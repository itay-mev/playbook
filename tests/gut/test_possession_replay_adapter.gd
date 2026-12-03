extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Action := Timeline.Action
const SCREEN: Play = preload("res://resources/plays/pick_and_roll.tres")
const KICK_OUT_THREE: Play = preload("res://resources/plays/kick_out_three.tres")
const KICK_OUT_PASS: Play = preload("res://resources/plays/kick_out_pass.tres")
const RETURN_PASS: Play = preload("res://resources/plays/return_pass.tres")

var _guard: Player
var _wing: Player
var _center: Player
var _away_guard: Player
var _away_wing: Player
var _away_center: Player


func before_each() -> void:
	_guard = _player(Player.Position.PG, &"duplicate")
	_wing = _player(Player.Position.SG, &"duplicate")
	_center = _player(Player.Position.C)
	_away_guard = _player(Player.Position.PG, &"duplicate")
	_away_wing = _player(Player.Position.SG, &"duplicate")
	_away_center = _player(Player.Position.C)


func test_binding_uses_resource_identity_within_each_match_side() -> void:
	var adapter := PossessionReplayAdapter.new(
		[_guard, _wing, _center, _guard, null], [_away_guard, _away_center, _guard],
	)
	assert_eq(adapter.teams.size(), 6)
	assert_ne(adapter.player_id(GameState.Side.PLAYER, _guard), _home_id(adapter, _wing))
	assert_ne(_home_id(adapter, _center), _away_id(adapter, _away_center))
	assert_ne(_home_id(adapter, _guard), _away_id(adapter, _guard))
	assert_eq(_home_id(adapter, _away_guard), &"")
	assert_eq(_home_id(adapter, _player(Player.Position.PG, _guard.id)), &"")
	assert_eq(_away_id(adapter, null), &"")


func test_home_screen_and_kick_out_make_then_away_miss_and_named_board() -> void:
	var kick_out := _certain_kick_out()
	var game := _game([SCREEN, kick_out], [_shot(0.0)])
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var guard := _home_id(adapter, _guard)
	var wing := _home_id(adapter, _wing)
	var center := _home_id(adapter, _center)
	var away_guard := _away_id(adapter, _away_guard)
	var screen := game.resolve_call(game.hand.find(SCREEN), _guard, _center)
	assert_eq(screen.result, GameState.PlayResult.SETUP)
	var kick := game.resolve_call(game.hand.find(kick_out), _wing)
	assert_eq(kick.result, GameState.PlayResult.MAKE)
	var events := screen.events.duplicate()
	events.append_array(kick.events)
	var move_for_beat := func(
		_event: GameState.PossessionEvent, action: Timeline.Action,
	) -> Dictionary[StringName, Vector2]:
		if action == Action.ROLL:
			return {center: Vector2(350, 210), away_guard: Vector2(360, 200)}
		return {}
	var replay := _replay(adapter, events, guard, move_for_beat)
	assert_eq(_actions(replay), [
		Action.DRIBBLE, Action.SCREEN, Action.ROLL, Action.PASS, Action.CATCH,
		Action.SHOT, Action.HANDOFF, Action.SHOT, Action.REBOUND, Action.HANDOFF,
	])
	assert_eq(replay.beats[0].actor, guard)
	assert_eq(replay.beats[1].actor, center)
	assert_eq(replay.beats[2].actor, center)
	assert_eq(replay.beats[3].actor, guard)
	assert_eq(replay.beats[3].receiver, wing)
	assert_eq(replay.beats[5].actor, wing)
	assert_eq(replay.beats[5].shot_result, Timeline.ShotResult.MAKE)
	assert_eq(replay.beats[7].actor, away_guard)
	assert_eq(replay.beats[7].shot_result, Timeline.ShotResult.MISS)
	assert_eq(replay.beats[8].actor, guard)
	assert_eq(replay.beats[8].team, Timeline.Team.HOME)

	_step(replay, 3)
	assert_eq(replay.holder, guard)
	assert_eq(replay.positions[center], Vector2(350, 210))
	assert_eq(replay.positions[away_guard], Vector2(360, 200))
	_step(replay, 1)
	assert_eq(replay.holder, &"")
	_step(replay, 1)
	assert_eq(replay.holder, wing)
	replay.advance(0.4)
	assert_eq(replay.score, Vector2i.ZERO)
	assert_eq(replay.holder, &"")
	_step(replay, 1)
	assert_eq(replay.ball_floor, Vector2(750, 220))
	assert_eq(replay.score, Vector2i(game.player_score, 0))
	_step(replay, 1)
	assert_eq(replay.holder, away_guard)
	_step(replay, 1)
	assert_eq(replay.ball_floor, Vector2(150, 220))
	assert_eq(replay.holder, &"")
	_step(replay, 1)
	assert_eq(replay.holder, guard)
	assert_eq(replay.score, Vector2i(game.player_score, game.opponent_score))
	assert_true(replay.current_beat().retains_holder)
	_step(replay, 1)
	assert_eq(replay.holder, guard)
	assert_null(replay.current_beat())


