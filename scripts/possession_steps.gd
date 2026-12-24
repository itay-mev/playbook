class_name PossessionSteps
extends RefCounted
## One possession. The caller owns playback and may stop between any two reads.
## The resolver commits only one action and returns its ordered events.

const Floor := preload("res://scripts/possession_floor.gd")
const Kind := GameState.EventKind
const CONTINUE := &"continue"
const RECOVER := &"recover_to_shooter"

enum Stage { START, ACTION, OPPORTUNITY, TERMINAL, INVALIDATED }

class Opportunity extends RefCounted:
	var id: int
	var team: int
	var instructions: Array[StringName] = [CONTINUE, RECOVER]
	var helper: Player
	var outlet: Player
	var floor: PossessionFloor


var stage: Stage:
	get:
		if _stage != Stage.TERMINAL and _revision != _game.read_revision:
			return Stage.INVALIDATED
		return _stage

var _game: GameState
var _read: Callable
var _floor: Floor
var _recover: Callable
var _revision: int
var _stage := Stage.START


func _init(
	game: GameState, next_read: Callable = Callable(),
	live_floor: Floor = null, on_recover: Callable = Callable(),
) -> void:
	_game = game
	_floor = live_floor
	_recover = on_recover
	_read = next_read if next_read.is_valid() else game.step_autonomous
	_revision = game.read_revision
	if game.is_final:
		_stage = Stage.TERMINAL


## Each inspection returns a fresh view. Moving preview players cannot change
## the commitment or the next read. Short legacy lineups have no ten-player floor.
func pending() -> Opportunity:
	if stage != Stage.OPPORTUNITY:
		return null
	var context := _game.possession_context
	var view := Opportunity.new()
	view.id = _revision
	view.team = _game._other_side()
	view.helper = context.helping_defender
	view.outlet = context.open_teammate
	if _floor != null:
		view.floor = _floor.snapshot()
		return view
	var slots: Dictionary[Player, Player.Position] = {}
	for player in context.active_defenders():
		slots[player] = _game.get_player_lineup_slot(player)
	view.floor = Floor.from_context(context, null, slots)
	return view


func step() -> Array[GameState.PossessionEvent]:
	if stage not in [Stage.START, Stage.ACTION]:
		return []
	return _advance()


## Use the same id and team for an explicit answer or an expired opportunity.
func respond(id: int, team: int, instruction: StringName = CONTINUE) -> Array[GameState.PossessionEvent]:
	if stage != Stage.OPPORTUNITY or id != _revision or team != _game._other_side():
		return []
	if instruction not in [CONTINUE, RECOVER]:
		return []
	var events: Array[GameState.PossessionEvent] = []
	if instruction == RECOVER:
		var applied := _decision_event(events, Kind.INSTRUCTION_APPLIED)
		applied.instruction = instruction
		if _recover.is_valid():
			_recover.call(applied.defender, applied.receiver)
		_game.possession_context.set_defensive_read()
	return _advance(events)


func run_to_end() -> Array[GameState.PossessionEvent]:
	var events: Array[GameState.PossessionEvent] = []
	while stage not in [Stage.TERMINAL, Stage.INVALIDATED]:
		if stage == Stage.OPPORTUNITY:
			events.append_array(respond(_revision, _game._other_side()))
		else:
			events.append_array(step())
	return events


func _advance(events: Array[GameState.PossessionEvent] = []) -> Array[GameState.PossessionEvent]:
	# Consume the boundary before entering the resolver, even during a callback.
	_stage = Stage.INVALIDATED
	var before := _game.read_revision
	var committed: Array[GameState.PossessionEvent] = _read.call()
	if committed.is_empty() or before == _game.read_revision:
		return events
	events.append_array(committed)
	_revision = _game.read_revision
	if _game.is_final or _game._events_end_possession(committed):
		_stage = Stage.TERMINAL
		return events
	_stage = Stage.ACTION
	var context := _game.possession_context
	var last: GameState.PossessionEvent = committed.back()
	if last.kind in [Kind.SETUP_RESOLVED, Kind.SCREEN_RESPONSE] \
			and context.phase == PossessionContext.Phase.SCREEN \
			and context.helping_defender != null and context.open_teammate != null \
			and not context.passing_lane_is_blocked(context.open_teammate):
		_stage = Stage.OPPORTUNITY
		_decision_event(events, Kind.COACHING_OPPORTUNITY)
	return events


func _decision_event(
	events: Array[GameState.PossessionEvent], kind: GameState.EventKind,
) -> GameState.PossessionEvent:
	var event := _game._add_event(events, kind, _game._other_side())
	event.decision_id = _revision
	event.defender = _game.possession_context.helping_defender
	event.receiver = _game.possession_context.open_teammate
	return event
