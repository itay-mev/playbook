extends GutTest

const SCREEN: Play = preload("res://resources/plays/pick_and_roll.tres")
const ISOLATION: Play = preload("res://resources/plays/isolation_drive.tres")
const KICK_OUT_THREE: Play = preload("res://resources/plays/kick_out_three.tres")
const KICK_OUT_PASS: Play = preload("res://resources/plays/kick_out_pass.tres")
const RETURN_PASS: Play = preload("res://resources/plays/return_pass.tres")
const RESET: Play = preload("res://resources/plays/reset_offense.tres")
const CORNER_THREE: Play = preload("res://resources/plays/corner_three.tres")
const DRIBBLE_HANDOFF: Play = preload("res://resources/plays/dribble_handoff.tres")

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
	assert_eq(game.preview_call(0, _point_guard).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.preview_call(2).reason, PlayContext.IllegalReason.WRONG_PHASE)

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
	var game := _make_game([SCREEN, KICK_OUT_PASS, RETURN_PASS, CORNER_THREE, DRIBBLE_HANDOFF])
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.call_play(0, _wing), GameState.PlayResult.SETUP)
	var rng_before := game._rng.state

	var corner := game.preview_call(1, _wing)
	assert_eq(corner.reason, PlayContext.IllegalReason.NONE)
	assert_eq(corner.shooter, _wing)
	assert_eq(game.preview_call(1).shooter, _wing)
	assert_eq(game.preview_call(1, _point_guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	var rejected := game.resolve_call(1, _point_guard)
	assert_eq(rejected.result, GameState.PlayResult.ILLEGAL)
	assert_eq(rejected.events, [])
	assert_eq(game.ball_handler, _wing)
	assert_eq(game.hand, [RETURN_PASS, CORNER_THREE, DRIBBLE_HANDOFF])
	assert_eq(game.play_calls, 2)
	assert_eq(game.get_player_exhaustion(_point_guard), 2)
	assert_eq(game._rng.state, rng_before)

	assert_eq(game.call_play(0, _point_guard), GameState.PlayResult.SETUP)
	var shot := game.resolve_call(1, _point_guard)
	assert_ne(shot.result, GameState.PlayResult.ILLEGAL)
	assert_eq(shot.events[1].play_id, DRIBBLE_HANDOFF.id)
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

	for attempt in range(3):
		var preview := game.preview_call(0, _point_guard)
		assert_eq(preview.effective_cost, 2, "Preview %d" % attempt)
		assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, initial_hand)
	assert_eq(game.get_player_exhaustion(_point_guard), 0)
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
