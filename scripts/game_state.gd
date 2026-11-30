class_name GameState
extends RefCounted

enum Side { PLAYER, OPPONENT }
enum PlayResult { ILLEGAL, MISS, MAKE }

const HAND_SIZE: int = 5
const CALLS_PER_POSSESSION: int = 3
const DEFAULT_POSSESSIONS_PER_SIDE: int = 8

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
var _is_final: bool = false
var _draw_piles: Array[Array] = []
var _discard_piles: Array[Array] = [[], []]
var _previous_play: Play
var _remaining_possessions: int
var _rng := RandomNumberGenerator.new()
var _player_conditions: Dictionary[Player, PlayerCondition] = {}


func _init(
	starting_roster: Array[Player],
	starting_deck: Deck,
	possessions_per_side: int = DEFAULT_POSSESSIONS_PER_SIDE,
	seed: int = 0,
	opponent_deck: Deck = null,
) -> void:
	roster = starting_roster.duplicate()
	for player in roster:
		if player != null:
			_player_conditions[player] = PlayerCondition.new(player)
	deck = starting_deck.plays.duplicate()
	_draw_piles.append(deck.duplicate())
	if opponent_deck == null:
		opponent_deck = starting_deck
	_draw_piles.append(opponent_deck.plays.duplicate())
	_remaining_possessions = maxi(possessions_per_side, 1) * 2
	_rng.seed = seed
	_start_possession()


## The hand index identifies one copy even if several cards share a Play resource.
## A participant is a player from the starting roster on the player's possession.
func call_play(hand_index: int, participant: Player = null) -> PlayResult:
	if is_final or hand_index < 0 or hand_index >= _hand.size():
		return PlayResult.ILLEGAL

	var play: Play = _hand[hand_index]
	if play == null or play.call_cost > _play_calls:
		return PlayResult.ILLEGAL

	var condition: PlayerCondition
	if participant != null:
		if _active_side != Side.PLAYER or not _player_conditions.has(participant):
			return PlayResult.ILLEGAL
		condition = _player_conditions[participant]
	if play.is_heat_check and (condition == null or condition.heat < condition.heat_cap):
		return PlayResult.ILLEGAL

	var make_chance := play.make_chance
	if previous_play_has_tag(play.previous_play_tag):
		make_chance += play.chain_make_bonus
	if condition != null:
		make_chance -= condition.exhaustion * condition.exhaustion_make_penalty
		condition.exhaustion += condition.exhaustion_per_play
		if play.is_heat_check:
			condition.heat = 0

	_play_calls -= play.call_cost
	_hand.remove_at(hand_index)
	_discard_piles[_active_side].append(play)
	_previous_play = play

	var roll := _rng.randf()
	if make_chance < 1.0 and roll >= make_chance:
		return PlayResult.MISS

	if _active_side == Side.PLAYER:
		player_score += play.points
	else:
		opponent_score += play.points
	if condition != null:
		condition.heat = mini(condition.heat + 1, condition.heat_cap)
	return PlayResult.MAKE


func get_player_heat(player: Player) -> int:
	var condition: PlayerCondition = _player_conditions.get(player)
	return condition.heat if condition != null else 0


func get_player_exhaustion(player: Player) -> int:
	var condition: PlayerCondition = _player_conditions.get(player)
	return condition.exhaustion if condition != null else 0


func previous_play_has_tag(tag: StringName) -> bool:
	return tag != &"" and _previous_play != null and tag in _previous_play.tags


func end_possession() -> void:
	if is_final:
		return

	_discard_piles[_active_side].append_array(_hand)
	_hand.clear()
	_previous_play = null
	_play_calls = 0
	_remaining_possessions -= 1
	if _remaining_possessions == 0:
		_is_final = true
		return

	_active_side = Side.OPPONENT if _active_side == Side.PLAYER else Side.PLAYER
	_start_possession()


func _start_possession() -> void:
	_play_calls = CALLS_PER_POSSESSION
	var draw_pile: Array = _draw_piles[_active_side]
	var discard_pile: Array = _discard_piles[_active_side]
	while _hand.size() < HAND_SIZE:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile.append_array(discard_pile)
			discard_pile.clear()
		_hand.append(draw_pile.pop_front())
