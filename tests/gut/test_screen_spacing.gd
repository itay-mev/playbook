extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Spacing := preload("res://scripts/screen_spacing.gd")
const TURN := Vector2(5, 25)
const ROLL := Vector2(2, 12)
const CORNER := Vector2(-23, 4)
const CATCH := Vector2(-23, 0)

var offense: Array[Player]
var defense: Array[Player]


func _team() -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.position = slot
		players.append(player)
	return players


func before_each() -> void:
	offense = _team()
	defense = _team()


func _screen(side: int, lead: int = 0, pick: int = 4) -> Floor:
	var context := PossessionContext.new()
	context._start(side, offense[lead], offense, defense, false)
	var state := Floor.from_context(context)
	state.move_player(offense[lead], Vector2(0, 27))
	state.move_player(offense[pick], Vector2(2, 24))
	state.start_screen(offense[pick])
	return state


func test_roller_waits_for_plant_and_interior_clears_while_wings_hold() -> void:
	var state := _screen(GameState.Side.PLAYER)
	var spacing := Spacing.plan(state, TURN, ROLL)
	assert_eq(spacing.handler, offense[0])
	assert_eq(spacing.roller, offense[4])
	assert_eq(spacing.corner, offense[3])
	assert_eq(spacing.feet_at(spacing.roller, 0.25), Vector2(2, 24))
	assert_eq(spacing.feet_at(spacing.roller, 0.5), Vector2(2, 20))
	assert_eq(spacing.feet_at(spacing.corner, 0.5), Vector2(-15, 8))
	assert_eq(spacing.feet_at(spacing.roller, 1.0), ROLL)
	assert_eq(spacing.feet_at(spacing.handler, 1.0), TURN)
	assert_eq(spacing.feet_at(spacing.corner, 1.0), CORNER)
	assert_eq(spacing.feet_at(spacing.corner, 3.0), CORNER)
	for wing: Player in [spacing.near_wing, spacing.weak_wing]:
		assert_eq(spacing.feet_at(wing, 3.0), state.feet_of(wing))
	for player in state.attackers():
		assert_eq(spacing.feet_at(player, 0.0), state.feet_of(player))


func test_help_opens_a_kick_out_for_the_substitute_on_either_team() -> void:
	for side: int in [GameState.Side.PLAYER, GameState.Side.OPPONENT]:
		var state := _screen(side)
		var reserve := Player.new()
		assert_true(state.substitute(offense[3], reserve))
		assert_true(state.start_screen(offense[4]))
		var spacing := Spacing.plan(state, TURN, ROLL, reserve)
		assert_eq(spacing.corner, reserve)
		assert_eq(spacing.feet_at(offense[3], 1.0), Vector2.INF)
		assert_eq(spacing.feet_at(reserve, 1.0), CORNER)
		assert_eq(spacing.feet_at(reserve, 1.25), Vector2(-23, 2))
		assert_eq(spacing.feet_at(reserve, 1.5), CATCH)
		# Help tags the roll while another defender obstructs the high pass.
		state.move_player(state.defender_for(reserve), Vector2(0, 10))
		state.move_player(defense[2], Vector2(-13, 12.5))
		for player in state.attackers():
			assert_true(state.move_player(player, spacing.feet_at(player, 1.5)))
		assert_lt(state.lane_clearance(CORNER), 1.0)
		assert_gt(state.lane_clearance(CATCH), 2.5)
		assert_gt(state.separation(reserve), 6.0)
		assert_eq(CourtGeometry.points(state.feet_of(reserve)), 3)
		assert_true(state.pass_to(reserve))
		assert_eq(state.destination, spacing.feet_at(reserve, 2.0))
		assert_true(state.recover(reserve, Floor.Recovery.CATCH))
		assert_eq(state.ball_handler, reserve)
		assert_eq(spacing.feet_at(reserve, 0.0), Vector2(-7, 12))


func test_help_from_opposite_wing_lifts_only_that_wing_after_read() -> void:
	var state := _screen(GameState.Side.PLAYER)
	state.move_player(offense[2], Vector2(-18, 18))
	var spacing := Spacing.plan(state, TURN, ROLL, offense[2])
	assert_eq(spacing.feet_at(spacing.weak_wing, 1.0), Vector2(-18, 18))
	assert_eq(spacing.feet_at(spacing.weak_wing, 1.75), Vector2(-12, 24))
	assert_eq(spacing.feet_at(spacing.near_wing, 1.75), Vector2(16, 20))
	assert_eq(spacing.feet_at(spacing.corner, 1.75), CORNER)


