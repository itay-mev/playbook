class_name ScreenDefense
extends RefCounted
## Detached high screen. Time is measured in seconds since the pick was planted.
## Sample both teams from the same clock, independent of earlier samples.

const Floor := preload("res://scripts/possession_floor.gd")

enum Coverage { UNDER, OVER, SWITCH }

const Location := PossessionContext.Location
const TURN := 1.0
const EXCHANGE := 0.4
const RECOVERY_SPEED := 18.0 # Feet per second.
const PASS_REACH := 2.0
const TIGHT := 2.5
const OPEN := 6.0


class Read:
	var context := PossessionContext.new()
	var seconds: float
	var assignments: Dictionary[Player, Player] = {}
	var closest: Dictionary[Player, Player] = {}
	var separation: Dictionary[Player, float] = {}
	var lane_clearance: Dictionary[Player, float] = {}
	var positions: Dictionary[Player, Vector2] = {}

	## Call once on a fresh preview before applying skills and contest stats.
	func apply_contest(shot: PlayContext) -> bool:
		if not separation.has(shot.shooter) or shot.play == null:
			return false
		shot.set_release(positions[shot.shooter])
		shot.defender = closest[shot.shooter]
		shot.contest_multiplier *= 1.0 - smoothstep(TIGHT, OPEN, separation[shot.shooter])
		return true

	func trace() -> String:
		var entries := PackedStringArray()
		for player in assignments:
			var mark := assignments[player]
			entries.append("%s guarded by %s, nearest %s %.2fft" % [
				player.id, mark.id if mark != null else &"none", closest[player].id, separation[player],
			])
		return "side=%d t=%.2fs | " % [context.side, seconds] + " | ".join(entries)


var coverage: Coverage
var corner: Player
var _handler: Player
var _roller: Player
var _guard: Player
var _big: Player
var _helper: Player
var _attack_path: Callable
var _marks: Dictionary[Player, Player] = {}
var _starts: Dictionary[Player, Vector2] = {}


## Pass ScreenSpacing.feet_at and the corner player to tag the roll.
## Without a helper, the corner defender stays with their assignment.
static func plan(
	floor_state: Floor, attack_path: Callable, route: Coverage, help_off: Player = null,
) -> ScreenDefense:
	if floor_state.screener == null or floor_state.in_flight or not attack_path.is_valid():
		return null
	if help_off != null and (not floor_state.can_receive(help_off) or help_off == floor_state.screener):
		return null
	var result := ScreenDefense.new()
	result.coverage = route
	result.corner = help_off
	result._attack_path = attack_path
	result._handler = floor_state.ball_handler
	result._roller = floor_state.screener
	result._guard = floor_state.defender_for(result._handler)
	result._big = floor_state.defender_for(result._roller)
	result._helper = floor_state.defender_for(help_off)
	for attacker in floor_state.attackers():
		var defender := floor_state.defender_for(attacker)
		result._marks[defender] = attacker
		result._starts[defender] = floor_state.feet_of(defender)
	return result


func feet_at(player: Player, seconds: float) -> Vector2:
	if not _marks.has(player):
		return _attack_path.call(player, seconds) if player in _marks.values() else Vector2.INF
	var start := _starts[player]
	var mark := _marks[player]
	var read_spot: Vector2 = _attack_path.call(mark, TURN)
	var target: Vector2 = _attack_path.call(mark, seconds)
	var destination := read_spot.move_toward(Vector2.ZERO, TIGHT)
	var recovery := target.move_toward(Vector2.ZERO, TIGHT)
	var fraction := clampf(seconds / TURN, 0.0, 1.0)
	if player == _guard:
		var screen: Vector2 = _attack_path.call(_roller, 0.0)
		var bend := screen + Vector2(2, -5)
		match coverage:
			Coverage.UNDER:
				# Sink into the pocket pass, conceding the pull-up.
				destination = read_spot + Vector2(0, -7)
			Coverage.OVER:
				bend = screen + Vector2(-2, 4)
				destination = read_spot + Vector2(-2, 2)
				recovery = target + Vector2(-TIGHT, 0)
			Coverage.SWITCH:
				bend = screen + Vector2(-2, -4)
				destination = _attack_path.call(_roller, TURN) + Vector2(-TIGHT, 0)
				recovery = _attack_path.call(_roller, seconds) + Vector2(-TIGHT, 0)
		if seconds < EXCHANGE:
			return start.lerp(bend, maxf(seconds, 0.0) / EXCHANGE)
		start = bend
		fraction = clampf((seconds - EXCHANGE) / (TURN - EXCHANGE), 0.0, 1.0)
	elif player == _big:
		if coverage == Coverage.OVER:
			# Show on the outside shoulder. Return down the right of the roll.
			destination = _attack_path.call(_handler, TURN) + Vector2(3, -2)
			recovery = target + Vector2(TIGHT, 0)
		elif coverage == Coverage.SWITCH:
			destination = _attack_path.call(_handler, TURN) + Vector2(1, -TIGHT)
			recovery = _attack_path.call(_handler, seconds) + Vector2(1, -TIGHT)
	elif player == _helper:
		destination = _attack_path.call(_roller, TURN) + Vector2(-2, -2)
	if seconds <= TURN:
		return start.lerp(destination, fraction)
	return destination.move_toward(recovery, RECOVERY_SPEED * (seconds - TURN))


