extends SceneTree

const HomeScene := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")

var failed := false
var destination := ""
var dimensions := Vector2i.ZERO


func _initialize() -> void:
	verify.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("VISUAL CHECK: " + message)


func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		check(false, "No rendered image for " + label)
		return
	check(image.get_size() == dimensions, "Unexpected render size for " + label)
	check(image.save_png(destination.path_join(label + ".png")) == OK,
		"Could not write " + label)
	print("CAPTURED ", label, " ", image.get_size())


func click(button: BaseButton) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		check(false, "Expected visible, enabled control")
		return
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down: bool in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = center
		input.global_position = center
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(input, true)
	await process_frame
	await process_frame


func verify() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 3:
		quit(2)
		return
	dimensions = Vector2i(int(arguments[0]), int(arguments[1]))
	destination = arguments[2]
	root.size = dimensions
	var app := HomeScene.instantiate()
	app.preferences = Preferences.new(destination.path_join("isolated-preferences.cfg"))
	app.preferences.window_size = dimensions
	app.campaign_save_directory = destination.path_join("isolated-saves")
	root.add_child(app)
	await process_frame
	var title := app.get_node("%HomeMenu/Title") as Label
	check(title.get_theme_font("font") == PlaybookTheme.DISPLAY_FONT, "Default title face")
	await capture("01-menu")

	var run := CampaignRun.new(null, 190)
	run.coach_id = "old_school_grinder"
	run.save_directory = app.campaign_save_directory
	run.begin_draft()
	for _index: int in run.draft_candidates.size():
		check(run.choose_draft_candidate(0) == OK, "Draft fixture pick")
	check(run.record_result(0, 81, 73) == OK, "Completed-match scoreboard fixture")
	if run.has_between_match_event():
		check(run.skip_between_match_event() == OK, "Clear fixture event before the next match")
	app.campaign = run
	app.get_node("%HomeMenu").hide()
	app._show_bracket()
	await process_frame
	var bracket: Control = app._active_content
	check(bracket.find_child("BracketRounds", true, false) != null, "Bracket loaded")
	await capture("02-bracket")
	var next_match: Button
	for button: Button in bracket.find_children("*", "Button", true, false):
		if button.text == "Continue to Match":
			next_match = button
			break
	await click(next_match)
	var match_view: Node = app._active_content
	if match_view.scene_file_path != "res://scenes/full_court_match.tscn":
		check(false, "Bracket Continue did not launch a match")
		quit(1)
		return
	var score := match_view.get_node("%Score") as Label
	var coach := match_view.get_node("%CoachInfo") as Label
	check(score.get_theme_font("font") == PlaybookTheme.SCOREBOARD_FONT, "Scoreboard face")
	check(coach.visible and coach.get_theme_font("font") == PlaybookTheme.SCOREBOARD_FONT,
		"Campaign coach scoreboard line")
	await capture("03-scoreboard")
	var first := coach.get_character_bounds(0)
	var last := coach.get_character_bounds(coach.text.length() - 1)
	var coach_rect := Rect2(Vector2(-1, -1), coach.size + Vector2(2, 2))
	check(first.has_area() and last.has_area() and coach_rect.encloses(first)
		and coach_rect.encloses(last), "Coach line glyphs fit")

	var clipboard: Control = match_view.get_node("OverlayLayer/Overlay/Clipboard")
	var tab := clipboard.find_child("ClipboardTab", true, false) as Button
	await click(tab)
	await create_timer(0.35).timeout
	var tiles := clipboard.find_child("PlayTiles", true, false) as Control
	check(tiles.get_child_count() > 0 and tiles.is_visible_in_tree(), "Visible hand cards")
	if tiles.get_child_count() > 0:
		var card_title := tiles.get_child(0).get_node("Title") as Label
		check(card_title.get_theme_font("font") == PlaybookTheme.DISPLAY_FONT, "Card title face")
	await capture("04-hand")

	await click(tab)
	await create_timer(0.35).timeout
	var roster := match_view.find_child("RosterBenchToggle", true, false) as Button
	await click(roster)
	var overlay: RosterRecoveryOverlay = match_view.get_node("OverlayLayer/Overlay/RosterRecoveryOverlay")
	check(overlay.is_open(), "Roster opens through its visible button")
	await capture("05-roster")
	quit(1 if failed else 0)
