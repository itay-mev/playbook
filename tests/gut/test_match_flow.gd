extends GutTest

const Timeline := PossessionReplayAdapter.Timeline

var _viewport: SubViewport
var _main: Node2D
var _court: CourtView
var _hand: ItemList
var _participant: OptionButton
var _call_play: Button
var _score: Label
var _detail: Label
var _feedback: Label


func before_each() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1152, 648)
	add_child_autofree(_viewport)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_viewport.add_child(_main)
	_court = _main.get_node("%Court")
	_hand = _main.get_node("%Hand")
	_participant = _main.get_node("%Participant")
	_call_play = _main.get_node("%CallPlay")
	_score = _main.get_node("%Score")
	_detail = _main.get_node("%CardDetail")
	_feedback = _main.get_node("%Feedback")
	await wait_process_frames(3)


func test_blocked_shot_uses_the_existing_feedback_label() -> void:
	var play := Play.new()
	play.display_name = "Finish Drive"
	var event := GameState.PossessionEvent.new()
	event.blocked = true
	event.play = play
	event.shooter = _main.game.roster[Player.Position.PG]
	event.side = GameState.Side.PLAYER
	_main._playing_event = event
	var shot := Timeline.Beat.new(Timeline.Action.SHOT, &"", 0.2)
	shot.shot_result = Timeline.ShotResult.MISS

	_main._on_shot_landed(shot)

	assert_string_contains(_feedback.text, "Finish Drive")
	assert_string_contains(_feedback.text, "blocked")
	assert_string_contains(_feedback.text, "PG #4")


func test_help_read_connects_the_handler_to_a_distinct_shooter() -> void:
	var game: GameState = _main.game # The playable alpha starts with seed 0.
	# Keep this tactical flow focused on possession wiring; neutral Stamina leaves
	# the legacy fatigue baseline and random stream unchanged for the seeded scene.
	for player: Player in game.roster + game.opponent_roster:
		player.stats.stamina = PlayerStats.NEUTRAL
	var pg := _court.get_player(&"PG")
	var sg := _court.get_player(&"SG")
	var roller := _court.get_player(&"PF")
	var screener: OptionButton = _main.get_node("%Screener")
	var opening_help: Label = _main.get_node("%OpeningHelp")

	assert_eq(game.possession_number, 1)
	assert_eq(game.play_calls, 3)
	assert_eq(_hand.item_count, 5)
	assert_true(_viewport.get_visible_rect().encloses(_hand.get_global_rect()))
	assert_string_contains(opening_help.text, "Pick and Roll")
	assert_string_contains(opening_help.text, "Play Calls")
	assert_eq(_main.get_node("%ParticipantRole").text, "Handler")
	assert_eq(_participant.get_selected_id(), Player.Position.PG)
	assert_true(_participant.disabled)
	assert_eq(screener.get_selected_id(), Player.Position.C)

	_select_play(&"kick_out_three")
	assert_true(_call_play.disabled)
	assert_eq(_detail.text, "Requires a live screen.")

	_select_play(&"pick_and_roll")
	_select_person(screener, Player.Position.PF)
	_press("%CallPlay")
	assert_eq(game.hand.size(), 4)
	assert_eq(game.play_calls, 3)
	assert_eq(game.player_score, 0)
	assert_eq(game.get_player_exhaustion(game.roster[Player.Position.PG]), 1)
	assert_eq(game.get_player_exhaustion(game.roster[Player.Position.PF]), 1)
	assert_true(_court.is_playing())
	assert_eq(_court.ball.handler, pg)
	assert_true(_call_play.disabled)
	assert_true(_main.get_node("%EndPossession").disabled)
	assert_true(_participant.disabled)
	assert_true(screener.disabled)
	_press("%CallPlay")
	_press("%EndPossession")
	assert_eq(game.possession_number, 1)
	_finish_animation()

	assert_eq(game.possession_context.phase, PossessionContext.Phase.SCREEN)
	assert_eq(_court.ball.handler, pg)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	assert_string_contains(_main.get_node("%CourtRead").text, "Defense helps off SG #12")
	assert_eq(_main.get_node("%ParticipantRole").text, "Receiver")
	assert_eq(_participant.get_selected_id(), Player.Position.SG)
	assert_false(_main.get_node("%ScreenerControls").visible)
	assert_string_contains(_detail.text, "PG #4 passes · SG #12 receives and shoots")
	_select_person(_participant, Player.Position.SF)
	assert_true(_call_play.disabled)
	assert_string_contains(_detail.text, "passing lane")
	_select_person(_participant, Player.Position.SG)
	assert_false(_call_play.disabled)

	var handler_position := pg.position
	var roller_position := roller.position
	var shooter_position := sg.position
	var start := _court.ball.global_position
	_press("%CallPlay")
	assert_eq(game.player_score, 3)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	assert_eq(_court.ball.global_position, start)
	assert_eq(pg.position, handler_position)
	assert_eq(roller.position, roller_position)
	assert_eq(sg.position, shooter_position)

	var animation := _court._sequence_tween
	animation.pause()
	animation.custom_step(0.17)
	assert_null(_court.ball.handler)
	assert_ne(_court.ball.global_position, start)
	assert_ne(_court.ball.global_position, sg.ball_position())
	animation.custom_step(0.36)
	assert_eq(_court.ball.handler, sg)
	assert_string_contains(_feedback.text, "SG #12 catches and shoots")
	assert_eq(_score.text, "You 0  –  0 Opponent")
	animation.custom_step(0.60)
	assert_null(_court.ball.handler)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	animation.custom_step(0.50)
	assert_almost_eq(_court.to_local(_court.ball.global_position), CourtView.HOOP, Vector2(0.01, 0.01))
	assert_eq(_score.text, "You 3  –  0 Opponent")
	assert_string_contains(_feedback.text, "SG #12 made Kick-Out Three")
	assert_true(_call_play.disabled)
	_finish_animation()

	assert_eq(game.possession_number, 2)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(_court.ball.handler, pg)
	assert_eq(game.get_player_heat(game.roster[Player.Position.SG]), 1)
	assert_eq(game.get_player_heat(game.roster[Player.Position.PG]), 0)
	assert_eq(game.get_player_heat(game.roster[Player.Position.PF]), 0)
	assert_false(opening_help.visible)


