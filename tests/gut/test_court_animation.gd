extends GutTest

var _court: CourtView
var _sequence: PlayAnimationSequence


func before_each() -> void:
	var court_scene := load("res://scenes/court.tscn") as PackedScene
	_court = court_scene.instantiate() as CourtView
	add_child_autofree(_court)
	_sequence = load("res://resources/animations/pick_and_roll.tres") as PlayAnimationSequence


func test_catalog_pick_and_roll_runs_with_sg_and_c() -> void:
	_assert_pick_and_roll(&"SG", &"C")


func test_catalog_pick_and_roll_runs_with_pg_and_pf() -> void:
	_assert_pick_and_roll(&"PG", &"PF")


func test_both_teams_have_five_visible_unique_jerseys() -> void:
	var home_numbers: Array[int] = []
	var away_numbers: Array[int] = []
	for child in _court.get_node("Players").get_children():
		var player := child as CourtPlayer
		var numbers := home_numbers if player.team == CourtPlayer.Team.HOME else away_numbers
		assert_true(player.is_visible_in_tree())
		assert_gt(player.jersey_number, 0)
		assert_does_not_have(numbers, player.jersey_number)
		numbers.append(player.jersey_number)
	assert_eq(home_numbers.size(), 5)
	assert_eq(away_numbers.size(), 5)
	assert_eq(_court.ball.handler, _court.get_player(&"PG"))
	assert_true(_court.ball.handler.has_ball)
	assert_true(_court.ball.is_visible_in_tree())


func test_transition_spacing_uses_the_same_order_on_both_teams() -> void:
	var slots: Array[StringName] = [&"PG", &"SG", &"SF", &"PF", &"C"]
	var spots_by_handler := [
		[0, 1, 2, 3, 4],
		[1, 0, 2, 3, 4],
		[1, 2, 0, 3, 4],
		[1, 2, 3, 0, 4],
		[1, 2, 3, 4, 0],
	]
	var standard: Array[Vector2] = []
	var roster: Array[Player] = []
	for index in range(slots.size()):
		standard.append(_court.get_player(slots[index]).position)
		var player := Player.new()
		player.position = Player.Position[slots[index]]
		roster.append(player)

	for team: CourtPlayer.Team in [CourtPlayer.Team.HOME, CourtPlayer.Team.AWAY]:
		for handler_index in range(slots.size()):
			var handler := _court.get_player(slots[handler_index], team)
			_court.reset_formation(handler)
			var destinations := _court.formation_positions(handler, handler_index != 0)
			var possession := PossessionContext.new()
			possession._start(team, roster[handler_index], roster, [], handler_index != 0)
			for index in range(slots.size()):
				var spot: int = spots_by_handler[handler_index][index]
				var marker := _court.get_player(slots[index], team)
				var target := CourtView.TRANSITION_START if spot == 0 and handler_index != 0 else standard[spot]
				assert_eq(marker.position, standard[spot])
				assert_eq(destinations[marker], target)
				var location := PossessionContext.Location.PAINT if spot >= 3 \
					else PossessionContext.Location.PERIMETER
				assert_eq(possession.location_of(roster[index]), location)
			var markers := destinations.keys()
			for index in range(markers.size()):
				var first: Vector2 = destinations[markers[index]]
				assert_true(Rect2(40, 40, 700, 540).grow(-CourtPlayer.MARKER_RADIUS).has_point(first))
				for other_index in range(index + 1, markers.size()):
					var second: Vector2 = destinations[markers[other_index]]
					assert_gt(first.distance_to(second), 2.0 * CourtPlayer.MARKER_RADIUS)
			assert_eq(possession.ball_handler, roster[handler_index])
			assert_eq(_court.ball.handler, handler)


