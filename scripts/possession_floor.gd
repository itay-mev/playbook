class_name PossessionFloor
extends RefCounted
## Detached, rim-relative preview. Matching array indices describe assignments.
## Identity stays with a Player even when a switch changes their matchup.

enum Recovery { CATCH, STEAL, DEFLECTION, REBOUND }

var side: int:
	get:
		return _side
var phase: PossessionContext.Phase:
	get:
		return _phase
var ball_handler: Player:
	get:
		return _handler
var screener: Player:
	get:
		return _screener
var in_flight: bool:
	get:
		return _handler == null
var origin: Vector2:
	get:
		return _origin
var destination: Vector2:
	get:
		return _destination
var target: Player:
	get:
		return _target

var _side: int
var _phase: PossessionContext.Phase
var _handler: Player
var _screener: Player
var _origin := Vector2.INF
var _destination := Vector2.INF
var _target: Player
var _feet: Dictionary[Player, Vector2] = {}
var _opposite_feet: Dictionary[Player, Vector2] = {}
var _attackers: Array[Player] = []
var _defenders: Array[Player] = []


## Keep the floor between reads to preserve movement and defensive switches.
## For out-of-position defenders pass slots from GameState.get_player_lineup_slot.
static func from_context(
	context: PossessionContext, handler: Player = null,
	defensive_slots: Dictionary[Player, Player.Position] = {},
) -> PossessionFloor:
	if handler != null and context.phase != PossessionContext.Phase.SET:
		return null
	var lead := context.formation_lead_slot()
	if handler == null:
		handler = context.ball_handler
	else:
		lead = context.lineup_slot_for(handler)
	var offense := context.active_attackers()
	var slots: Dictionary[Player, Player.Position] = {}
	for player in offense:
		slots[player] = context.lineup_slot_for(player)
	var result := PossessionFloor.new()
	if not result._place(offense, slots, lead, true):
		return null
	if not result._place(context.active_defenders(), defensive_slots, lead, false):
		return null
	if not result._attackers.has(handler):
		return null
	result._handler = handler
	result._side = context.side
	result._phase = context.phase
	if context.phase == PossessionContext.Phase.SCREEN and not result.start_screen(context.screener):
		return null
	return result


func _place(
	team: Array[Player], slots: Dictionary[Player, Player.Position], lead: Player.Position, attacking: bool,
) -> bool:
	if team.size() != LineupFormation.SPACING_ORDER.size():
		return false
	var lineup := _attackers if attacking else _defenders
	lineup.resize(team.size())
	for player in team:
		if player == null or _feet.has(player):
			return false
		var slot: Player.Position = slots.get(player, player.position)
		if slot < 0 or slot >= lineup.size() or lineup[slot] != null:
			return false
		lineup[slot] = player
		var spot := LineupFormation.spot_for(slot, lead) if attacking else slot
		_set_feet(player, LineupFormation.OFFENSE[spot] if attacking else LineupFormation.DEFENSE[spot])
	return true


## Detach positions, assignments and flight state. Keep the same roster identities.
func snapshot() -> PossessionFloor:
	var copy := PossessionFloor.new()
	copy._side = _side
	copy._phase = _phase
	copy._handler = _handler
	copy._screener = _screener
	copy._origin = _origin
	copy._destination = _destination
	copy._target = _target
	copy._feet = _feet.duplicate()
	copy._opposite_feet = _opposite_feet.duplicate()
	copy._attackers = _attackers.duplicate()
	copy._defenders = _defenders.duplicate()
	return copy


func attackers() -> Array[Player]:
	return _active(_attackers)


func defenders() -> Array[Player]:
	return _active(_defenders)


## A foul can leave a slot vacant. Keep the other assignments paired by
## index, even when a defensive rebound turns this team into the offense.
func _active(slots: Array[Player]) -> Array[Player]:
	var players := slots.duplicate()
	while null in players:
		players.erase(null)
	return players


func feet_of(player: Player) -> Vector2:
	return _feet.get(player, Vector2.INF)


func move_player(player: Player, feet: Vector2) -> bool:
	if not _feet.has(player) or not CourtGeometry.on_floor(feet):
		return false
	if _feet[player] != feet:
		_set_feet(player, feet)
	return true


## Preserve the original float32 coordinates so two changes of ends cannot
## turn a stationary player's foot on the arc into a three.
func _set_feet(player: Player, feet: Vector2) -> void:
	_feet[player] = feet
	_opposite_feet[player] = CourtGeometry.other_end(feet)