func test_later_screen_offers_a_handler_finish_through_a_defensive_rebound() -> void:
	# Reuse the opening group so the later stay-home read has the same available counters.
	var home := Deck.new()
	var finish := preload("res://resources/plays/finish_drive.tres").duplicate() as Play
	finish.make_chance = 0.0
	home.plays = [
		preload("res://resources/plays/pick_and_roll.tres"),
		preload("res://resources/plays/kick_out_three.tres"),
		finish,
		preload("res://resources/plays/reset_offense.tres"),
	]
	var away := Deck.new()
	away.plays = [Play.new()]
	var game := GameState.new(_main.game.roster, home, 4, 1, away, _main.game.opponent_roster, false)
	_main.game = game
	_main._refresh()
	var pg := _court.get_player(&"PG")
	_press("%CallPlay")
	_finish_animation()
	assert_string_contains(_main.get_node("%CourtRead").text, "Defense helps off SG #12")
	_press("%EndPossession")
	_finish_animation()
	_press("%EndPossession")
	_finish_animation()
	assert_eq(game.possession_number, 3)
	assert_true(_select_play(&"pick_and_roll"))
	_press("%CallPlay")
	_finish_animation()

	assert_string_contains(_main.get_node("%CourtRead").text, "Defense stays home")
	assert_true(_call_play.disabled)
	assert_string_contains(_detail.text, "No open kick-out receiver")
	_select_play(&"reset_offense")
	assert_false(_call_play.disabled)
	assert_string_contains(_detail.text, "PG #4 resets the offense")
	_select_play(&"finish_drive")
	assert_eq(_main.get_node("%ParticipantRole").text, "Handler")
	assert_eq(_participant.get_selected_id(), Player.Position.PG)
	assert_false(_call_play.disabled)
	assert_string_contains(_detail.text, "PG #4 shoots")

	var position_before := pg.position
	var score_before := _score.text
	_press("%CallPlay")
	assert_eq(_court.ball.handler, pg)
	assert_eq(pg.position, position_before)
	assert_eq(game.possession_number, 3)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_string_contains(_main.get_node("%Possession").text, "Possession 3")
	var animation := _court._sequence_tween
	animation.pause()
	animation.custom_step(1.09)
	assert_null(_court.ball.handler)
	assert_ne(pg.position, position_before)
	assert_string_contains(_feedback.text, "PG #4 missed Finish Drive")
	assert_eq(_score.text, score_before)
	_finish_animation()

	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_string_contains(_main.get_node("%Possession").text, "Possession 4")
	assert_eq(game.get_player_heat(game.roster[Player.Position.PG]), 0)


