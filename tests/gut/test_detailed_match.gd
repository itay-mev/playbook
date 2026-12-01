extends GutTest

const Preview := preload("res://scenes/previews/detailed_match.tscn")
const Main := preload("res://scenes/main.tscn")
const Timeline := PossessionReplayAdapter.Timeline
const PlayerArt := preload("res://scripts/previews/detailed_match_player.gd")
const ArenaArt := preload("res://scripts/previews/detailed_match_arena.gd")
const BallArt := preload("res://scripts/previews/detailed_match_ball.gd")


func test_preview_compares_the_same_match_with_default_markers() -> void:
	var preview: Node2D = add_child_autofree(Preview.instantiate())
	var regular: Node2D = add_child_autofree(Main.instantiate())
	var court: CourtView = preview.get_node("%Court")
	var normal_court: CourtView = regular.get_node("%Court")
	var comparison: CheckButton = preview.find_child("CompareOriginalArt", true, false)
	var marks := court.formation_positions()
	for marker: CourtPlayer in marks:
		var regular_marker := normal_court.get_node(NodePath("Players/" + String(marker.name))) as CourtPlayer
		var art := marker.get_node("DetailedPlayer") as PlayerArt
		assert_true(art.visible)
		assert_eq(marker.team, regular_marker.team)
		assert_eq(marker.position, regular_marker.position)
		assert_eq(marker.jersey_number, regular_marker.jersey_number)
		assert_eq(marker.ball_offset, Vector2(34, -20))
		assert_eq(marker.self_modulate.a, 0.0)
		assert_eq(regular_marker.self_modulate, Color.WHITE)
		assert_eq(regular_marker.ball_offset, Vector2(25, -12))

	var original_game: GameState = preview.game
	var handler := court.ball.handler
	comparison.button_pressed = true
	assert_eq(preview.game, original_game)
	assert_eq(court.ball.handler, handler)
	assert_eq(court.ball.global_position, handler.ball_position())
	assert_eq(handler.ball_offset, Vector2(25, -12))
	assert_eq(handler.self_modulate, Color.WHITE)
	assert_false(handler.get_node("DetailedPlayer").visible)
	assert_false(court.get_node("DetailedArena").visible)
	assert_false(court.ball.get_node("DetailedBall").visible)

	comparison.button_pressed = false
	assert_eq(court.ball.handler, handler)
	assert_eq(court.ball.global_position, handler.ball_position())
	assert_eq(handler.ball_offset, Vector2(34, -20))
	assert_true(handler.get_node("DetailedPlayer").visible)
	assert_true(court.get_node("DetailedArena").visible)
	assert_true(court.ball.get_node("DetailedBall").visible)
	assert_eq(PlayerArt.CELL, Vector2i(32, 36))
	assert_almost_eq(float(BallArt.DIAMETER) / ArenaArt.RIM_INSIDE_DIAMETER, 0.5, 0.03)


func test_preview_replays_both_teams_at_tipoff_through_buzzer_and_restart() -> void:
	var preview: Node2D = add_child_autofree(Preview.instantiate())
	var court: CourtView = preview.get_node("%Court")
	var feedback: Label = preview.get_node("%Feedback")
	var hand: ItemList = preview.get_node("%Hand")
	var call_play: Button = preview.get_node("%CallPlay")
	var end_possession: Button = preview.get_node("%EndPossession")
	var comparison: CheckButton = preview.find_child("CompareOriginalArt", true, false)
	var game: GameState = preview.game
	var shots: Array[Timeline.Team] = []
	var landings: Array[Vector2] = []
	var rebounds: Array[Timeline.Team] = []
	var buzzers: Array[Timeline.Action] = []
	court.beat_started.connect(func(beat: Timeline.Beat) -> void:
		if beat.action == Timeline.Action.SHOT:
			shots.append(beat.team)
			assert_not_null(court.ball.handler)
			assert_true(court.ball.handler.get_node("DetailedPlayer").shooting)
		elif beat.action == Timeline.Action.REBOUND:
			rebounds.append(beat.team)
		elif beat.action == Timeline.Action.BUZZER:
			buzzers.append(beat.action)
	)
	court.shot_landed.connect(func(beat: Timeline.Beat) -> void:
		if beat.shot_result == Timeline.ShotResult.MAKE:
			landings.append(court.to_local(court.ball.global_position))
	)

	call_play.pressed.emit() # Opening Pick and Roll.
	assert_true(comparison.disabled)
	_finish_playback(court)
	assert_string_contains(feedback.text, "C #45 sets a screen for PG #4")
	call_play.pressed.emit() # Opening Kick-Out Three.
	assert_true(comparison.disabled)
	_finish_playback(court)
	assert_true(Timeline.Team.HOME in shots)
	assert_true(landings.any(func(point: Vector2) -> bool: return point.is_equal_approx(CourtView.HOOP)))
	assert_false(comparison.disabled)

	for _play: int in range(5 * GameState.DEFAULT_POSSESSIONS_PER_SIDE):
		if game.is_final:
			break
		for index: int in hand.item_count:
			hand.select(index)
			hand.item_selected.emit(index)
			if not call_play.disabled:
				break
		if call_play.disabled:
			end_possession.pressed.emit()
		else:
			call_play.pressed.emit()
		_finish_playback(court)

	assert_true(game.is_final)
	assert_true(Timeline.Team.AWAY in shots)
	assert_gt(rebounds.size(), 0)
	assert_eq(buzzers.size(), 1)
	assert_null(court.ball.handler)
	assert_true(preview.get_node("%Result").visible)

	preview.get_node("%Restart").pressed.emit()
	assert_ne(preview.game, game)
	assert_eq(preview.game.possession_number, 1)
	assert_eq(court.ball.handler, court.get_player(&"PG"))
	assert_eq(court.ball.global_position, court.ball.handler.ball_position())


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		var playback := court._sequence_tween
		playback.pause()
		playback.custom_step(5.0)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")
