class_name GameState
extends RefCounted

enum Side { PLAYER, OPPONENT }
enum PlayResult { ILLEGAL, MISS, MAKE, REBOUND, TURNOVER }

const HAND_SIZE: int = 5
const CALLS_PER_POSSESSION: int = 3
const DEFAULT_POSSESSIONS_PER_SIDE: int = 8
const MAX_OPPONENT_PLAYS: int = 2
const STARTER_PLAYBOOK: Deck = preload("res://resources/decks/starter_playbook.tres")
const OPPONENT_PLAYBOOK: Deck = preload("res://resources/decks/opponent_playbook.tres")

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
var play_calls: int:
	get:
		return _play_calls
var is_final: bool:
	get:
		return _is_final

var _hand: Array[Play] = []
var _active_side := Side.PLAYER
var _play_calls: int = 0
var _extra_call_pending: Array[bool] = [false, false]
var _is_final: bool = false
var _draw_piles: Array[Array] = []
var _discard_piles: Array[Array] = [[], []]
var _previous_play: Play
var _remaining_possessions: int
var _rng := RandomNumberGenerator.new()
var _player_conditions: Dictionary[Player, PlayerCondition] = {}
var _opponent_conditions: Dictionary[Player, PlayerCondition] = {}
var _possession_participants: Array[Player] = []
var _opponent_roster: Array[Player] = []
var _next_opponent_shooter: int = 0


## The playable alpha matchup. The regular constructor also supports manually driven opponents.
static func start_alpha_game(starting_roster: Array[Player] = [], seed: int = 0) -> GameState:
	var opponents: Array[Player] = []
	for position: Player.Position in Player.Position.values():
		var player := Player.new()
		var position_name: String = Player.Position.keys()[position]
		player.id = StringName("opponent_" + position_name.to_lower())
		player.display_name = "Opponent " + position_name
		player.position = position
		opponents.append(player)
	return GameState.new(
		starting_roster, STARTER_PLAYBOOK, DEFAULT_POSSESSIONS_PER_SIDE, seed,
		OPPONENT_PLAYBOOK, opponents,
	)


func _init(
	starting_roster: Array[Player],
	starting_deck: Deck,
	possessions_per_side: int = DEFAULT_POSSESSIONS_PER_SIDE,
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
	_remaining_possessions = maxi(possessions_per_side, 1) * 2
	_rng.seed = seed
	_start_possession()


## The hand index identifies one copy even if several cards share a Play resource.
## On offense, the participant takes the shot and a pick-and-roll can name a partner.
## A player-team defender can contest an opponent play when resolving it manually.
func call_play(
	hand_index: int,
	participant: Player = null,
	partner: Player = null,
	defender: Player = null,
) -> PlayResult:
	if is_final or hand_index < 0 or hand_index >= _hand.size():
		return PlayResult.ILLEGAL

	var play: Play = _hand[hand_index]
	if play == null or not _participants_are_eligible(play, participant, partner, defender):
		return PlayResult.ILLEGAL

	var offense_conditions := _offense_conditions()
	var shooter_condition: PlayerCondition
	if participant != null:
		shooter_condition = offense_conditions[participant]
	if play.is_heat_check and (
		shooter_condition == null or shooter_condition.heat < shooter_condition.heat_cap
	):
		return PlayResult.ILLEGAL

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

	var call_cost := maxi(context.call_cost, 0)
	if call_cost > _play_calls:
		return PlayResult.ILLEGAL

	_play_calls -= call_cost
	_hand.remove_at(hand_index)
	_discard_piles[_active_side].append(play)
	if play.grants_next_possession_call:
		_extra_call_pending[_active_side] = true
	_previous_play = play
	_record_participation(participant, context, shooter_condition)
	if partner != null:
		_record_participation(partner, context, offense_conditions[partner])
	if defender != null:
		_record_participation(defender, context, _player_conditions[defender])
	if play.is_heat_check:
		shooter_condition.heat = 0

	if defender != null and context.turnover_chance > 0.0 and _roll_succeeds(context.turnover_chance):
		end_possession()
		return PlayResult.TURNOVER
	if not _roll_succeeds(context.make_chance):
		if (
			participant != null and context.rebound_chance > 0.0
			and _roll_succeeds(context.rebound_chance)
		):
			return PlayResult.REBOUND
		if play.ends_possession_on_miss:
			end_possession()
		return PlayResult.MISS

	var points := maxi(context.points, 0)
	if _active_side == Side.PLAYER:
		player_score += points
	else:
		opponent_score += points
	if shooter_condition != null and points > 0:
		shooter_condition.heat = mini(shooter_condition.heat + 1, shooter_condition.heat_cap)
	return PlayResult.MAKE


func _participants_are_eligible(
	play: Play, participant: Player, partner: Player, defender: Player,
) -> bool:
	if defender != null and (_active_side != Side.OPPONENT or not _player_conditions.has(defender)):
		return false
	var offense := _offense_conditions()
	if participant != null and not offense.has(participant):
		return false
	return partner == null or (
		participant != null and partner != participant
		and offense.has(partner) and &"pick_and_roll" in play.tags
	)


func _apply_ability(player: Player, role: PlayContext.Role, context: PlayContext) -> void:
	if player == null or player.ability == null:
		return
	context.role = role
	context.first_play_through = player not in _possession_participants
	player.ability.on_play_through(player, context)


func _offense_conditions() -> Dictionary[Player, PlayerCondition]:
	return _player_conditions if _active_side == Side.PLAYER else _opponent_conditions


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


## The configured AI immediately plays its possession when the player hands over the ball.
func end_possession() -> void:
	if is_final:
		return

	_discard_piles[_active_side].append_array(_hand)
	_hand.clear()
	_previous_play = null
	_possession_participants.clear()
	_play_calls = 0
	_remaining_possessions -= 1
	if _remaining_possessions == 0:
		_is_final = true
		return

	_active_side = Side.OPPONENT if _active_side == Side.PLAYER else Side.PLAYER
	_start_possession()
	if _active_side == Side.OPPONENT and not _opponent_roster.is_empty():
		_run_opponent_possession()


func _run_opponent_possession() -> void:
	for _play_number in range(MAX_OPPONENT_PLAYS):
		if not _call_first_legal_opponent_play():
			break
		if is_final or _active_side != Side.OPPONENT:
			return
	end_possession()


func _call_first_legal_opponent_play() -> bool:
	# Call through the same validation and resolution path as the player's plays.
	var roster_size := _opponent_roster.size()
	for hand_index in range(_hand.size()):
		for offset in range(roster_size):
			var shooter_index := (_next_opponent_shooter + offset) % roster_size
			var shooter := _opponent_roster[shooter_index]
			if call_play(hand_index, shooter) != PlayResult.ILLEGAL:
				_next_opponent_shooter = (shooter_index + 1) % roster_size
				return true
	return false


func _start_possession() -> void:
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
