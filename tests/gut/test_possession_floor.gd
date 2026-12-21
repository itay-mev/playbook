extends GutTest

const Camera := preload("res://scripts/full_court_projection.gd")
const Recovery := PossessionFloor.Recovery

var offense: Array[Player]
var defense: Array[Player]
var context: PossessionContext


func _team() -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.id = StringName(Player.Position.keys()[slot])
		player.position = slot
		players.append(player)
	return players


func before_each() -> void:
	offense = _team()
	defense = _team()
	context = PossessionContext.new()
	context._start(GameState.Side.PLAYER, offense[0], offense, defense, false)


func _check_ten(state: PossessionFloor) -> void:
	var seen := {}
	for attacker in state.attackers():
		var defender := state.defender_for(attacker)
		for player: Player in [attacker, defender]:
			assert_not_null(player)
			assert_false(seen.has(player))
			assert_true(CourtGeometry.on_floor(state.feet_of(player)))
			seen[player] = true
	assert_eq(seen.size(), 10)


func test_screen_switch_and_substitutions_preserve_active_identity() -> void:
	var state := PossessionFloor.from_context(context)
	_check_ten(state)
	assert_eq(state.ball_handler, offense[0])
	assert_false(state.start_screen(offense[0]))
	assert_true(state.start_screen(offense[4]))
	assert_eq(state.phase, PossessionContext.Phase.SCREEN)
	assert_eq(state.screener, offense[4])
	_check_ten(state)
	assert_true(state.switch_defenders(defense[0], defense[4]))
	assert_eq(state.defender_for(offense[0]), defense[4])
	assert_eq(state.defender_for(offense[4]), defense[0])
	_check_ten(state)
	var reserve := Player.new()
	assert_false(state.pass_to(reserve))
	assert_false(state.substitute(offense[4], defense[4]))
	assert_true(state.substitute(offense[4], reserve))
	assert_null(state.screener)
	assert_eq(state.defender_for(reserve), defense[0])
	assert_eq(state.feet_of(reserve), LineupFormation.OFFENSE[4])
	assert_false(state.pass_to(offense[4]))
	assert_true(state.can_receive(reserve))
	assert_true(state.substitute(defense[0], Player.new()))
	assert_false(state.can_contest(defense[0]))
	assert_false(state.switch_defenders(defense[0], defense[1]))
	assert_false(state.move_player(defense[0], Vector2.ZERO))
	_check_ten(state)
	assert_eq(context.phase, PossessionContext.Phase.SET)
	assert_eq(PossessionFloor.from_context(context).defender_for(offense[4]), defense[4])


func test_invalid_lineups_are_rejected_and_assigned_slots_override_natural_position() -> void:
	var replacement := Player.new()
	offense[4] = replacement
	context._start(GameState.Side.PLAYER, offense[1], offense, defense, false)
	assert_null(PossessionFloor.from_context(context))
	context._start(GameState.Side.PLAYER, offense[1], offense, defense, false, {replacement: Player.Position.C})
	var state := PossessionFloor.from_context(context)
	assert_eq(state.feet_of(offense[1]), LineupFormation.OFFENSE[0])
	assert_eq(state.defender_for(replacement), defense[4])
	context.set_location(replacement, PossessionContext.Location.UNAVAILABLE)
	assert_null(PossessionFloor.from_context(context))
	defense[0] = offense[0]
	context._start(GameState.Side.PLAYER, offense[1], offense, defense, false, {replacement: Player.Position.C})
	assert_null(PossessionFloor.from_context(context))


func test_plan_targets_an_active_handler_only_at_set_without_mutating_live_roles() -> void:
	var state := PossessionFloor.from_context(context, offense[2])
	assert_eq(state.ball_handler, offense[2])
	assert_eq(state.feet_of(offense[2]), LineupFormation.OFFENSE[0])
	assert_true(state.start_screen(offense[4]))
	assert_eq(context.ball_handler, offense[0])
	assert_null(PossessionFloor.from_context(context, Player.new()))
	assert_null(PossessionFloor.from_context(context, defense[2]))
	context._start_screen(offense[0], offense[4])
	assert_null(PossessionFloor.from_context(context, offense[2]))
	assert_eq(PossessionFloor.from_context(context).screener, offense[4])


func test_defensive_substitute_uses_assigned_slot_when_opponent_attacks() -> void:
	var replacement := Player.new()
	defense[4] = replacement
	context._start(GameState.Side.OPPONENT, offense[0], offense, defense, false)
	var state := PossessionFloor.from_context(context, null, {replacement: Player.Position.C})
	assert_eq(state.defender_for(offense[4]), replacement)
	assert_eq(state.feet_of(replacement), LineupFormation.DEFENSE[4])


func test_flight_has_fixed_endpoints_and_only_the_correct_recovery_can_claim_it() -> void:
	var state := PossessionFloor.from_context(context)
	assert_true(state.pass_to(offense[1]))
	assert_null(state.ball_handler)
	assert_true(state.in_flight)
	assert_eq(state.target, offense[1])
	assert_false(state.shoot())
	assert_false(state.pass_to(offense[2]))
	assert_false(state.substitute(offense[1], Player.new()))
	state.move_player(offense[0], Vector2(1, 27))
	state.move_player(offense[1], Vector2(15, 20))
	assert_eq(state.origin, LineupFormation.OFFENSE[0])
	assert_eq(state.destination, LineupFormation.OFFENSE[1])
	assert_false(state.recover(offense[2], Recovery.CATCH))
	assert_false(state.recover(offense[1], Recovery.REBOUND))
	assert_false(state.recover(Player.new(), Recovery.DEFLECTION))
	assert_true(state.recover(offense[1], Recovery.CATCH))
	assert_false(state.recover(offense[1], Recovery.CATCH))
	assert_eq(state.ball_handler, offense[1])
	assert_false(state.in_flight)
	assert_null(state.target)
	assert_eq(state.phase, PossessionContext.Phase.OUTLET)
	assert_true(state.pass_to(offense[2]))
	assert_true(state.recover(offense[3], Recovery.DEFLECTION))
	assert_eq(state.ball_handler, offense[3])
	assert_false(state.recover(offense[2], Recovery.CATCH))
	assert_true(state.shoot())
	assert_eq(state.destination, Vector2.ZERO)
	assert_false(state.recover(defense[3], Recovery.STEAL))
	assert_true(state.recover(offense[4], Recovery.REBOUND))
	assert_eq(state.ball_handler, offense[4])
	assert_eq(state.side, GameState.Side.PLAYER)