func test_paid_reset_returns_the_ball_handler_and_roller_to_formation() -> void:
	var game: GameState = _main.game
	var pg := _court.get_player(&"PG")
	var starting_position := pg.position
	_press("%CallPlay")
	_finish_animation()
	var screen_position := pg.position
	_select_play(&"reset_offense")
	_select_person(_participant, Player.Position.PG)
	var actions: Array[Timeline.Action] = []
	_court.beat_started.connect(func(beat: Timeline.Beat) -> void: actions.append(beat.action))
	_press("%CallPlay")
	assert_eq(pg.position, screen_position)
	assert_eq(_court.ball.handler, pg)
	assert_eq(game.play_calls, 2)
	_finish_animation()
	assert_eq(actions, [Timeline.Action.RESET])
	assert_eq(pg.position, starting_position)
	assert_eq(_court.ball.handler, pg)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SET)
	assert_eq(game.player_score, 0)
	_select_play(&"finish_drive")
	assert_true(_call_play.disabled)
	assert_eq(_detail.text, "Requires a live screen.")


func test_reset_passes_to_the_selected_handler_before_the_whole_lineup_re_spaces() -> void:
	var game: GameState = _main.game
	var pg := _court.get_player(&"PG")
	var center := _court.get_player(&"C")
	var pg_start := pg.position
	_press("%CallPlay")
	_finish_animation()
	assert_true(_select_play(&"reset_offense"))
	assert_eq(_main.get_node("%ParticipantRole").text, "New Handler")
	assert_eq(_participant.get_selected_id(), Player.Position.PG)
	assert_eq(_participant.item_count, 5)
	assert_false(_participant.disabled)
	_select_person(_participant, Player.Position.C)
	assert_string_contains(_detail.text, "passes")
	assert_string_contains(_detail.text, "resets the offense")

	var actions: Array[Timeline.Action] = []
	_court.beat_started.connect(func(beat: Timeline.Beat) -> void: actions.append(beat.action))
	_press("%CallPlay")
	assert_eq(game.ball_handler, game.roster[Player.Position.C])
	assert_eq(_court.ball.handler, pg)
	var animation := _court._sequence_tween
	animation.pause()
	animation.custom_step(0.2)
	assert_null(_court.ball.handler)
	animation.custom_step(0.35)
	assert_eq(_court.ball.handler, center)
	assert_eq(actions, [Timeline.Action.PASS, Timeline.Action.CATCH])
	_finish_animation()

	assert_eq(actions, [Timeline.Action.PASS, Timeline.Action.CATCH, Timeline.Action.RESET])
	assert_eq(_court.ball.handler, center)
	assert_eq(center.position, pg_start)
	var positions := _court.formation_positions(center)
	for player in positions:
		assert_eq(player.position, positions[player])
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SET)
	assert_eq(game.possession_number, 1)
	assert_eq(game.play_calls, 2)
	assert_eq(game.player_score, 0)
	assert_eq(_hand.item_count, 3)
	assert_true(_select_play(&"corner_three"))
	assert_string_contains(_detail.text, "%s passes" % _main._starter_label(game.ball_handler))


