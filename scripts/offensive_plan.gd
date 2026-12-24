class_name OffensivePlan
extends RefCounted
## One plan per team per match. A trip hands off participants before the first
## read. It never moves the ball, spends calls or chooses a finish.

const SCREEN: Play = preload("res://resources/plays/pick_and_roll.tres")
const Reason := PlayContext.IllegalReason


class HighScreen extends RefCounted:
	var trip: int
	var handler_id: StringName
	var screener_id: StringName


class Entry extends RefCounted:
	var phase := PossessionContext.Phase.INACTIVE
	var handler: Player
	var screener: Player
	var reason: PlayContext.IllegalReason

	func _init(rejection: PlayContext.IllegalReason = Reason.NONE) -> void:
		reason = rejection


var _side: GameState.Side
var _pending: HighScreen
var _last_started := 0


func _init(side: GameState.Side) -> void:
	_side = side


## Empty IDs leave that role to the lineup. A bad edit preserves the prior call.
func call_high_screen(
	game: GameState, handler_id: StringName = &"", screener_id: StringName = &"",
) -> PlayContext.IllegalReason:
	var call := HighScreen.new()
	call.trip = game.possession_number
	call.handler_id = handler_id
	call.screener_id = screener_id
	var entry := _resolve(game, call)
	if entry.reason == Reason.NONE:
		_pending = call
	return entry.reason


func preview(game: GameState) -> Entry:
	var current := _pending != null and _pending.trip == game.possession_number
	return _resolve(game, _pending if current else null)


## Recheck after stoppages. A stale target is rejected, never silently
## transferred to its substitute. The coach may retry with the base plan.
func begin_trip(game: GameState) -> Entry:
	var entry := preview(game)
	if game.active_side == _side:
		_pending = null
		if entry.reason == Reason.NONE:
			_last_started = game.possession_number
	return entry


func _resolve(game: GameState, call: HighScreen) -> Entry:
	if game.is_final:
		return Entry.new(Reason.GAME_OVER)
	if game.active_side != _side or game.possession_number == _last_started \
		or game.possession_context.phase not in SCREEN.required_phases:
		return Entry.new(Reason.WRONG_PHASE)

	var lineup := game.roster if _side == GameState.Side.PLAYER else game.opponent_roster
	var entry := Entry.new()
	if call != null and call.screener_id != &"":
		entry.screener = _target(game, lineup, call.screener_id)
		if entry.screener == null:
			return Entry.new(Reason.INELIGIBLE_PARTNER)
	if call != null and call.handler_id != &"":
		entry.handler = _target(game, lineup, call.handler_id)
		if entry.handler == null:
			return Entry.new(Reason.INELIGIBLE_PARTICIPANT)
	else:
		entry.handler = _default_handler(game, lineup, entry.screener)
		if entry.handler == null:
			return Entry.new(Reason.NO_HANDLER)

	if entry.screener == null:
		entry.screener = game._default_screener(entry.handler)
		if entry.screener == null:
			return Entry.new(Reason.NO_SCREENER)
	if entry.screener == entry.handler:
		return Entry.new(Reason.INELIGIBLE_PARTNER)
	entry.phase = SCREEN.setup_phase if call != null else PossessionContext.Phase.SET
	return entry


static func _target(game: GameState, lineup: Array[Player], id: StringName) -> Player:
	var target: Player
	for player: Player in lineup:
		if player == null or player.id != id:
			continue
		if target != null or not game._available_offensive_player(player):
			return null
		target = player
	return target


static func _default_handler(game: GameState, lineup: Array[Player], screener: Player) -> Player:
	var fallback: Player
	for player: Player in lineup:
		if player == null or player == screener or not game._available_offensive_player(player):
			continue
		if game.possession_context.lineup_slot_for(player) == Player.Position.PG:
			return player
		if fallback == null:
			fallback = player
	return fallback
