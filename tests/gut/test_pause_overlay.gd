extends GutTest

const Home := preload("res://scenes/home.tscn")
const Match := preload("res://scenes/full_court_match.tscn")
const Bracket := preload("res://scenes/campaign_bracket.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")

var _settings_path: String


func before_each() -> void:
	get_tree().paused = false
	_settings_path = "user://gut_pause_overlay_%s.cfg" % Time.get_ticks_usec()


func after_each() -> void:
	get_tree().paused = false
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func test_escape_opens_the_pause_overlay_instead_of_leaving_the_match() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var match_view: Node = _start_home_match(app)
	var overlay: Control = match_view.get_node("%Pause")

	assert_false(overlay.visible)
	assert_false(get_tree().paused)
	assert_false(app.get_node("%HomeMenu").visible)

	get_viewport().push_input(_escape())

	assert_true(overlay.visible)
	assert_true(get_tree().paused)
	assert_same(app.get("_active_content"), match_view)
	assert_false(app.get_node("%HomeMenu").visible)
	assert_true(overlay.get_node("%PauseUnpause").has_focus())

	get_viewport().push_input(_escape())

	assert_false(overlay.visible)
	assert_false(get_tree().paused)
	assert_same(app.get("_active_content"), match_view)


func test_pause_button_opens_the_overlay_for_a_mouse_only_player() -> void:
	var match_view: Node = _match()
	var overlay: Control = match_view.get_node("%Pause")
	var pause_button: Button = match_view.get_node("%PauseButton")

	assert_false(overlay.visible)
	assert_null(overlay.find_child("Hint", true, false))
	pause_button.pressed.emit()
	assert_true(overlay.visible)
	assert_true(get_tree().paused)

	overlay.get_node("%PauseUnpause").pressed.emit()
	assert_false(overlay.visible)
	assert_false(get_tree().paused)


func test_bracket_escape_opens_the_shared_pause_overlay_without_a_pause_button() -> void:
	var bracket := Bracket.instantiate()
	bracket.run = CampaignRun.new(null, 823)
	bracket.run.begin_draft()
	add_child_autofree(bracket)
	var overlay: Control = bracket.get_node("Pause")
	assert_null(overlay.find_child("Hint", true, false))

	get_viewport().push_input(_escape())
	assert_true(overlay.visible)
	assert_true(get_tree().paused)
	assert_eq(overlay.get_node("%PauseExit").text, "Back")
	overlay.get_node("%PauseUnpause").pressed.emit()
	assert_false(get_tree().paused)

	assert_null(bracket.find_child("PauseButton", true, false))
	bracket.open_pause()
	assert_true(overlay.visible)
	assert_true(get_tree().paused)
	overlay.get_node("%PauseUnpause").pressed.emit()
	assert_false(get_tree().paused)
	assert_null(bracket.find_child("ExitToLobby", true, false))


func test_bracket_pause_exit_uses_the_lobby_return_signal() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var run := CampaignRun.new(null, 824)
	run.begin_draft()
	app.campaign = run
	app._show_bracket()
	var bracket: Node = app.get("_active_content")
	assert_not_null(bracket)
	bracket.open_pause()
	bracket.get_node("Pause").get_node("%PauseExit").pressed.emit()
	assert_null(app.get("_active_content"))
	assert_true(app.get_node("%HomeMenu").visible)
	assert_false(get_tree().paused)


func test_paused_match_freezes_the_replay_and_the_game_state() -> void:
	var match_view: Node = _match()
	var court: CourtView = match_view.get_node("%Court")
	var game: GameState = match_view.game
	_start_automatic_turnover(match_view)
	assert_true(court.is_playing())
	var playback: Tween = court._sequence_tween
	var elapsed := playback.get_total_elapsed_time()
	var frozen := _state_snapshot(match_view)

	get_viewport().push_input(_escape())
	assert_true(get_tree().paused)

	await wait_process_frames(8)

	assert_true(court.is_playing())
	assert_almost_eq(playback.get_total_elapsed_time(), elapsed, 0.0001)
	assert_eq(_state_snapshot(match_view), frozen)
	assert_eq(game.possession_number, frozen["possession"])
	assert_true(match_view._pause.is_open())


