extends GutTest

const SCREEN: Play = preload("res://resources/plays/pick_and_roll.tres")
const ISOLATION: Play = preload("res://resources/plays/isolation_drive.tres")
const MID_RANGE_PULLUP: Play = preload("res://resources/plays/mid_range_pullup.tres")
const HANDOFF: Play = preload("res://resources/plays/dribble_handoff.tres")
const KICK_OUT_THREE: Play = preload("res://resources/plays/kick_out_three.tres")
const KICK_OUT_PASS: Play = preload("res://resources/plays/kick_out_pass.tres")
const RETURN_PASS: Play = preload("res://resources/plays/return_pass.tres")
const RESET: Play = preload("res://resources/plays/reset_offense.tres")
const CORNER_THREE: Play = preload("res://resources/plays/corner_three.tres")
const PICK_AND_POP: Play = preload("res://resources/plays/pick_and_pop.tres")
const STARTER_DECK: Deck = preload("res://resources/decks/starter_playbook.tres")

var _point_guard: Player
var _wing: Player
var _other_wing: Player
var _center: Player
var _helper: Player


func before_each() -> void:
	_point_guard = _make_player(Player.Position.PG)
	_wing = _make_player(Player.Position.SG)
	_other_wing = _make_player(Player.Position.SF)
	_center = _make_player(Player.Position.C)
	_helper = _make_player(Player.Position.SG)


func test_set_openers_become_unavailable_in_a_live_screen_until_a_paid_reset() -> void:
	var game := _make_game([SCREEN, ISOLATION, RESET, SCREEN])
	assert_eq(game.preview_call(0).screener, _center)
	assert_eq(game.preview_call(0, _wing, _center).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	assert_eq(game.preview_call(1, _point_guard).reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.preview_call(2).reason, PlayContext.IllegalReason.WRONG_PHASE)

	var screen := game.resolve_call(0, _point_guard, _center)
	assert_eq(screen.result, GameState.PlayResult.SETUP)
	assert_eq(screen.events[1].handler, _point_guard)
	assert_eq(screen.events[1].screener, _center)
	assert_null(screen.events[1].shooter)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SCREEN)
	assert_eq(game.possession_context.location_of(_point_guard), PossessionContext.Location.PAINT)
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.preview_call(2).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(game.call_play(2, _point_guard), GameState.PlayResult.ILLEGAL)

	var before_reset := game.play_calls
	var reset_preview := game.preview_call(1)
	assert_eq(reset_preview.effective_cost, 1)
	assert_eq(game.call_play(1), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, before_reset - reset_preview.effective_cost)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SET)
	assert_null(game.possession_context.helping_defender)
	assert_null(game.possession_context.driver)
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.preview_call(1).reason, PlayContext.IllegalReason.NONE)


func test_reset_selects_an_available_new_handler_from_a_live_screen() -> void:
	var game := _make_game([SCREEN, RESET, ISOLATION])
	assert_eq(game.preview_call(1, _center).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	var court := game.possession_context
	assert_true(court.set_location(_wing, PossessionContext.Location.UNAVAILABLE))
	assert_true(court.set_passing_lane_blocked(_center, true))
	var rng_before := game._rng.state
	var calls_before := game.play_calls
	for ineligible in [_wing, _helper]:
		assert_eq(game.preview_call(0, ineligible).reason, PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT)
		assert_eq(game.resolve_call(0, ineligible).events, [])
	assert_eq(game.ball_handler, _point_guard)
	assert_eq(court.phase, PossessionContext.Phase.SCREEN)
	assert_eq(game.hand, [RESET, ISOLATION])
	assert_eq(game.play_calls, calls_before)

	var reset := game.resolve_call(0, _center)
	assert_eq(reset.result, GameState.PlayResult.SETUP)
	assert_eq(reset.events.size(), 2)
	assert_eq(reset.events[0].ball_handler, _point_guard)
	assert_eq(reset.events[1].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(reset.events[1].ball_handler, _center)
	assert_eq(reset.events[1].passer, _point_guard)
	assert_eq(reset.events[1].receiver, _center)
	assert_null(reset.events[1].shooter)
	assert_eq(game.ball_handler, _center)
	assert_eq(court.phase, PossessionContext.Phase.SET)
	assert_false(court.passing_lane_is_blocked(_center))
	assert_eq(court.location_of(_wing), PossessionContext.Location.UNAVAILABLE)
	assert_eq(court.location_of(_center), PossessionContext.Location.PERIMETER)
	assert_eq(court.location_of(_point_guard), PossessionContext.Location.PERIMETER)
	assert_eq(court.location_of(_other_wing), PossessionContext.Location.PAINT)
	assert_eq(game.hand, [ISOLATION])
	assert_eq(game.play_calls, calls_before - RESET.call_cost)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.possession_number, 1)
	assert_eq(game.player_score, 0)
	assert_eq(game._rng.state, rng_before)
	assert_eq(game.preview_call(0).shooter, _center)
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)