func test_dribble_handoff_exchanges_the_ball_then_restores_set_spacing() -> void:
	var cards := Deck.new()
	cards.plays = [preload("res://resources/plays/dribble_handoff.tres")]
	_main.game = GameState.new(_main.game.roster, cards, 1, 0, null, _main.game.opponent_roster, false)
	_main._refresh()
	var pg := _court.get_player(&"PG")
	var sg := _court.get_player(&"SG")
	var pg_start := pg.position
	var sg_start := sg.position
	_press("%CallPlay")
	var handoff := _court._sequence_tween
	handoff.pause()
	handoff.custom_step(0.28)
	assert_eq(_court.ball.handler, pg)
	assert_ne(pg.position, pg_start)
	assert_ne(sg.position, sg_start)
	assert_string_contains(_feedback.text, "PG #4 hands off to SG #12")
	handoff.custom_step(0.25)
	assert_eq(_court.ball.handler, sg)
	_finish_animation()
	assert_eq(_main.game.ball_handler, _main.game.roster[Player.Position.SG])
	assert_eq(_main.game.possession_context.phase, PossessionContext.Phase.SET)
	assert_eq(pg.position, pg_start)
	assert_eq(sg.position, sg_start)
	assert_eq(_court.ball.handler, sg)
	assert_false(_main.get_node("%EndPossession").disabled)


func test_retained_rebound_restores_set_spacing_after_the_catch() -> void:
	var pg := _court.get_player(&"PG")
	var pg_start := pg.position
	var glass_cleaner := GlassCleaner.new()
	glass_cleaner.rebound_chance = 1.0
	_main.game.roster[Player.Position.PG].ability = glass_cleaner
	var cards := Deck.new()
	var miss := Play.new()
	miss.make_chance = 0.0
	miss.court_roles = Play.CourtRoles.HANDLER
	cards.plays = [miss]
	_main.game = GameState.new(_main.game.roster, cards, 1, 0, null, _main.game.opponent_roster, false)
	_main._refresh()
	_press("%CallPlay")
	_finish_current_animation() # The missed shot starts the rebound sequence.
	var rebound := _court._sequence_tween
	rebound.pause()
	rebound.custom_step(0.35)
	assert_eq(_court.ball.handler, pg)
	assert_ne(pg.position, pg_start)
	assert_string_contains(_feedback.text, "PG #4 grabbed the rebound")
	_finish_animation()
	assert_eq(_main.game.active_side, GameState.Side.PLAYER)
	assert_eq(_main.game.possession_context.phase, PossessionContext.Phase.SET)
	assert_eq(pg.position, pg_start)
	assert_eq(_court.ball.handler, pg)


func test_home_make_hands_off_to_an_away_screen_and_kick_out_at_the_buzzer() -> void:
	var game := _start_opponent_fixture(1.0, 1)
	var home_pg := _court.get_player(&"PG")
	var away_pg := _court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var away_pf := _court.get_player(&"PF", CourtPlayer.Team.AWAY)
	var away_sg := _court.get_player(&"SG", CourtPlayer.Team.AWAY)
	var home_start := home_pg.position

	_press("%CallPlay")
	assert_eq(game.player_score, 2)
	assert_eq(game.opponent_score, 0)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	_finish_current_animation()
	assert_eq(_score.text, "You 2  –  0 Opponent")
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SET)
	assert_string_contains(_main.get_node("%Possession").text, "Opponent")
	assert_true(_court.is_playing())

	_finish_current_animation()
	assert_eq(_court.ball.handler, away_pg)
	assert_eq(away_pg.position, home_start)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SCREEN)
	assert_eq(game.possession_context.screener, game.opponent_roster[Player.Position.PF])
	var setup := _court._sequence_tween
	setup.pause()
	setup.custom_step(0.36)
	assert_string_contains(_feedback.text, "Opponent PF #32 sets a screen for Opponent PG #3")
	var screener_start := away_pf.position
	assert_eq(game.opponent_score, 0)

	# Signal attempts also go through the coach input guard while the away team plays.
	var away_hand := _hand_ids(game)
	_call_play.pressed.emit()
	_main.get_node("%EndPossession").pressed.emit()
	_main.get_node("%Restart").pressed.emit()
	_hand.item_selected.emit(0)
	assert_eq(_main.game, game)
	assert_eq(_hand_ids(game), away_hand)
	assert_true(_call_play.disabled)
	assert_true(_main.get_node("%EndPossession").disabled)
	assert_true(_participant.disabled)

	_finish_current_animation()
	assert_ne(away_pf.position, screener_start)
	assert_eq(_court.ball.handler, away_pg)
	assert_string_contains(_feedback.text, "Opponent PG #3 passes to Opponent SG #11")
	assert_eq(game.opponent_score, 3)
	assert_true(game.is_final)
	assert_eq(_score.text, "You 2  –  0 Opponent")
	assert_false(_main.get_node("%Result").visible)
	assert_eq(game.step_opponent(), [])
	assert_eq(game.get_player_exhaustion(game.opponent_roster[Player.Position.SG], GameState.Side.OPPONENT), 1)
	assert_eq(game.get_player_exhaustion(game.opponent_roster[Player.Position.SF], GameState.Side.OPPONENT), 0)

	var shot := _court._sequence_tween
	shot.pause()
	shot.custom_step(0.55)
	assert_eq(_court.ball.handler, away_sg)
	assert_string_contains(_feedback.text, "Opponent SG #11 catches and shoots")
	shot.custom_step(0.57)
	assert_null(_court.ball.handler)
	assert_eq(_score.text, "You 2  –  0 Opponent")
	shot.custom_step(0.50)
	assert_almost_eq(_court.to_local(_court.ball.global_position), CourtView.HOOP, Vector2(0.01, 0.01))
	assert_eq(_score.text, "You 2  –  3 Opponent")
	assert_false(_main.get_node("%Result").visible)
	_finish_animation()
	assert_true(_main.get_node("%Result").visible)
	assert_null(_court.ball.handler)
	assert_string_contains(_main.get_node("%FinalScore").text, "You 2  –  3 Opponent")

	_press("%Restart")
	assert_ne(_main.game, game)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	assert_eq(_court.ball.handler, home_pg)
	assert_eq(home_pg.position, home_start)
	assert_false(_court.is_playing())
	assert_false(_call_play.disabled)


