class_name GameState
extends RefCounted

enum Side { PLAYER, OPPONENT }
enum PlayResult { ILLEGAL, MISS, MAKE, REBOUND, TURNOVER, SETUP }
enum EventKind {
	CALL_ACCEPTED, SETUP_RESOLVED, SHOT_MADE, SHOT_MISSED, REBOUND, TURNOVER,
	POSSESSION_ENDED, POSSESSION_STARTED, BUZZER,
}
enum EndReason {
	NONE, MADE_SHOT, DEFENSIVE_REBOUND, FORCED_TURNOVER, NO_LEGAL_CALL, COACH_ENDED, AI_CALL_LIMIT,
}

const HAND_SIZE: int = 5
const CALLS_PER_POSSESSION: int = 3
const DEFAULT_POSSESSIONS_PER_SIDE: int = 8
const MAX_OPPONENT_PLAYS: int = 2

class PossessionEvent extends RefCounted:
	var kind: EventKind
	var side: int
	var possession_number: int
	var play_id: StringName
	var actor: Player
	var partner: Player
	var defender: Player
	var ball_handler: Player
	var points: int = 0
	var reason: EndReason = EndReason.NONE


class CallOutcome extends RefCounted:
	var result: PlayResult = PlayResult.ILLEGAL
	var events: Array[PossessionEvent] = []

class PlayerCondition extends RefCounted:
	var heat: int = 0
	var exhaustion: int = 0
	var heat_cap: int
	var exhaustion_per_play: int
	var exhaustion_make_penalty: float

	func _init(player: Player) -> void:
		heat_cap = player.heat_cap
		exhaustion_per_play = player.exhaustion_per_play
		exhaustion_make_penalty = player.exhaustion_make_penalty


var roster: Array[Player]
var deck: Array[Play]
var opponent_roster: Array[Player]:
	get:
		return _opponent_roster.duplicate()
var player_score: int = 0:
	set(value):
		if not is_final:
			player_score = value
var opponent_score: int = 0:
	set(value):
		if not is_final:
			opponent_score = value
var hand: Array[Play]:
	get:
		return _hand.duplicate()
var active_side: int:
	get:
		return _active_side
var ball_handler: Player:
	get:
		return _ball_handler
var play_calls: int:
	get:
		return _play_calls
var possessions_per_side: int:
	get:
		return _possessions_per_side
var possession_number: int:
	get:
		var rounds_left := ceili(_remaining_possessions / 2.0)
		return mini(_possessions_per_side - rounds_left + 1, _possessions_per_side)
var is_final: bool:
	get:
		return _is_final

var _hand: Array[Play] = []
var _active_side := Side.PLAYER
var _ball_handler: Player
var _play_calls: int = 0
var _extra_call_pending: Array[bool] = [false, false]
var _is_final: bool = false
var _draw_piles: Array[Array] = []
var _discard_piles: Array[Array] = [[], []]
var _previous_play: Play
var _possessions_per_side: int
var _remaining_possessions: int
var _rng := RandomNumberGenerator.new()
var _player_conditions: Dictionary[Player, PlayerCondition] = {}
var _opponent_conditions: Dictionary[Player, PlayerCondition] = {}
var _possession_participants: Array[Player] = []
var _opponent_roster: Array[Player] = []
var _next_opponent_shooter: int = 0


func _init(
	starting_roster: Array[Player],
	starting_deck: Deck,
	possession_limit: int = DEFAULT_POSSESSIONS_PER_SIDE,
	seed: int = 0,
	opponent_deck: Deck = null,
	starting_opponent_roster: Array[Player] = [],
) -> void:
	roster = starting_roster.duplicate()
	for player in roster:
		if player != null:
			_player_conditions[player] = PlayerCondition.new(player)
	for player in starting_opponent_roster:
		if player != null and not _opponent_conditions.has(player):
			_opponent_roster.append(player)
			_opponent_conditions[player] = PlayerCondition.new(player)
	deck = starting_deck.plays.duplicate()
	_draw_piles.append(deck.duplicate())
	if opponent_deck == null:
		opponent_deck = starting_deck
	_draw_piles.append(opponent_deck.plays.duplicate())
	_possessions_per_side = maxi(possession_limit, 1)
	_remaining_possessions = _possessions_per_side * 2
	_rng.seed = seed
	_start_possession()