func test_reset_defaults_to_the_pg_after_a_post_entry() -> void:
	var post: Play = preload("res://resources/plays/post_up.tres")
	_point_guard.ability = FloorGeneral.new()
	var game := _make_game([post, RESET])
	assert_eq(game.call_play(0, _center), GameState.PlayResult.SETUP)
	assert_eq(game.ball_handler, _center)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.POST)

	var retained := game.preview_call(0, _center)
	assert_eq(retained.reason, PlayContext.IllegalReason.NONE)
	assert_null(retained.passer)
	assert_null(retained.receiver)
	assert_true(game.possession_context.set_location(_point_guard, PossessionContext.Location.UNAVAILABLE))
	assert_eq(game.preview_call(0).handler, _center)
	assert_null(game.preview_call(0).receiver)
	assert_true(game.possession_context.set_location(_point_guard, PossessionContext.Location.PERIMETER))
	var preview := game.preview_call(0)
	assert_eq(preview.passer, _center)
	assert_eq(preview.receiver, _point_guard)
	assert_eq(preview.effective_cost, RESET.call_cost)
	var reset := game.resolve_call(0, _point_guard)
	assert_eq(reset.result, GameState.PlayResult.SETUP)
	assert_eq(reset.events[0].ball_handler, _center)
	assert_eq(reset.events[1].ball_handler, _point_guard)
	assert_eq(game.ball_handler, _point_guard)


func test_kick_out_preview_checks_help_spacing_availability_and_lane() -> void:
	var game := _make_game([SCREEN, KICK_OUT_THREE])
	var court := game.possession_context
	assert_eq(game.preview_call(1, _wing).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(court.helping_defender, _helper)
	assert_eq(court.open_teammate, _wing)
	assert_eq(game.preview_call(0).reason, PlayContext.IllegalReason.RECEIVER_REQUIRED)
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.SELF_PASS)
	assert_eq(game.preview_call(0, _helper).reason, PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT)
	assert_eq(game.preview_call(0, _center).reason, PlayContext.IllegalReason.RECEIVER_NOT_SPACED)
	assert_eq(game.preview_call(0, _other_wing).reason, PlayContext.IllegalReason.PASSING_LANE_CLOSED)

	assert_true(court.set_defensive_read())
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.NO_HELP_READ)
	assert_true(court.set_defensive_read(_helper, _wing))
	assert_true(court.set_passing_lane_blocked(_wing, true))
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.PASSING_LANE_CLOSED)
	assert_true(court.set_passing_lane_blocked(_wing, false))
	assert_true(court.set_location(_wing, PossessionContext.Location.UNAVAILABLE))
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT)
	assert_true(court.set_location(_wing, PossessionContext.Location.PERIMETER))
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.NONE)
	assert_true(court.set_defensive_read(_helper, _other_wing))
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.PASSING_LANE_CLOSED)
	assert_eq(game.preview_call(0, _other_wing).reason, PlayContext.IllegalReason.NONE)


func test_kick_out_three_awards_the_shot_and_heat_to_the_receiver() -> void:
	var kick_out := KICK_OUT_THREE.duplicate() as Play
	kick_out.make_chance = 1.0
	var game := _make_game([SCREEN, kick_out])
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	var preview := game.preview_call(0, _wing)
	assert_eq(preview.passer, _point_guard)
	assert_eq(preview.receiver, _wing)
	assert_eq(preview.shooter, _wing)
	var outcome := game.resolve_call(0, _wing)
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	assert_eq(outcome.events[0].ball_handler, _point_guard)
	assert_eq(outcome.events[1].ball_handler, _wing)
	assert_eq(outcome.events[1].actor, _wing)
	assert_eq(outcome.events[1].passer, _point_guard)
	assert_eq(outcome.events[1].receiver, _wing)
	assert_eq(outcome.events[1].shooter, _wing)
	assert_eq(game.player_score, 3)
	assert_eq(game.get_player_heat(_wing), 1)
	assert_eq(game.get_player_heat(_point_guard), 0)