func test_end_possession_replays_away_screen_pass_and_score_delta() -> void:
	var game := _game([], [SCREEN, _certain_kick_out()])
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var replay := _replay(adapter, game.resolve_end_possession(), _home_id(adapter, _guard))
	assert_eq(_actions(replay), [
		Action.TURNOVER, Action.HANDOFF, Action.DRIBBLE, Action.SCREEN, Action.ROLL, Action.PASS,
		Action.CATCH, Action.SHOT, Action.HANDOFF,
	])
	assert_eq(replay.beats[0].actor, _away_id(adapter, _away_guard))
	assert_eq(replay.beats[0].team, Timeline.Team.AWAY)
	assert_eq(replay.beats[1].actor, _away_id(adapter, _away_guard))
	assert_true(replay.beats[1].retains_holder)
	assert_eq(replay.beats[2].actor, _away_id(adapter, _away_guard))
	assert_eq(replay.beats[3].actor, _away_id(adapter, _away_center))
	assert_eq(replay.beats[4].actor, _away_id(adapter, _away_center))
	assert_eq(replay.beats[5].actor, _away_id(adapter, _away_guard))
	assert_eq(replay.beats[5].receiver, _away_id(adapter, _away_wing))
	assert_eq(replay.beats[7].actor, _away_id(adapter, _away_wing))
	_step(replay, 1)
	replay.advance(0.15)
	assert_eq(replay.holder, _away_id(adapter, _away_guard))
	_step(replay, 6)
	assert_eq(replay.holder, _away_id(adapter, _away_wing))
	replay.advance(0.4)
	assert_eq(replay.score, Vector2i.ZERO)
	_step(replay, 1)
	assert_eq(replay.score, Vector2i(0, game.opponent_score))
	assert_eq(replay.ball_floor, Vector2(150, 220))
	_step(replay, 1)
	assert_eq(replay.holder, _home_id(adapter, _guard))


func test_outlet_and_return_end_at_catch_and_rejected_pass_has_no_beats() -> void:
	_guard.ability = FloorGeneral.new()
	var game := _game([SCREEN, KICK_OUT_PASS, RETURN_PASS], [])
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var rejected := game.resolve_call(game.hand.find(KICK_OUT_PASS), _wing)
	assert_eq(rejected.result, GameState.PlayResult.ILLEGAL)
	assert_eq(_replay(adapter, rejected.events, _home_id(adapter, _guard)).beats.size(), 0)
	assert_eq(game.resolve_call(game.hand.find(SCREEN)).result, GameState.PlayResult.SETUP)
	var outlet := game.resolve_call(game.hand.find(KICK_OUT_PASS), _wing)
	var returned := game.resolve_call(game.hand.find(RETURN_PASS), _guard)
	assert_eq(outlet.result, GameState.PlayResult.SETUP)
	assert_eq(returned.result, GameState.PlayResult.SETUP)
	var events := outlet.events.duplicate()
	events.append_array(returned.events)
	var replay := _replay(adapter, events, _home_id(adapter, _guard))
	assert_eq(_actions(replay), [Action.PASS, Action.CATCH, Action.PASS, Action.CATCH, Action.RESET])
	assert_eq(replay.beats[0].actor, _home_id(adapter, _guard))
	assert_eq(replay.beats[0].receiver, _home_id(adapter, _wing))
	assert_eq(replay.beats[2].actor, _home_id(adapter, _wing))
	assert_eq(replay.beats[2].receiver, _home_id(adapter, _guard))
	_step(replay, 2)
	assert_eq(replay.holder, _home_id(adapter, _wing))
	_step(replay, 2)
	assert_eq(replay.holder, _home_id(adapter, _guard))


func test_turnover_interrupts_an_accepted_passing_shot() -> void:
	var lockdown := Lockdown.new()
	lockdown.turnover_chance = 1.0
	_away_wing.ability = lockdown
	var kick_out := _certain_kick_out()
	var game := _game([SCREEN, kick_out], [_shot(1.0)])
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	assert_eq(game.resolve_call(game.hand.find(SCREEN)).result, GameState.PlayResult.SETUP)
	var kick := game.resolve_call(game.hand.find(kick_out), _wing, null, _away_wing)
	assert_eq(kick.result, GameState.PlayResult.TURNOVER)
	assert_eq(kick.events[0].passer, _guard)
	assert_eq(kick.events[0].receiver, _wing)
	var replay := _replay(adapter, kick.events, _home_id(adapter, _guard))
	assert_eq(_actions(replay), [Action.TURNOVER, Action.HANDOFF, Action.SHOT, Action.HANDOFF])
	assert_eq(replay.beats[0].actor, _away_id(adapter, _away_wing))
	_step(replay, 1)
	assert_eq(replay.holder, _away_id(adapter, _away_wing))
	assert_eq(replay.beats[2].team, Timeline.Team.AWAY)
	assert_eq(game.player_score, 0)