## Convenience wrapper for callers that only need the primary result.
func call_play(
	hand_index: int,
	participant: Player = null,
	partner: Player = null,
	defender: Player = null,
) -> PlayResult:
	return resolve_call(hand_index, participant, partner, defender).result


## The hand index identifies one copy even if several cards share a Play resource.
## The participant handles a setup or takes a shot. A play may also name a partner and defender.
func resolve_call(
	hand_index: int,
	participant: Player = null,
	partner: Player = null,
	defender: Player = null,
) -> CallOutcome:
	var outcome := CallOutcome.new()
	outcome.result = _resolve_play(hand_index, participant, partner, defender, outcome.events)
	if outcome.result != PlayResult.ILLEGAL:
		_run_opponent_if_started(outcome.events)
	return outcome


func _legal_context(
	hand_index: int, participant: Player, partner: Player, defender: Player,
) -> PlayContext:
	if is_final or hand_index < 0 or hand_index >= _hand.size():
		return null

	var play: Play = _hand[hand_index]
	if play == null or not _participants_are_eligible(play, participant, partner, defender):
		return null

	var offense_conditions := _offense_conditions()
	var shooter_condition: PlayerCondition
	if participant != null:
		shooter_condition = offense_conditions[participant]
	if play.resolution == Play.Resolution.SHOT and play.is_heat_check and (
		shooter_condition == null or shooter_condition.heat < shooter_condition.heat_cap
	):
		return null

	var context := PlayContext.new(play)
	if previous_play_has_tag(play.previous_play_tag):
		context.make_chance += play.chain_make_bonus
	if shooter_condition != null:
		context.make_chance -= (
			shooter_condition.exhaustion * shooter_condition.exhaustion_make_penalty
		)
	_apply_ability(participant, PlayContext.Role.SHOOTER, context)
	_apply_ability(partner, PlayContext.Role.PARTNER, context)
	_apply_ability(defender, PlayContext.Role.DEFENDER, context)

	context.call_cost = maxi(context.call_cost, 0)
	return context if context.call_cost <= _play_calls else null


func _resolve_play(
	hand_index: int, participant: Player, partner: Player, defender: Player,
	events: Array[PossessionEvent],
) -> PlayResult:
	var context := _legal_context(hand_index, participant, partner, defender)
	if context == null:
		return PlayResult.ILLEGAL

	var play := context.play
	var offense_conditions := _offense_conditions()
	var shooter_condition: PlayerCondition = offense_conditions.get(participant)
	_play_calls -= context.call_cost
	_hand.remove_at(hand_index)
	_discard_piles[_active_side].append(play)
	if play.grants_next_possession_call:
		_extra_call_pending[_active_side] = true
	_previous_play = play
	_record_participation(participant, context, shooter_condition)
	if partner != null:
		_record_participation(partner, context, offense_conditions[partner])
	if defender != null:
		_record_participation(defender, context, _conditions_for(_other_side())[defender])
	if participant != null:
		_ball_handler = participant
	var called := _add_event(events, EventKind.CALL_ACCEPTED, _active_side)
	called.play_id = play.id
	called.actor = participant
	called.partner = partner
	called.defender = defender

	if play.resolution == Play.Resolution.SHOT and play.is_heat_check:
		shooter_condition.heat = 0
	if defender != null and context.turnover_chance > 0.0 and _roll_succeeds(context.turnover_chance):
		_record_turnover(events, EndReason.FORCED_TURNOVER, defender, play.id)
		return PlayResult.TURNOVER
	if play.resolution == Play.Resolution.SETUP:
		var setup := _add_event(events, EventKind.SETUP_RESOLVED, _active_side)
		setup.play_id = play.id
		setup.actor = participant
		return PlayResult.SETUP
	if not _roll_succeeds(context.make_chance):
		return _resolve_miss(events, context, participant, defender)

	var points := maxi(context.points, 0)
	if _active_side == Side.PLAYER:
		player_score += points
	else:
		opponent_score += points
	if shooter_condition != null and points > 0:
		shooter_condition.heat = mini(shooter_condition.heat + 1, shooter_condition.heat_cap)
	var made := _add_event(events, EventKind.SHOT_MADE, _active_side)
	made.play_id = play.id
	made.actor = participant
	made.points = points
	_finish_possession(events, EndReason.MADE_SHOT)
	return PlayResult.MAKE


