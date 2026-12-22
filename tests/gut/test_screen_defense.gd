extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Coverage := Defense.Coverage
const SIDES := [GameState.Side.PLAYER, GameState.Side.OPPONENT]

var handler: Player
var roller: Player
var corner: Player
var guard: Player
var big: Player
var helper: Player


func _team(prefix: String) -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.id = StringName(prefix + Player.Position.keys()[slot])
		player.position = slot
		players.append(player)
	return players


func _planted(side: int) -> Floor:
	var offense := _team("O")
	var defense := _team("D")
	handler = offense[0]
	corner = offense[3]
	roller = offense[4]
	guard = defense[0]
	helper = defense[3]
	big = defense[4]
	var context := PossessionContext.new()
	context._start(side, handler, offense, defense, false)
	var state := Floor.from_context(context)
	state.move_player(handler, Vector2(0, 27))
	state.move_player(roller, Vector2(2, 24))
	state.start_screen(roller)
	return state


## Shared high screen destinations from #331. The weak corner drifts after help.
func _attack(player: Player, seconds: float) -> Vector2:
	var progress := clampf(seconds, 0, 1)
	if player == handler:
		return Vector2(0, 27).lerp(Vector2(5, 25), progress)
	if player == roller:
		return Vector2(2, 24).lerp(Vector2(2, 12), maxf(0, (progress - 0.25) / 0.75))
	if player == corner:
		var spot := Vector2(-23, 4)
		if seconds > 1:
			return spot.move_toward(Vector2(-23, 0), 8 * (seconds - 1))
		return LineupFormation.OFFENSE[3].lerp(spot, progress)
	return LineupFormation.OFFENSE[player.position]


func _shot(read: Defense.Read, shooter: Player) -> PlayContext:
	var shot := PlayContext.new(Play.new())
	shot.shooter = shooter
	assert_true(read.apply_contest(shot))
	return shot


func test_under_protects_pocket_pass_and_over_concedes_roller_for_both_sides() -> void:
	for side: int in SIDES:
		var state := _planted(side)
		var under := Defense.plan(state, _attack, Coverage.UNDER)
		var over := Defense.plan(state, _attack, Coverage.OVER)
		assert_eq(under.feet_at(guard, 0), over.feet_at(guard, 0))
		assert_lt(under.feet_at(guard, 0.4).y, state.feet_of(roller).y)
		assert_gt(over.feet_at(guard, 0.4).y, state.feet_of(roller).y)
		var drop := under.apply_at(state, 1.0)
		var show := over.apply_at(state, 1.0)
		print("under ", drop.trace())
		print("over ", show.trace())
		assert_eq(drop.context.side, side)
		assert_eq(drop.positions[handler], show.positions[handler])
		assert_eq(drop.context.location_of(handler), PossessionContext.Location.PERIMETER)
		assert_eq(_shot(drop, handler).points, 3)
		assert_gt(drop.separation[handler], show.separation[handler])
		assert_lt(_shot(drop, handler).contest_multiplier, _shot(show, handler).contest_multiplier)
		assert_true(drop.context.passing_lane_is_blocked(roller))
		assert_lt(drop.lane_clearance[roller], show.lane_clearance[roller])
		assert_null(drop.context.open_teammate)
		assert_eq(show.context.open_teammate, roller)
		assert_eq(show.context.helping_defender, big)
		assert_eq(show.assignments[roller], big)
		assert_gt(show.separation[roller], Defense.OPEN)
		assert_false(show.context.passing_lane_is_blocked(roller))
		assert_eq(show.lane_clearance[roller], state.lane_clearance(state.feet_of(roller)))
		var reset := over.apply_at(state, 2.0)
		assert_null(reset.context.open_teammate)
		assert_eq(reset.closest[roller], big)
		assert_lt(reset.separation[roller], show.separation[roller])


func test_switch_exchanges_existing_assignments_once_and_sampling_is_pure() -> void:
	for side: int in SIDES:
		var state := _planted(side)
		var route := Defense.plan(state, _attack, Coverage.SWITCH)
		for frame in 61:
			for player in state.defenders():
				assert_true(CourtGeometry.on_floor(route.feet_at(player, frame / 30.0)))
		assert_eq(state.feet_of(guard), LineupFormation.DEFENSE[0])
		assert_eq(state.defender_for(handler), guard)
		var before := route.apply_at(state, 0.2)
		assert_eq(before.assignments[handler], guard)
		var read := route.apply_at(state, 1.0)
		print("switch ", read.trace())
		assert_eq(read.assignments[handler], big)
		assert_eq(read.assignments[roller], guard)
		assert_eq(read.closest[handler], big)
		assert_eq(read.closest[roller], guard)
		assert_null(read.context.open_teammate)
		assert_eq(route.apply_at(state, 1.0).trace(), read.trace())
		assert_eq(state.defender_for(handler), big)
		assert_eq(state.defender_for(roller), guard)


func test_tag_opens_corner_and_late_closeout_contests_less_at_release() -> void:
	for side: int in SIDES:
		var state := _planted(side)
		var route := Defense.plan(state, _attack, Coverage.OVER, corner)
		var tag := route.apply_at(state, 1.0)
		print("help ", tag.trace())
		assert_eq(tag.closest[roller], helper)
		assert_eq(tag.context.helping_defender, helper)
		assert_eq(tag.context.open_teammate, corner)
		assert_eq(tag.context.location_of(corner), PossessionContext.Location.PERIMETER)
		assert_false(tag.context.passing_lane_is_blocked(corner))
		assert_gt(_shot(tag, roller).contest_multiplier, 0.8)
		assert_eq(_shot(tag, corner).contest_multiplier, 0.0)
		# Throw after the drift so the receiver stays at the fixed catch point.
		route.apply_at(state, 1.5)
		assert_true(state.pass_to(corner))
		assert_null(route.apply_at(state, 1.6))
		assert_true(state.recover(corner, Floor.Recovery.CATCH))
		var late := route.apply_at(state, 2.1)
		var set_read := route.apply_at(state, 2.5)
		print("recovered ", set_read.trace())
		assert_eq(set_read.context.phase, PossessionContext.Phase.OUTLET)
		assert_eq(set_read.context.ball_handler, corner)
		assert_null(set_read.context.helping_defender)
		assert_null(set_read.context.open_teammate)
		assert_eq(set_read.closest[roller], big)
		assert_eq(set_read.closest[corner], helper)
		var rushed := _shot(late, corner)
		var on_time := _shot(set_read, corner)
		assert_eq(rushed.release_feet, Vector2(-23, 0))
		assert_eq(on_time.release_feet, rushed.release_feet)
		assert_eq(on_time.points, 3)
		assert_eq(on_time.defender, helper)
		assert_gt(rushed.contest_multiplier, 0.0)
		assert_gt(on_time.contest_multiplier, rushed.contest_multiplier)
		assert_eq(tag.context.open_teammate, corner)


func test_invalid_roles_and_changed_lineup_cannot_move_the_floor() -> void:
	var state := _planted(GameState.Side.OPPONENT)
	assert_null(Defense.plan(state, _attack, Coverage.OVER, handler))
	assert_null(Defense.plan(state, _attack, Coverage.OVER, roller))
	assert_null(Defense.plan(state, _attack, Coverage.OVER, big))
	var route := Defense.plan(state, _attack, Coverage.OVER, corner)
	assert_null(route.apply_at(state, -1.0))
	assert_true(state.substitute(helper, Player.new()))
	assert_null(route.apply_at(state, 1.0))
	assert_eq(state.feet_of(handler), Vector2(0, 27))