func test_return_pass_transfers_the_ball_before_the_original_passer_can_shoot() -> void:
	var shot := Play.new()
	shot.court_roles = Play.CourtRoles.HANDLER
	shot.required_phases = [PossessionContext.Phase.SET, PossessionContext.Phase.OUTLET]
	_point_guard.ability = FloorGeneral.new()
	var game := _make_game([SCREEN, KICK_OUT_PASS, RETURN_PASS, shot])
	var rng_before := game._rng.state
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	var kick_out := game.resolve_call(0, _wing)
	assert_eq(kick_out.result, GameState.PlayResult.SETUP)
	assert_eq(kick_out.events[1].ball_handler, _wing)
	assert_null(kick_out.events[1].shooter)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.OUTLET)
	assert_eq(game.ball_handler, _wing)
	assert_eq(game.preview_call(1, _point_guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	assert_eq(game.call_play(1, _point_guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.preview_call(1, _wing).shooter, _wing)
	assert_eq(game.preview_call(0, _other_wing).reason, PlayContext.IllegalReason.WRONG_RETURN_TARGET)
	assert_true(game.possession_context.set_passing_lane_blocked(_point_guard, true))
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.PASSING_LANE_CLOSED)
	assert_true(game.possession_context.set_passing_lane_blocked(_point_guard, false))

	var returned := game.resolve_call(0, _point_guard)
	assert_eq(returned.result, GameState.PlayResult.SETUP)
	assert_eq(returned.events[1].passer, _wing)
	assert_eq(returned.events[1].receiver, _point_guard)
	assert_null(returned.events[1].shooter)
	assert_eq(game.ball_handler, _point_guard)
	assert_eq(game.play_calls, 1)
	assert_eq(game._rng.state, rng_before)
	assert_eq(game.player_score, 0)
	assert_eq(game.get_player_heat(_point_guard), 0)
	assert_eq(game.preview_call(0, _point_guard).shooter, _point_guard)
	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(_point_guard), 1)


func test_unmigrated_shot_cannot_take_the_ball_from_the_outlet_receiver() -> void:
	_point_guard.ability = FloorGeneral.new()
	var legacy := Play.new()
	var game := _make_game([SCREEN, KICK_OUT_PASS, RETURN_PASS, CORNER_THREE, legacy])
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.call_play(0, _wing), GameState.PlayResult.SETUP)
	var rng_before := game._rng.state
	var guard_exhaustion_before := game.get_player_exhaustion(_point_guard)

	assert_eq(game.preview_call(1, _wing).reason, PlayContext.IllegalReason.WRONG_PHASE)
	var corner := game.preview_call(2, _wing)
	assert_eq(corner.reason, PlayContext.IllegalReason.NONE)
	assert_eq(corner.shooter, _wing)
	assert_eq(game.preview_call(2).shooter, _wing)
	assert_eq(game.preview_call(2, _point_guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	var rejected := game.resolve_call(2, _point_guard)
	assert_eq(rejected.result, GameState.PlayResult.ILLEGAL)
	assert_eq(rejected.events, [])
	assert_eq(game.ball_handler, _wing)
	assert_eq(game.hand, [RETURN_PASS, CORNER_THREE, legacy])
	assert_eq(game.play_calls, 2)
	assert_eq(game.get_player_exhaustion(_point_guard), guard_exhaustion_before)
	assert_eq(game._rng.state, rng_before)

	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.SETUP)
	var shot := game.resolve_call(1, _point_guard)
	assert_ne(shot.result, GameState.PlayResult.ILLEGAL)
	assert_eq(shot.events[1].play, legacy)
	assert_eq(shot.events[1].shooter, _point_guard)


func test_unmigrated_setup_cannot_replace_the_return_pass() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	var game := _make_game([SCREEN, KICK_OUT_PASS, setup])
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.call_play(0, _wing), GameState.PlayResult.SETUP)
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.ball_handler, _wing)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.OUTLET)


func test_preview_keeps_first_use_and_rng_and_reports_insufficient_budget() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.call_cost = 3
	_point_guard.ability = FloorGeneral.new()
	var game := _make_game([setup, SCREEN, KICK_OUT_THREE, RESET])
	var initial_hand := game.hand
	var rng_before := game._rng.state
	var exhaustion_rng_before := game._exhaustion_rng.state

	for attempt in range(3):
		var preview := game.preview_call(0, _point_guard)
		assert_eq(preview.effective_cost, 2, "Preview %d" % attempt)
		assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, initial_hand)
	assert_eq(game._exhaustion_rng.state, exhaustion_rng_before)
	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 1)
	assert_eq(game.preview_call(0).effective_cost, 1)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 0)

	var kick_out := game.preview_call(0, _wing)
	assert_eq(kick_out.effective_cost, 2)
	assert_eq(kick_out.reason, PlayContext.IllegalReason.INSUFFICIENT_CALLS)
	var reset := game.preview_call(1)
	assert_eq(reset.effective_cost, 1)
	assert_eq(reset.reason, PlayContext.IllegalReason.INSUFFICIENT_CALLS)
	assert_eq(game.resolve_call(0, _wing).events, [])
	assert_eq(game.call_play(1), GameState.PlayResult.ILLEGAL)
	assert_eq(game._rng.state, rng_before)
	assert_eq(game.hand, [KICK_OUT_THREE, RESET])
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SCREEN)


