extends RefCounted
## Convert the two coaches' committed instructions into court decisions.
## One instance per trip. All distances are in attacking-rim feet.

const Floor := preload("res://scripts/possession_floor.gd")
const Effects := preload("res://scripts/coaching_effects.gd")
const Driver := preload("res://scripts/autonomous_match.gd")
const Resolver := preload("res://scripts/high_screen.gd")
const Coverage := ScreenDefense.Coverage
const Pos := Player.Position

# At the first read, the handler comes first. Other slots follow in lineup order.
const SETS := {
	"isolation": [Vector2(10, 23), Vector2(-13, 22), Vector2(-23, 4), Vector2(-22, 15), Vector2(-6, 5)],
	"space_and_pace": [Vector2(0, 25), Vector2(17, 19), Vector2(-17, 19), Vector2(-23, 3), Vector2(23, 3)],
	"princeton": [Vector2(13, 22), Vector2(20, 14), Vector2(-17, 18), Vector2(-22, 4), Vector2(0, 14)],
	"motion": [Vector2(-3, 26), Vector2(18, 17), Vector2(-19, 16), Vector2(-6, 6), Vector2(6, 10)],
	"read_and_react": [Vector2(4, 24), Vector2(15, 21), Vector2(-16, 20), Vector2(-23, 3), Vector2(6, 6)],
	"dribble_drive": [Vector2(-9, 19), Vector2(20, 15), Vector2(-23, 5), Vector2(23, 3), Vector2(6, 5)],
}
# The press anchors describe the first half-court read after the inbound.
const SHAPES := {
	"zone_3_2": [Vector2(0, 22), Vector2(15, 16), Vector2(-15, 16), Vector2(-7, 5), Vector2(7, 5)],
	"zone_2_3": [Vector2(8, 19), Vector2(-8, 19), Vector2(15, 6), Vector2(-15, 6), Vector2(0, 4)],
	"zone_1_3_1": [Vector2(0, 22), Vector2(16, 13), Vector2(-16, 13), Vector2(0, 4), Vector2(0, 13)],
	"zone_2_1_2": [Vector2(9, 20), Vector2(-9, 20), Vector2(9, 5), Vector2(-9, 5), Vector2(0, 13)],
	"zone_1_2_2": [Vector2(0, 23), Vector2(13, 15), Vector2(-13, 15), Vector2(-9, 5), Vector2(9, 5)],
	"press_1_2_1_1": [Vector2(0, 29), Vector2(11, 23), Vector2(-11, 23), Vector2(0, 16), Vector2(0, 6)],
	"press_2_2_1": [Vector2(6, 27), Vector2(-6, 27), Vector2(13, 17), Vector2(-13, 17), Vector2(0, 6)],
	"press_1_2_2": [Vector2(0, 29), Vector2(9, 22), Vector2(-9, 22), Vector2(-10, 9), Vector2(10, 9)],
}

## A set without a ball screen still has passing lanes, cuts and help.
## Reuse the same read and execution code without emitting a screen event.
class SetSpacing extends ScreenSpacing:
	var finish: Dictionary[Player, Vector2] = {}
	var spots: Dictionary[Player, Vector2] = {}

	func _init(state: PossessionFloor, scheme: String, shape: Array) -> void:
		handler = state.ball_handler
		var actors := state.attackers()
		actors.erase(handler)
		actors.push_front(handler)
		roller = actors[4]
		corner = actors[3]
		near_wing = actors[1]
		weak_wing = actors[2]
		for i in actors.size():
			spots[actors[i]] = shape[i]
		finish = spots.duplicate()
		match scheme:
			"princeton":
				finish[near_wing] = Vector2(4, 3)
			"motion":
				finish[near_wing] = Vector2(3, 24)
				finish[weak_wing] = Vector2(-23, 5)
				finish[corner] = Vector2(-15, 17)
			"read_and_react":
				finish[roller] = Vector2(-6, 5)
				finish[weak_wing] = Vector2(-8, 25)
			"dribble_drive":
				finish[near_wing] = Vector2(13, 23)
			"space_and_pace":
				finish[handler] = Vector2(0, 18)

	func feet_at(player: Player, time: float) -> Vector2:
		if player not in spots:
			return Vector2.INF
		return spots[player].move_toward(finish[player], maxf(time - 1.0, 0.0) * RUN_FEET_PER_SECOND)


class Contain extends ScreenDefense:
	var gap: float

	func _init(state: PossessionFloor, movement: SetSpacing, cushion: float) -> void:
		gap = cushion
		_handler = movement.handler
		_roller = movement.roller
		_attack_path = movement.feet_at
		for attacker in state.attackers():
			_marks[state.defender_for(attacker)] = attacker

	func feet_at(player: Player, time: float) -> Vector2:
		var attacker: Player = _marks.get(player, player)
		var spot: Vector2 = _attack_path.call(attacker, time)
		if player == attacker:
			return spot
		return spot.move_toward(Vector2.ZERO, gap if attacker == _handler else TIGHT)


var _attack: Effects
var _defense: Effects
var _handler: Player
var _offense_id: String
var _defense_id: String
var _opening := true


func _init(attack: Effects, defense: Effects, holder: Player, offense_id: String, defense_id: String) -> void:
	_attack = attack
	_defense = defense
	_handler = holder
	_offense_id = offense_id
	_defense_id = defense_id