## Advance the detached floor at a decision. Previous reads retain their own
## context and distances even while a defender is recovering.
func apply_at(floor_state: Floor, seconds: float) -> Read:
	if seconds < 0.0 or not is_finite(seconds) or floor_state.in_flight:
		return null
	var offense := floor_state.attackers()
	var defense := floor_state.defenders()
	var positions: Dictionary[Player, Vector2] = {}
	for index in offense.size():
		var attacker := offense[index]
		if attacker not in _marks.values() or not _marks.has(defense[index]):
			return null
	for player in offense + defense:
		var feet := feet_at(player, seconds)
		if not CourtGeometry.on_floor(feet):
			return null
		positions[player] = feet
	for player in positions:
		floor_state.move_player(player, positions[player])
	if coverage == Coverage.SWITCH:
		var expected := _big if seconds >= EXCHANGE else _guard
		if floor_state.defender_for(_handler) != expected:
			floor_state.switch_defenders(_guard, _big)
	return inspect_floor(floor_state, seconds)


## Measure a live continuation without rewinding a rotation or a drive.
func inspect_floor(floor_state: Floor, seconds: float) -> Read:
	var read := Read.new()
	read.seconds = seconds
	var offense := floor_state.attackers()
	var slots: Dictionary[Player, Player.Position] = {}
	for index in offense.size():
		slots[offense[index]] = index as Player.Position
	for player in offense + floor_state.defenders():
		read.positions[player] = floor_state.feet_of(player)
	var context := read.context
	context._start(floor_state.side, _handler, offense, floor_state.defenders(), false, slots)
	if floor_state.phase == PossessionContext.Phase.SET:
		context._take_offensive_rebound(floor_state.ball_handler)
	else:
		context._start_screen(_handler, _roller)
		context.set_defensive_read()
	if floor_state.phase == PossessionContext.Phase.OUTLET:
		context._receive_outlet(floor_state.ball_handler)
	for attacker in offense:
		var feet := read.positions[attacker]
		var in_paint := CourtGeometry.in_lane(feet)
		context.set_location(attacker, Location.PAINT if in_paint else Location.PERIMETER)
		read.assignments[attacker] = floor_state.defender_for(attacker)
		read.separation[attacker] = floor_state.separation(attacker)
		for defender in floor_state.defenders():
			if feet.distance_to(read.positions[defender]) == read.separation[attacker]:
				read.closest[attacker] = defender
				break
		if floor_state.can_receive(attacker):
			read.lane_clearance[attacker] = floor_state.lane_clearance(feet)
			context.set_passing_lane_blocked(attacker, read.lane_clearance[attacker] <= PASS_REACH)
	var helper := floor_state.defender_for(corner)
	var big := floor_state.defender_for(_roller)
	if helper != null and floor_state.can_receive(corner) and read.separation[corner] >= OPEN \
			and read.positions[helper].distance_to(read.positions[_roller]) < OPEN:
		context.set_defensive_read(helper, corner)
	elif coverage == Coverage.OVER and big != null and floor_state.can_receive(_roller) \
			and read.separation[_roller] >= OPEN \
			and read.positions[big].distance_to(read.positions[_handler]) < OPEN:
		context.set_defensive_read(big, _roller)
	return read