func test_invalid_roles_leave_the_court_idle() -> void:
	var handler := _court.get_player(&"PG")
	var bindings: Dictionary[StringName, CourtPlayer] = {&"handler": handler}
	watch_signals(_court)
	assert_false(_court.play_sequence(_sequence, bindings))

	bindings[&"screener"] = handler
	assert_false(_court.play_sequence(_sequence, bindings))
	assert_false(_court.is_playing())
	assert_eq(_court.ball.handler, handler)
	assert_signal_not_emitted(_court, "sequence_completed")


func test_unmapped_play_leaves_the_court_idle() -> void:
	var play := Play.new()
	play.id = &"unmapped_play"
	play.display_name = "Pick and Roll"
	var bindings: Dictionary[StringName, CourtPlayer] = {
		&"handler": _court.get_player(&"PG"),
		&"screener": _court.get_player(&"PF"),
	}
	watch_signals(_court)
	assert_false(_court.play_named(play, bindings))
	assert_false(_court.play_named(null, bindings))
	assert_false(_court.is_playing())
	assert_eq(_court.ball.handler, _court.get_player(&"PG"))
	assert_signal_not_emitted(_court, "sequence_completed")


func _assert_pick_and_roll(handler_slot: StringName, screener_slot: StringName) -> void:
	var play := load("res://resources/plays/pick_and_roll.tres") as Play
	assert_not_null(play, "The catalog should provide Pick and Roll as a Play resource.")
	if play == null:
		return
	var handler := _court.get_player(handler_slot)
	var screener := _court.get_player(screener_slot)
	var bindings: Dictionary[StringName, CourtPlayer] = {
		&"handler": handler,
		&"screener": screener,
	}
	var bystander := _court.get_player(&"SF")
	var bystander_start := bystander.position
	var steps := _sequence.steps
	var primitives: Array[PlayAnimationStep.Primitive] = [
		PlayAnimationStep.Primitive.CUT,
		PlayAnimationStep.Primitive.SCREEN,
		PlayAnimationStep.Primitive.DRIVE,
		PlayAnimationStep.Primitive.ROLL,

	]
	watch_signals(_court)
	assert_true(_court.play_named(play, bindings))
	var animation := _court._sequence_tween
	if animation == null:
		return
	animation.pause()
	assert_eq(_court.ball.handler, handler)
	assert_true(handler.has_ball)
	assert_false(screener.has_ball)
	assert_false(_court.play_named(play, bindings))

	assert_eq(steps.size(), primitives.size())
	_assert_movement(animation, steps[0], primitives[0], handler, screener)
	_assert_movement(animation, steps[1], primitives[1], screener, handler)
	_assert_movement(animation, steps[2], primitives[2], handler, screener)
	_assert_movement(animation, steps[3], primitives[3], screener, handler)

	animation.custom_step(0.01)
	assert_eq(_court.ball.handler, handler)
	assert_true(handler.has_ball)
	assert_false(screener.has_ball)
	assert_eq(_court.ball.global_position, handler.ball_position())
	assert_eq(bystander.position, bystander_start)
	assert_false(_court.is_playing())
	assert_signal_emit_count(_court, "sequence_completed", 1)
	assert_signal_emitted_with_parameters(_court, "sequence_completed", [&"pick_and_roll"])


func _assert_movement(
	animation: Tween,
	step: PlayAnimationStep,
	primitive: PlayAnimationStep.Primitive,
	actor: CourtPlayer,
	waiting_player: CourtPlayer,
) -> void:
	var actor_start := actor.position
	var waiting_start := waiting_player.position
	assert_eq(step.primitive, primitive)
	animation.custom_step(step.duration / 2.0)
	assert_ne(actor.position, actor_start)
	assert_ne(actor.position, step.destination)
	assert_eq(waiting_player.position, waiting_start)
	assert_eq(_court.ball.global_position, _court.ball.handler.ball_position())
	assert_true(_court.ball.handler.has_ball)
	assert_signal_not_emitted(_court, "sequence_completed")

	animation.custom_step(step.duration / 2.0)
	assert_eq(actor.position, step.destination)
