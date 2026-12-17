extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const CameraProjection := preload("res://scripts/full_court_projection.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action
const OpponentAppearanceGenerator := preload("res://scripts/opponent_appearance_generator.gd")
const Catalog := preload("res://resources/player_appearance_catalog.tres")


func test_referee_is_projected_and_ball_origin_tracks_the_raised_handoff_point() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var referee: CourtReferee = court.referee
	assert_false(court.visible)
	assert_true(arena.referee_art.is_visible_in_tree())
	assert_eq(arena.referee_art.get_parent(), arena)
	var floor_point := CameraProjection.to_floor(referee.position)
	assert_eq(arena.referee_art.position, arena.camera.project(floor_point).round())
	assert_eq(arena.referee_art.z_index, arena._depth_layer(floor_point))

	var shooter := court.get_player(&"PG")
	assert_eq(arena.referee_art._sheet.get_size(), Vector2(96, 36))
	referee.call_foul()
	arena.update_projection()
	assert_eq(arena.referee_art.pose, CourtReferee.Pose.FOUL)
	court.cancel_playback()
	assert_eq(referee.pose, CourtReferee.Pose.READY)
	court._begin_referee_approach()
	arena.update_projection()
	assert_eq(arena.referee_art.pose, CourtReferee.Pose.MOVING)
	var handoff_target := court._referee_handoff_target()
	assert_eq(handoff_target, Vector2(390.0, 110.0))
	var target_floor := CameraProjection.to_floor(handoff_target)
	assert_lt(target_floor.distance_to(Vector2(-42.2, 0.0)), 2.0,
		"The referee meets the ball under the active rim.")
	var shooter_floor := CameraProjection.to_floor(CourtView.FREE_THROW_LINE)
	assert_gt(target_floor.distance_to(shooter_floor), 10.0,
		"The referee passes the ball from the hoop to the shooter at the line.")
	court._begin_referee_pass(shooter)
	arena.update_projection()
	assert_true(arena.referee_hand_art.visible)
	assert_eq(arena.referee_art.pose, CourtReferee.Pose.READY)
	var ball_floor := CameraProjection.to_floor(court.to_local(court.ball.global_position))
	var lifted_ball := arena.camera.project(ball_floor, CourtBall.HAND_HEIGHT).round()
	assert_eq(arena.referee_hand_art.position, lifted_ball)
	assert_eq(arena.ball_art.position, lifted_ball)
	assert_gt(lifted_ball.x, arena.referee_art.position.x + 6.0)
	court._advance_referee_pass(1.0, shooter)
	court.ball.attach_to(shooter)
	arena.update_projection()
	assert_false(arena.referee_hand_art.visible)
	assert_eq(arena.referee_art.pose, CourtReferee.Pose.MOVING)
	court._finish_referee_handoff()
	assert_eq(referee.pose, CourtReferee.Pose.READY)
	assert_eq(court.ball.handler, shooter)

func test_roster_overlay_replaces_team_heat_hud_and_campaign_player_heat_remains_available() -> void:
	var standalone := Match.instantiate()
	add_child_autofree(standalone)
	assert_null(standalone.get_node_or_null("%TeamHeat"))
	assert_false(standalone.game.campaign_rules_enabled)
	var standalone_overlay: RosterRecoveryOverlay = standalone._roster_recovery
	assert_true(standalone_overlay.get_node("RosterBenchToggle").visible)
	standalone_overlay._open_modal()
	assert_eq(standalone_overlay._roster_columns.get_child_count(), 2)
	for column: VBoxContainer in standalone_overlay._roster_columns.get_children():
		assert_eq(column.get_child_count(), 6, "Each roster column shows five players under its heading.")
	standalone_overlay._close_modal()

	var campaign := Match.instantiate()
	campaign.campaign_mode = true
	add_child_autofree(campaign)
	assert_null(campaign.get_node_or_null("%TeamHeat"))
	assert_true(campaign.game.campaign_rules_enabled)
	var campaign_overlay: RosterRecoveryOverlay = campaign._roster_recovery
	assert_true(campaign_overlay.get_node("RosterBenchToggle").visible)
	var player: Player = campaign.game.roster[0]
	assert_eq(campaign.game.add_player_heat(player, 1), 1)
	assert_eq(campaign.game.get_player_heat(player), 1)


func test_intermission_walk_and_crowd_do_not_advance_match_playback() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var home := court.get_player(&"PG")
	var away := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var home_start := home.position
	var away_start := away.position
	var movement := court.move_to_bench_huddles()
	movement.pause()
	movement.custom_step(0.5)
	assert_ne(home.position, home_start)
	assert_ne(away.position, away_start)
	assert_false(court.is_playing())
	assert_eq(match_scene.game.quarter, 1)
	movement.custom_step(1.0)
	assert_lt(home.position.y, CourtView.MIDCOURT.y)
	assert_gt(away.position.y, CourtView.MIDCOURT.y)

	arena.set_crowd_reacting(true)
	arena._process(FullCourtArena.CROWD_REACTION_INTERVAL)
	assert_eq(arena._crowd_frame, 1)
	arena.set_crowd_reacting(false)
	arena._process(FullCourtArena.CROWD_REACTION_INTERVAL)
	assert_eq(arena._crowd_frame, 0)


func test_quarter_break_starts_huddle_and_recovers_active_exhaustion_once() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var starter: Player = game.roster[0]
	game._player_conditions[starter].exhaustion = 2

	match_scene._enter_quarter_break()
	var movement: Tween = match_scene._intermission_tween
	assert_eq(game.get_player_exhaustion(starter), 1)
	assert_true(arena._crowd_reacting)
	assert_true(movement.is_running())
	match_scene._enter_quarter_break()
	assert_eq(game.get_player_exhaustion(starter), 1)

	match_scene.continue_after_quarter_break()
	assert_false(arena._crowd_reacting)
	assert_false(movement.is_running())
	assert_null(match_scene._intermission_tween)
	assert_false(match_scene.team_roster.substitution_window_open)
	assert_eq(court.get_player(&"PG").position, court.formation_positions()[court.get_player(&"PG")])


func test_playback_stops_at_each_quarter_break_until_the_roster_panel_continues() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var court: CourtView = match_scene.get_node("%Court")
	var panel: RosterPanel = match_scene._roster_panel
	var card: EndOfQuarterCard = match_scene._quarter_card

	# A tied game goes to overtime (#134), so give the home team a lead up front
	# to keep this quarter-break test inside regulation.
	game.player_score = 2

	for completed_quarter: int in range(1, game.quarter_count + 1):
		for _possession: int in game.possessions_per_side_per_quarter:
			_force_no_legal_player_calls(match_scene)
			_finish_playback(court)
		if completed_quarter == game.quarter_count:
			assert_true(game.is_final)
			assert_false(panel.is_open)
			break

		assert_true(card.is_open)
		card.continue_requested.emit()
		assert_true(panel.is_open)
		assert_eq(game.quarter, completed_quarter + 1)
		var held_possession := game.possession_number
		match_scene._resolve_empty_player_possession()
		assert_eq(game.possession_number, held_possession)
		assert_false(court.is_playing())
		assert_false(match_scene._coach_can_act())

		if completed_quarter == 1:
			match_scene.open_pause()
			panel.continue_requested.emit()
			assert_true(panel.is_open)
			match_scene.get_node("%Pause").get_node("%PauseUnpause").pressed.emit()
			assert_false(get_tree().paused)
			assert_true(panel.is_open)
			var reserve := game.get_bench_roster()[0]
			panel.substitute_requested.emit(0, 0)
			assert_same(game.roster[0], reserve)
		panel.continue_requested.emit()
		assert_false(panel.is_open)
		assert_true(match_scene._coach_can_act())


func test_halftime_recovers_two_for_starters_and_bench_and_third_quarter_recovers_one() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var starter := game.roster[0]
	var reserve := game.get_bench_roster()[0]
	for expected_quarter: int in [3, 4]:
		while game.quarter < expected_quarter:
			game.resolve_end_possession()
		game._player_conditions[starter].exhaustion = 3
		game._bench_conditions[reserve].exhaustion = 3
		match_scene._enter_quarter_break()
		assert_eq(game.get_player_exhaustion(starter), expected_quarter - 2)
		assert_eq(game.get_player_exhaustion(reserve), expected_quarter - 2)
		match_scene.continue_after_quarter_break()


func test_quarter_break_actions_stay_outside_scrolling_content_and_tab_reaches_continue() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	match_scene._enter_quarter_break()
	var panel: RosterPanel = match_scene._roster_panel
	var content_scroll: ScrollContainer = panel.get_node("RosterModal/Frame/ContentScroll")
	var action_row: HBoxContainer = panel.get_node("RosterModal/Frame/ActionRow")
	var substitute: Button = panel.get_node("RosterModal/Frame/ActionRow/SubstituteButton")
	var continue_button: Button = panel.get_node("RosterModal/Frame/ActionRow/ContinueButton")
	var starters: HFlowContainer = panel.get_node("RosterModal/Frame/ContentScroll/Content/StarterBoxes")
	var bench: HFlowContainer = panel.get_node("RosterModal/Frame/ContentScroll/Content/BenchScroll/BenchBoxes")

	assert_same(action_row.get_parent(), panel.get_node("RosterModal/Frame"))
	assert_ne(action_row.get_parent(), content_scroll)
	assert_eq(substitute.focus_next, substitute.get_path_to(continue_button))
	assert_eq(continue_button.focus_mode, Control.FOCUS_ALL)
	assert_eq(substitute.get_theme_color("font_color"), PlaybookTheme.INK,
		"Substitute text stays ink colored while focused")
	assert_eq(substitute.get_theme_color("font_focus_color"), PlaybookTheme.INK)
	assert_eq(substitute.get_theme_color("font_hover_color"), PlaybookTheme.INK)
	assert_eq(substitute.get_theme_color("font_pressed_color"), PlaybookTheme.INK)
	assert_eq(substitute.get_theme_color("font_hover_pressed_color"), PlaybookTheme.INK)
	assert_eq(substitute.get_theme_color("font_disabled_color"), PlaybookTheme.INK)
	assert_eq(starters.get_child_count(), 5)
	assert_eq(bench.get_child_count(), 5)
	for box: Button in starters.get_children() + bench.get_children():
		assert_true(box is RosterPanel.PlayerBox)
	var first_starter := starters.get_child(0) as RosterPanel.PlayerBox
	assert_false(first_starter._can_drop_data(Vector2.ZERO, {"roster_kind": "bench", "roster_index": 0}))
	assert_false(first_starter._can_drop_data(Vector2.ZERO, {"playbook_roster_drag": true,
		"roster_kind": "bench", "roster_index": 0, "owner_id": -1}))
	var first_box: Control = starters.get_child(0)
	assert_eq(first_box.focus_next, first_box.get_path_to(starters.get_child(1)))
	var last_bench: Control = bench.get_child(bench.get_child_count() - 1)
	assert_eq(last_bench.focus_next, last_bench.get_path_to(continue_button))

func test_quarter_break_takes_focus_on_first_open_without_stealing_it_after_a_substitution() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var panel: RosterPanel = match_scene._roster_panel
	var starters: HFlowContainer = panel.get_node("RosterModal/Frame/ContentScroll/Content/StarterBoxes")
	var continue_button: Button = panel.get_node("RosterModal/Frame/ActionRow/ContinueButton")

	match_scene._enter_quarter_break()
	await get_tree().process_frame
	assert_same(get_viewport().gui_get_focus_owner(), starters.get_child(0))
	continue_button.grab_focus()
	panel.substitute_requested.emit(0, 0)
	await get_tree().process_frame
	assert_same(get_viewport().gui_get_focus_owner(), continue_button)

func test_dragging_bench_player_onto_starter_swaps_without_position_restrictions() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	match_scene._enter_quarter_break()
	var panel: RosterPanel = match_scene._roster_panel
	var starter: RosterPanel.PlayerBox = panel._active_rows.get_child(Player.Position.C)
	var bench: RosterPanel.PlayerBox = panel._bench_rows.get_child(0)
	var reserve: Player = match_scene.game.get_bench_roster()[0]
	reserve.position = Player.Position.PG
	var drag_data: Variant = bench._get_drag_data(Vector2.ZERO)
	assert_true(starter._can_drop_data(Vector2.ZERO, drag_data))
	starter._drop_data(Vector2.ZERO, drag_data)
	assert_same(match_scene.game.roster[Player.Position.C], reserve)
	assert_eq(starter.roster_index, Player.Position.C)
	assert_eq(match_scene.game.get_player_lineup_slot(reserve), Player.Position.C)
	assert_eq(reserve.position, Player.Position.PG)
	assert_same(match_scene._court_player(reserve, GameState.Side.PLAYER),
		match_scene._court.get_player(StringName(Player.Position.keys()[Player.Position.C])))
	var natural_guard: Player = match_scene.game.roster[Player.Position.PG]
	match_scene.game._start_possession(natural_guard)
	assert_eq(match_scene.game.possession_context.location_of(reserve), PossessionContext.Location.PAINT)
	var post_up: Play = load("res://resources/plays/post_up.tres")
	match_scene.game._hand.assign([post_up])
	match_scene.game._play_calls = GameState.CALLS_PER_POSSESSION
	var entry: GameState.PlayResult = match_scene.game.call_play(0, reserve)
	assert_eq(entry, GameState.PlayResult.SETUP)
	assert_same(match_scene.game.ball_handler, reserve)
	assert_eq(reserve.position, Player.Position.PG)

func test_roster_panel_fits_reference_viewports_and_accepts_mouse_drag() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		viewport.gui_disable_input = false
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		match_scene._enter_quarter_break()
		await wait_process_frames(2)
		var panel: RosterPanel = match_scene._roster_panel
		var continue_button: Button = panel.get_node("RosterModal/Frame/ActionRow/ContinueButton")
		var substitute_button: Button = panel.get_node("RosterModal/Frame/ActionRow/SubstituteButton")
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		# The panel root is full-rect by design (#161); the cream modal is
		# what must fit inside the viewport.
		var modal: Control = panel.get_node("RosterModal")
		assert_true(bounds.encloses(modal.get_global_rect()), "roster modal is clipped at %s" % viewport_size)
		assert_true(bounds.encloses(continue_button.get_global_rect()),
			"Continue is unreachable at %s" % viewport_size)
		assert_true(bounds.encloses(substitute_button.get_global_rect()),
			"Substitute is unreachable at %s" % viewport_size)
		assert_true(continue_button.focus_mode == Control.FOCUS_ALL)
		var bench_box: RosterPanel.PlayerBox = panel._bench_rows.get_child(0)
		var starter_box: RosterPanel.PlayerBox = panel._active_rows.get_child(0)
		var reserve: Player = match_scene.game.get_bench_roster()[0]
		var start := bench_box.get_global_rect().get_center()
		var finish := starter_box.get_global_rect().get_center()
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = start
		viewport.push_input(press)
		var motion := InputEventMouseMotion.new()
		motion.position = finish
		motion.relative = finish - start
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		viewport.push_input(motion)
		assert_true(viewport.gui_is_dragging())
		assert_lt(bench_box.modulate.a, 0.5)
		var preview := viewport.find_child("RosterDragPreview", true, false) as Control
		assert_not_null(preview)
		if preview != null:
			var lifted := preview.get_child(0) as RosterPanel.PlayerBox
			assert_eq(lifted.size, bench_box.size)
			assert_eq(lifted.name_label.text, bench_box.name_label.text)
			assert_not_null(lifted.find_child("PlayerPortrait", true, false))
			assert_almost_eq(lifted.rotation_degrees, -3.0, 0.01)
			assert_eq(lifted.pivot_offset, bench_box.size / 2.0)
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		# A release over the original row cancels without leaving a faded slot.
		var back := motion.duplicate() as InputEventMouseMotion
		back.position = start
		back.relative = start - finish
		viewport.push_input(back)
		release.position = start
		viewport.push_input(release)
		assert_false(viewport.gui_is_dragging())
		assert_eq(bench_box.modulate.a, 1.0)
		assert_same(match_scene.game.get_bench_roster()[0], reserve)
		viewport.push_input(press)
		viewport.push_input(motion)
		release.position = finish
		viewport.push_input(release)
		assert_same(match_scene.game.roster[0], reserve,
			"bench drag did not swap at %s" % viewport_size)

func test_campaign_appearance_seeds_change_away_art_and_leave_playback_and_kit_intact() -> void:
	var first := Match.instantiate()
	first.opponent_appearance_seed = 42
	add_child_autofree(first)
	var second := Match.instantiate()
	second.opponent_appearance_seed = 314
	add_child_autofree(second)
	var standalone := Match.instantiate()
	add_child_autofree(standalone)
	var repeat := Match.instantiate()
	repeat.opponent_appearance_seed = 42
	add_child_autofree(repeat)

	var first_away := _away_rendering(first)
	var second_away := _away_rendering(second)
	var standalone_away := _away_rendering(standalone)
	assert_eq(_away_rendering(repeat), first_away)
	var changed_players := 0
	var numbers: Array[int] = []
	for player: Player in first.game.opponent_roster:
		var marker: CourtPlayer = first._court_player(player, GameState.Side.OPPONENT)
		var art = first._arena.players[marker]
		var profile := OpponentAppearanceGenerator.generate(42, AlphaMatch.OPPONENT_TEAM_ID, String(player.id), Catalog)
		var skin: PackedStringArray = Catalog.value("skin", profile["skin"])
		assert_eq(art._sprite._inks["S"], Color(skin[1]), String(player.id))
		assert_eq(art._sprite._hair, Array(Catalog.value("hair", profile["hair"])), String(player.id))
		assert_eq(art._sprite._build, String(profile["build"]), String(player.id))
		var first_appearance: Array = first_away[player.id]
		var second_appearance: Array = second_away[player.id]
		var standalone_appearance: Array = standalone_away[player.id]
		assert_eq(first_appearance.slice(0, 2), standalone_appearance.slice(0, 2))
		assert_eq(second_appearance.slice(0, 2), standalone_appearance.slice(0, 2))
		assert_does_not_have(numbers, marker.jersey_number)
		numbers.append(marker.jersey_number)
		if first_appearance.slice(2) != second_appearance.slice(2):
			changed_players += 1
	assert_gte(changed_players, 3)

	first.game._opponent_roster.reverse()
	first._bind_replay_rosters()
	assert_eq(_away_rendering(first), first_away)
	first.game._opponent_roster.reverse()
	first._bind_replay_rosters()
	var initial_roll_state: int = standalone.game._rng.state
	assert_eq(first.game._rng.state, initial_roll_state)
	assert_eq(second.game._rng.state, initial_roll_state)
	var first_possession := _play_away_possession(first)
	var second_possession := _play_away_possession(second)
	var standalone_possession := _play_away_possession(standalone)
	assert_eq(first_possession, standalone_possession)
	assert_eq(second_possession, standalone_possession)
	assert_ne(first.game._rng.state, initial_roll_state)
	assert_eq(first.game._rng.state, standalone.game._rng.state)
	assert_eq(second.game._rng.state, standalone.game._rng.state)


func test_live_art_uses_the_adopted_team_kits_and_marker_numbers_by_default() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var home_pg := court.get_player(&"PG")
	var home_sg := court.get_player(&"SG")
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var away_sg := court.get_player(&"SG", CourtPlayer.Team.AWAY)

	assert_eq(arena.players[home_pg]._sprite._inks["M"], Color("#3c69b6"))
	assert_eq(arena.players[away_pg]._sprite._inks["M"], Color("#b84953"))
	assert_eq(arena.players[home_pg]._sprite._inks["D"], Color("#244575"))
	assert_eq(arena.players[away_pg]._sprite._inks["D"], Color("#792c45"))
	assert_eq(match_scene.get_node("%HomeLegend").text, "Home")
	assert_eq(match_scene.get_node("%AwayLegend").text, "AWAY")
	assert_ne(arena.players[home_pg]._sprite._hair, arena.players[home_sg]._sprite._hair)
	for marker: CourtPlayer in [home_pg, home_sg, away_pg, away_sg]:
		arena.players[marker]._process(0.0)
		assert_eq(arena.players[marker]._number, marker.jersey_number)
	assert_eq(home_sg.jersey_number, 12)
	assert_eq(away_sg.jersey_number, 11)


func test_live_kits_are_independent_of_each_other_and_the_starter_profiles() -> void:
	var match_scene := Match.instantiate()
	var home_kit := match_scene.home_kit.duplicate() as PlayerKit
	home_kit.legend_name = "Green"
	home_kit.trim = Color("#cce786")
	home_kit.jersey = Color("#58722d")
	home_kit.footwear = Color("#e0edb8")
	var away_kit := match_scene.away_kit.duplicate() as PlayerKit
	away_kit.legend_name = ""
	away_kit.trim = Color("#e0a7ec")
	away_kit.jersey = Color("#7c41a6")
	match_scene.home_kit = home_kit
	match_scene.away_kit = away_kit

	var appearances := Appearances.new()
	appearances.set_id(0, "hair", "braids")
	appearances.set_id(0, "shoes", "team")
	appearances.set_id(1, "hair", "shaved")
	appearances.set_id(1, "shoes", "graphite")
	match_scene.starter_appearances = appearances
	add_child_autofree(match_scene)

	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var home_pg := court.get_player(&"PG")
	var home_sg := court.get_player(&"SG")
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var graphite: PackedStringArray = appearances.catalog.value("shoes", "graphite")
	assert_eq(arena.players[home_pg]._sprite._inks["M"], home_kit.jersey)
	assert_eq(arena.players[home_sg]._sprite._inks["M"], home_kit.jersey)
	assert_eq(arena.players[away_pg]._sprite._inks["M"], away_kit.jersey)
	var home_legend: Label = match_scene.get_node("%HomeLegend")
	var away_legend: Label = match_scene.get_node("%AwayLegend")
	assert_eq(home_legend.text, "Home")
	assert_eq(away_legend.text, "AWAY")
	assert_eq(home_legend.get_theme_color("font_color"), PlaybookTheme.TEXT_ON_DARK)
	assert_eq(away_legend.get_theme_color("font_color"), PlaybookTheme.TEXT_ON_DARK)
	assert_eq(arena.players[home_pg]._sprite._inks["W"], home_kit.footwear)
	assert_eq(arena.players[home_sg]._sprite._inks["W"], Color(graphite[1]))
	assert_eq(arena.players[home_pg]._sprite._hair, Array(appearances.catalog.value("hair", "braids")))
	assert_eq(arena.players[home_sg]._sprite._hair, Array(appearances.catalog.value("hair", "shaved")))
	assert_eq(home_pg.jersey_number, 4)
	assert_eq(home_sg.jersey_number, 12)
	assert_eq(away_pg.jersey_number, 3)
	assert_same(court.ball.handler, home_pg)


func test_camera_pans_with_the_same_ten_players_and_keeps_controls_locked() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var clipboard: Control = match_scene.get_node("%Clipboard")
	var markers := match_scene._replay_markers.duplicate() as Dictionary
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var starting_away_pg := away_pg.position
	var left_before := arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT)
	var home_circle := arena.camera.project(Vector2.ZERO)
	var viewport_rect := Rect2(Vector2.ZERO, CameraProjection.FRAME_SIZE)
	for side: float in [-1.0, 1.0]:
		arena.camera.attack_direction = side
		for x: float in [-47.0, 47.0]:
			for y: float in [-25.0, 25.0]:
				assert_true(viewport_rect.has_point(arena.camera.project(Vector2(x, y))))
	arena.camera.attack_direction = -1.0
	assert_eq(arena.players.size(), 10)
	assert_null(match_scene.find_child("CompareOriginalArt", true, false))
	assert_false(court.visible)

	_force_no_legal_player_calls(match_scene)
	assert_true(match_scene.get_node("%CallPlay").disabled)
	assert_false(clipboard.visible)
	assert_true(match_scene.get_node("%ClipboardTab").disabled)
	_step(court) # Turnover to away PG.
	assert_same(court.ball.handler, away_pg)
	assert_eq(court.attack_direction, -1.0)
	assert_eq(away_pg.position, starting_away_pg)
	var destination := court.formation_positions(away_pg)[away_pg]
	_step(court, 0.44) # Same player and ball are now crossing toward the other end.
	arena.update_projection()
	assert_between(court.attack_direction, -0.9, 0.9)
	assert_between(away_pg.position.y, starting_away_pg.y, destination.y)
	assert_same(court.ball.handler, away_pg)
	assert_eq(court.ball.global_position, away_pg.ball_position())
	assert_gt(arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT).x, 4.0)
	assert_lt(arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT).x, left_before.x)
	assert_lt(arena.camera.project(Vector2.ZERO).x, home_circle.x)
	assert_eq(match_scene._replay_markers, markers)
	var transverse_positions: Array[float] = []
	for marker: CourtPlayer in markers.values():
		transverse_positions.append(marker.position.x)
	assert_gt(float(transverse_positions.max()) - float(transverse_positions.min()), 400.0)
	assert_true(match_scene.get_node("%CallPlay").disabled)

	_step(court)
	assert_eq(court.attack_direction, 1.0)
	assert_eq(away_pg.position, destination)
	assert_same(court.ball.handler, away_pg)
	assert_true(match_scene.get_node("%CallPlay").disabled)