func test_pausing_mid_playback_resumes_without_losing_or_repeating_events() -> void:
	var paused_match: Node = _match()
	var control_match: Node = _match()
	var paused_court: CourtView = paused_match.get_node("%Court")
	var control_court: CourtView = control_match.get_node("%Court")

	_start_automatic_turnover(paused_match)
	_start_automatic_turnover(control_match)
	_step(paused_court, 0.5)
	_step(control_court, 0.5)
	var possession_at_pause: int = paused_match.game.possession_number

	get_viewport().push_input(_escape())
	assert_true(get_tree().paused)
	await wait_process_frames(6)
	assert_eq(paused_match.game.possession_number, possession_at_pause)

	get_viewport().push_input(_escape())
	assert_false(get_tree().paused)

	_finish_playback(paused_court)
	_finish_playback(control_court)

	assert_eq(_state_snapshot(paused_match), _state_snapshot(control_match))
	assert_false(paused_court.is_playing())
	assert_false(control_court.is_playing())
	assert_false(paused_match._pause.is_open())


func test_pause_settings_round_trip_returns_to_the_paused_overlay_and_saves() -> void:
	var match_view: Node = _match()
	var overlay: Control = match_view.get_node("%Pause")
	var preferences: CoachPreferences = match_view.preferences
	var menu: Control = overlay.get_node("%PauseMenu")
	var page: Control = overlay.get_node("%PauseSettingsPage")

	get_viewport().push_input(_escape())
	overlay.get_node("%PauseSettings").pressed.emit()

	assert_true(page.visible)
	assert_false(menu.visible)
	assert_true(get_tree().paused)
	assert_null(page.find_child("PauseStartingFive", true, false))
	assert_eq(page.get_node("%Back").text, "Back")

	var window_size: OptionButton = page.get_node("%WindowSize")
	assert_eq(window_size.item_count, Preferences.WINDOW_SIZES.size())
	window_size.select(1)
	window_size.item_selected.emit(1)
	assert_eq(preferences.window_size, Preferences.WINDOW_SIZES[1])

	var fullscreen: CheckButton = page.get_node("%Fullscreen")
	fullscreen.button_pressed = true
	fullscreen.toggled.emit(true)
	assert_true(preferences.fullscreen)
	assert_eq(fullscreen.text, "On")
	assert_true(window_size.disabled)

	var fast_animations := page.get_node("%AnimationSpeed") as CheckButton
	assert_false(fast_animations.button_pressed)
	fast_animations.button_pressed = true
	assert_true(preferences.fast_animations)
	assert_eq(fast_animations.text, "5×")
	assert_eq(fast_animations.get_theme_color("font_hover_pressed_color"), PlaybookTheme.TEXT_ON_DARK)
	assert_same(fast_animations.get_theme_stylebox("hover_pressed"),
		fast_animations.get_theme_stylebox("hover"))

	page.get_node("%Back").pressed.emit()
	assert_true(menu.visible)
	assert_false(page.visible)
	assert_true(get_tree().paused)
	assert_same(match_view.get_node("%Pause"), overlay)

	var restored := Preferences.new(_settings_path)
	assert_eq(restored.load_saved(), OK)
	assert_true(restored.fullscreen)
	assert_true(restored.fast_animations)
	assert_eq(restored.window_size, Preferences.WINDOW_SIZES[1])

	get_viewport().push_input(_escape())
	assert_false(get_tree().paused)
	assert_false(overlay.visible)


func test_escape_from_the_pause_settings_page_returns_to_the_paused_menu() -> void:
	var match_view: Node = _match()
	var overlay: Control = match_view.get_node("%Pause")

	get_viewport().push_input(_escape())
	overlay.get_node("%PauseSettings").pressed.emit()
	assert_true(overlay.get_node("%PauseSettingsPage").visible)

	get_viewport().push_input(_escape())

	assert_true(overlay.get_node("%PauseMenu").visible)
	assert_false(overlay.get_node("%PauseSettingsPage").visible)
	assert_true(get_tree().paused)
	assert_true(overlay.visible)


func test_exit_to_lobby_unpauses_returns_home_and_frees_the_match() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var match_view: Node = _start_home_match(app)
	var overlay: Control = match_view.get_node("%Pause")

	get_viewport().push_input(_escape())
	assert_true(get_tree().paused)

	overlay.get_node("%PauseExit").pressed.emit()

	assert_false(get_tree().paused)
	assert_false(overlay.visible)
	assert_eq(app.get("_active_content").scene_file_path, "res://scenes/campaign_bracket.tscn")
	assert_not_null(app.get("campaign"))
	assert_false(match_view.is_inside_tree())

	await wait_process_frames(3)

	assert_false(is_instance_valid(match_view))
	assert_false(get_tree().paused)


