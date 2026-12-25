extends RefCounted
## Isolated match driver. One call commits one whole trip for the active team.
## A controller may change orders between calls, never inside an unresolved read.

const Floor := preload("res://scripts/possession_floor.gd")
const Screen := preload("res://scripts/high_screen.gd")
const Plan := preload("res://scripts/defensive_plan.gd")
const Offense := preload("res://scripts/offensive_plan.gd")
const Tendencies := preload("res://scripts/player_tendencies.gd")
const Kind := GameState.EventKind
const Side := GameState.Side
const Action := Tendencies.Action

var game: GameState
var last_screen: Screen
var pop := false
var shot_preference := 1.0
## Called with (player, stat, execution). Execution is null for a read or fatigue.
## Return an additive rating delta. Never write to a player's saved stats.
var stat_bonus: Callable
## Optional positional changes on the live floor just before each choice.
var on_read: Callable
var on_setup: Callable
var on_result: Callable
var _defenses: Array[Plan] = []
var _offenses: Array[Offense] = []
var _seed: int
var _playing := false


func _init(state: GameState, decision_seed: int = 0) -> void:
	game = state
	_seed = decision_seed
	for side in [Side.PLAYER, Side.OPPONENT]:
		_defenses.append(Plan.new(game, side))
		_offenses.append(Offense.new(side))


func defense(side: int) -> Plan:
	return _defenses[side]


## An absent participant means use the system. Reject an explicit stale target
## before touching the possession or drawing randomness.
func play_trip(
	handler: Player = null, screener: Player = null, corner_help := false,
) -> Array[GameState.PossessionEvent]:
	var events: Array[GameState.PossessionEvent] = []
	if _playing or game.is_final or game.possession_context.phase != PossessionContext.Phase.SET:
		return events
	var attackers := game._eligible_players(game.active_side)
	var defenders := game._eligible_players(game._other_side())
	if attackers.is_empty() or defenders.is_empty():
		return events
	if handler != null and handler not in attackers:
		return events
	if screener != null and (screener == handler or screener not in attackers):
		return events
	_playing = true
	last_screen = null
	# Refresh both sides after a timeout or foul substitution. Keep the actual
	# rebounder or interceptor in possession until the outlet reaches the lead.
	var holder := game.ball_handler if game.ball_handler in attackers else attackers[0]
	var context := game.possession_context
	context._start(game.active_side, holder, attackers, defenders,
		context.transition_available, game._lineup_slots)
	var offense := _offenses[game.active_side]
	if handler != null or screener != null:
		offense.call_high_screen(game, handler.id if handler else &"", screener.id if screener else &"")
	var entry := offense.begin_trip(game)
	if handler == null:
		handler = entry.handler if entry.handler != null else holder
	if screener == null:
		screener = entry.screener
	_handoff(handler, events)
	var slots: Dictionary[Player, Player.Position] = {}
	for defender in defenders:
		slots[defender] = game.get_player_lineup_slot(defender)
	var floor_state := Floor.from_context(context, handler, slots)
	var plan := defense(game._other_side())
	# Both sides share a schedule number but have independent decisions.
	var decision_seed := _seed ^ (game.possession_number * 2 + game.active_side)
	game._trip_stat_bonus = stat_bonus
	if floor_state != null and floor_state.can_receive(screener) and plan.prepare(floor_state):
		last_screen = Screen.new(game, decision_seed, ScreenDefense.Coverage.UNDER, corner_help, floor_state)
		last_screen.defensive_plan = plan
		last_screen.screener = screener
		last_screen.pop = pop
		last_screen.shot_preference = shot_preference
		last_screen.on_read = on_read
		last_screen.on_result = on_result
		if on_setup.is_valid():
			on_setup.call(last_screen)
		for event in last_screen.steps().run_to_end():
			if event.kind != Kind.COACHING_OPPORTUNITY:
				events.append(event)
		last_screen.on_read = Callable()
		last_screen.on_release = Callable()
		last_screen.on_result = Callable()
	else:
		_short_lineup(events, decision_seed)
	game._trip_stat_bonus = Callable()
	_playing = false
	return events


func _handoff(handler: Player, events: Array[GameState.PossessionEvent]) -> void:
	if handler == game.ball_handler:
		return
	var pass_play := PlayContext.new(Screen.PASS)
	pass_play.handler = game.ball_handler
	pass_play.passer = game.ball_handler
	pass_play.receiver = handler
	game._add_play_event(events, Kind.PASS, pass_play)
	game.possession_context._set_offense(handler, true)
	game._add_play_event(events, Kind.CATCH, pass_play)


## A short lineup cannot run a ten-player route. Resolve a one-on-one read
## against an eligible defender instead. A foul or board can earn another look.
func _short_lineup(events: Array[GameState.PossessionEvent], decision_seed: int) -> void:
	var participants: Array[Player] = []
	var second_chance := false
	var first_read := true
	while true:
		var shooter := game.ball_handler
		var defender := game._first_player(game._other_side())
		for opponent in game._eligible_players(game._other_side()):
			if game.get_player_lineup_slot(opponent) == game.get_player_lineup_slot(shooter):
				defender = opponent
				break
		var look := Tendencies.Look.new()
		look.stat_bonus = stat_bonus
		look.shot_preference = shot_preference
		look.three_available = first_read
		look.midrange_available = not first_read
		look.rim_path_open = first_read
		look.reset_available = false
		look.separation_feet = ScreenDefense.TIGHT if defender != null else ScreenDefense.OPEN
		var choice := Tendencies.choose(shooter, look, decision_seed)
		var event := game._add_event(events, Kind.PLAYER_CHOICE, game.active_side)
		event.actor = shooter
		event.action = choice.action
		var play := Screen.PULL_UP if first_read else Screen.TWO
		if choice.action == Action.DRIVE:
			play = Screen.FINISH
		var shot := PlayContext.new(play)
		shot.handler = shooter
		shot.actor = shooter
		shot.shooter = shooter
		shot.defender = defender
		game._price_execution(shot, true)
		if second_chance:
			shot.rebound_chance = 0.0
		participants.append_array([shooter, defender])
		var start := events.size()
		var result := game._resolve_context_inner(shot, -1, events, false, true)
		if on_result.is_valid():
			on_result.call(events.slice(start))
		if game._events_end_possession(events):
			game._apply_play_exhaustion(shot, events, participants)
			return
		second_chance = result == GameState.PlayResult.REBOUND
		first_read = false
