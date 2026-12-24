class_name DefensivePlan
extends RefCounted
## Keep one plan per defending side for the match. Apply it to the detached
## floor once at the start of a trip. A live switch belongs to that floor.

const Floor := preload("res://scripts/possession_floor.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Coverage := Defense.Coverage
const INHERIT := -1

var _game: GameState
var _side: GameState.Side
var _coverage := Coverage.UNDER
var _matchups: Dictionary[Player, Player] = {}
var _overrides: Dictionary[Player, int] = {}


func _init(game: GameState, defending_side: GameState.Side) -> void:
	_game = game
	_side = defending_side


func set_coverage(coverage: int) -> bool:
	if coverage not in Coverage.values():
		return false
	_coverage = coverage as Defense.Coverage
	return true


## A defender cannot be promised twice. Reject conflicts without erasing a
## different instruction. Omitting coverage follows future team changes.
func assign(attacker: Player, defender: Player, coverage: int = INHERIT) -> bool:
	if coverage != INHERIT and coverage not in Coverage.values():
		return false
	if not _eligible(attacker, defender):
		return false
	_revalidate()
	var previous := _matchups.find_key(defender) as Player
	if previous != null and previous != attacker:
		return false
	_matchups[attacker] = defender
	_overrides[attacker] = coverage
	return true


func clear(attacker: Player) -> void:
	_matchups.erase(attacker)
	_overrides.erase(attacker)


## Resolve edits from lineup slots in stable order. Assignments never move feet.
func prepare(state: Floor) -> bool:
	if state == null or state.phase != PossessionContext.Phase.SET:
		return false
	var defenders := _assignments(state)
	if defenders.is_empty():
		return false
	var attackers := state.attackers()
	for index in attackers.size():
		var current := state.defender_for(attackers[index])
		if current != defenders[index]:
			state.switch_defenders(current, defenders[index])
	return true


## Call after planting the pick. Reject a stale floor after a substitution or
## matchup change. Sample the returned route for all subsequent reads.
func screen(
	state: Floor, attack_path: Callable, help_off: Player = null, switch_once: bool = false,
) -> Defense:
	if state == null or state.phase != PossessionContext.Phase.SCREEN:
		return null
	if state.defenders() != _assignments(state):
		return null
	var coverage: int = _overrides.get(state.ball_handler, INHERIT)
	if switch_once:
		coverage = Coverage.SWITCH
	elif coverage == INHERIT:
		coverage = _coverage
	return Defense.plan(state, attack_path, coverage as Defense.Coverage, help_off)


func _eligible(attacker: Player, defender: Player) -> bool:
	var offense := _game.roster if _side == GameState.Side.OPPONENT else _game.opponent_roster
	var defense := _game.roster if _side == GameState.Side.PLAYER else _game.opponent_roster
	return attacker in offense and defender in defense \
		and _game.can_player_enter(attacker) and _game.can_player_enter(defender)


func _revalidate() -> void:
	for attacker: Player in _matchups.keys():
		if not _eligible(attacker, _matchups[attacker]):
			clear(attacker)


func _assignments(state: Floor) -> Array[Player]:
	if _game.is_final or state.side != _game.active_side or _side != _game._other_side():
		return []
	_revalidate()
	var attackers := state.attackers()
	var defenders := state.defenders()
	var result: Array[Player] = []
	result.resize(attackers.size())
	for index in attackers.size():
		var attacker := attackers[index]
		var defender := defenders[index]
		if not _eligible(attacker, defender) or not _game._available_offensive_player(attacker):
			return []
		var slot := _game.get_player_lineup_slot(defender)
		if slot < 0 or slot >= result.size() or result[slot] != null:
			return []
		result[slot] = defender
	for index in attackers.size():
		var requested: Player = _matchups.get(attackers[index])
		if requested != null:
			var displaced := result.find(requested)
			if displaced < 0:
				return []
			result[displaced] = result[index]
			result[index] = requested
	return result