func test_steal_and_rebound_rotate_the_same_ten_players_without_reset() -> void:
	var state := PossessionFloor.from_context(context)
	state.move_player(defense[1], Vector2(8, 24))
	assert_true(state.pass_to(offense[1]))
	assert_true(state.recover(defense[1], Recovery.STEAL))
	assert_eq(state.side, GameState.Side.OPPONENT)
	assert_eq(state.ball_handler, defense[1])
	assert_eq(state.defender_for(defense[1]), offense[1])
	assert_eq(state.feet_of(defense[1]), CourtGeometry.other_end(Vector2(8, 24)))
	assert_false(state.recover(defense[1], Recovery.STEAL))
	_check_ten(state)
	assert_true(state.shoot())
	assert_true(state.recover(offense[4], Recovery.REBOUND))
	assert_eq(state.side, GameState.Side.PLAYER)
	assert_eq(state.ball_handler, offense[4])
	assert_true(state.feet_of(defense[1]).is_equal_approx(Vector2(8, 24)))
	_check_ten(state)


func test_two_steals_preserve_exact_arc_and_baseline_positions() -> void:
	var state := PossessionFloor.from_context(context)
	var arc := Vector2(12.9, sqrt(CourtGeometry.ARC * CourtGeometry.ARC - 12.9 * 12.9))
	var baseline := Vector2(6, -CourtGeometry.BASELINE_DEPTH)
	assert_true(state.move_player(offense[0], arc))
	assert_true(state.move_player(offense[1], baseline))
	assert_eq(CourtGeometry.points(state.feet_of(offense[0])), 2)
	assert_true(state.recover(defense[0], Recovery.STEAL))
	assert_eq(state.feet_of(offense[0]), CourtGeometry.other_end(arc))
	assert_eq(state.feet_of(offense[1]), CourtGeometry.other_end(baseline))
	assert_true(CourtGeometry.on_floor(state.feet_of(offense[1])))
	assert_false(state.move_player(offense[1], state.feet_of(offense[1]) + Vector2(0, 0.001)))
	assert_true(state.move_player(offense[0], state.feet_of(offense[0])))
	var reserve := Player.new()
	assert_true(state.substitute(offense[1], reserve))
	assert_true(state.recover(offense[0], Recovery.STEAL))
	assert_eq(state.feet_of(offense[0]), arc)
	assert_eq(CourtGeometry.points(state.feet_of(offense[0])), 2)
	assert_eq(state.feet_of(reserve), baseline)
	assert_false(state.can_receive(offense[1]))
	_check_ten(state)


func test_lane_contest_and_shot_value_use_rim_feet_at_either_end() -> void:
	for side: int in [GameState.Side.PLAYER, GameState.Side.OPPONENT]:
		context._start(side, offense[0], offense, defense, false)
		var state := PossessionFloor.from_context(context)
		assert_false(state.move_player(offense[1], Vector2(26, 10)))
		state.move_player(offense[0], Vector2(0, 12))
		state.move_player(offense[1], Vector2(6, 12))
		state.move_player(defense[0], Vector2(3, 12))
		assert_eq(state.lane_clearance(state.feet_of(offense[1])), 0.0)
		assert_eq(state.separation(offense[0]), 3.0)
		state.move_player(defense[0], Vector2(3, 8))
		assert_eq(state.lane_clearance(state.feet_of(offense[1])), 4.0)
		assert_eq(state.separation(offense[0]), 5.0)
		for line: Vector2 in [Vector2(0, 23.75), Vector2(-22, 2)]:
			state.move_player(offense[0], line)
			assert_eq(CourtGeometry.points(state.feet_of(state.ball_handler)), 2)
			state.move_player(offense[0], line * 1.01)
			assert_eq(CourtGeometry.points(state.feet_of(state.ball_handler)), 3)


func test_render_sampling_cannot_change_a_seeded_read() -> void:
	var camera := Camera.new()
	for size: Vector2 in [Vector2(1152, 648), Vector2(960, 540)]:
		for samples: int in [1, 8]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 329
			var state := PossessionFloor.from_context(context)
			var receiver := offense[rng.randi_range(1, 4)]
			state.pass_to(receiver)
			camera.attack_direction = -1.0 if samples == 1 else 1.0
			for frame in range(samples):
				var feet := state.origin.lerp(state.destination, float(frame) / samples)
				var projected := camera.project(Camera.to_floor(CourtGeometry.world(feet)))
				var screen: Vector2 = projected * size / Camera.FRAME_SIZE
				assert_true(screen.is_finite())
			assert_true(state.recover(receiver, Recovery.CATCH))
			assert_eq(state.ball_handler, receiver)
			assert_eq(state.feet_of(receiver), LineupFormation.OFFENSE[receiver.position])