func test_away_miss_keeps_the_coach_locked_until_the_home_rebound_and_handoff() -> void:
	var game := _start_opponent_fixture(0.0, 2)
	var home_sg := _court.get_player(&"SG")
	var home_sg_start := home_sg.position
	var home_pg := _court.get_player(&"PG")

	_press("%CallPlay")
	_finish_current_animation() # Home make.
	_finish_current_animation() # Away handoff.
	_finish_current_animation() # Away screen.
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.ball_handler, game.roster[Player.Position.SG])
	assert_string_contains(_main.get_node("%Possession").text, "Opponent")
	_finish_current_animation() # Away miss.
	assert_string_contains(_feedback.text, "Opponent SG #11 missed Kick-Out Three")
	assert_eq(_score.text, "You 2  –  0 Opponent")
	assert_true(_main.get_node("%EndPossession").disabled)
	assert_null(_court.ball.handler)
	_finish_current_animation() # Home rebound.
	assert_eq(_court.ball.handler, home_sg)
	assert_ne(home_sg.position, home_sg_start)
	assert_gt(home_sg.z_index, _court.get_player(&"PG").z_index)
	assert_string_contains(_feedback.text, "SG #12 grabbed the rebound")
	assert_true(_main.get_node("%EndPossession").disabled)
	var handoff := _court._sequence_tween
	handoff.pause()
	handoff.custom_step(0.25)
	assert_eq(_court.ball.handler, home_sg)
	assert_ne(home_sg.position, home_sg_start)
	_finish_animation() # Home handoff.
	assert_eq(_court.ball.handler, home_sg)
	assert_eq(home_sg.position, CourtView.TRANSITION_START)
	assert_eq(home_pg.position, home_sg_start)
	assert_true(home_sg.has_ball)
	assert_eq(_court.ball.global_position, home_sg.ball_position())
	assert_true(game.possession_context.transition_available)
	assert_string_contains(_main.get_node("%CourtRead").text, "Transition available")
	assert_eq(game.possession_number, 2)
	assert_false(_main.get_node("%EndPossession").disabled)


