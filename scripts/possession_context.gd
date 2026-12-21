class_name PossessionContext
extends RefCounted
## The alpha tracks coarse offensive spacing and an explicit defensive help read.

enum Phase { INACTIVE, SET, SCREEN, OUTLET, POST }
enum Location { UNAVAILABLE, PERIMETER, PAINT }

var side: int:
	get:
		return _side
var ball_handler: Player:
	get:
		return _ball_handler
var phase: Phase:
	get:
		return _phase
var transition_available: bool:
	get:
		return _transition_available
var last_offensive_rebounder: Player:
	get:
		return _last_offensive_rebounder
var driver: Player:
	get:
		return _driver
var screener: Player:
	get:
		return _screener
var helping_defender: Player:
	get:
		return _helping_defender
var open_teammate: Player:
	get:
		return _open_teammate

var _side: int
var _ball_handler: Player
var _formation_lead := Player.Position.PG
var _lineup_slots: Dictionary[Player, Player.Position] = {}
var _phase: Phase = Phase.INACTIVE
var _transition_available := false
var _last_offensive_rebounder: Player
var _driver: Player
var _screener: Player
var _helping_defender: Player
var _open_teammate: Player
var _locations: Dictionary[Player, Location] = {}
var _defenders: Array[Player] = []
var _blocked_lanes: Dictionary[Player, bool] = {}


func location_of(player: Player) -> Location:
	return _locations.get(player, Location.UNAVAILABLE)


## Updates an offensive player's spacing or availability for the current possession.
func set_location(player: Player, location: Location) -> bool:
	if not _locations.has(player):
		return false
	_locations[player] = location
	return true


## Closing a lane is independent of whether a defender has committed to help.
func set_passing_lane_blocked(receiver: Player, blocked: bool) -> bool:
	if not _locations.has(receiver):
		return false
	if blocked:
		_blocked_lanes[receiver] = true
	else:
		_blocked_lanes.erase(receiver)
	return true


func passing_lane_is_blocked(receiver: Player) -> bool:
	return _blocked_lanes.has(receiver)


## A help read identifies a defender and the offensive teammate they left open.
## Passing both arguments as null closes that read.
func set_defensive_read(helper: Player = null, teammate: Player = null) -> bool:
	if helper != null or teammate != null:
		if helper == null or not _defenders.has(helper) or not _locations.has(teammate):
			return false
	_helping_defender = helper
	_open_teammate = teammate
	return true


func _start(
	side_value: int, handler: Player, offense: Array[Player], defense: Array[Player],
	in_transition: bool, lineup_slots: Dictionary[Player, Player.Position] = {},
) -> void:
	_side = side_value
	_defenders = defense
	_lineup_slots.clear()
	for player: Player in lineup_slots:
		_lineup_slots[player] = lineup_slots[player]
	_locations.clear()
	_formation_lead = lineup_slot_for(handler) if handler != null else Player.Position.PG
	for player in offense:
		_locations[player] = _starting_location(player)
	_set_offense(handler)
	_transition_available = in_transition


func _clear() -> void:
	_locations.clear()
	_defenders.clear()
	_set_offense(null)
	_phase = Phase.INACTIVE


func _set_offense(handler: Player, reassign_lead: bool = false) -> void:
	if reassign_lead and handler != null:
		_formation_lead = lineup_slot_for(handler)
	_phase = Phase.SET
	_transition_available = false
	_last_offensive_rebounder = null
	_ball_handler = handler
	_driver = null
	_screener = null
	set_defensive_read()
	_blocked_lanes.clear()
	for player in _locations:
		if _locations[player] != Location.UNAVAILABLE:
			_locations[player] = _starting_location(player)


func _take_offensive_rebound(rebounder: Player) -> void:
	_set_offense(rebounder)
	_last_offensive_rebounder = rebounder


func _start_screen(handler: Player, roller: Player) -> void:
	_phase = Phase.SCREEN
	_ball_handler = handler
	_driver = handler
	_screener = roller
	set_location(handler, Location.PAINT)
	set_location(roller, Location.PAINT)
	# Alpha defense helps off the first spaced teammate. Prefer their positional matchup.
	if _defenders.is_empty():
		return
	for teammate in _locations:
		if location_of(teammate) != Location.PERIMETER:
			continue
		var helper := _defenders[0]
		for defender in _defenders:
			if defender.position == teammate.position:
				helper = defender
				break
		set_defensive_read(helper, teammate)
		return


func _receive_outlet(receiver: Player) -> void:
	_phase = Phase.OUTLET
	_ball_handler = receiver
	set_defensive_read()


func _enter_post(receiver: Player) -> void:
	_set_offense(receiver)
	_phase = Phase.POST
	set_location(receiver, Location.PAINT)


func _starting_location(player: Player) -> Location:
	var spot := LineupFormation.spot_for(lineup_slot_for(player), _formation_lead)
	if CourtGeometry.in_lane(LineupFormation.OFFENSE[spot]):
		return Location.PAINT
	return Location.PERIMETER


func lineup_slot_for(player: Player) -> Player.Position:
	return _lineup_slots.get(player, player.position) if player != null else Player.Position.PG


## Start an isolated simulation from the current formation. Keep this floor
## between reads so later actions preserve movement and defensive switches.
## When the opponent attacks, supply the user team's assigned defensive slots
## from GameState.get_player_lineup_slot for out-of-position substitutes.
func preview_floor(
	handler: Player = null, defensive_slots: Dictionary[Player, Player.Position] = {},
) -> PossessionFloor:
	if handler != null and phase != Phase.SET:
		return null
	var lead := lineup_slot_for(handler) if handler != null else _formation_lead
	var attackers: Array[Player] = []
	for player in _locations:
		if location_of(player) != Location.UNAVAILABLE:
			attackers.append(player)
	var slots := _lineup_slots.duplicate()
	for defender in _defenders:
		if defensive_slots.has(defender):
			slots[defender] = defensive_slots[defender]
	return PossessionFloor.from_lineups(
		self, attackers, _defenders, lead, handler if handler != null else ball_handler, slots,
	)
