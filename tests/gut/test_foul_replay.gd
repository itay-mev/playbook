extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Adapter := preload("res://scripts/possession_replay_adapter.gd")
const Action := Timeline.Action
const COURT := preload("res://scenes/court.tscn")


func test_court_owns_a_persistent_official_outside_the_playing_floor() -> void:
	var court := COURT.instantiate()
	add_child(court)
	await get_tree().process_frame
	var referee := court.get_node_or_null("Referee")
	assert_not_null(referee)
	assert_eq(referee.get_parent(), court)
	assert_ne(referee.get_parent(), court.get_node("Players"))
	assert_lt(referee.position.x, 40.0)
	assert_true(referee.has_method("call_foul"))
	assert_true(referee.has_method("announce"))
	referee.position = Vector2(180.0, 220.0)
	court.cancel_playback()
	assert_eq(referee.position, referee.home_position)
	court.queue_free()


func test_free_throw_positions_put_five_on_the_key_and_shooter_at_the_line() -> void:
	var court := COURT.instantiate()
	add_child(court)
	await get_tree().process_frame
	var shooter: CourtPlayer = court.get_player(&"PG")
	var spots: Dictionary[CourtPlayer, Vector2] = court.free_throw_positions(shooter)
	assert_eq(spots.size(), 10)
	assert_eq(spots[shooter], CourtView.FREE_THROW_LINE)
	var key_defense := 0
	var key_offense := 0
	var behind_arc := 0
	var seen: Dictionary[Vector2, bool] = {}
	for player in spots:
		var spot: Vector2 = spots[player]
		assert_true(Rect2(40, 40, 700, 540).has_point(spot))
		assert_false(seen.has(spot))
		seen[spot] = true
		if player == shooter:
			continue
		if (spot.x < 280.0 or spot.x > 500.0) and spot.y < 260.0:
			if player.team == shooter.team:
				key_offense += 1
			else:
				key_defense += 1
		elif spot.y > 300.0:
			behind_arc += 1
	assert_eq(key_defense, 3)
	assert_eq(key_offense, 2)
	assert_eq(behind_arc, 4)
	court.queue_free()


func test_referee_handoff_resets_all_players_into_free_throw_spots() -> void:
	var court := COURT.instantiate()
	add_child(court)
	await get_tree().process_frame
	var shooter: CourtPlayer = court.get_player(&"PG")
	var markers: Dictionary[StringName, CourtPlayer] = {}
	for slot in Player.Position.keys():
		var index: int = Player.Position[slot]
		markers[&"home_%d" % index] = court.get_player(StringName(slot))
		markers[&"away_%d" % index] = court.get_player(StringName(slot), CourtPlayer.Team.AWAY)
	var beats: Array[Timeline.Beat] = [
		Timeline.Beat.new(Action.REFEREE_HANDOFF, &"home_0", 0.95),
	]
	court.play_replay(beats, &"free_throw", markers, null, null)
	await get_tree().create_timer(1.05).timeout
	var spots: Dictionary[CourtPlayer, Vector2] = court.free_throw_positions(shooter)
	for player in spots:
		assert_lt(player.position.distance_to(spots[player]), 2.0)
	court.queue_free()


func test_referee_walks_in_passes_ball_and_returns_to_sideline() -> void:
	var court := COURT.instantiate()
	add_child(court)
	await get_tree().process_frame
	var shooter: CourtPlayer = court.get_player(&"PG")
	var markers: Dictionary[StringName, CourtPlayer] = {&"home_0": shooter}
	var beats: Array[Timeline.Beat] = [
		Timeline.Beat.new(Action.REFEREE_HANDOFF, &"home_0", 0.55),
	]
	var referee: CourtReferee = court.referee
	var sideline_position := referee.home_position
	court.play_replay(beats, &"free_throw", markers, null, null)
	await get_tree().create_timer(0.12).timeout
	assert_gt(referee.position.x, sideline_position.x)
	await get_tree().create_timer(0.27).timeout
	assert_eq(court.ball.handler, shooter)
	await get_tree().create_timer(0.22).timeout
	assert_eq(referee.position, sideline_position)
	court.queue_free()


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

	var shooter_id := adapter.player_id(GameState.Side.PLAYER, shooter)
	var destinations_for := func(
		_event: GameState.PossessionEvent, action: Timeline.Action,
	) -> Dictionary[StringName, Vector2]:
		var moves: Dictionary[StringName, Vector2] = {}
		if action == Action.REFEREE_HANDOFF:
			moves[shooter_id] = Vector2(365.0, 190.0)
		return moves
	var beats := adapter.build_beats(events, shooter_id, _landing, destinations_for)
	assert_eq(beats.size(), 6)
	assert_eq(beats[0].action, Action.FOUL)
	assert_gt(beats[0].duration, 0.0)
	assert_eq(beats[1].action, Action.REFEREE_HANDOFF)
	assert_eq(beats[1].actor, shooter_id)
	# The handoff beat carries the free-throw reset, so it runs long enough
	# for five players to take their spots on the key.
	assert_true(beats[1].duration >= 0.9)
	assert_eq(beats[1].destinations[shooter_id], Vector2(365.0, 190.0))
	assert_eq(beats[2].action, Action.SHOT)
	assert_true(beats[2].free_throw)
	assert_eq(beats[3].action, Action.REFEREE_HANDOFF)
	assert_true(beats[3].duration >= 0.9)
	assert_eq(beats[4].action, Action.SHOT)
	assert_true(beats[4].free_throw)
	assert_eq(beats[5].action, Action.HANDOFF)

	var starts: Dictionary[StringName, Vector2] = {
		&"home_0": Vector2(100, 100), &"away_0": Vector2(200, 100), &"away_1": Vector2(240, 100),
	}
	var replay := Timeline.new(starts, adapter.teams, &"home_0", beats)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i.ZERO)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i.ZERO)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i(1, 0))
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