func _resolve_miss(
	events: Array[PossessionEvent], context: PlayContext, shooter: Player, defender: Player,
) -> PlayResult:
	var missed := _add_event(events, EventKind.SHOT_MISSED, _active_side)
	missed.play_id = context.play.id
	missed.actor = shooter
	var rebounder := context.offensive_rebounder
	if rebounder != null and context.rebound_chance > 0.0 and _roll_succeeds(context.rebound_chance):
		_ball_handler = rebounder
		_record_rebound(events, context.play.id, _active_side, rebounder)
		return PlayResult.REBOUND
	var defense := _other_side()
	rebounder = defender if defender != null else _first_player(defense)
	_record_rebound(events, context.play.id, defense, rebounder)
	_finish_possession(events, EndReason.DEFENSIVE_REBOUND, rebounder)
	return PlayResult.MISS


func _record_rebound(
	events: Array[PossessionEvent], play_id: StringName, side: int, rebounder: Player,
) -> void:
	var rebound := _add_event(events, EventKind.REBOUND, side)
	rebound.play_id = play_id
	rebound.actor = rebounder
	rebound.ball_handler = rebounder


func _participants_are_eligible(
	play: Play, participant: Player, partner: Player, defender: Player,
) -> bool:
	if defender != null and not _conditions_for(_other_side()).has(defender):
		return false
	var offense := _offense_conditions()
	if participant != null and not offense.has(participant):
		return false
	return partner == null or (
		participant != null and partner != participant
		and offense.has(partner) and play.supports_partner()
	)


func _apply_ability(player: Player, role: PlayContext.Role, context: PlayContext) -> void:
	if player == null or player.ability == null:
		return
	context.role = role
	context.first_play_through = player not in _possession_participants
	player.ability.on_play_through(player, context)


func _offense_conditions() -> Dictionary[Player, PlayerCondition]:
	return _conditions_for(_active_side)


func _conditions_for(side: int) -> Dictionary[Player, PlayerCondition]:
	return _player_conditions if side == Side.PLAYER else _opponent_conditions


func _other_side() -> int:
	return Side.OPPONENT if _active_side == Side.PLAYER else Side.PLAYER


func _first_player(side: int) -> Player:
	var players := _conditions_for(side)
	return null if players.is_empty() else players.keys()[0]


func _record_participation(
	player: Player, context: PlayContext, condition: PlayerCondition,
) -> void:
	if player == null:
		return
	condition.exhaustion += condition.exhaustion_per_play + context.extra_exhaustion.get(player, 0)
	if player not in _possession_participants:
		_possession_participants.append(player)


func _roll_succeeds(chance: float) -> bool:
	# Even certain shots advance the seeded sequence.
	var roll := _rng.randf()
	return chance >= 1.0 or roll < chance


func get_player_heat(player: Player, side: int = Side.PLAYER) -> int:
	var conditions := _player_conditions if side == Side.PLAYER else _opponent_conditions
	var condition: PlayerCondition = conditions.get(player)
	return condition.heat if condition != null else 0


func get_player_exhaustion(player: Player, side: int = Side.PLAYER) -> int:
	var conditions := _player_conditions if side == Side.PLAYER else _opponent_conditions
	var condition: PlayerCondition = conditions.get(player)
	return condition.exhaustion if condition != null else 0


func previous_play_has_tag(tag: StringName) -> bool:
	return tag != &"" and _previous_play != null and tag in _previous_play.tags


## Convenience wrapper for callers that do not need the ordered events.
func end_possession() -> void:
	resolve_end_possession()