func test_seeded_match_lands_both_teams_at_their_rims_and_restarts() -> void:
	var match_scene := Match.instantiate()
	match_scene.opponent_appearance_seed = 42
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var clipboard: Control = match_scene.get_node("%Clipboard")
	var call_play: Button = match_scene.get_node("%CallPlay")
	var score: Label = match_scene.get_node("%Score")
	var game: GameState = match_scene.game
	var away_before_restart := _away_rendering(match_scene)
	var art_before_restart := arena.players.duplicate()
	var child_count_before_restart := arena.get_child_count()
	var landed_teams: Array[Timeline.Team] = []
	var actions: Array[Timeline.Action] = []
	court.beat_started.connect(func(beat: Timeline.Beat) -> void: actions.append(beat.action))
	court.shot_landed.connect(func(beat: Timeline.Beat) -> void:
		if beat.shot_result == Timeline.ShotResult.MAKE:
			var is_home := beat.team == Timeline.Team.HOME
			var expected := FullCourtArena.LEFT_RIM if is_home else FullCourtArena.RIGHT_RIM
			var floor_point := CameraProjection.to_floor(court.to_local(court.ball.global_position))
			assert_almost_eq(floor_point, expected, Vector2(0.01, 0.01))
			assert_almost_eq(court.ball.presentation_height, CourtBall.RIM_HEIGHT, 0.01)
			assert_eq(court.attack_direction, -1.0 if is_home else 1.0)
			assert_null(court.ball.handler)
			arena.update_projection()
			var basket := arena.camera.project(expected, CourtBall.RIM_HEIGHT).round()
			assert_eq(arena.ball_art.position, basket)
			assert_eq(score.text, str(match_scene._displayed_player_score))
			assert_eq(match_scene.get_node("%AwayScore").text, str(match_scene._displayed_opponent_score))
			landed_teams.append(beat.team)
	)
	var initial_positions := court.formation_positions(court.ball.handler)
	var initial_ball_art := arena.ball_art.position
	assert_true(score.visible)
	assert_true(_select_play(match_scene, "Pick and Roll"))
	var screener: OptionButton = _role_picker(match_scene, "Screener")
	var center: Player = game.roster[Player.Position.C]
	var center_option := _option_index_for_player(screener, center)
	assert_gte(center_option, 0)
	screener.select(center_option)
	screener.item_selected.emit(center_option)
	call_play.pressed.emit()
	assert_true(call_play.disabled)
	assert_false(clipboard.visible)
	_finish_playback(court)
	assert_true(_select_play(match_scene, "Kick-Out Three"))
	call_play.pressed.emit()
	_finish_playback(court)

	for _play: int in range(7 * game.possessions_per_side):
		if game.is_final:
			break
		if match_scene._quarter_card.is_open:
			match_scene._quarter_card.continue_requested.emit()
		if match_scene._roster_panel.is_open:
			match_scene._roster_panel.continue_requested.emit()
		match_scene.get_node("%ClipboardTab").pressed.emit()
		if call_play.disabled:
			_force_no_legal_player_calls(match_scene)
		else:
			call_play.pressed.emit()
		_finish_playback(court)
	assert_true(game.is_final)
	assert_eq(game.possession_number, game.possessions_per_side)
	assert_true(Timeline.Team.HOME in landed_teams)
	assert_true(Timeline.Team.AWAY in landed_teams)
	assert_true(Action.REBOUND in actions)
	assert_true(Action.HANDOFF in actions)
	assert_eq(actions.count(Action.BUZZER), 1)
	assert_null(court.ball.handler)
	assert_eq(court.attack_direction, 1.0)
	assert_true(match_scene.get_node("%Result").visible)
	assert_true(score.visible)
	assert_eq(match_scene.get_node("%Possession").text, "FINAL")

	match_scene.get_node("%Restart").pressed.emit()
	arena.update_projection()
	assert_ne(match_scene.game, game)
	assert_eq(_away_rendering(match_scene), away_before_restart)
	assert_eq(arena.players, art_before_restart)
	assert_eq(arena.players.size(), 10)
	assert_eq(arena.get_child_count(), child_count_before_restart)
	assert_eq(match_scene.game.possession_number, 1)
	assert_eq(match_scene.game.possessions_per_side, game.possessions_per_side)
	assert_eq(court.attack_direction, -1.0)
	assert_eq(arena.ball_art.position, initial_ball_art)
	assert_same(court.ball.handler, court.get_player(&"PG"))
	for player: CourtPlayer in initial_positions:
		assert_eq(player.position, initial_positions[player])


