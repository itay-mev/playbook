extends GutTest

const RecoveryOverlay := preload("res://scripts/presentation/roster_recovery_overlay.gd")
const Match := preload("res://scenes/full_court_match.tscn")


func test_fatigue_gain_keeps_fractional_trait_progress_without_a_soft_cap() -> void:
	var game := AlphaMatch.start([], 1, false)
	var condition := game._player_conditions[game.roster[0]] as GameState.PlayerCondition
	condition.exhaustion_fraction = 0.5

	game._record_exhaustion_gain(condition, 0.75)

	assert_eq(condition.exhaustion, 1)
	assert_almost_eq(condition.exhaustion_fraction, 0.25, 0.0001)
	condition.exhaustion = 7
	game._record_exhaustion_gain(condition, 1.0)
	assert_eq(condition.exhaustion, 8, "Exhaustion continues to grow without the superseded soft cap.")


func test_play_recovery_and_gain_rates_use_role_and_stamina() -> void:
	var game := AlphaMatch.start([], 1, false)
	var shooter := game.roster[Player.Position.PG]
	var teammate := game.roster[Player.Position.C]
	var outsider := game.roster[Player.Position.SG]
	shooter.stats.stamina = 99
	teammate.stats.stamina = 50
	outsider.stats.stamina = 0

	assert_almost_eq(game._play_recovery_chance(true, true, shooter), 0.0495, 0.0001)
	assert_almost_eq(game._play_recovery_chance(false, true, teammate), 0.175, 0.0001)
	assert_almost_eq(game._play_recovery_chance(false, false, outsider), 0.30, 0.0001)
	assert_almost_eq(game._play_exhaustion_chance(true, true, shooter), 0.901, 0.0001)
	assert_almost_eq(game._play_exhaustion_chance(false, true, teammate), 0.45, 0.0001)
	assert_almost_eq(game._play_exhaustion_chance(false, false, outsider), 0.10, 0.0001)


func test_roster_category_ratings_match_the_six_issue_groups() -> void:
	var player := Player.new()
	player.stats = PlayerStats.new()
	player.stats.close_shot = 80
	player.stats.driving_layup = 60
	player.stats.mid_range_shot = 70
	player.stats.three_point_shot = 80
	player.stats.free_throw = 90
	player.stats.interior_defense = 50
	player.stats.perimeter_defense = 60
	player.stats.steal = 70
	player.stats.block = 80
	player.stats.aggression = 90
	player.stats.speed = 70
	player.stats.strength = 80
	player.stats.vertical = 90
	player.stats.stamina = 50

	assert_eq(RecoveryOverlay.category_rating(player, 0), 70)
	assert_eq(RecoveryOverlay.category_rating(player, 1), 80)
	assert_eq(RecoveryOverlay.category_rating(player, 3), 70)
	assert_eq(RecoveryOverlay.category_rating(player, 5), 73)


func test_roster_button_stays_put_when_clipboard_changes_position() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	await wait_process_frames(2)
	var clipboard: Control = match_scene._clipboard
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	var roster_button: Button = overlay.get_node("RosterBenchToggle")
	var button_bounds := roster_button.get_global_rect()
	var closed_position := clipboard.position
	match_scene._clipboard._set_open(true, false)
	assert_ne(clipboard.position, closed_position, "The clipboard moved.")
	assert_eq(roster_button.get_global_rect(), button_bounds,
		"The roster button is stationary in the same frame as the clipboard opens.")
	match_scene._clipboard.close_drawer()
	await wait_seconds(0.25)
	assert_eq(roster_button.get_global_rect(), button_bounds,
		"The roster button is stationary after the drawer finishes sliding.")
	match_scene._set_playback_input(true)
	assert_false(roster_button.visible, "Replay still hides the live roster button.")


func test_mouse_toggle_closes_clipboard_when_modal_opens_and_keeps_it_closed() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
		var button: Button = overlay.get_node("RosterBenchToggle")
		match_scene._clipboard._set_open(true, false)
		await wait_process_frames(2)
		assert_true(match_scene._clipboard._open)

		_push_mouse_click(button)
		await wait_process_frames(1)
		assert_true(overlay.is_open(), "A mouse click opens the roster modal at %s." % viewport_size)
		assert_false(match_scene._clipboard._open, "Opening the modal closes the clipboard.")
		_push_mouse_click(button)
		await wait_process_frames(1)
		assert_false(overlay.is_open(), "Clicking the physical bench toggle closes the modal at %s." % viewport_size)
		assert_false(match_scene._clipboard._open, "Closing the modal leaves the clipboard closed.")


func test_escape_closes_roster_before_pause_and_modal_blocks_background_enter() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	var button: Button = overlay.get_node("RosterBenchToggle")
	match_scene._clipboard._set_open(true, false)
	_push_mouse_click(button)
	await wait_process_frames(1)
	assert_true(overlay.is_open())
	assert_same(viewport.gui_get_focus_owner(), overlay._close_button, "Opening the modal focuses Close.")

	var tab: Button = match_scene.get_node("%ClipboardTab")
	watch_signals(match_scene._clipboard)
	tab.grab_focus()
	assert_same(viewport.gui_get_focus_owner(), tab, "Fixture can focus the background clipboard tab.")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	viewport.push_input(enter)
	await wait_process_frames(1)
	assert_signal_not_emitted(match_scene._clipboard, "play_committed")
	assert_same(viewport.gui_get_focus_owner(), overlay._close_button)

	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape)
	assert_false(overlay.is_open(), "Escape closes the roster first.")
	assert_false(match_scene.get_node("%Pause").is_open(), "Escape did not open the pause overlay.")


func test_pointer_focus_transfers_keep_rings_hidden_until_keyboard_navigation() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	var roster: Button = overlay._bench_button
	var close: Button = overlay._close_button
	var playbook: Button = overlay._playbook_button

	_push_mouse_click(roster)
	assert_same(viewport.gui_get_focus_owner(), close)
	assert_true(close.get_theme_stylebox("focus") is StyleBoxEmpty)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape)
	assert_false(overlay.is_open())
	assert_same(viewport.gui_get_focus_owner(), roster)
	assert_true(roster.get_theme_stylebox("focus") is StyleBoxEmpty)

	_push_mouse_click(roster)
	await wait_process_frames(1)
	_push_mouse_click(playbook)
	await wait_process_frames(1)
	assert_true(overlay._deck_viewer.is_open())
	_push_mouse_click(overlay._deck_viewer._close_button)
	assert_same(viewport.gui_get_focus_owner(), playbook)
	assert_true(playbook.get_theme_stylebox("focus") is StyleBoxEmpty)

	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	viewport.push_input(tab)
	assert_same(viewport.gui_get_focus_owner(), close)
	assert_false(close.get_theme_stylebox("focus") is StyleBoxEmpty)


func _push_mouse_click(control: Control) -> void:
	var viewport := control.get_viewport()
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	assert_same(viewport.gui_get_hovered_control(), control, "Bench toggle receives pointer at %s." % point)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	viewport.push_input(click, true)
	click = click.duplicate() as InputEventMouseButton
	click.pressed = false
	viewport.push_input(click, true)