## Relinquish the ball with no additional shot. The configured AI answers synchronously.
func resolve_end_possession() -> Array[PossessionEvent]:
	var events: Array[PossessionEvent] = []
	if is_final:
		return events
	var reason := EndReason.COACH_ENDED if _has_legal_call() else EndReason.NO_LEGAL_CALL
	_record_turnover(events, reason)
	_run_opponent_if_started(events)
	return events


func _has_legal_call() -> bool:
	var participants := _offense_conditions().keys()
	if participants.is_empty():
		participants.append(null)
	for hand_index in range(_hand.size()):
		for participant: Player in participants:
			if _legal_context(hand_index, participant, null, null) != null:
				return true
			if _hand[hand_index] != null and _hand[hand_index].supports_partner():
				for partner: Player in participants:
					if participant != partner and _legal_context(hand_index, participant, partner, null) != null:
						return true
	return false


func _record_turnover(
	events: Array[PossessionEvent], reason: EndReason, receiver: Player = null,
	play_id: StringName = &"",
) -> void:
	if receiver == null:
		receiver = _first_player(_other_side())
	var turnover := _add_event(events, EventKind.TURNOVER, _other_side())
	turnover.actor = receiver
	turnover.ball_handler = receiver
	turnover.play_id = play_id
	turnover.reason = reason
	_finish_possession(events, reason, receiver)


func _add_event(events: Array[PossessionEvent], kind: EventKind, side: int) -> PossessionEvent:
	var event := PossessionEvent.new()
	event.kind = kind
	event.side = side
	event.possession_number = possession_number
	event.ball_handler = _ball_handler
	events.append(event)
	return event


func _finish_possession(
	events: Array[PossessionEvent], reason: EndReason, next_handler: Player = null,
) -> void:
	_add_event(events, EventKind.POSSESSION_ENDED, _active_side).reason = reason

	_discard_piles[_active_side].append_array(_hand)
	_hand.clear()
	_previous_play = null
	_possession_participants.clear()
	_play_calls = 0
	_ball_handler = null
	_remaining_possessions -= 1
	if _remaining_possessions == 0:
		_is_final = true
		_add_event(events, EventKind.BUZZER, _active_side).reason = reason
		return

	_active_side = _other_side()
	_start_possession(next_handler)
	_add_event(events, EventKind.POSSESSION_STARTED, _active_side).reason = reason


func _run_opponent_if_started(events: Array[PossessionEvent]) -> void:
	if events.is_empty() or _opponent_roster.is_empty():
		return
	var last := events.back() as PossessionEvent
	if last.kind != EventKind.POSSESSION_STARTED or last.side != Side.OPPONENT:
		return
	for _play_number in range(MAX_OPPONENT_PLAYS):
		if not _call_first_legal_opponent_play(events):
			_record_turnover(events, EndReason.NO_LEGAL_CALL)
			return
		if is_final or _active_side != Side.OPPONENT:
			return
	_record_turnover(events, EndReason.AI_CALL_LIMIT)


func _call_first_legal_opponent_play(events: Array[PossessionEvent]) -> bool:
	# Call through the same validation and resolution path as the player's plays.
	var roster_size := _opponent_roster.size()
	for hand_index in range(_hand.size()):
		for offset in range(roster_size):
			var shooter_index := (_next_opponent_shooter + offset) % roster_size
			var shooter := _opponent_roster[shooter_index]
			if _resolve_play(hand_index, shooter, null, null, events) != PlayResult.ILLEGAL:
				_next_opponent_shooter = (shooter_index + 1) % roster_size
				return true
	return false


func _start_possession(handler: Player = null) -> void:
	_ball_handler = handler if handler != null else _first_player(_active_side)
	_play_calls = CALLS_PER_POSSESSION + int(_extra_call_pending[_active_side])
	_extra_call_pending[_active_side] = false
	var draw_pile: Array = _draw_piles[_active_side]
	var discard_pile: Array = _discard_piles[_active_side]
	while _hand.size() < HAND_SIZE:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile.append_array(discard_pile)
			discard_pile.clear()
		_hand.append(draw_pile.pop_front())
