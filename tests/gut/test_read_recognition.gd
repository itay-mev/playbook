extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Recognition := preload("res://scripts/read_recognition.gd")
const Rotation := Recognition.Rotation
const Action := PlayerTendencies.Action
const SAMPLES := 512

var handler: Player
var roller: Player
var corner: Player
var helper: Player


func _team(prefix: String) -> Array[Player]:
	var team: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.id = StringName(prefix + Player.Position.keys()[slot])
		player.position = slot
		player.stats = PlayerStats.new()
		team.append(player)
	return team


func _screen(side: int, tag: bool, route := Defense.Coverage.OVER) -> Defense.Read:
	var offense := _team("O")
	var defense := _team("D")
	handler = offense[0]
	roller = offense[4]
	corner = offense[3]
	helper = defense[3]
	var context := PossessionContext.new()
	context._start(side, handler, offense, defense, false)
	var floor_state := Floor.from_context(context)
	floor_state.move_player(roller, Vector2(2, 24))
	floor_state.start_screen(roller)
	var plan := Defense.plan(floor_state, _attack, route, corner if tag else null)
	return plan.apply_at(floor_state, Defense.TURN)


func _attack(player: Player, seconds: float) -> Vector2:
	var spot := LineupFormation.OFFENSE[player.position]
	var finish := spot
	if player == handler:
		finish = Vector2(5, 25)
	elif player == roller:
		spot = Vector2(2, 24)
		finish = Vector2(2, 12)
	elif player == corner:
		finish = Vector2(-23, 4)
	return spot.lerp(finish, seconds)


func _look(read: Defense.Read) -> PlayerTendencies.Look:
	var look := PlayerTendencies.Look.new()
	look.three_available = CourtGeometry.points(read.positions[handler]) == 3
	look.separation_feet = read.separation[handler]
	for target in read.context.active_attackers():
		if target == handler or read.context.passing_lane_is_blocked(target):
			continue
		look.eligible_receivers.append(target)
		if read.separation[target] >= Defense.OPEN:
			look.receiver_advantage[target] = 1.0
	return look


func _sample(read: Defense.Read, target: Player, iq: int) -> Array[int]:
	var look := _look(read)
	var noticed := 0
	var passes := 0
	var shots := 0
	var rotations := 0
	var expected := Rotation.RECOVER if target == corner else Rotation.HELP
	# Measure the two readers independently on exactly the same committed floor.
	handler.stats.game_iq = iq
	for decision_seed in SAMPLES:
		var offense := Recognition.offense(handler, look, decision_seed)
		if decision_seed == 0:
			print(offense.trace())
		noticed += int(target in offense.recognized)
		passes += int(offense.chosen.receiver == target)
		shots += int(offense.chosen.action == Action.PULL_UP_THREE)
		if offense.chosen.receiver in offense.missed:
			fail_test(offense.trace())
	handler.stats.game_iq = PlayerStats.NEUTRAL
	helper.stats.game_iq = iq
	for decision_seed in SAMPLES:
		var response := Recognition.defense(read, corner, decision_seed)
		if decision_seed == 0:
			print(response.trace())
		rotations += int(response.action == expected)
		if response.defender != helper or response.threat != target:
			fail_test(response.trace())
	helper.stats.game_iq = PlayerStats.NEUTRAL
	print("Recognition side=%d target=%s iq=%d n=%d seen=%d missed=%d to_target=%d threes=%d %s=%d" % [
		read.context.side, target.id, iq, SAMPLES, noticed, SAMPLES - noticed, passes, shots,
		Rotation.keys()[expected], rotations,
	])
	return [noticed, passes, shots, rotations]