func test_zero_point_make_releases_from_recorded_legacy_shooter_without_a_pass() -> void:
	_away_guard.ability = RimProtector.new()
	var game := _game([_shot(1.0, 1)], [])
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var outcome := game.resolve_call(0, _wing, null, _away_guard)
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	var replay := _replay(adapter, outcome.events, _home_id(adapter, _guard))
	var shot := replay.current_beat()
	var wing := _home_id(adapter, _wing)
	assert_eq(shot.action, Action.SHOT)
	assert_eq(shot.actor, wing)
	assert_eq(shot.shot_result, Timeline.ShotResult.MAKE)
	assert_eq(shot.points, 0)
	var start := replay.positions[wing] + Timeline.HAND_OFFSET
	replay.advance(shot.duration * 0.5)
	assert_eq(replay.ball_floor, start.lerp(shot.landing, 0.5))
	_step(replay, 1)
	assert_eq(replay.score, Vector2i.ZERO)


func test_anonymous_shooter_still_scores_and_anonymous_rebound_stays_loose() -> void:
	var shot := _shot(1.0, 2)
	var miss := _shot(0.0)
	var scoring_game := GameState.new([_guard], _deck([shot]), 1, 5)
	var rebound_game := GameState.new([_guard], _deck([miss]), 1, 5)
	var adapter := PossessionReplayAdapter.new(scoring_game.roster, scoring_game.opponent_roster)
	var first := _home_id(adapter, _guard)
	var scoring := _replay(adapter, scoring_game.resolve_call(0).events, first)
	var rebounding := _replay(adapter, rebound_game.resolve_call(0).events, first)
	assert_eq(_actions(scoring), [Action.SHOT, Action.HANDOFF])
	assert_eq(scoring.current_beat().actor, &"")
	_step(scoring, 1)
	assert_eq(scoring.score, Vector2i(scoring_game.player_score, 0))
	assert_eq(_actions(rebounding), [Action.SHOT, Action.REBOUND, Action.HANDOFF])
	assert_eq(rebounding.beats[1].actor, &"")
	assert_eq(rebounding.beats[1].team, Timeline.Team.AWAY)
	_step(rebounding, 2)
	assert_eq(rebounding.holder, &"")


func test_buzzer_clears_last_named_board_and_restart_replays_it() -> void:
	var game := _game([], [_shot(0.0)], 1)
	var adapter := PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	var first := _home_id(adapter, _guard)
	# A tied game goes to overtime (#134), so lead before the final possession.
	game.player_score = 2
	var events := game.resolve_end_possession()
	assert_true(game.is_final)
	var replay := _replay(adapter, events, first)
	assert_eq(_actions(replay), [Action.TURNOVER, Action.HANDOFF, Action.SHOT, Action.REBOUND, Action.BUZZER])
	_step(replay, 4)
	assert_eq(replay.holder, first)
	_step(replay, 1)
	assert_eq(replay.holder, &"")
	assert_null(replay.current_beat())
	assert_eq(game.resolve_end_possession(), [])
	replay.restart()
	assert_eq(replay.index, 0)
	assert_eq(replay.holder, first)
	replay.advance(30.0)
	assert_eq(replay.holder, &"")
	assert_eq(replay.score, Vector2i.ZERO)


func _game(home: Array[Play], away: Array[Play], possessions: int = 2) -> GameState:
	return GameState.new(
		[_guard, _wing, _center], _deck(home), possessions, 5,
		_deck(away), [_away_guard, _away_wing, _away_center],
	)


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _shot(chance: float, points: int = 2) -> Play:
	var shot := Play.new()
	shot.make_chance = chance
	shot.points = points
	return shot


func _certain_kick_out() -> Play:
	var kick_out := KICK_OUT_THREE.duplicate() as Play
	kick_out.make_chance = 1.0
	return kick_out


func _player(position: Player.Position, id: StringName = &"") -> Player:
	var player := Player.new()
	player.position = position
	player.id = id
	player.exhaustion_make_penalty = 0.0
	return player


func _replay(
	adapter: PossessionReplayAdapter, events: Array[GameState.PossessionEvent],
	first: StringName, destinations_for: Callable = Callable(),
) -> Timeline:
	var starts: Dictionary[StringName, Vector2] = {}
	var teams := adapter.teams
	for id in teams:
		starts[id] = Vector2(250 + 25 * starts.size(), 150)
	return Timeline.new(starts, teams, first, adapter.build_beats(
		events, first, _landing_for, destinations_for,
	))


func _landing_for(event: GameState.PossessionEvent) -> Vector2:
	return Vector2(750, 220) if event.side == GameState.Side.PLAYER else Vector2(150, 220)


func _home_id(adapter: PossessionReplayAdapter, player: Player) -> StringName:
	return adapter.player_id(GameState.Side.PLAYER, player)


func _away_id(adapter: PossessionReplayAdapter, player: Player) -> StringName:
	return adapter.player_id(GameState.Side.OPPONENT, player)


func _actions(replay: Timeline) -> Array[Timeline.Action]:
	var actions: Array[Timeline.Action] = []
	for beat in replay.beats:
		actions.append(beat.action)
	return actions


func _step(replay: Timeline, count: int) -> void:
	for step in count:
		replay.advance_to_next_beat()