func defender_for(attacker: Player) -> Player:
	var index := _attackers.find(attacker) if attacker != null else -1
	return _defenders[index] if index >= 0 else null


func can_contest(player: Player) -> bool:
	return player != null and _defenders.has(player)


func separation(attacker: Player) -> float:
	if attacker == null or not _attackers.has(attacker):
		return INF
	var nearest := INF
	for defender in _defenders:
		if defender != null:
			nearest = minf(nearest, _feet[defender].distance_to(_feet[attacker]))
	return nearest


## Closest defender to the full path in feet. The read supplies its own reach.
func lane_clearance(to_feet: Vector2) -> float:
	if in_flight or not CourtGeometry.on_floor(to_feet):
		return 0.0
	var nearest := INF
	for defender in _defenders:
		if defender == null:
			continue
		var point := Geometry2D.get_closest_point_to_segment(_feet[defender], _feet[_handler], to_feet)
		nearest = minf(nearest, _feet[defender].distance_to(point))
	return nearest


func can_receive(receiver: Player) -> bool:
	return not in_flight and receiver != null and receiver != _handler and _attackers.has(receiver)


func start_screen(roller: Player) -> bool:
	if not can_receive(roller):
		return false
	_phase = PossessionContext.Phase.SCREEN
	_screener = roller
	return true


func switch_defenders(first: Player, second: Player) -> bool:
	if first == second or not can_contest(first) or not can_contest(second):
		return false
	var left := _defenders.find(first)
	var right := _defenders.find(second)
	_defenders[left] = second
	_defenders[right] = first
	return true


## At a stoppage a replacement inherits the outgoing player's spot and assignment.
func substitute(outgoing: Player, incoming: Player) -> bool:
	if in_flight or not _feet.has(outgoing) or incoming == null or _feet.has(incoming):
		return false
	_replace_slot(outgoing, incoming)
	if _handler == outgoing:
		_handler = incoming
	_phase = PossessionContext.Phase.SET
	_screener = null
	return true


## A foul during an unresolved action preserves the current matchups.
func replace_fouled_defender(outgoing: Player, incoming: Player) -> bool:
	if in_flight or not can_contest(outgoing) or _feet.has(incoming):
		return false
	_replace_slot(outgoing, incoming)
	return true


func _replace_slot(outgoing: Player, incoming: Player) -> void:
	var team := _attackers if _attackers.has(outgoing) else _defenders
	team[team.find(outgoing)] = incoming
	if incoming != null:
		_feet[incoming] = _feet[outgoing]
		_opposite_feet[incoming] = _opposite_feet[outgoing]
	_feet.erase(outgoing)
	_opposite_feet.erase(outgoing)


func pass_to(receiver: Player, catch_feet := Vector2.INF) -> bool:
	if catch_feet == Vector2.INF:
		catch_feet = _feet.get(receiver, Vector2.INF)
	if not can_receive(receiver) or not CourtGeometry.on_floor(catch_feet):
		return false
	_target = receiver
	_release(catch_feet)
	return true


func shoot() -> bool:
	if in_flight:
		return false
	_release(Vector2.ZERO)
	return true


func _release(end: Vector2) -> void:
	_origin = _feet[_handler]
	_destination = end
	_handler = null


## The caller resolves the outcome. Transfer control once, including a pickpocket
## on a live dribble or possession secured after a deflection.
func recover(player: Player, how: Recovery) -> bool:
	if not _feet.has(player):
		return false
	match how:
		Recovery.CATCH:
			if player != _target:
				return false
		Recovery.STEAL:
			if not can_contest(player) or (in_flight and _target == null):
				return false
		Recovery.DEFLECTION:
			if not in_flight:
				return false
		Recovery.REBOUND:
			if not in_flight or _target != null:
				return false
		_:
			return false
	if can_contest(player):
		var previous := _attackers
		_attackers = _defenders
		_defenders = previous
		_side = GameState.Side.OPPONENT if _side == GameState.Side.PLAYER else GameState.Side.PLAYER
		var previous_feet := _feet
		_feet = _opposite_feet
		_opposite_feet = previous_feet
	_handler = player
	_target = null
	_origin = Vector2.INF
	_destination = Vector2.INF
	_screener = null
	_phase = PossessionContext.Phase.OUTLET if how == Recovery.CATCH else PossessionContext.Phase.SET
	return true