func test_baseline_clears_the_near_side_even_when_the_corner_defender_helps() -> void:
	var state := _screen(GameState.Side.PLAYER)
	var right := Spacing.plan(state, Vector2(22, 3), ROLL)
	assert_eq(right.near_wing, offense[1])
	assert_eq(right.feet_at(right.near_wing, 1.5), Vector2(12, 24))
	assert_eq(right.feet_at(right.weak_wing, 1.5), Vector2(-17, 19))
	var left := Spacing.plan(state, Vector2(-22, 3), ROLL, offense[3])
	assert_eq(left.near_wing, offense[2])
	assert_eq(left.feet_at(left.near_wing, 1.5), Vector2(-12, 24))
	assert_eq(left.feet_at(left.corner, 3.0), Vector2(-23, 15))
	assert_eq(left.feet_at(left.handler, 3.0), Vector2(-22, 3))


func test_drive_above_restricted_area_still_clears_the_corner() -> void:
	var state := _screen(GameState.Side.PLAYER)
	var drive := Vector2(-23, 5)
	var spacing := Spacing.plan(state, drive, ROLL)
	assert_eq(spacing.feet_at(spacing.handler, 3.5), drive)
	assert_gt(spacing.feet_at(spacing.corner, 3.5).distance_to(drive), 6.0)
	_check_paths(state, spacing)


func test_wing_screen_vacates_both_blocks_for_the_roll() -> void:
	var state := _screen(GameState.Side.PLAYER, Player.Position.PG, Player.Position.SG)
	for destination: Vector2 in [ROLL, Vector2(-7, 12)]:
		var spacing := Spacing.plan(state, TURN, destination)
		assert_eq(spacing.feet_at(offense[3], 1.0), CORNER)
		assert_eq(spacing.feet_at(offense[4], 1.0), LineupFormation.OFFENSE[Player.Position.SG])
		assert_eq(spacing.feet_at(offense[1], 1.25), destination)
		_check_paths(state, spacing)


func test_all_handler_and_screener_pairs_use_their_live_formation() -> void:
	for lead in range(offense.size()):
		for pick in range(offense.size()):
			if pick == lead:
				continue
			var state := _screen(GameState.Side.OPPONENT, lead, pick)
			var spacing := Spacing.plan(state, TURN, ROLL)
			assert_eq(spacing.handler, offense[lead])
			assert_eq(spacing.roller, offense[pick])
			assert_eq(spacing.feet_at(spacing.handler, 1.0), TURN)
			assert_eq(spacing.feet_at(spacing.roller, 1.0), ROLL)
			_check_paths(state, spacing)


func test_sampled_paths_stay_in_bounds_and_separated_on_both_ends() -> void:
	for side: int in [GameState.Side.PLAYER, GameState.Side.OPPONENT]:
		var state := _screen(side)
		for target: Vector2 in [TURN, Vector2(22, 3), Vector2(-22, 3)]:
			for helped: Player in [null, offense[2], offense[3]]:
				var spacing := Spacing.plan(state, target, ROLL, helped)
				_check_paths(state, spacing)
				assert_eq(spacing.feet_at(spacing.handler, 3.5), target)


func _check_paths(state: Floor, spacing: Spacing) -> void:
	var nearest := INF
	var fastest := 0.0
	for tick in range(211):
		var time := tick / 60.0
		var positions: Array[Vector2] = []
		for player in offense:
			var feet := spacing.feet_at(player, time)
			if not CourtGeometry.on_floor(feet):
				fail_test("Off floor at %s s, %s" % [time, feet])
				return
			if tick == 0:
				assert_eq(feet, state.feet_of(player))
			var step := feet.distance_to(spacing.feet_at(player, time - 1.0 / 60))
			fastest = maxf(fastest, step * 60)
			for other in positions:
				nearest = minf(nearest, feet.distance_to(other))
			positions.append(feet)
		if CourtGeometry.in_lane(spacing.feet_at(spacing.roller, time)):
			for off_ball: Player in [spacing.corner, spacing.near_wing, spacing.weak_wing]:
				if CourtGeometry.in_lane(spacing.feet_at(off_ball, time)):
					fail_test("Second cutter entered the occupied lane at %s s" % time)
					return
	# The planted screen may contact the defender, never another attacker.
	assert_gt(nearest, 2.0)
	assert_lt(fastest, 18.0)


func test_requires_a_live_screen_and_valid_destinations_and_teammates() -> void:
	var state := _screen(GameState.Side.PLAYER)
	assert_null(Spacing.plan(state, Vector2(26, 2), ROLL))
	assert_null(Spacing.plan(state, TURN, Vector2.INF))
	assert_null(Spacing.plan(state, TURN, ROLL, defense[2]))
	assert_true(state.pass_to(offense[2]))
	assert_null(Spacing.plan(state, TURN, ROLL))
	assert_true(state.recover(offense[2], Floor.Recovery.CATCH))
	assert_null(Spacing.plan(state, TURN, ROLL))