func test_paired_roll_corner_and_recovery_reads_on_both_ends() -> void:
	for side: int in [GameState.Side.PLAYER, GameState.Side.OPPONENT]:
		for tag: bool in [false, true]:
			var read := _screen(side, tag)
			var target := corner if tag else roller
			assert_same(read.context.open_teammate, target)
			assert_false(read.context.passing_lane_is_blocked(target))
			var low := _sample(read, target, 0)
			var neutral := _sample(read, target, PlayerStats.NEUTRAL)
			var high := _sample(read, target, 99)
			for index: int in [0, 1, 3]:
				assert_gt(low[index], 0)
				assert_lt(low[index], neutral[index])
				assert_lt(neutral[index], high[index])
				assert_lt(high[index], SAMPLES)
			assert_gt(high[2], 0)
			assert_lt(high[2], neutral[2])


func test_neutral_or_missing_sheet_preserves_the_preference_draw_and_route_timing() -> void:
	var read := _screen(GameState.Side.PLAYER, true)
	var look := _look(read)
	for decision_seed in 64:
		var baseline := PlayerTendencies.choose(handler, look, decision_seed)
		var rated := Recognition.offense(handler, look, decision_seed)
		var response := Recognition.defense(read, corner, decision_seed)
		assert_eq(rated.preferred.action, baseline.action)
		assert_eq(rated.preferred.receiver, baseline.receiver)
		assert_eq(rated.chosen.action, baseline.action)
		assert_eq(rated.chosen.receiver, baseline.receiver)
		assert_eq(response.timing_delta, 0.0)
		handler.stats = null
		helper.stats = null
		assert_eq(Recognition.offense(handler, look, decision_seed).trace(), rated.trace())
		assert_eq(Recognition.defense(read, corner, decision_seed).trace(), response.trace())
		handler.stats = PlayerStats.new()
		helper.stats = PlayerStats.new()


func test_no_read_of_a_closed_lane_even_with_stale_advantage_data() -> void:
	var read := _screen(GameState.Side.PLAYER, false, Defense.Coverage.UNDER)
	assert_true(read.context.passing_lane_is_blocked(roller))
	var look := _look(read)
	look.receiver_advantage[roller] = 1.0
	handler.stats.game_iq = 99
	helper.stats.game_iq = 99
	for decision_seed in 64:
		var offense := Recognition.offense(handler, look, decision_seed)
		assert_false(roller in offense.recognized or roller in offense.missed)
		assert_false(offense.chosen.receiver == roller)
		assert_eq(Recognition.defense(read, corner, decision_seed).action, Rotation.STAY)
	var tag := _screen(GameState.Side.OPPONENT, true)
	helper.stats.game_iq = 99
	tag.context.set_passing_lane_blocked(corner, true)
	assert_null(Recognition.defense(tag, corner, 8).threat)


func test_recorded_decision_outlives_the_look_and_does_not_advance_execution() -> void:
	var read := _screen(GameState.Side.PLAYER, true)
	var look := _look(read)
	var shot := Play.new()
	shot.release_feet = read.positions[handler]
	shot.make_chance = 0.5
	var defender := read.closest[handler]
	defender.stats.perimeter_defense = 90
	var deck := Deck.new()
	deck.plays = [shot]
	var game := GameState.new([handler], deck, 1, 338, Deck.new(), [defender], false)
	var before := game._rng.state
	var baseline := game.preview_call(0, handler, null, defender)
	assert_eq(baseline.reason, PlayContext.IllegalReason.NONE)
	assert_same(baseline.shooter, handler)
	assert_same(baseline.defender, defender)
	assert_eq(baseline.points, 3)
	for iq: int in [0, 99]:
		handler.stats.game_iq = iq
		var preview := Recognition.offense(handler, look, 338)
		var committed := Recognition.offense(handler, look, 338)
		assert_eq(committed.trace(), preview.trace())
		var fixed := game.preview_call(0, handler, null, defender)
		assert_eq(fixed.make_chance, baseline.make_chance)
		assert_eq(fixed.release_feet, baseline.release_feet)
		assert_eq(fixed.turnover_chance, baseline.turnover_chance)
		var recorded := committed.trace()
		look.eligible_receivers.clear()
		look.receiver_advantage.clear()
		handler.stats.game_iq = PlayerStats.NEUTRAL
		assert_eq(committed.trace(), recorded)
		assert_eq(game._rng.state, before)
		look = _look(read)