func _start_opponent_fixture(away_make_chance: float, rounds: int) -> GameState:
	var home_cards := Deck.new()
	var home_shot := (preload("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	home_shot.make_chance = 1.0
	home_cards.plays = [home_shot]
	var away_cards := Deck.new()
	var kick := (preload("res://resources/plays/kick_out_three.tres") as Play).duplicate() as Play
	kick.make_chance = away_make_chance
	kick.chain_make_bonus = 0.0
	# The live screen gives the kick-out priority over an affordable generic shot.
	away_cards.plays = [
		preload("res://resources/plays/pick_and_roll.tres"),
		Play.new(),
		kick,
	]
	var home_roster: Array[Player] = _main.game.roster
	var away_roster: Array[Player] = _main.game.opponent_roster
	for player: Player in home_roster + away_roster:
		player.stats.stamina = PlayerStats.NEUTRAL
	var game := GameState.new(home_roster, home_cards, rounds, 7,
		away_cards, away_roster, false)
	_main.game = game
	_main._refresh()
	return game


func test_legacy_away_shot_switches_to_the_actual_shooter_and_lands_a_zero_point_make() -> void:
	var initial: GameState = _main.game
	var play := Play.new()
	play.id = &"one_point_fixture"
	play.display_name = "One Point Fixture"
	play.points = 1
	var away_cards := Deck.new()
	away_cards.plays = [play]
	initial.roster[Player.Position.SG].ability = RimProtector.new()
	var game := GameState.new(initial.roster, Deck.new(), 1, 7, away_cards, initial.opponent_roster, false)
	# A tied game goes to overtime (#134), so lead before the away shot.
	game.player_score = 2
	game._next_opponent_shooter = Player.Position.SG
	_main.game = game
	_main._refresh()
	var actions: Array[Timeline.Action] = []
	var landings: Array[Timeline.Beat] = []
	_court.beat_started.connect(func(beat: Timeline.Beat) -> void: actions.append(beat.action))
	_court.shot_landed.connect(func(beat: Timeline.Beat) -> void: landings.append(beat))

	_press("%EndPossession")
	_finish_current_animation() # Turnover transfers to the away point guard.
	assert_eq(_court.ball.handler, _court.get_player(&"PG", CourtPlayer.Team.AWAY))
	_finish_current_animation() # Formation shifts with the same holder.
	var away_sg := _court.get_player(&"SG", CourtPlayer.Team.AWAY)
	assert_eq(_court.ball.handler, away_sg)
	assert_string_contains(_feedback.text, "Opponent SG #11 runs One Point Fixture")
	assert_eq(actions, [Timeline.Action.TURNOVER, Timeline.Action.HANDOFF, Timeline.Action.SHOT])

	var shot := _court._sequence_tween
	shot.pause()
	shot.custom_step(0.36)
	assert_null(_court.ball.handler)
	assert_lt(_court.ball.global_position.distance_to(away_sg.ball_position()), 12.0)
	assert_true(landings.is_empty())
	shot.custom_step(0.50)
	assert_eq(landings.size(), 1)
	assert_eq(landings[0].shot_result, Timeline.ShotResult.MAKE)
	assert_eq(landings[0].points, 0)
	assert_almost_eq(_court.to_local(_court.ball.global_position), CourtView.HOOP, Vector2(0.01, 0.01))
	assert_eq(_score.text, "You 2  –  0 Opponent")
	assert_string_contains(_feedback.text, "Opponent SG #11 made One Point Fixture for 0 points")
	_finish_animation()
	assert_null(_court.ball.handler)


func test_play_through_the_scene_and_restart_at_a_fresh_tipoff() -> void:
	var game: GameState = _main.game
	var possession_label: Label = _main.get_node("%Possession")
	var end_possession: Button = _main.get_node("%EndPossession")
	var result: Control = _main.get_node("%Result")
	var displayed_score := [0, 0]
	var played_shots: Array[Timeline.Team] = []
	var played_handoffs: Array[Timeline.Team] = []
	_court.beat_started.connect(func(beat: Timeline.Beat) -> void:
		assert_true(_call_play.disabled)
		assert_true(end_possession.disabled)
		if beat.action == PossessionReplayAdapter.Action.SHOT:
			played_shots.append(beat.team)
		elif beat.action == PossessionReplayAdapter.Action.HANDOFF:
			played_handoffs.append(beat.team)
		elif beat.action == PossessionReplayAdapter.Action.BUZZER:
			assert_true(game.is_final)
			assert_false(result.visible)
		var touches := played_handoffs.size()
		assert_eq(possession_label.text, _quarter_label(ceili((touches + 1) / 2.0), touches % 2 == 1))
	)
	_court.shot_landed.connect(func(beat: Timeline.Beat) -> void:
		if beat.shot_result == Timeline.ShotResult.MAKE:
			displayed_score[0 if beat.team == Timeline.Team.HOME else 1] += beat.points
		assert_eq(_score.text, "You %d  –  %d Opponent" % displayed_score)
	)
	var opening_ids := _hand_ids(game)
	var starting_positions := _court._starting_positions.duplicate()
	var expected_abilities: Array[Script] = [
		FloorGeneral, Sharpshooter, Lockdown, GlassCleaner, RimProtector,
	]
	for position in Player.Position.values():
		assert_eq(game.roster[position].position, position)
		assert_eq(game.roster[position].ability.get_script(), expected_abilities[position])

	for possession in range(1, 21):
		assert_eq(game.possession_number, possession)
		assert_eq(possession_label.text, _quarter_label(possession))
		assert_eq(_score.text, "You %d  –  %d Opponent" % displayed_score)
		assert_eq(_main.get_node("%OpeningHelp").visible, possession == 1)
		for _attempt in range(5):
			if game.is_final or game.possession_number != possession:
				break
			if _select_first_legal_play():
				_press("%CallPlay")
			else:
				_press("%EndPossession")
			_finish_animation()

	assert_true(game.is_final)
	assert_null(_court.ball.handler)
	assert_true(Timeline.Team.HOME in played_shots)
	assert_true(Timeline.Team.AWAY in played_shots)
	assert_eq(played_handoffs.count(Timeline.Team.HOME), 19)
	assert_eq(played_handoffs.count(Timeline.Team.AWAY), 20)
	assert_true(result.is_visible_in_tree())
	assert_eq(possession_label.text, "Q4 of 4 · Possession 5 of 5")
	assert_false(_main.get_node("%Offense").visible)
	assert_eq(_main.get_node("%FinalScore").text, "Final score   You %d  –  %d Opponent" % displayed_score)
	assert_gt(game.opponent_score, 0)
	assert_gt(game.player_score, 0)
	assert_true(game.roster.any(func(player: Player) -> bool: return game.get_player_heat(player) > 0))
	assert_eq(game.hand, [])

	_press("%Restart")
	var fresh: GameState = _main.game
	assert_ne(fresh, game)
	assert_eq(_score.text, "You 0  –  0 Opponent")
	assert_eq(possession_label.text, "Q1 of 4 · Possession 1 of 5")
	assert_eq(fresh.possession_number, 1)
	assert_eq(fresh.active_side, GameState.Side.PLAYER)
	assert_eq(fresh.play_calls, GameState.CALLS_PER_POSSESSION)
	assert_eq(_hand_ids(fresh), opening_ids)
	assert_eq(_hand.item_count, 5)
	assert_true(_main.get_node("%OpeningHelp").visible)
	assert_false(_main.get_node("%Result").visible)
	assert_eq(_court.ball.handler, _court.get_player(&"PG"))
	assert_false(_court.is_playing())
	assert_false(fresh.possession_context.transition_available)
	assert_eq(fresh.possession_context.phase, PossessionContext.Phase.SET)
	assert_null(fresh.possession_context.screener)
	assert_null(fresh.possession_context.open_teammate)
	for marker: CourtPlayer in starting_positions:
		assert_eq(marker.position, starting_positions[marker])
	for player in fresh.roster:
		assert_eq(fresh.get_player_heat(player), 0)
		assert_eq(fresh.get_player_exhaustion(player), 0)
	for player in fresh.opponent_roster:
		assert_eq(fresh.get_player_heat(player, GameState.Side.OPPONENT), 0)
		assert_eq(fresh.get_player_exhaustion(player, GameState.Side.OPPONENT), 0)


func _quarter_label(round_number: int, away: bool = false) -> String:
	var suffix := " · Opponent" if away else ""
	return "Q%d of 4 · Possession %d of 5%s" % [ceili(round_number / 5.0), (round_number - 1) % 5 + 1, suffix]


func test_restart_cancels_a_shot_that_was_still_in_flight() -> void:
	_press("%CallPlay")
	_finish_animation()
	_press("%CallPlay")
	var discarded_animation := _court._sequence_tween
	discarded_animation.pause()
	discarded_animation.custom_step(1.13)
	assert_null(_court.ball.handler)

	_main._start_game()
	assert_false(discarded_animation.is_valid())
	assert_false(_court.is_playing())
	assert_eq(_court.ball.handler, _court.get_player(&"PG"))
	assert_eq(_score.text, "You 0  –  0 Opponent")
	assert_eq(_feedback.text, "")
	assert_false(_call_play.disabled)


func test_heat_locked_card_stays_in_hand_and_shows_its_reason() -> void:
	_press("%EndPossession")
	_finish_animation()
	var game: GameState = _main.game
	_hand.grab_focus()
	for _index in range(1, _hand.item_count):
		_viewport.push_input(GutInputFactory.action_down("ui_down"))
		_viewport.push_input(GutInputFactory.action_up("ui_down"))
	assert_eq(game.hand[_hand.get_selected_items()[0]].id, &"logo_three")

	var hand_before := _hand_ids(game)
	assert_true(_call_play.disabled)
	assert_string_contains(_detail.text, "needs full heat")
	_press("%CallPlay")
	assert_eq(_hand_ids(game), hand_before)
	assert_eq(game.play_calls, 3)


func test_the_buzzer_labels_wins_losses_and_overtime() -> void:
	for expected in [[3, "You won"], [1, "You lost"]]:
		# An empty deck lets the final possession end without changing either score.
		var fixture := GameState.new([], Deck.new(), 1, 0, null, [Player.new()], false)
		fixture.player_score = expected[0]
		fixture.opponent_score = 2
		_main.game = fixture
		_press("%EndPossession")
		_finish_animation()
		assert_true(fixture.is_final)
		assert_eq(_main.get_node("%ResultTitle").text, expected[1])
		_press("%Restart")

	# A tied game goes to overtime instead of showing "Tie game" (#134).
	var tied := GameState.new([], Deck.new(), 1, 0, null, [Player.new()], false)
	tied.player_score = 2
	tied.opponent_score = 2
	_main.game = tied
	_press("%EndPossession")
	_finish_animation()
	assert_false(tied.is_final)
	assert_true(tied.is_overtime)
	assert_eq(tied.overtime_number, 1)
	assert_eq(tied.period_label, "OT1")
	# Take the lead in OT1 and finish it out.
	tied.player_score = 3
	var guard := 0
	while not tied.is_final and guard < 10:
		_press("%EndPossession")
		_finish_animation()
		guard += 1
	assert_true(tied.is_final)
	assert_eq(_main.get_node("%ResultTitle").text, "You won in OT1")
	_press("%Restart")


func _press(path: String) -> void:
	var button: Button = _main.get_node(path)
	button.grab_focus()
	_viewport.push_input(GutInputFactory.action_down("ui_accept"))
	_viewport.push_input(GutInputFactory.action_up("ui_accept"))


func _select_first_legal_play() -> bool:
	for index in range(_hand.item_count):
		_hand.select(index)
		_hand.item_selected.emit(index)
		if not _call_play.disabled:
			return true
	return false


func _select_play(play_id: StringName) -> bool:
	var index := _hand_ids(_main.game).find(play_id)
	if index < 0:
		return false
	_hand.select(index)
	_hand.item_selected.emit(index)
	return true


func _select_person(control: OptionButton, position: Player.Position) -> void:
	control.select(control.get_item_index(position))
	control.item_selected.emit(control.selected)


func _finish_animation() -> void:
	for _index in range(12):
		if not _court.is_playing():
			return
		_finish_current_animation()
	fail_test("Possession playback did not finish within 12 sequences.")


func _finish_current_animation() -> void:
	if _court.is_playing():
		var animation := _court._sequence_tween
		animation.pause()
		animation.custom_step(5.0)


func _hand_ids(game: GameState) -> Array[StringName]:
	var ids: Array[StringName] = []
	for play in game.hand:
		ids.append(play.id)
	return ids
