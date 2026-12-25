extends RefCounted
## One coach's hand for a single match. The caller owns the basketball clock
## and applies returned orders on the next applicable possession.

const REFILL := 5
const HAND_LIMIT := 10
const CALLS := 3
const EXCHANGES := 3

var _cards: Dictionary
var _coach: String
var _tendencies: Array[String]
var _rng := RandomNumberGenerator.new()
var _remaining: Array[String]
var _discard: Array[String] = []
var _hand: Array[String] = []
var _schemes := {"offense": "", "defense": ""}
var _play_calls := CALLS
var _exchanges_left := EXCHANGES
var _order_played := false
var _stoppage := true
var _last_stop := 0
var _last_trip := 0
var _revision := 0


func _init(
	cards: Dictionary, deck_ids: Array[String], coach: String,
	tendencies: Array[String], match_seed: int,
) -> void:
	_cards = cards.duplicate(true)
	_coach = coach
	_tendencies = tendencies.duplicate()
	_rng.seed = match_seed
	_remaining = deck_ids.duplicate()
	_draw(REFILL)


## Copies and counts only. There is no precomputed next card to expose.
func snapshot() -> Dictionary:
	var counts := {}
	for id in _remaining:
		counts[id] = counts.get(id, 0) + 1
	counts.sort()
	return {
		"revision": _revision,
		"hand": _hand.duplicate(),
		"play_calls": _play_calls,
		"offense": _schemes.offense,
		"defense": _schemes.defense,
		"stoppage": _stoppage,
		"exchanges_left": _exchanges_left if _stoppage else 0,
		"order_available": not _stoppage or not _order_played,
		"remaining": counts,
		"discard": _discard.duplicate(),
		"coach": _coach,
		"tendencies": _tendencies.duplicate(),
	}


## Use increasing positive IDs, including in overtime. A basket pause alone
## never enters a stoppage and grants no extra exchanges, cards or energy.
func begin_possession(number: int) -> bool:
	if number <= _last_trip:
		return false
	_last_trip = number
	_stoppage = false
	_play_calls = CALLS
	_revision += 1
	return true


func begin_stoppage(number: int) -> bool:
	if _stoppage or number <= _last_stop:
		return false
	_last_stop = number
	_stoppage = true
	_exchanges_left = EXCHANGES
	_order_played = false
	_play_calls = CALLS
	_draw(REFILL - _hand.size())
	_revision += 1
	return true


## Resume an interrupted possession without a second refresh.
func resume() -> bool:
	if not _stoppage:
		return false
	_stoppage = false
	_revision += 1
	return true


func preview(index: int, targets: Array, allies: Array, opponents: Array) -> Dictionary:
	if index < 0 or index >= _hand.size():
		return _reject("index")
	var id := _hand[index]
	var card: Dictionary = _cards[id]
	var scheme := _schemes.has(card.kind)
	if scheme and not _stoppage:
		return _reject("scheme_locked")
	if not scheme and _stoppage and _order_played:
		return _reject("order_limit")
	if not _legal_targets(card.targets, targets, allies, opponents):
		return _reject("targets")
	var cost := int(card.cost)
	if _stoppage:
		cost -= int(card.get("stoppage_discount", 0))
	if cost > _play_calls:
		return _reject("play_calls")
	return {
		"ok": true, "reason": "", "id": id, "kind": card.kind,
		"cost": cost, "targets": targets.duplicate(),
	}


## Commit against the displayed revision and revalidate the current lineups.
## A cancelled preview never consumes a card or a draw.
func play(
	index: int, targets: Array, allies: Array, opponents: Array, revision: int,
) -> Dictionary:
	if revision != _revision:
		return _reject("stale")
	var order := preview(index, targets, allies, opponents)
	if not order.ok:
		return order
	_play_calls -= order.cost
	_hand.remove_at(index)
	if _schemes.has(order.kind):
		var previous: String = _schemes[order.kind]
		if not previous.is_empty():
			_discard.append(previous)
		_schemes[order.kind] = order.id
	else:
		_order_played = true
		# A card cannot draw itself while its own effect resolves.
		_draw(int(_cards[order.id].get("draw", 0)))
		_discard.append(order.id)
	_revision += 1
	return order


func exchange(index: int, revision: int) -> bool:
	if revision != _revision or not _stoppage or _exchanges_left <= 0:
		return false
	if index < 0 or index >= _hand.size():
		return false
	var replacement := _take()
	if replacement.is_empty():
		return false
	_discard.append(_hand[index])
	_hand[index] = replacement
	_exchanges_left -= 1
	_revision += 1
	return true


func _draw(amount: int) -> void:
	for i in mini(amount, HAND_LIMIT - _hand.size()):
		var id := _take()
		if id.is_empty():
			break
		_hand.append(id)


func _take() -> String:
	if _remaining.is_empty():
		if _discard.is_empty():
			return ""
		_remaining = _discard
		_discard = []
	return _remaining.pop_at(_rng.randi_range(0, _remaining.size() - 1))


static func _legal_targets(
	roles: Array, targets: Array, allies: Array, opponents: Array,
) -> bool:
	if roles.size() != targets.size():
		return false
	for i in roles.size():
		var eligible := allies if roles[i] == "ally" else opponents
		var id: Variant = targets[i]
		if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME] or String(id).is_empty() or id not in eligible:
			return false
		for j in i:
			if roles[i] == roles[j] and targets[j] == id:
				return false
	return true


static func _reject(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "id": "", "kind": "", "cost": 0, "targets": []}
