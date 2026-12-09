extends GutTest
## Interaction and visual-state regressions for issue #221.

const Home := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")
const Run := preload("res://scripts/campaign_run.gd")
const DraftScreen := preload("res://scenes/campaign_draft.tscn")
const BracketScreen := preload("res://scenes/campaign_bracket.tscn")

var _settings_path: String
var _campaign_path: String


func before_each() -> void:
	_settings_path = "user://gut_issue_221_%s.cfg" % Time.get_ticks_usec()
	_campaign_path = _settings_path.get_basename() + "_campaign"


func after_each() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	var campaign_dir := DirAccess.open(_campaign_path)
	if campaign_dir != null:
		for filename: String in campaign_dir.get_files():
			campaign_dir.remove(filename)
		DirAccess.remove_absolute(_campaign_path)


func test_mouse_activation_clears_focus_ring_and_keyboard_restores_it() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	await wait_process_frames(1)
	var play := app.get_node("%Play") as Button
	var feedback := app.get_node("ButtonStateFeedback")
	assert_eq(play.focus_mode, Control.FOCUS_ALL, "Keyboard navigation remains enabled")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	feedback._on_button_gui_input(click, play)
	assert_true(play.get_theme_stylebox("focus") is StyleBoxEmpty,
		"Mouse activation does not leave a keyboard focus ring")
	feedback._restore_keyboard_focus_style()
	assert_false(play.get_theme_stylebox("focus") is StyleBoxEmpty,
		"Keyboard activation restores a visible focus keyline")


func test_disabled_bracket_nodes_are_static_and_only_next_match_is_focusable() -> void:
	var run := Run.new(null, 221)
	run.begin_draft()
	assert_eq(run.record_result(0, 80, 70), OK)
	assert_eq(run.skip_between_match_event(), OK)
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	var active := screen._round_buttons[1][0] as Button
	var completed := screen._round_buttons[0][0] as Button
	var future := screen._round_buttons[2][0] as Button
	assert_false(active.disabled)
	assert_eq(active.focus_mode, Control.FOCUS_ALL)
	assert_true(completed.disabled)
	assert_eq(completed.focus_mode, Control.FOCUS_NONE)
	var completed_style := completed.get_theme_stylebox("disabled") as StyleBoxFlat
	assert_eq(completed_style.bg_color, PlaybookTheme.PAPER,
		"Completed scores remain readable static cards")
	assert_eq(completed_style.border_color, PlaybookTheme.INK,
		"Completed scores do not carry the progression highlight")
	assert_true(future.disabled)
	assert_eq(future.focus_mode, Control.FOCUS_NONE)
	assert_eq((future.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color,
		PlaybookTheme.ARENA_PANEL, "Future nodes use a muted static surface")


func test_replace_slot_dialog_uses_opaque_readable_paper_and_labeled_actions() -> void:
	var screen := DraftScreen.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	var dialog: ConfirmationDialog = screen._overwrite_dialog
	assert_true(dialog.is_embedded(), "The confirmation is rendered in the game UI")
	assert_eq(dialog.title, "Replace campaign slot?")
	assert_string_contains(dialog.dialog_text, "saved run")
	assert_string_contains(dialog.dialog_text, "Continue?")
	var panel := dialog.get_theme_stylebox("panel") as StyleBoxFlat
	var title_frame := dialog.get_theme_stylebox("embedded_border") as StyleBoxFlat
	assert_eq(title_frame.bg_color, PlaybookTheme.PAPER)
	assert_eq(title_frame.border_color, PlaybookTheme.INK)
	assert_gte(title_frame.expand_margin_top, float(dialog.get_theme_constant("title_height")))
	assert_eq(dialog.get_theme_color("title_color"), PlaybookTheme.INK)
	assert_eq(panel.bg_color, PlaybookTheme.PAPER)
	assert_eq(panel.bg_color.a, 1.0)
	assert_eq(dialog.get_ok_button().text, "OK")
	assert_eq(dialog.get_cancel_button().text, "Cancel")
	assert_eq((dialog.get_ok_button().get_theme_stylebox("normal") as StyleBoxFlat).bg_color,
		PlaybookTheme.ACCENT)
	assert_eq((dialog.get_cancel_button().get_theme_stylebox("normal") as StyleBoxFlat).bg_color,
		PlaybookTheme.PAPER)