func test_possession_handoff_clears_active_roles_locations_reads_and_lane_overrides() -> void:
	var game := _make_game([SCREEN, KICK_OUT_THREE])
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	var court := game.possession_context
	assert_true(court.set_location(_wing, PossessionContext.Location.UNAVAILABLE))
	assert_true(court.set_passing_lane_blocked(_wing, true))
	var events := game.resolve_end_possession()
	assert_eq(events[2].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(events[2].side, GameState.Side.OPPONENT)
	assert_eq(events[2].ball_handler, _helper)
	assert_eq(court.side, GameState.Side.PLAYER)
	assert_eq(court.phase, PossessionContext.Phase.SET)
	assert_eq(court.ball_handler, _point_guard)
	assert_eq(court.location_of(_wing), PossessionContext.Location.PERIMETER)
	assert_false(court.passing_lane_is_blocked(_wing))
	assert_null(court.driver)
	assert_null(court.screener)
	assert_null(court.open_teammate)
	assert_null(court.helping_defender)
	assert_eq(game.preview_call(game.hand.find(KICK_OUT_THREE), _wing).reason, PlayContext.IllegalReason.WRONG_PHASE)


func test_opponent_uses_the_same_screen_and_kick_out_roles() -> void:
	var kick_out := KICK_OUT_THREE.duplicate() as Play
	kick_out.make_chance = 1.0
	var opponent_deck := Deck.new()
	opponent_deck.plays = [SCREEN, kick_out]
	var game := GameState.new(
		[_helper], Deck.new(), 2, 0, opponent_deck, [_point_guard, _wing, _center],
	)

	var events := game.resolve_end_possession()
	assert_eq(events[4].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(events[4].handler, _point_guard)
	assert_eq(events[4].screener, _center)
	assert_eq(events[6].kind, GameState.EventKind.SHOT_MADE)
	assert_eq(events[6].passer, _point_guard)
	assert_eq(events[6].shooter, _wing)
	assert_eq(game.opponent_score, 3)
	assert_eq(game.active_side, GameState.Side.PLAYER)


func test_defensive_rebound_lead_handler_hands_off_to_pg_for_one_call() -> void:
	_point_guard.ability = FloorGeneral.new()
	var game := _game_after_wing_defensive_rebound([ISOLATION])
	var before_hand := game.hand
	var before_rng := game._rng.state
	var round_number := game.possession_number
	var preview := game.preview_pg_handoff()
	assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	assert_eq(preview.passer, _wing)
	assert_eq(preview.receiver, _point_guard)
	assert_eq(preview.effective_cost, 1)
	assert_eq(game.ball_handler, _wing)
	assert_true(game.possession_context.transition_available)

	var outcome := game.resolve_pg_handoff()
	assert_eq(outcome.result, GameState.PlayResult.SETUP)
	assert_eq(outcome.events.size(), 2)
	assert_eq(outcome.events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(outcome.events[0].ball_handler, _wing)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(outcome.events[1].ball_handler, _point_guard)
	assert_null(outcome.events[1].shooter)
	assert_eq(outcome.events[1].points, 0)
	assert_eq(game.ball_handler, _point_guard)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.possession_number, round_number)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION - 1)
	assert_eq(game.hand, before_hand)
	assert_eq(game.player_score, 0)
	assert_eq(game.opponent_score, 0)
	assert_eq(game.get_player_heat(_point_guard), 0)
	assert_eq(game._rng.state, before_rng)
	assert_false(game.possession_context.transition_available)

	var next_call := game.preview_call(0)
	assert_eq(next_call.reason, PlayContext.IllegalReason.NONE)
	assert_eq(next_call.handler, _point_guard)
	assert_eq(next_call.effective_cost, ISOLATION.call_cost - 1)
	assert_eq(game.preview_call(0, _wing).reason, PlayContext.IllegalReason.WRONG_HANDLER)

	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var wing_id := adapter.player_id(GameState.Side.PLAYER, _wing)
	var pg_id := adapter.player_id(GameState.Side.PLAYER, _point_guard)
	var beats := adapter.build_beats(outcome.events, wing_id, Callable())
	assert_eq(beats.size(), 3)
	assert_eq(beats[0].action, PossessionReplayAdapter.Timeline.Action.PASS)
	assert_eq(beats[0].actor, wing_id)
	assert_eq(beats[0].receiver, pg_id)
	assert_eq(beats[1].action, PossessionReplayAdapter.Timeline.Action.CATCH)
	assert_eq(beats[1].actor, pg_id)
	assert_eq(beats[2].action, PossessionReplayAdapter.Timeline.Action.RESET)
	assert_eq(beats[2].actor, pg_id)


func test_pg_handoff_rejects_pg_holder_or_unavailable_players_without_mutation() -> void:
	_assert_pg_handoff_rejected(_make_game([ISOLATION]), PlayContext.IllegalReason.PG_ALREADY_HAS_BALL)

	var game := _game_after_wing_defensive_rebound([ISOLATION])
	var court := game.possession_context
	assert_true(court.set_location(_point_guard, PossessionContext.Location.UNAVAILABLE))
	_assert_pg_handoff_rejected(game, PlayContext.IllegalReason.NO_AVAILABLE_PG)
	assert_true(court.set_location(_wing, PossessionContext.Location.UNAVAILABLE))
	_assert_pg_handoff_rejected(game, PlayContext.IllegalReason.NO_HANDLER)


func test_pg_handoff_rejects_when_the_first_call_has_run_or_budget_is_spent() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.court_roles = Play.CourtRoles.HANDLER
	var empty_budget_setup := setup.duplicate() as Play
	empty_budget_setup.call_cost = GameState.CALLS_PER_POSSESSION

	var late_game := _game_after_wing_defensive_rebound([setup])
	assert_eq(late_game.call_play(0), GameState.PlayResult.SETUP)
	_assert_pg_handoff_rejected(late_game, PlayContext.IllegalReason.HANDOFF_TOO_LATE)

	var spent_game := _game_after_wing_defensive_rebound([empty_budget_setup])
	assert_eq(spent_game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(spent_game.play_calls, 0)
	_assert_pg_handoff_rejected(spent_game, PlayContext.IllegalReason.INSUFFICIENT_CALLS)


func _assert_pg_handoff_rejected(game: GameState, reason: PlayContext.IllegalReason) -> void:
	var handler := game.ball_handler
	var phase := game.possession_context.phase
	var transition := game.possession_context.transition_available
	var budget := game.play_calls
	var round_number := game.possession_number
	var hand_before := game.hand
	var rng_before := game._rng.state
	assert_eq(game.preview_pg_handoff().reason, reason)
	var outcome := game.resolve_pg_handoff()
	assert_eq(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_eq(outcome.events, [])
	assert_eq(game.ball_handler, handler)
	assert_eq(game.possession_context.phase, phase)
	assert_eq(game.possession_context.transition_available, transition)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.possession_number, round_number)
	assert_eq(game.play_calls, budget)
	assert_eq(game.hand, hand_before)
	assert_eq(game._rng.state, rng_before)


func _game_after_wing_defensive_rebound(plays: Array[Play]) -> GameState:
	var deck := Deck.new()
	deck.plays = plays
	var miss := Play.new()
	miss.make_chance = 0.0
	var opponent_deck := Deck.new()
	opponent_deck.plays = [miss]
	var game := GameState.new(
		[_point_guard, _wing, _other_wing, _center], deck, 2, 0, opponent_deck, [_helper], false,
	)
	game.resolve_end_possession()
	var outcome := game.resolve_call(0, _helper, null, _wing)
	assert_eq(outcome.result, GameState.PlayResult.MISS)
	assert_eq(outcome.events[2].kind, GameState.EventKind.REBOUND)
	assert_eq(outcome.events[2].ball_handler, _wing)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	return game


func _make_player(position: Player.Position) -> Player:
	var player := Player.new()
	player.position = position
	player.exhaustion_make_penalty = 0.0
	return player


func _make_game(plays: Array[Play]) -> GameState:
	var deck := Deck.new()
	deck.plays = plays
	return GameState.new(
		[_point_guard, _wing, _other_wing, _center], deck, 2, 0, Deck.new(), [_helper],
	)


func test_legal_offers_cover_set_screen_and_outlet_after_hand_exhaustion() -> void:
	_point_guard.ability = FloorGeneral.new()
	var game := _make_game([SCREEN, CORNER_THREE, SCREEN])
	assert_eq(_offer_ids(game), [&"pick_and_roll", &"corner_three", &"isolation_drive", &"mid_range_pullup", &"post_up"])
	var screen_offers := _offers_for(game, &"pick_and_roll")
	assert_eq(screen_offers.size(), 6)
	var chosen := screen_offers[5]
	assert_eq(chosen.hand_index, 2, "The second copy keeps its own hand index.")
	assert_eq(chosen.preview.handler, _point_guard)
	assert_eq(chosen.participant, _point_guard)
	assert_eq(chosen.partner, _center)
	assert_eq(chosen.preview.screener, _center)
	assert_eq(chosen.cost, 0)
	assert_eq(chosen.make_percentage, -1)
	assert_eq(chosen.role_labels, PackedStringArray(["Handler: PG", "Screener: C"]))
	assert_false(chosen.description.is_empty())

	var outcome := game.resolve_offer(chosen)
	assert_eq(outcome.result, GameState.PlayResult.SETUP)
	assert_eq(outcome.events[1].handler, chosen.preview.handler)
	assert_eq(outcome.events[1].screener, chosen.preview.screener)
	assert_eq(game.hand, [SCREEN, CORNER_THREE])
	assert_eq(game.play_calls, 3)
	assert_eq(game.resolve_offer(chosen).result, GameState.PlayResult.ILLEGAL)
	assert_eq(_offer_ids(game), [&"isolation_drive", &"mid_range_pullup", &"finish_drive", &"kick_out_pass", &"reset_offense"])
	var kick_out := _offers_for(game, &"kick_out_pass")[0]
	assert_eq(kick_out.preview.passer, _point_guard)
	assert_eq(kick_out.participant, _wing)
	assert_eq(kick_out.cost, 1)
	assert_eq(game.resolve_offer(kick_out).result, GameState.PlayResult.SETUP)
	assert_eq(game.ball_handler, _wing)
	assert_eq(_offer_ids(game), [&"isolation_drive", &"mid_range_pullup", &"return_pass", &"outlet_jumper"])
	var jumper := _offers_for(game, &"outlet_jumper")[0]
	assert_eq(jumper.preview.shooter, _wing)
	assert_eq(jumper.participant, _wing)
	assert_null(jumper.preview.passer)
	assert_eq(jumper.make_percentage, 44)

	var empty_hand := _make_game([SCREEN])
	assert_eq(empty_hand.call_play(0), GameState.PlayResult.SETUP)
	assert_true(empty_hand.hand.is_empty())
	assert_eq(_offer_ids(empty_hand), [&"isolation_drive", &"mid_range_pullup", &"finish_drive", &"kick_out_pass", &"reset_offense"])
	assert_eq(empty_hand.resolve_end_possession()[0].reason, GameState.EndReason.COACH_ENDED)


func test_basic_scoring_options_follow_handler_and_return_after_offensive_rebound() -> void:
	var handoff_game := _make_game([HANDOFF])
	var handoff_index := handoff_game.hand.find(HANDOFF)
	assert_eq(handoff_game.resolve_call(handoff_index, _wing).result, GameState.PlayResult.SETUP)
	for play_id: StringName in [&"isolation_drive", &"mid_range_pullup"]:
		var options := _offers_for(handoff_game, play_id)
		assert_eq(options.size(), 1)
		assert_eq(options[0].participant, _wing, "%s must follow the changed handler." % play_id)
		assert_eq(options[0].preview.handler, _wing)
		assert_eq(options[0].description, options[0].play.description)

	var hand_with_equivalents := _make_game([ISOLATION, MID_RANGE_PULLUP])
	for play_id: StringName in [&"isolation_drive", &"mid_range_pullup"]:
		var options := _offers_for(hand_with_equivalents, play_id)
		assert_eq(options.size(), 1, "%s must not appear twice." % play_id)
		assert_gte(options[0].hand_index, 0, "The hand copy is the only offer.")

	var guaranteed_miss := ISOLATION.duplicate() as Play
	guaranteed_miss.make_chance = 0.0
	var glass_cleaner := GlassCleaner.new()
	glass_cleaner.rebound_chance = 1.0
	_point_guard.ability = glass_cleaner
	var rebound_game := _make_game([guaranteed_miss])
	var calls_before := rebound_game.play_calls
	var rebound := rebound_game.resolve_call(0, _point_guard)
	assert_eq(rebound.result, GameState.PlayResult.REBOUND)
	assert_eq(rebound_game.active_side, GameState.Side.PLAYER)
	assert_eq(rebound_game.ball_handler, _point_guard)
	assert_eq(rebound_game.play_calls, calls_before - 1)
	for play_id: StringName in [&"isolation_drive", &"mid_range_pullup"]:
		assert_eq(_offers_for(rebound_game, play_id).size(), 1,
			"%s must remain available after a retained-ball shot." % play_id)


func test_basic_shot_quality_uses_the_existing_defensive_matchup() -> void:
	var pullup := MID_RANGE_PULLUP.duplicate() as Play
	var drive := ISOLATION.duplicate() as Play
	var game := _make_game([pullup, drive])
	var strong_defender_stats := PlayerStats.new()
	strong_defender_stats.interior_defense = 99
	strong_defender_stats.perimeter_defense = 99
	_helper.stats = strong_defender_stats
	for index: int in range(game.hand.size()):
		var play := game.hand[index]
		if play.id not in [&"isolation_drive", &"mid_range_pullup"]:
			continue
		var open_preview := game.preview_call(index, _point_guard)
		var contested_preview := game.preview_call(index, _point_guard, null, _helper)
		assert_eq(open_preview.reason, PlayContext.IllegalReason.NONE)
		assert_eq(contested_preview.reason, PlayContext.IllegalReason.NONE)
		assert_lt(contested_preview.make_chance, open_preview.make_chance,
			"The existing perimeter contest should make an unprepared jumper less attractive.")

	var prepared_game := _make_game([SCREEN, pullup, drive])
	var unprepared_pullup := prepared_game.preview_call(1, _point_guard, null, _helper)
	var unprepared_drive := prepared_game.preview_call(2, _point_guard, null, _helper)
	assert_almost_eq(unprepared_pullup.make_chance, 0.55 - 0.15 - 0.1715, 0.001)
	assert_almost_eq(unprepared_drive.make_chance, 0.55 - 0.15 - 0.1715, 0.001)
	assert_eq(prepared_game.resolve_call(0, _point_guard, _center).result, GameState.PlayResult.SETUP)
	var prepared_pullup := prepared_game.preview_call(0, _point_guard, null, _helper)
	var prepared_drive := prepared_game.preview_call(1, _point_guard, null, _helper)
	assert_almost_eq(prepared_pullup.make_chance, unprepared_pullup.make_chance + 0.15, 0.001)
	assert_almost_eq(prepared_drive.make_chance, unprepared_drive.make_chance + 0.15, 0.001)


func test_basic_scoring_cards_have_distinct_midrange_and_drive_identity() -> void:
	assert_eq(MID_RANGE_PULLUP.display_name, "Midrange Pull-Up")
	assert_eq(ISOLATION.display_name, "Isolation Drive")
	var diagram_script: Script = load("res://scripts/presentation/play_diagram.gd")
	var diagram: Variant = diagram_script.new()
	diagram.play_id = &"mid_range_pullup"
	var pullup_routes: Array = diagram._routes()
	diagram.play_id = &"isolation_drive"
	var drive_routes: Array = diagram._routes()
	assert_ne(pullup_routes, drive_routes, "The card diagrams should show distinct actions.")
	diagram.free()


func test_legal_post_offers_respect_available_receivers_and_per_possession_uses() -> void:
	var game := _make_game([])
	var court := game.possession_context
	assert_true(court.set_passing_lane_blocked(_center, true))
	assert_eq(_offer_ids(game), [&"isolation_drive", &"mid_range_pullup"])
	assert_true(court.set_passing_lane_blocked(_center, false))
	var entry := _offers_for(game, &"post_up")[0]
	assert_eq(entry.preview.passer, _point_guard)
	assert_eq(entry.participant, _center)
	assert_eq(entry.role_labels, PackedStringArray(["Passer: PG", "Receiver: C"]))
	assert_eq(entry.hand_index, -1)
	var entry_outcome := game.resolve_offer(entry)
	assert_eq(entry_outcome.result, GameState.PlayResult.SETUP)
	assert_eq(entry_outcome.events[1].passer, entry.preview.passer)
	assert_eq(entry_outcome.events[1].receiver, entry.preview.receiver)
	assert_eq(game.ball_handler, _center)
	assert_eq(court.phase, PossessionContext.Phase.POST)
	assert_eq(_offer_ids(game), [&"isolation_drive", &"mid_range_pullup", &"baseline_reverse", &"reset_offense"])
	assert_true(court.set_location(_point_guard, PossessionContext.Location.UNAVAILABLE))
	var resets := _offers_for(game, &"reset_offense")
	for reset in resets:
		assert_ne(reset.participant, _point_guard)
	assert_eq(game.resolve_offer(resets.back()).result, GameState.PlayResult.SETUP)
	assert_eq(game.ball_handler, _center)
	assert_eq(court.phase, PossessionContext.Phase.SET)
	assert_false(&"post_up" in _offer_ids(game), "The entry cannot be reused as a situational play.")


func test_pick_and_pop_labels_the_screener_who_catches_and_shoots() -> void:
	var game := _make_game([PICK_AND_POP])
	var offer: GameState.CallOffer
	for candidate: GameState.CallOffer in _offers_for(game, &"pick_and_pop"):
		if candidate.partner == _center:
			offer = candidate
			break
	assert_not_null(offer)
	assert_eq(offer.preview.handler, _point_guard)
	assert_eq(offer.preview.passer, _point_guard)
	assert_eq(offer.preview.receiver, _center)
	assert_eq(offer.preview.screener, _center)
	assert_eq(offer.preview.shooter, _center)
	assert_eq(offer.role_labels, PackedStringArray([
		"Passer: PG", "Receiver: C", "Screener: C", "Shooter: C",
	]))
	var outcome := game.resolve_offer(offer)
	assert_true(outcome.result in [GameState.PlayResult.MAKE, GameState.PlayResult.MISS])
	assert_eq(outcome.events[1].passer, offer.preview.passer)
	assert_eq(outcome.events[1].receiver, offer.preview.receiver)
	assert_eq(outcome.events[1].screener, offer.preview.screener)
	assert_eq(outcome.events[1].shooter, offer.preview.shooter)


func test_starter_deck_role_labels_follow_preview_roles_in_each_play_phase() -> void:
	var starter_ids: Array[StringName] = []
	for play in STARTER_DECK.plays:
		starter_ids.append(play.id)
	var covered_ids: Array[StringName] = []
	var set_game := _make_game([])
	set_game._hand = STARTER_DECK.plays.duplicate()
	var pg_condition: GameState.PlayerCondition = set_game._player_conditions[_point_guard]
	pg_condition.heat = pg_condition.heat_cap
	for offer: GameState.CallOffer in set_game.get_legal_call_offers():
		_assert_offer_roles_match_preview(offer)
		if offer.play.id not in covered_ids:
			covered_ids.append(offer.play.id)

	var screen_game := _make_game([SCREEN])
	assert_eq(screen_game.call_play(0, _point_guard, _center), GameState.PlayResult.SETUP)
	screen_game._hand = STARTER_DECK.plays.duplicate()
	for offer: GameState.CallOffer in screen_game.get_legal_call_offers():
		_assert_offer_roles_match_preview(offer)
		if offer.play.id not in covered_ids:
			covered_ids.append(offer.play.id)

	var transition_game := _game_after_wing_defensive_rebound([])
	transition_game._hand = STARTER_DECK.plays.duplicate()
	for offer: GameState.CallOffer in transition_game.get_legal_call_offers():
		_assert_offer_roles_match_preview(offer)
		if offer.play.id not in covered_ids:
			covered_ids.append(offer.play.id)

	var post_game := _make_game([])
	var post_entry := _offers_for(post_game, &"post_up")[0]
	assert_eq(post_game.resolve_offer(post_entry).result, GameState.PlayResult.SETUP)
	post_game._hand = STARTER_DECK.plays.duplicate()
	for offer: GameState.CallOffer in post_game.get_legal_call_offers():
		_assert_offer_roles_match_preview(offer)
		if offer.play.id not in covered_ids:
			covered_ids.append(offer.play.id)
	for play_id: StringName in starter_ids:
		assert_true(play_id in covered_ids, "Role coverage is missing %s." % play_id)


func _assert_offer_roles_match_preview(offer: GameState.CallOffer) -> void:
	var preview := offer.preview
	var expected := PackedStringArray()
	if preview.passer != null:
		expected.append(_role_label(preview.passer, "Passer"))
	if preview.passer != null:
		expected.append(_role_label(preview.receiver, "Receiver"))
	elif preview.handler != null and preview.handler != preview.shooter:
		expected.append(_role_label(preview.handler, "Handler"))
	if preview.screener != null:
		expected.append(_role_label(preview.screener, "Screener"))
	elif preview.partner != null:
		expected.append(_role_label(preview.partner, "Partner"))
	if preview.shooter != null:
		expected.append(_role_label(preview.shooter, "Shooter"))
	assert_eq(offer.role_labels, expected, "Role labels must identify the preview's resolved actors.")


func _role_label(player: Player, role: String) -> String:
	var label := player.display_name
	if label.is_empty():
		label = Player.Position.keys()[player.position]
	return "%s: %s" % [role, label]


func test_transition_offers_pg_pass_with_real_playback_and_preserve_restrictions() -> void:
	_point_guard.ability = FloorGeneral.new()
	var game := _game_after_wing_defensive_rebound([])
	assert_eq(_offer_ids(game), [
		&"isolation_drive", &"mid_range_pullup", &"post_up", &"fast_break", &"trail_three", GameState.PG_HANDOFF_ID,
	])
	var handoff := _offers_for(game, GameState.PG_HANDOFF_ID)[0]
	assert_eq(handoff.play.display_name, "Pass to PG")
	assert_eq(handoff.cost, 1)
	assert_eq(handoff.preview.passer, _wing)
	assert_eq(handoff.participant, _point_guard)

	assert_true(game.possession_context.set_passing_lane_blocked(_point_guard, true))
	assert_false(GameState.PG_HANDOFF_ID in _offer_ids(game))
	assert_eq(game.resolve_offer(handoff).result, GameState.PlayResult.ILLEGAL)
	assert_true(game.possession_context.set_passing_lane_blocked(_point_guard, false))
	var rng_before := game._rng.state
	var outcome := game.resolve_offer(handoff)
	assert_eq(outcome.result, GameState.PlayResult.SETUP)
	assert_eq(outcome.events[0].ball_handler, _wing)
	assert_eq(outcome.events[1].ball_handler, _point_guard)
	assert_eq(game.ball_handler, _point_guard)
	assert_eq(game.play_calls, 2)
	assert_eq(_offer_ids(game), [&"isolation_drive", &"mid_range_pullup", &"post_up"])
	assert_eq(game._rng.state, rng_before)


func test_offer_queries_keep_rng_card_state_and_ability_previews_pure() -> void:
	_point_guard.ability = FloorGeneral.new()
	_wing.ability = Sharpshooter.new()
	var logo: Play = load("res://resources/plays/logo_three.tres")
	var game := _make_game([CORNER_THREE, logo])
	var rng_before := game._rng.state
	var hand_before := game.hand
	for attempt in range(3):
		var corners := _offers_for(game, &"corner_three")
		assert_eq(corners.size(), 2)
		assert_eq(corners[0].preview.passer, _point_guard)
		assert_eq(corners[0].preview.shooter, _wing)
		assert_eq(corners[0].cost, 1)
		assert_eq(corners[0].make_percentage, roundi(corners[0].preview.make_chance * 100.0))
		assert_gt(corners[0].make_percentage, corners[1].make_percentage)
		assert_false(&"logo_three" in _offer_ids(game))
		assert_eq(game.hand, hand_before)
		assert_eq(game.play_calls, 3)
		assert_eq(game.player_score, 0)
		assert_eq(game.ball_handler, _point_guard)
		assert_eq(game.get_player_exhaustion(_point_guard), 0)
		assert_eq(game.get_player_heat(_wing), 0)
		assert_eq(game._rng.state, rng_before)

	var foreign := _make_game([CORNER_THREE])
	var other_game_offer := _offers_for(foreign, &"corner_three")[0]
	assert_eq(game.resolve_offer(other_game_offer).result, GameState.PlayResult.ILLEGAL)


func test_offers_filter_unaffordable_cards_and_respect_no_legal_call_and_opponent_turn() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.call_cost = GameState.CALLS_PER_POSSESSION
	var game := _make_game([setup, CORNER_THREE])
	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 0)
	assert_true(game.get_legal_call_offers().is_empty())
	assert_eq(game.resolve_end_possession()[0].reason, GameState.EndReason.NO_LEGAL_CALL)

	var opponent_deck := Deck.new()
	opponent_deck.plays = [ISOLATION]
	var manual := GameState.new([_point_guard, _wing], Deck.new(), 1, 0, opponent_deck, [_helper], false)
	var home_offer := manual.get_legal_call_offers()[0]
	assert_eq(manual.resolve_end_possession()[0].reason, GameState.EndReason.COACH_ENDED)
	assert_eq(manual.active_side, GameState.Side.OPPONENT)
	assert_false(manual.hand.is_empty())
	assert_true(manual.get_legal_call_offers().is_empty())
	assert_eq(manual.resolve_offer(home_offer).result, GameState.PlayResult.ILLEGAL)
	# A tied game goes to overtime (#134), so lead before the final possession.
	manual.player_score = 2
	manual.resolve_end_possession()
	assert_true(manual.is_final)
	assert_true(manual.get_legal_call_offers().is_empty())


func _offer_ids(game: GameState) -> Array[StringName]:
	var ids: Array[StringName] = []
	for offer in game.get_legal_call_offers():
		if offer.play.id not in ids:
			ids.append(offer.play.id)
	return ids


func _offers_for(game: GameState, play_id: StringName) -> Array[GameState.CallOffer]:
	var matches: Array[GameState.CallOffer] = []
	for offer in game.get_legal_call_offers():
		if offer.play.id == play_id:
			matches.append(offer)
	return matches