func resolve(driver: Driver) -> Array[GameState.PossessionEvent]:
	var plan := driver.defense(1 - driver.game.active_side)
	for attacker in driver.game._eligible_players(driver.game.active_side):
		plan.clear(attacker)
	var marks := _defense.matchups()
	for attacker in marks:
		plan.assign(attacker, marks[attacker])
	var pressure := _defense_id.begins_with("press") and _defense_id != "pressure_man"
	var chase := pressure or _defense_id == "pressure_man"
	plan.set_coverage(Coverage.OVER if chase else Coverage.UNDER)
	driver.pop = _offense_id == "pick_and_pop"
	driver.shot_preference = 1.25 if _attack.prefers_shot(_handler) else 1.0
	driver.stat_bonus = _bonus
	driver.on_read = _position
	driver.on_setup = _prepare
	driver.on_result = _observe
	var events := driver.play_trip(_handler, null, pressure)
	driver.stat_bonus = Callable()
	driver.on_read = Callable()
	driver.on_setup = Callable()
	driver.on_result = Callable()
	return events


## A missed three and a retained board change the next read on the same trip.
func _observe(events: Array) -> void:
	_attack.observe(events)
	_defense.observe(events)


func _prepare(sim: Resolver) -> void:
	sim.on_release = _crash
	if _offense_id in SETS:
		var spacing := SetSpacing.new(sim.floor, _offense_id, SETS[_offense_id])
		var gap := 4.0
		if _defense_id == "sagging_man":
			gap = 7.0
		elif _defense_id.begins_with("press"):
			gap = 1.5
		sim.start_set(spacing, Contain.new(sim.floor, spacing, gap))


func _bonus(player: Player, stat: PlayerStats.Stat, play: PlayContext) -> int:
	return _attack.stat_bonus(player, stat, play) + _defense.stat_bonus(player, stat, play)


func _position(state: Floor) -> void:
	var holder := state.ball_handler
	var ball := state.feet_of(holder)
	# A targeted mismatch requires the defender to be in reach of the switch.
	if _opening:
		var links := _attack.weak_links()
		for player in links:
			var requested := links[player]
			var current := state.defender_for(player)
			if current != requested and state.feet_of(player).distance_to(state.feet_of(requested)) <= 12.0:
				state.switch_defenders(current, requested)
	for player in _attack.wings():
		if player == holder:
			continue
		var left := Vector2(-18, 18)
		var right := Vector2(18, 18)
		var side := left if _clearance(state, left) > _clearance(state, right) else right
		state.move_player(player, state.feet_of(player).move_toward(side, 12.0))
	if _defense_id in SHAPES:
		var anchors: Array = SHAPES[_defense_id]
		for i in state.attackers().size():
			var attacker := state.attackers()[i]
			var defender := state.defender_for(attacker)
			if defender == null:
				continue
			var zone: Vector2 = anchors[i]
			var spot := zone.lerp(state.feet_of(attacker), 0.25)
			state.move_player(defender, spot.move_toward(ball, 2.0))
	elif _defense_id == "sagging_man":
		for defender in state.defenders():
			state.move_player(defender, state.feet_of(defender).move_toward(Vector2.ZERO, 2.0))
	elif _defense_id == "pressure_man_press":
		for player in state.attackers():
			var marker := state.defender_for(player)
			if marker != null:
				state.move_player(marker, state.feet_of(player).move_toward(Vector2.ZERO, 1.5))
	if _defense.double_team(holder):
		var helper: Player
		for defender in state.defenders():
			if defender == state.defender_for(holder):
				continue
			if helper == null or state.feet_of(defender).distance_to(ball) < state.feet_of(helper).distance_to(ball):
				helper = defender
		if helper != null:
			var destination := ball + Vector2(-1.75 if ball.x > 0 else 1.75, 0)
			state.move_player(helper, state.feet_of(helper).move_toward(destination, 18.0))
	_attack.track_floor(state)
	if _opening and state.screener != null:
		_screen_contact(state)
	_opening = false


## At the turn, temporary Strength affects how quickly the guard recovers
## around a pick. Do not apply screen contact again on the catch or rebound.
func _screen_contact(state: Floor) -> void:
	var guard := state.defender_for(_handler)
	var screener := state.screener
	if guard == null:
		return
	var strength := PlayerStats.Stat.STRENGTH
	var boost := _attack.effective_stat(screener, strength, {
		"screener": screener, "screening": true, "defender": state.defender_for(screener),
	}) - screener.stat_value(strength)
	var resistance := _defense.effective_stat(guard, strength) - guard.stat_value(strength)
	var delay := clampf(float(boost - resistance) * 0.1, -1.5, 1.5)
	var mark := state.feet_of(guard)
	var gap := mark - state.feet_of(_handler)
	if not is_zero_approx(delay) and not gap.is_zero_approx():
		state.move_player(guard, mark + gap.normalized() * maxf(delay, -gap.length()))


func _clearance(state: Floor, spot: Vector2) -> float:
	var nearest := INF
	for defender in state.defenders():
		nearest = minf(nearest, spot.distance_to(state.feet_of(defender)))
	return nearest


## Commit to the glass after the shot choice, leaving fewer players outside.
func _crash(state: Floor, shot: PlayContext) -> void:
	for team in [_attack, _defense]:
		var best: Player
		for player in team.crashers():
			if player == shot.shooter:
				continue
			var spot := Vector2(-5 if state.feet_of(player).x < 0 else 5, 4)
			state.move_player(player, state.feet_of(player).move_toward(spot, 12.0))
			if best == null or state.feet_of(player).length() < state.feet_of(best).length():
				best = player
		if team == _attack and best != null and CourtGeometry.in_lane(state.feet_of(best)):
			shot.offensive_rebounder = best
