extends GutTest

const Fixture := preload("res://scripts/previews/possession_replay_fixture.gd")
const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const ReplayCourt := preload("res://scripts/previews/possession_replay_court.gd")
const Preview := preload("res://scenes/previews/possession_replay.tscn")
const Action := Timeline.Action


func test_both_sides_move_and_pass_to_the_supplied_receivers() -> void:
	var replay := Fixture.create()
	var home_start := replay.positions[&"home_4"]
	var away_start := replay.positions[&"away_2"]
	replay.advance(0.25)
	assert_lt(home_start.distance_to(replay.positions[&"home_4"]), 58.0)
	assert_ne(replay.positions[&"home_4"], home_start)
	assert_ne(replay.positions[&"away_2"], away_start)
	assert_eq(replay.holder, &"home_4")

	_until(replay, Action.PASS)
	replay.advance(0.2)
	assert_eq(replay.holder, &"")
	assert_gt(replay.ball_height, 0.0)
	replay.advance_to_next_beat()
	assert_eq(replay.current_beat().action, Action.CATCH)
	assert_eq(replay.holder, &"")
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"home_9")

	_until(replay, Action.HANDOFF)
	replay.advance_to_next_beat()
	var home_defender := replay.positions[&"home_4"]
	var away_handler := replay.positions[&"away_2"]
	replay.advance_to_next_beat()
	assert_ne(replay.positions[&"home_4"], home_defender)
	assert_ne(replay.positions[&"away_2"], away_handler)
	assert_eq(replay.holder, &"away_2")
	_until(replay, Action.PASS)
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"")
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"away_45")


func test_score_resolves_at_the_make_and_miss_leaves_a_loose_ball_for_named_board() -> void:
	var replay := Fixture.create()
	_until(replay, Action.SHOT)
	replay.advance(0.4)
	assert_eq(replay.score, Vector2i.ZERO)
	assert_eq(replay.holder, &"")
	replay.advance_to_next_beat()
	assert_eq(replay.ball_floor, ReplayCourt.RIGHT_RIM)
	assert_eq(replay.score, Vector2i(3, 0))
	assert_eq(replay.holder, &"")
	replay.advance(0.2)
	assert_eq(replay.holder, &"")
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"away_2")

	_until(replay, Action.SHOT)
	replay.advance_to_next_beat()
	assert_eq(replay.score, Vector2i(3, 0))
	assert_eq(replay.ball_floor, ReplayCourt.LEFT_RIM)
	assert_eq(replay.holder, &"")
	replay.advance(0.25)
	assert_eq(replay.holder, &"")
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"home_34")
	assert_null(replay.current_beat())


func test_playback_uses_supplied_ids_and_scores_an_away_make_verbatim() -> void:
	var starts: Dictionary[StringName, Vector2] = {
		&"outside": Vector2(100, 100), &"inside": Vector2(40, 100),
	}
	var teams: Dictionary[StringName, Timeline.Team] = {
		&"outside": Timeline.Team.AWAY, &"inside": Timeline.Team.AWAY,
	}
	var beats: Array[Timeline.Beat] = [
		Timeline.Beat.new(Action.PASS, &"outside", 0.5, {}, &"inside"),
		Timeline.Beat.new(Action.CATCH, &"inside", 0.25),
		Timeline.Beat.new(Action.SHOT, &"inside", 0.75, {}, &"", Vector2(20, 75), 2),
	]
	var replay := Timeline.new(starts, teams, &"outside", beats)
	replay.advance(0.5)
	assert_eq(replay.ball_floor, Vector2(21, 85))
	assert_eq(replay.holder, &"")
	replay.advance(0.25)
	assert_eq(replay.holder, &"inside")
	replay.advance(0.75)
	assert_eq(replay.ball_floor, Vector2(20, 75))
	assert_eq(replay.score, Vector2i(0, 2))


func test_restart_reproduces_intermediate_and_final_states() -> void:
	var replay := Fixture.create()
	var starts := replay.positions.duplicate()
	var ball_start := replay.ball_floor
	_until(replay, Action.SHOT)
	replay.advance(0.4)
	assert_eq(replay.holder, &"")
	var shot_positions := replay.positions.duplicate()
	var shot_ball := replay.ball_floor
	var shot_height := replay.ball_height
	replay.restart()
	assert_eq(replay.positions, starts)
	assert_eq(replay.ball_floor, ball_start)
	assert_eq(replay.ball_height, 0.0)
	assert_eq(replay.holder, &"home_4")
	assert_eq(replay.score, Vector2i.ZERO)
	assert_eq(replay.index, 0)

	_until(replay, Action.SHOT)
	replay.advance(0.4)
	assert_eq(replay.positions, shot_positions)
	assert_eq(replay.ball_floor, shot_ball)
	assert_eq(replay.ball_height, shot_height)
	replay.advance(30.0)
	var end_positions := replay.positions.duplicate()
	var end_ball := replay.ball_floor
	replay.restart()
	while replay.current_beat() != null:
		replay.advance_to_next_beat()
	assert_eq(replay.positions, end_positions)
	assert_eq(replay.ball_floor, end_ball)
	assert_eq(replay.score, Vector2i(3, 0))
	assert_eq(replay.holder, &"home_34")


func test_preview_step_and_restart_show_timeline_status() -> void:
	var preview: Control = add_child_autofree(Preview.instantiate())
	var step: Button = preview.get_node("%Step")
	var restart: Button = preview.get_node("%Restart")
	var ownership: Label = preview.get_node("%Ownership")
	var home_score: Label = preview.get_node("%HomeScore")
	var result: Label = preview.get_node("%Result")
	assert_eq(ownership.text, "Ball · Home #4")
	for i in 6:
		step.pressed.emit()
	assert_eq(home_score.text, "03")
	assert_eq(result.text, "Make +3 · Home #9")
	assert_eq(ownership.text, "Ball · Loose")
	step.pressed.emit()
	assert_eq(ownership.text, "Ball · Away #2")
	for i in 7:
		step.pressed.emit()
	assert_eq(result.text, "Miss · Away #45")
	assert_eq(ownership.text, "Ball · Loose")
	step.pressed.emit()
	assert_eq(result.text, "Rebound · Home #34")
	assert_eq(ownership.text, "Ball · Home #34")
	restart.pressed.emit()
	assert_eq(ownership.text, "Ball · Home #4")
	assert_eq(home_score.text, "00")
	assert_eq(result.text, "")


func _until(replay: Timeline, action: Timeline.Action) -> void:
	while replay.current_beat() != null and replay.current_beat().action != action:
		replay.advance_to_next_beat()
	assert_not_null(replay.current_beat())
