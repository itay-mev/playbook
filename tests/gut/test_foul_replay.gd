extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Adapter := preload("res://scripts/possession_replay_adapter.gd")
const Action := Timeline.Action


func test_foul_precedes_free_throws_and_playback_scores_before_next_possession() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	var next_handler := Player.new()
	var adapter := Adapter.new([shooter], [defender, next_handler])
	var events: Array[GameState.PossessionEvent] = []

	var foul := _event(GameState.EventKind.FOUL, GameState.Side.OPPONENT)
	foul.actor = defender
	events.append(foul)
	for attempt in 2:
		var free_throw := _event(GameState.EventKind.FREE_THROW_MADE, GameState.Side.PLAYER)
		free_throw.shooter = shooter
		free_throw.points = 1
		free_throw.attempt_number = attempt + 1
		free_throw.attempt_count = 2
		events.append(free_throw)
	var possession := _event(GameState.EventKind.POSSESSION_STARTED, GameState.Side.OPPONENT)
	possession.ball_handler = next_handler
	events.append(possession)

	var beats := adapter.build_beats(events, adapter.player_id(GameState.Side.PLAYER, shooter), _landing)
	assert_eq(beats.size(), 4)
	assert_eq(beats[0].action, Action.FOUL)
	assert_gt(beats[0].duration, 0.0)
	assert_eq(beats[1].action, Action.SHOT)
	assert_true(beats[1].free_throw)
	assert_eq(beats[2].action, Action.SHOT)
	assert_true(beats[2].free_throw)
	assert_eq(beats[3].action, Action.HANDOFF)

	var starts: Dictionary[StringName, Vector2] = {
		&"home_0": Vector2(100, 100), &"away_0": Vector2(200, 100), &"away_1": Vector2(240, 100),
	}
	var replay := Timeline.new(starts, adapter.teams, &"home_0", beats)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i.ZERO)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i(1, 0))
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i(2, 0))
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"away_1")
	assert_null(replay.current_beat())


func _event(kind: GameState.EventKind, side: GameState.Side) -> GameState.PossessionEvent:
	var event := GameState.PossessionEvent.new()
	event.kind = kind
	event.side = side
	return event


func _landing(_event: GameState.PossessionEvent) -> Vector2:
	return Vector2(150, 60)