func test_pause_works_while_the_playbook_is_open_and_keeps_the_selection() -> void:
	var match_view: Node = _match()
	var clipboard: Control = match_view.get_node("%Clipboard")
	var tab: Button = match_view.get_node("%ClipboardTab")
	var sheet: Control = match_view.get_node("%Sheet")
	var overlay: Control = match_view.get_node("%Pause")

	tab.mouse_entered.emit()
	assert_false(sheet.visible, "Hovering the tab must not open the playbook.")
	tab.pressed.emit()
	assert_true(sheet.visible)
	assert_eq(clipboard.get("_open"), true)
	var offer_before: Variant = clipboard.get("_offer")
	assert_not_null(offer_before)

	match_view.get_node("%PauseButton").pressed.emit()
	assert_true(overlay.visible)
	assert_true(get_tree().paused)

	await wait_process_frames(6)

	assert_eq(clipboard.get("_open"), true)
	assert_true(sheet.visible)
	assert_same(clipboard.get("_offer"), offer_before)

	get_viewport().push_input(_escape())

	assert_false(get_tree().paused)
	assert_eq(clipboard.get("_open"), true)
	assert_true(sheet.visible)
	assert_same(clipboard.get("_offer"), offer_before)
	assert_true(match_view.game.active_side == GameState.Side.PLAYER)


func test_pause_overlay_encloses_its_controls_at_both_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_view := Match.instantiate()
		match_view.preferences = Preferences.new(_settings_path)
		viewport.add_child(match_view)
		await wait_process_frames(3)
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var overlay: Control = match_view.get_node("%Pause")

		match_view.get_node("%PauseButton").pressed.emit()
		assert_true(overlay.visible, str(viewport_size))
		assert_true(get_tree().paused, str(viewport_size))
		await wait_process_frames(2)

		assert_eq(overlay.size, Vector2(viewport_size), str(viewport_size))
		for node_name: String in ["PauseMenu", "PauseUnpause", "PauseSettings", "PauseExit"]:
			var control: Control = overlay.get_node("%" + node_name)
			assert_true(bounds.encloses(control.get_global_rect()), "%s %s" % [viewport_size, node_name])

		overlay.get_node("%PauseSettings").pressed.emit()
		await wait_process_frames(2)
		var page := overlay.get_node("%PauseSettingsPage") as Control
		assert_true(bounds.encloses(page.get_global_rect()))
		for node_name: String in ["Fullscreen", "WindowSize", "AnimationSpeed", "Back"]:
			var control: Control = page.get_node("%" + node_name)
			assert_true(bounds.encloses(control.get_global_rect()), "%s %s" % [viewport_size, node_name])

		page.get_node("%Back").pressed.emit()
		overlay.get_node("%PauseUnpause").pressed.emit()
		assert_false(get_tree().paused, str(viewport_size))


func test_tearing_down_the_match_while_paused_releases_the_tree() -> void:
	var match_view := Match.instantiate()
	match_view.preferences = Preferences.new(_settings_path)
	add_child(match_view)
	get_viewport().push_input(_escape())
	assert_true(get_tree().paused)

	match_view.free()

	assert_false(get_tree().paused)


func _match() -> Node:
	var match_view := Match.instantiate()
	match_view.preferences = Preferences.new(_settings_path)
	add_child_autofree(match_view)
	return match_view


func _start_home_match(app: Node) -> Node:
	app.get_node("%Play").pressed.emit()
	var run := CampaignRun.new(null, 417)
	run.begin_draft()
	for pick: int in 7:
		assert_eq(run.choose_draft_candidate(pick % 2), OK)
	app._on_campaign_ready(run)
	var bracket: Node = app.get("_active_content")
	assert_not_null(bracket)
	app._launch_campaign_match(0)
	var match_view: Node = app.get("_active_content")
	assert_not_null(match_view)
	assert_eq(match_view.get_node("%Pause").get_node("%PauseExit").text, "Back")
	return match_view


func _state_snapshot(match_view: Node) -> Dictionary:
	var game: GameState = match_view.game
	return {
		"player_score": game.player_score,
		"opponent_score": game.opponent_score,
		"possession": game.possession_number,
		"quarter": game.quarter,
		"quarter_possession": game.quarter_possession_number,
		"side": game.active_side,
		"calls": game.play_calls,
		"rng": game._rng.state,
		"pending": match_view._pending_events.size(),
	}


func _step(court: CourtView, seconds: float) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)


func _start_automatic_turnover(match_view: Node) -> void:
	var game: GameState = match_view.game
	game._hand.clear()
	game._possession_participants.assign(game.roster)
	game._play_calls = 0
	match_view._refresh()
	match_view._resolve_empty_player_possession()


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		_step(court, 5.0)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")


func _escape() -> InputEventKey:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	return escape
