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
	await get_tree().create_timer(0.68).timeout
	assert_true(referee.handoff_active)
	assert_null(court.ball.handler)
	await get_tree().create_timer(0.10).timeout
	assert_eq(court.ball.handler, shooter)
	await get_tree().create_timer(0.80).timeout
	assert_eq(referee.position, sideline_position)
	assert_false(referee.handoff_active)
	assert_false(referee.in_handoff)
	court.queue_free()


func test_free_throw_handoff_stages_all_ten_players_at_the_near_basket() -> void:
	var court := COURT.instantiate() as CourtView
	add_child(court)
	await get_tree().process_frame
	court.full_court = true
	var shooter := court.get_player(&"PG")
	var markers: Dictionary[StringName, CourtPlayer] = {}
	for slot: StringName in [&"PG", &"SG", &"SF", &"PF", &"C"]:
		markers[StringName("home_" + String(slot))] = court.get_player(slot)
		markers[StringName("away_" + String(slot))] = court.get_player(slot, CourtPlayer.Team.AWAY)
	var handoff := Timeline.Beat.new(Action.REFEREE_HANDOFF, &"home_PG", 0.55)
	handoff.destinations[&"home_PG"] = CourtView.FREE_THROW_LINE
	handoff.team = Timeline.Team.HOME
	var home_beats: Array[Timeline.Beat] = [handoff]
	court.play_replay(home_beats, &"free_throw", markers, null, null)
	court._sequence_tween.pause()
	court._sequence_tween.custom_step(0.42)
	assert_eq(shooter.position, CourtView.FREE_THROW_LINE)
	assert_eq(court.referee.position, court.referee.home_position)
	var home_lane := [CourtView.FREE_THROW_LANE_SPOTS[3], CourtView.FREE_THROW_LANE_SPOTS[4]]
	var away_lane := CourtView.FREE_THROW_LANE_SPOTS.slice(0, 3)
	for index in range(2):
		assert_eq(court.get_player([&"SG", &"SF"][index]).position, home_lane[index])
	for index in range(3):
		assert_eq(court.get_player([&"PG", &"SG", &"SF"][index], CourtPlayer.Team.AWAY).position,
			away_lane[index])
	var clear_positions: Array[Vector2] = []
	for player: CourtPlayer in court._starting_positions:
		if player != shooter and player.position not in CourtView.FREE_THROW_LANE_SPOTS:
			clear_positions.append(player.position)
	assert_eq(clear_positions.size(), 4)
	for first in range(clear_positions.size()):
		for second in range(first + 1, clear_positions.size()):
			assert_gt(clear_positions[first].distance_to(clear_positions[second]), 1.0)

	var away_shooter := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	court.reset_formation(away_shooter)
	var away_handoff := Timeline.Beat.new(Action.REFEREE_HANDOFF, &"away_PG", 0.55)
	away_handoff.destinations[&"away_PG"] = CourtView.FREE_THROW_LINE
	away_handoff.team = Timeline.Team.AWAY
	var away_beats: Array[Timeline.Beat] = [away_handoff]
	court.play_replay(away_beats, &"free_throw", markers, null, null)
	court._sequence_tween.pause()
	court._sequence_tween.custom_step(0.42)
	var mirrored_line := 2.0 * CourtView.MIDCOURT - CourtView.FREE_THROW_LINE
	assert_eq(away_shooter.position, mirrored_line)
	for index in range(2):
		var expected_offense: Vector2 = 2.0 * CourtView.MIDCOURT - CourtView.FREE_THROW_LANE_SPOTS[3 + index]
		assert_eq(court.get_player([&"SG", &"SF"][index], CourtPlayer.Team.AWAY).position, expected_offense)
	for index in range(3):
		var expected_defense: Vector2 = 2.0 * CourtView.MIDCOURT - CourtView.FREE_THROW_LANE_SPOTS[index]
		assert_eq(court.get_player([&"PG", &"SG", &"SF"][index]).position, expected_defense)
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
	assert_eq(beats[1].destinations[shooter_id], Vector2(365.0, 190.0))
	assert_eq(beats[2].action, Action.SHOT)
	assert_true(beats[2].free_throw)
	assert_eq(beats[3].action, Action.REFEREE_HANDOFF)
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