func test_named_buzzer_rebounder_draws_over_people_at_the_same_spot() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var rebounder := court.get_player(&"PG")
	var other := court.get_player(&"C")
	var original: GameState = match_scene.game
	var drive := (load("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	drive.make_chance = 0.0
	var away_deck := Deck.new()
	away_deck.plays = [drive]
	var buzzer_game := GameState.new(original.roster, Deck.new(), 1, 0,
		away_deck, original.opponent_roster, false)
	# A tied game goes to overtime (#134), so lead before the final possession.
	buzzer_game.player_score = 2
	match_scene.game = buzzer_game
	match_scene._bind_replay_rosters()

	_force_no_legal_player_calls(match_scene)
	_step(court) # Turnover.
	_step(court) # Away formation.
	_step(court) # Away miss.
	_step(court, 0.4) # Defensive rebound.
	assert_same(court.ball.handler, rebounder)
	assert_true(rebounder.has_ball)
	other.position = rebounder.position
	_step(court) # Buzzer begins.
	_step(court) # Result.
	arena.update_projection()

	assert_null(court.ball.handler)
	assert_false(rebounder.has_ball)
	assert_eq(court.ball.presentation_height, CourtBall.FLOOR_BALL_HEIGHT)
	assert_same(court.final_rebounder, rebounder)
	assert_eq(arena.players[rebounder].position, arena.players[other].position)
	assert_gt(arena.players[rebounder].z_index, arena.players[other].z_index)
	assert_string_contains(match_scene.get_node("%Feedback").text, "PG #4 grabbed the rebound.")
	assert_true(match_scene.get_node("%Result").visible)
	match_scene.get_node("%Restart").pressed.emit()
	assert_null(court.final_rebounder)


func test_clipboard_opens_and_encloses_legal_controls_at_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		var tab: Button = match_scene.get_node("%ClipboardTab")
		var sheet: Control = match_scene.get_node("%Sheet")
		var arena: FullCourtArena = match_scene._arena
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		assert_true(viewport.gui_get_focus_owner() == tab)
		assert_true(bounds.encloses(tab.get_global_rect()))
		assert_false(sheet.visible)
		assert_null(match_scene.find_child("OpeningHelp", true, false))
		assert_eq(tab.tooltip_text, "")
		for x: float in [-47.0, 47.0]:
			for y: float in [-25.0, 25.0]:
				assert_true(bounds.has_point(arena.to_global(arena.camera.project(Vector2(x, y)))))

		tab.mouse_entered.emit()
		assert_false(sheet.visible, "Hovering the tab must not open the playbook.")
		tab.pressed.emit()
		assert_true(sheet.visible, "Clicking the tab opens the playbook.")
		assert_true(viewport.gui_get_focus_owner() is Button)
		assert_true(_select_play(match_scene, "Pick and Roll"))
		var role_rows: VBoxContainer = match_scene.get_node("%RoleRows")
		assert_gt(role_rows.get_child_count(), 0)
		var multi_option := false
		for picker: OptionButton in match_scene._clipboard._role_row_controls:
			assert_true(picker.visible)
			if picker.item_count > 1:
				multi_option = true
		assert_true(multi_option, "At least one role should offer more than one player.")
		var offers: Array[GameState.CallOffer] = match_scene.game.get_legal_call_offers()
		var expected_cards: Dictionary[String, bool] = {}
		for offer in offers:
			var key := str(offer.hand_index) if offer.hand_index >= 0 else String(offer.play.id)
			expected_cards[key] = true
		assert_eq(match_scene.get_node("%PlayTiles").get_child_count(), expected_cards.size())
		assert_null(match_scene.get_node_or_null("%CallCost"),
			"The cost lives on the card face now, not in the detail panel.")
		var selected_cost: String = match_scene.get_node("%PlayTiles").get_child(0).get_node("Cost").text
		assert_true(selected_cost.is_valid_int(), "The card cost is just a number: %s" % selected_cost)
		assert_false("make chance" in selected_cost)
		var slide: Tween = match_scene._clipboard._slide
		slide.pause()
		slide.custom_step(0.24)
		await wait_process_frames(2)
		for node_name: String in ["PlayDetail", "RoleRows", "CallPlay", "Score", "Feedback"]:
			var control: Control = match_scene.get_node("%" + node_name)
			assert_true(bounds.encloses(control.get_global_rect()), node_name)
		tab.pressed.emit()
		assert_same(viewport.gui_get_focus_owner(), tab)


func test_long_clipboard_detail_keeps_actions_visible_and_clickable_at_reference_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		var tab: Button = match_scene.get_node("%ClipboardTab")
		tab.pressed.emit()
		assert_true(_select_play(match_scene, "Corner Three"))
		var slide: Tween = match_scene._clipboard._slide
		slide.pause()
		slide.custom_step(0.24)
		var detail: Label = match_scene.get_node("%PlayDetail")
		detail.text = "Longest production description. ".repeat(400)
		await wait_process_frames(3)
		var bounds := Rect2(Vector2.ZERO, Vector2(viewport_size))
		var content_scroll: ScrollContainer = match_scene.get_node("%ContentScroll")
		var call_play: Button = match_scene.get_node("%CallPlay")
		var actions: HBoxContainer = match_scene.get_node("OverlayLayer/Overlay/Clipboard/Sheet/Actions")
		var role_picker: OptionButton = match_scene._clipboard._role_row_controls[0]
		assert_gt(content_scroll.get_v_scroll_bar().max_value, 0.0)
		assert_eq(actions.size_flags_vertical & Control.SIZE_EXPAND, 0)
		for button: Button in [call_play]:
			assert_true(button.is_visible_in_tree())
			assert_false(button.disabled)
			assert_eq(button.mouse_filter, Control.MOUSE_FILTER_STOP)
			assert_true(bounds.encloses(button.get_global_rect()), "action must remain inside %s" % viewport_size)
		content_scroll.scroll_vertical = int(content_scroll.get_v_scroll_bar().max_value)
		await wait_process_frames(2)
		var scroll_rect := Rect2(content_scroll.global_position, content_scroll.size)
		var role_rect := role_picker.get_global_rect()
		assert_true(role_picker.visible, "role assignment should be shown at %s" % viewport_size)
		assert_true(scroll_rect.intersects(role_rect),
			"role picker %s is outside scroll %s at %s" % [role_rect, scroll_rect, viewport_size])

		watch_signals(match_scene._clipboard)
		var motion := InputEventMouseMotion.new()
		motion.position = call_play.get_global_rect().get_center()
		viewport.push_input(motion)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = call_play.get_global_rect().get_center()
		click.pressed = true
		viewport.push_input(click)
		click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = call_play.get_global_rect().get_center()
		click.pressed = false
		viewport.push_input(click)
		assert_signal_emitted(match_scene._clipboard, "play_committed")


func test_pick_and_pop_roles_and_receiver_stay_together_above_pinned_actions() -> void:
	for viewport_size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var match_scene := Match.instantiate()
		viewport.add_child(match_scene)
		await wait_process_frames(3)
		var game: GameState = match_scene.game
		game._hand = [load("res://resources/plays/pick_and_pop.tres") as Play]
		game._play_calls = GameState.CALLS_PER_POSSESSION
		match_scene._refresh()
		match_scene.get_node("%ClipboardTab").pressed.emit()
		assert_true(_select_play(match_scene, "Pick and Pop"))
		var shooter: OptionButton = _role_picker(match_scene, "Shooter")
		assert_not_null(shooter, "Pick and Pop should have a Shooter role.")
		var center: Player = game.roster[Player.Position.C]
		var center_option := _option_index_for_player(shooter, center)
		assert_gte(center_option, 0, "Pick and Pop should offer the center as its shooter.")
		shooter.select(center_option)
		shooter.item_selected.emit(center_option)
		var offer: GameState.CallOffer = match_scene._clipboard._offer
		assert_same(offer.partner, center)
		assert_same(offer.preview.screener, center)
		assert_same(offer.preview.receiver, center)
		assert_same(offer.preview.shooter, center)
		# Selecting a role rebuilds the role rows, so re-fetch the picker:
		# the old control was queued for freeing by the rebuild.
		shooter = _role_picker(match_scene, "Shooter")
		assert_not_null(shooter)
		var scroll: ScrollContainer = match_scene.get_node("%ContentScroll")
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await wait_process_frames(2)
		var scroll_rect := Rect2(scroll.global_position, scroll.size)
		var role_rows: VBoxContainer = match_scene.get_node("%RoleRows")
		var role_rect := role_rows.get_global_rect()
		assert_true(scroll_rect.encloses(role_rect),
			"role block %s clips in %s at %s" % [role_rect, scroll_rect, viewport_size])
		assert_true(scroll_rect.encloses(shooter.get_global_rect()),
			"shooter control %s clips in %s at %s" % [shooter.get_global_rect(), scroll_rect, viewport_size])
		var call_play: Button = match_scene.get_node("%CallPlay")
		var clipboard: Control = match_scene.get_node("%Clipboard")
		var bounds := clipboard.get_global_rect()
		assert_true(bounds.encloses(call_play.get_global_rect()),
			"call action %s is outside %s at %s" % [call_play.get_global_rect(), bounds, viewport_size])


func test_clipboard_role_choices_follow_post_entry_and_pick_and_pop_assignments() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	match_scene._clipboard.set_active(true)

	var post_up: Play = load("res://resources/plays/post_up.tres")
	game._hand = [post_up]
	match_scene._clipboard.present(
		game.get_legal_call_offers(), 0, match_scene._picker_label, game.hand,
	)
	var center := game.roster[Player.Position.C]
	center.traits = [load("res://resources/traits/stoic.tres") as PlayerTrait]
	var receiver := _role_picker(match_scene, "Receiver")
	assert_not_null(receiver, "Post Up should have a Receiver role.")
	var center_index := _option_index_for_player(receiver, center)
	assert_gte(center_index, 0, "Post Up should offer the center as its receiver.")
	assert_eq(receiver.get_item_text(center_index), match_scene._picker_label(center))
	assert_false("Receiver" in receiver.get_item_text(center_index))
	receiver.select(center_index)
	receiver.item_selected.emit(center_index)
	var post_offer: GameState.CallOffer = match_scene._clipboard._offer
	assert_same(post_offer.participant, center)
	assert_same(post_offer.preview.receiver, center)
	# The hand tile hint only needs the authored play description.
	assert_eq(match_scene.get_node("%PlayDetail").text, "")
	assert_false("Traits:" in match_scene.get_node("%PlayDetail").text)
	assert_eq(match_scene.get_node("%PlayDetail").tooltip_text, "")
	var post_tile: Button = match_scene._clipboard._buttons[0]
	match_scene._clipboard._set_open(true, false)
	match_scene._clipboard._show_hint(post_tile)
	var hint_text: String = match_scene._clipboard._hint_label.text
	assert_eq(hint_text, post_up.description)
	var post_roles: Array[String] = match_scene._clipboard._role_row_names
	assert_eq(post_roles.size(), 2)
	assert_true("Passer" in post_roles)
	assert_true("Receiver" in post_roles)

	var pick_and_pop: Play = load("res://resources/plays/pick_and_pop.tres")
	game._hand = [pick_and_pop]
	match_scene._clipboard.present(
		game.get_legal_call_offers(), 0, match_scene._picker_label, game.hand,
	)
	var shooter := _role_picker(match_scene, "Shooter")
	assert_not_null(shooter, "Pick and Pop should have a Shooter role.")
	var center_option := _option_index_for_player(shooter, center)
	assert_gte(center_option, 0, "Pick and Pop should offer the center as its shooter.")
	assert_eq(shooter.get_item_text(center_option), match_scene._picker_label(center))
	assert_false("Shooter" in shooter.get_item_text(center_option))
	shooter.select(center_option)
	shooter.item_selected.emit(center_option)
	var pop_offer: GameState.CallOffer = match_scene._clipboard._offer
	assert_same(pop_offer.partner, center)
	assert_same(pop_offer.preview.screener, center)
	assert_same(pop_offer.preview.receiver, center)
	assert_same(pop_offer.preview.shooter, center)
	var pop_roles: Array[String] = match_scene._clipboard._role_row_names
	assert_false("Screener" in pop_roles)
	assert_false("Receiver" in pop_roles)
	assert_true("Shooter" in pop_roles)


func test_corner_three_shooter_links_receiver_only_across_matching_offers() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var clipboard = match_scene._clipboard
	clipboard.set_active(true)
	game._hand = [load("res://resources/plays/corner_three.tres") as Play]
	var offers := game.get_legal_call_offers()
	clipboard.present(offers, 0, match_scene._picker_label, game.hand)
	assert_null(_role_picker(match_scene, "Receiver"))
	var shooter := _role_picker(match_scene, "Shooter")
	assert_gt(shooter.item_count, 1)
	var target := shooter.get_item_metadata(1) as Player
	shooter.select(1)
	shooter.item_selected.emit(1)
	assert_same(clipboard._offer.preview.receiver, target)
	assert_same(clipboard._offer.preview.shooter, target)
	assert_true(clipboard._offer in offers)
	# The current pair still matches, but a different offer decouples the roles.
	offers[0].preview.shooter = target
	clipboard._rebuild_role_rows()
	assert_not_null(_role_picker(match_scene, "Receiver"))
	assert_not_null(_role_picker(match_scene, "Shooter"))


func test_make_chance_uses_black_card_pips_and_hides_for_setups() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	match_scene._clipboard.set_active(true)

	for play_path: String in ["res://resources/plays/corner_three.tres",
			"res://resources/plays/catch_and_shoot.tres"]:
		game._hand = [load(play_path) as Play]
		match_scene._clipboard.present(
			game.get_legal_call_offers(), 0, match_scene._picker_label, game.hand,
		)
		var offer: GameState.CallOffer = match_scene._clipboard._offer
		assert_not_null(offer)
		assert_gte(offer.make_percentage, 0, "A shot play must carry a make chance.")
		var tile := (match_scene.get_node("%PlayTiles") as HBoxContainer).get_child(0) as Button
		var pips := tile.get_node("MakePips") as Control
		assert_true(pips.visible, "A shot play shows its make chance as pips.")
		assert_same(pips.get("_texture"), match_scene._clipboard._cards)
		assert_same(tile.get_node("CostBall").texture, match_scene._clipboard._cost_texture)
		assert_false(tile.find_child("MakeChanceMeter", true, false) != null,
			"No make-chance bar remains on a card.")
		offer.make_percentage = 100
		match_scene._clipboard._refresh_tile_offer(tile, offer)
		assert_eq(pips.get("count"), 5)
		offer.make_percentage = 80
		match_scene._clipboard._refresh_tile_offer(tile, offer)
		assert_eq(pips.get("count"), 4, "80 percent rounds to four black pips.")
		assert_false("%" in (tile.get_node("Cost") as Label).text)

	game._hand = [load("res://resources/plays/pick_and_roll.tres") as Play]
	match_scene._clipboard.present(
		game.get_legal_call_offers(), 0, match_scene._picker_label, game.hand,
	)
	assert_eq(match_scene._clipboard._offer.make_percentage, -1)
	var setup_tile := (match_scene.get_node("%PlayTiles") as HBoxContainer).get_child(0) as Button
	assert_false((setup_tile.get_node("MakePips") as Control).visible,
		"A setup with no shot hides the pips.")
	assert_null(match_scene.get_node_or_null("%MakeChanceRow"),
		"The clipboard has no make-chance bar anywhere.")
	var tab: Button = match_scene.get_node("%ClipboardTab")
	assert_true(tab.get_theme_stylebox("normal") is StyleBoxEmpty,
		"Tab resting art comes from the drawn clipboard clamp.")
	for state: String in ["hover", "focus", "pressed"]:
		assert_true(tab.get_theme_stylebox(state) is StyleBoxEmpty,
			"Tab %s adds no visible perimeter over the resting clamp." % state)
	var content_scroll := match_scene.get_node("%ContentScroll") as ScrollContainer
	var play_scroll := match_scene.get_node("%PlayScroll") as ScrollContainer
	assert_eq(content_scroll.get_v_scroll_bar().custom_minimum_size.x, 7.0)
	assert_eq(play_scroll.get_h_scroll_bar().custom_minimum_size.y, 7.0)
	assert_eq((content_scroll.get_v_scroll_bar().get_theme_stylebox("grabber") as StyleBoxFlat).bg_color,
		PlaybookTheme.INK)
	assert_eq((play_scroll.get_h_scroll_bar().get_theme_stylebox("grabber") as StyleBoxFlat).bg_color,
		PlaybookTheme.INK)


func test_hand_tiles_show_diagram_title_cost_and_live_chain_state() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var play := load("res://resources/plays/kick_out_three.tres") as Play
	var offer := GameState.CallOffer.new()
	offer.play = play
	offer.description = play.description
	offer.cost = 1
	offer.hand_index = 0
	offer.chain_make_bonus_applied = true
	var offers: Array[GameState.CallOffer] = [offer]
	var hand: Array[Play] = [play]
	match_scene._clipboard.set_active(true)
	match_scene._clipboard.present(
		offers, 0, match_scene._picker_label, hand,
	)
	var tiles: HBoxContainer = match_scene.get_node("%PlayTiles")
	assert_eq(tiles.get_child_count(), 1)
	var tile := tiles.get_child(0) as Button
	# Face (#187): the diagram fills the tile, name at the top, cost number
	# at the bottom-right — no description node on the face.
	var diagram := tile.get_node_or_null("Diagram") as Control
	assert_not_null(diagram, "The diagram is the card background.")
	assert_eq(diagram.anchor_right, 1.0)
	assert_eq(diagram.anchor_bottom, 1.0)
	assert_eq((tile.get_node("Title") as Label).text, play.display_name)
	assert_null(tile.get_node_or_null("Body"), "The description moved to the hover hint bubble.")
	assert_eq(tile.tooltip_text, "", "No Godot default tooltip on the tile.")
	# The hint bubble is square-ish, cream, and anchored above the card —
	# it does not follow the mouse.
	match_scene._clipboard._set_open(true, false)
	await wait_process_frames(2)
	tile.mouse_entered.emit()
	var bubble := match_scene._clipboard.get_node("HintBubble") as PanelContainer
	assert_true(bubble.visible, "Hovering a card shows the hint bubble.")
	assert_eq((bubble.get_node("HintText") as Label).text, play.description)
	var tile_rect := tile.get_global_rect()
	var bubble_rect := bubble.get_global_rect()
	assert_lte(bubble_rect.end.y, tile_rect.position.y,
		"The bubble sits above the card, not at the mouse.")
	assert_almost_eq(bubble_rect.get_center().x, tile_rect.get_center().x, 1.0,
		"The bubble is centered on the card.")
	assert_gt(bubble_rect.size.x, tile_rect.size.x, "The hint gives the sentence more room than the tile.")
	var clipboard: Control = match_scene._clipboard
	var original := clipboard.position
	var viewport := clipboard.get_viewport_rect()
	for edge: float in [viewport.position.x + 1.0, viewport.end.x - 1.0]:
		clipboard.position.x += edge - tile.get_global_rect().get_center().x
		tile.mouse_entered.emit()
		assert_true(viewport.encloses(bubble.get_global_rect()), "The hint stays inside either edge.")
	clipboard.position = original
	var hint_style := bubble.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(hint_style.bg_color, PlaybookTheme.PAPER)
	assert_eq(hint_style.border_color, PlaybookTheme.INK)
	assert_eq(hint_style.corner_radius_top_left, PlaybookTheme.CORNER_TILE,
		"Squarer corners than the cards.")
	var cost := tile.get_node("Cost") as Label
	assert_eq(cost.text, "1")
	assert_true(cost.get_theme_stylebox("normal") is StyleBoxEmpty)
	assert_eq(cost.get_theme_constant("outline_size"), 2)
	assert_eq(cost.anchor_left, 1.0, "The cost sits bottom-right, over the background.")
	assert_eq(cost.anchor_top, 1.0)
	assert_eq(tile.get_child_count(), 6, "Diagram + Title + ball + cost + pips + chain edge.")
	var cost_ball := tile.get_node("CostBall") as TextureRect
	assert_eq(cost_ball.texture.get_size(), Vector2(28, 28))
	assert_true(tile.get_theme_stylebox("focus") is StyleBoxEmpty)
	tile.grab_focus()
	var focused := tile.get_theme_stylebox("pressed") as StyleBoxTexture
	assert_eq(focused.region_rect, Rect2(348, 142, 174, 142))
	tile.release_focus()
	assert_eq((tile.get_theme_stylebox("pressed") as StyleBoxTexture).region_rect.position.y, 0.0)
	var retained_tile := tile
	match_scene._clipboard.present(
		offers, 0, match_scene._picker_label, hand,
	)
	assert_same(tiles.get_child(0), retained_tile,
		"An unchanged refresh keeps the tile in place and does not replay its entrance.")
	var alternate := GameState.CallOffer.new()
	alternate.play = play
	alternate.description = "The receiver catches and shoots."
	alternate.cost = 2
	alternate.hand_index = 0
	match_scene._clipboard._select_offer(alternate)
	assert_eq((bubble.get_node("HintText") as Label).text, play.description,
		"The hint stays with the authored description when the offer changes.")
	tile.mouse_exited.emit()
	assert_false(bubble.visible, "Leaving the card hides the bubble.")
	assert_eq((tile.get_node("Cost") as Label).text, "2")
	assert_null(tile.get_node_or_null("ChainEdge"),
		"Role changes clear a chain bonus that no longer applies.")
	var restored_chain := GameState.CallOffer.new()
	restored_chain.play = play
	restored_chain.description = play.description
	restored_chain.cost = 1
	restored_chain.hand_index = 0
	restored_chain.chain_make_bonus_applied = true
	match_scene._clipboard._select_offer(restored_chain)
	var chain_edge := tile.get_node("ChainEdge") as Panel
	var edge := chain_edge.get_theme_stylebox("panel") as StyleBoxTexture
	assert_false(edge.draw_center, "The ember edge cannot tint the diagram.")
	assert_eq(edge.region_rect, Rect2(710, 14, 146, 114))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style := tile.get_theme_stylebox(state) as StyleBoxTexture
		var cell := 0 if state in ["normal", "disabled"] else (1 if state == "hover" else 2)
		assert_eq(style.region_rect, Rect2(174 * cell, 0, 174, 142))
	assert_eq(chain_edge.modulate.a, 0.0,
		"A newly active chain fades its edge in over 200ms.")
	match_scene._clipboard._select_offer(restored_chain)
	assert_same(tile.get_node("ChainEdge"), chain_edge,
		"Selecting another offer in the same active chain does not restart the glow.")
	offer._revision += 1
	offer.chain_make_bonus_applied = false
	match_scene._clipboard.present(offers, 0, match_scene._picker_label, hand)
	assert_ne(tiles.get_child(0), retained_tile,
		"A changed GameState revision refreshes executable offers.")


func test_clipboard_scrollbar_is_thin_and_ink() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var scroll: ScrollContainer = match_scene.get_node("%PlayScroll")
	var hbar := scroll.get_h_scroll_bar()
	assert_lte(hbar.custom_minimum_size.y, 8.0, "The scrollbar is thin.")
	var grabber := hbar.get_theme_stylebox("grabber") as StyleBoxFlat
	assert_eq(grabber.bg_color, PlaybookTheme.INK,
		"No orange, no amber: the grabber is ink.")
	assert_ne(grabber.bg_color, PlaybookTheme.ACCENT)
	assert_ne(grabber.bg_color, PlaybookTheme.HEAT)


func test_heat_check_tile_uses_warm_paper_and_amber_glow() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var play := Play.new()
	play.id = &"gut_heat_card"
	play.display_name = "Heat Check"
	play.description = "Take the deep three."
	play.is_heat_check = true
	play.make_chance = 0.4
	play.points = 3
	play.court_roles = Play.CourtRoles.LEGACY
	var offer := GameState.CallOffer.new()
	offer.play = play
	offer.description = play.description
	offer.cost = 2
	offer.hand_index = 0
	var offers: Array[GameState.CallOffer] = [offer]
	var hand: Array[Play] = [play]
	match_scene._clipboard.set_active(true)
	match_scene._clipboard.present(
		offers, 0, match_scene._picker_label, hand,
	)
	var tile: Button = match_scene.get_node("%PlayTiles").get_child(0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var face := tile.get_theme_stylebox(state) as StyleBoxTexture
		assert_eq(face.region_rect, Rect2(522, 0, 174, 142), "Heat keeps its outer glow.")
	var clipboard = match_scene._clipboard
	assert_eq(clipboard._board.get_size(), Vector2(720, 469))
	assert_null(clipboard._load_art("missing", Vector2(720, 469)))
	assert_null(clipboard._load_art("board", Vector2(1, 1)))
	clipboard._cards = null
	clipboard._refresh_tile_offer(tile, offer)
	var style := tile.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(style.border_color, PlaybookTheme.INK,
		"The Heat Check retains the thick ink outline.")
	assert_eq(style.shadow_color, PlaybookTheme.HEAT,
		"The Heat Check uses amber glow without a new UI accent color.")


func test_role_row_band_opens_picker_without_a_gap() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	match_scene.get_node("%ClipboardTab").pressed.emit()
	assert_true(_select_play(match_scene, "Pick and Roll"))
	await wait_process_frames(2)
	var role_rows: VBoxContainer = match_scene.get_node("%RoleRows")
	assert_eq(role_rows.get_theme_constant("separation"), 0,
		"Role rows sit flush: no gap band between them.")
	var rows := role_rows.get_children()
	assert_gt(rows.size(), 1)
	for i in range(1, rows.size()):
		var above := rows[i - 1] as Control
		var below := rows[i] as Control
		assert_eq(below.position.y, above.position.y + above.size.y,
			"Row %d starts exactly where row %d ends." % [i, i - 1])
	var picker := _role_picker(match_scene, "Screener")
	assert_not_null(picker, "Pick and Roll should have a Screener role.")
	var row := picker.get_parent() as HBoxContainer
	var row_rect := row.get_global_rect()
	# Click the row band clear of the picker itself: the far right end.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(row_rect.end.x - 5.0, row_rect.get_center().y)
	viewport.push_input(click)
	assert_true(picker.get_popup().visible,
		"A click anywhere on the row band opens the picker.")


func _role_picker(match_scene: Node, role: String) -> OptionButton:
	var clipboard = match_scene._clipboard
	for i in clipboard._role_row_names.size():
		if clipboard._role_row_names[i] == role:
			return clipboard._role_row_controls[i]
	return null


func _option_index_for_player(options: OptionButton, player: Player) -> int:
	for option_index in options.item_count:
		if options.get_item_metadata(option_index) == player:
			return option_index
	return -1


func test_empty_clipboard_auto_hands_off_without_a_manual_action() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var game: GameState = match_scene.game
	game._hand.clear()
	game._situational_plays.clear()
	game._play_calls = 0
	match_scene._refresh()
	assert_string_contains(match_scene.get_node("%PlayDetail").text, "No legal calls")
	assert_eq(match_scene.get_node("%PlayTiles").get_child_count(), 0)
	assert_true(match_scene.get_node("%CallPlay").disabled)
	match_scene._resolve_empty_player_possession()
	assert_null(match_scene.get_node_or_null("%SheetTitle"))
	assert_null(match_scene.get_node_or_null("%EndPossession"))
	assert_eq(match_scene._playing_event.kind, GameState.EventKind.TURNOVER)
	assert_eq(match_scene._playing_event.reason, GameState.EndReason.NO_LEGAL_CALL)
	_finish_playback(court)
	assert_eq(game.possession_number, 2)
	assert_eq(game.active_side, GameState.Side.PLAYER)


func test_last_legal_setup_auto_hands_off_once_after_replay() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var game: GameState = match_scene.game
	var setup := (load("res://resources/plays/pick_and_roll.tres") as Play).duplicate() as Play
	setup.call_cost = 2
	game._hand = [setup]
	game._situational_plays.clear()
	game._play_calls = 1
	match_scene._refresh()
	assert_true(_select_play(match_scene, "Pick and Roll"))
	var replayed_events: Array[Array] = []
	court.beat_started.connect(func(beat: Timeline.Beat) -> void:
		var event: GameState.PossessionEvent = match_scene._playing_event
		replayed_events.append([beat.action, event.kind, event.side, event.reason])
	)
	match_scene.get_node("%CallPlay").pressed.emit()
	assert_eq(game.play_calls, 0)
	_finish_playback(court)

	var automatic_turnovers := 0
	for replayed: Array in replayed_events:
		if replayed[1] != GameState.EventKind.TURNOVER:
			continue
		if replayed[2] != GameState.Side.OPPONENT:
			continue
		if replayed[3] == GameState.EndReason.NO_LEGAL_CALL:
			automatic_turnovers += 1
	assert_eq(automatic_turnovers, 1)
	var replayed_setup := false
	for replayed: Array in replayed_events:
		if replayed[0] == Timeline.Action.SCREEN:
			replayed_setup = true
	assert_true(replayed_setup)
	assert_eq(game.possession_number, 2)
	assert_eq(game.active_side, GameState.Side.PLAYER)


func test_heat_aura_appears_on_the_scoring_player_and_clears_on_heat_check() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var game: GameState = match_scene.game
	var shooter := game.roster[Player.Position.PG]
	var teammate := game.roster[Player.Position.SG]
	var condition: GameState.PlayerCondition = game._player_conditions[shooter]
	condition.heat_cap = 2
	condition.exhaustion_make_penalty = 0.0
	var shooter_art = match_scene._arena.players[match_scene._court_player(
		shooter, GameState.Side.PLAYER,
	)]
	var teammate_art = match_scene._arena.players[match_scene._court_player(
		teammate, GameState.Side.PLAYER,
	)]
	var shot := Play.new()
	shot.id = &"gut_heat_shot"
	shot.make_chance = 1.0
	var heat_check := Play.new()
	heat_check.id = &"gut_heat_check"
	heat_check.is_heat_check = true
	heat_check.make_chance = 0.0

	for score_count: int in [1, 2]:
		game._hand.assign([shot])
		var outcome := game.resolve_call(0, shooter)
		assert_eq(outcome.result, GameState.PlayResult.MAKE)
		match_scene._start_playback(outcome.events, 0)
		_finish_playback(court)
		assert_eq(game.get_player_heat(shooter), score_count)
		assert_eq(shooter_art.has_heat_aura, score_count == 2)
		assert_false(teammate_art.has_heat_aura)

	game._hand.assign([heat_check])
	var attempt := game.resolve_call(0, shooter)
	assert_eq(attempt.result, GameState.PlayResult.MISS)
	match_scene._start_playback(attempt.events, 0)
	_finish_playback(court)
	assert_eq(game.get_player_heat(shooter), 0)
	assert_false(shooter_art.has_heat_aura)


func test_roster_break_flags_an_exhausted_starter_and_clears_the_flag_after_a_swap() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	game._player_conditions[game.roster[0]].exhaustion = RosterPanel.EXHAUSTED_AT + 1
	match_scene._enter_quarter_break()
	var panel: RosterPanel = match_scene._roster_panel
	assert_true(panel.is_open)
	var row: RosterPanel.PlayerBox = panel._active_rows.get_child(0)
	assert_eq(row.exhausted_label.text, "EXHAUSTED")
	# The break recovers 1 exhaustion before the panel opens, so the
	# starter set to 4 arrives at exactly the exhausted threshold.
	assert_eq(row.exhaustion_ring.value, RosterPanel.EXHAUSTED_AT)
	assert_string_contains(row.tooltip_text, "Exhausted, consider a swap")

	panel.substitute_requested.emit(0, 0)
	row = panel._active_rows.get_child(0)
	assert_eq(row.exhausted_label.text, "")
	var bench_row: RosterPanel.PlayerBox = panel._bench_rows.get_child(0)
	assert_eq(bench_row.exhaustion_ring.value, RosterPanel.EXHAUSTED_AT)
	assert_eq(bench_row.exhausted_label.text, "EXHAUSTED")

func test_pass_to_pg_uses_the_same_clipboard_submit_as_any_other_play() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var game: GameState = match_scene.game
	var wing := game.roster[Player.Position.SG]
	var miss := Play.new()
	miss.make_chance = 0.0
	game.resolve_end_possession()
	game._hand.assign([miss])
	var opponent := game.opponent_roster[Player.Position.PG]
	match_scene._start_playback(game.resolve_call(0, opponent, null, wing).events, 0)
	_finish_playback(court)
	assert_same(court.ball.handler, court.get_player(&"SG"))
	assert_null(match_scene.find_child("PGHandoff", true, false))
	assert_true(_select_play(match_scene, "Pass to PG"))
	var pass_cost := ""
	for tile: Button in match_scene.get_node("%PlayTiles").get_children():
		if (tile.get_node("Title") as Label).text == "Pass to PG":
			pass_cost = (tile.get_node("Cost") as Label).text
	assert_eq(pass_cost, "1", "Pass to PG costs 1 call.")
	match_scene.get_node("%CallPlay").pressed.emit()
	assert_same(game.ball_handler, game.roster[Player.Position.PG])
	assert_same(court.ball.handler, court.get_player(&"SG"))
	_finish_playback(court)
	assert_same(court.ball.handler, court.get_player(&"PG"))
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION - 1)


func _select_play(match_scene: Node, name: String) -> bool:
	var sheet: Control = match_scene.get_node("%Sheet")
	if not sheet.visible:
		match_scene.get_node("%ClipboardTab").pressed.emit()
	for button: Button in match_scene.get_node("%PlayTiles").get_children():
		if (button.get_node("Title") as Label).text == name:
			button.set_pressed_no_signal(true)
			button.pressed.emit()
			return true
	return false


func _away_rendering(match_scene: Node) -> Dictionary:
	var rendered: Dictionary = {}
	for player: Player in match_scene.game.opponent_roster:
		var marker: CourtPlayer = match_scene._court_player(player, GameState.Side.OPPONENT)
		var art = match_scene._arena.players[marker]
		rendered[player.id] = [marker.jersey_number, art._sprite._inks["M"], art._sprite._inks["S"], art._sprite._hair, art._sprite._build]
	return rendered


func _play_away_possession(match_scene: Node) -> Array:
	var court: CourtView = match_scene.get_node("%Court")
	var replay_beats: Array = []
	court.beat_started.connect(func(beat: Timeline.Beat) -> void:
		replay_beats.append([beat.action, beat.team, beat.actor, beat.receiver, beat.shot_result, beat.points])
	)
	_force_no_legal_player_calls(match_scene)
	_finish_playback(court)
	assert_false(replay_beats.is_empty())
	return [match_scene.game.opponent_score, match_scene.game.possession_number, replay_beats]


func _force_no_legal_player_calls(match_scene: Node) -> void:
	var game: GameState = match_scene.game
	game._hand.clear()
	game._possession_participants.assign(game.roster)
	game._play_calls = 0
	match_scene._refresh()
	match_scene._resolve_empty_player_possession()


func _step(court: CourtView, seconds: float = 5.0) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		_step(court)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")
