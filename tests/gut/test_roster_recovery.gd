extends GutTest

const RecoveryOverlay := preload("res://scripts/presentation/roster_recovery_overlay.gd")
const Match := preload("res://scenes/full_court_match.tscn")


func test_fatigue_soft_cap_preserves_threshold_progress_and_continues_above_six() -> void:
	var game := AlphaMatch.start([], 1, false)
	var condition := game._player_conditions[game.roster[0]] as GameState.PlayerCondition
	condition.exhaustion = 5
	condition.exhaustion_fraction = 0.5

	game._record_exhaustion_gain(condition, 4.0)

	assert_eq(condition.exhaustion, 6, "A large event crosses the six-point threshold at reduced slope.")
	assert_almost_eq(condition.exhaustion_fraction, 0.875, 0.0001)
	game._record_exhaustion_gain(condition, 4.0)
	assert_eq(condition.exhaustion, 7, "The soft cap still allows fatigue to grow above six.")
	assert_almost_eq(condition.exhaustion_fraction, 0.875, 0.0001)


func test_two_inactive_resolved_calls_restore_one_point_but_reserves_use_existing_recovery() -> void:
	var game := AlphaMatch.start([], 1, false)
	var resting := game.roster[Player.Position.C]
	var starter_condition := game._player_conditions[resting] as GameState.PlayerCondition
	var reserve := game.get_bench_roster()[0]
	var reserve_condition := game._bench_conditions[reserve] as GameState.PlayerCondition
	starter_condition.exhaustion = 2
	reserve_condition.exhaustion = 2
	var context := PlayContext.new()
	context.actor = game.roster[Player.Position.PG]
	context.screener = resting

	game._update_inactive_rest(context)
	game._update_inactive_rest(context)
	assert_eq(starter_condition.exhaustion, 2, "A named screener counts as participating.")
	assert_eq(starter_condition.consecutive_inactive_calls, 0)
	context.screener = null
	game._update_inactive_rest(context)
	assert_eq(starter_condition.exhaustion, 2, "One inactive call does not restore fatigue.")
	game._update_inactive_rest(context)
	assert_eq(starter_condition.exhaustion, 1, "The second consecutive inactive call restores one point.")
	assert_eq(reserve_condition.exhaustion, 2, "Reserves keep the existing bench recovery schedule.")


func test_accepted_calls_advance_the_inactivity_clock() -> void:
	var game := AlphaMatch.start([], 1, false)
	var resting := game.roster[Player.Position.C]
	var condition := game._player_conditions[resting] as GameState.PlayerCondition
	condition.exhaustion = 2
	var context := game.preview_call(0, game.roster[Player.Position.PG])
	assert_eq(context.reason, PlayContext.IllegalReason.NONE)
	var events: Array[GameState.PossessionEvent] = []

	game._accept_call(context, events)
	assert_eq(condition.consecutive_inactive_calls, 1)
	game._accept_call(context, events)

	assert_eq(condition.exhaustion, 1)
	assert_eq(condition.consecutive_inactive_calls, 0)


func test_rest_clears_fractional_fatigue_when_integer_exhaustion_reaches_zero() -> void:
	var game := AlphaMatch.start([], 1, false)
	var resting := game.roster[Player.Position.C]
	var condition := game._player_conditions[resting] as GameState.PlayerCondition
	condition.exhaustion = 1
	condition.exhaustion_fraction = 0.4
	var context := PlayContext.new()
	context.actor = game.roster[Player.Position.PG]

	game._update_inactive_rest(context)
	game._update_inactive_rest(context)

	assert_eq(condition.exhaustion, 0)
	assert_almost_eq(condition.exhaustion_fraction, 0.0, 0.0001)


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
