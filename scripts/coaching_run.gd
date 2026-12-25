class_name CoachingRun
extends RefCounted
## Preview progression. The campaign slot serializer and its RNG stay independent.

const MatchDeck := preload("res://scripts/coaching_deck.gd")
const FORMAT := 1

var _catalog: Dictionary
var _coach: String
var _seed: int
var _matches := 0
var _cards: Array[String] = []
var _tendencies: Array[String] = []


## Use a validated coaching catalog. Keep copies of both the grants and any
## duplicates, even when an existing starter card is also a coach grant.
func _init(catalog: Dictionary, coach_id: String, run_seed: int) -> void:
	_catalog = catalog.duplicate(true)
	_seed = run_seed
	if coach_id not in _catalog.coaches:
		return
	_coach = coach_id
	_cards.assign(_catalog.base_deck)
	_cards.append_array(_catalog.coaches[_coach].grants)


func snapshot() -> Dictionary:
	return {
		"coach": _coach,
		"cards": _cards.duplicate(),
		"tendencies": _tendencies.duplicate(),
		"matches": _matches,
	}


func draft(card_id: String) -> bool:
	if _coach.is_empty() or card_id not in _catalog.cards:
		return false
	_cards.append(card_id)
	return true


func award(tendency_id: String) -> bool:
	if _coach.is_empty() or tendency_id not in _catalog.tendencies or tendency_id in _tendencies:
		return false
	_tendencies.append(tendency_id)
	return true


## A permanent effect is collected only once. Keep this draw separate from
## opening hands, exchanges and the basketball simulation.
func award_blind() -> String:
	var pool: Array = _catalog.tendencies.keys()
	for id in _tendencies:
		pool.erase(id)
	if _coach.is_empty() or pool.is_empty():
		return ""
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:tendency:%d" % [_seed, _tendencies.size()]).hash()
	var chosen: String = pool[rng.randi_range(0, pool.size() - 1)]
	award(chosen)
	return chosen


func start_match() -> MatchDeck:
	if _coach.is_empty():
		return null
	_matches += 1
	var match_seed := ("%d:hand:%d" % [_seed, _matches]).hash()
	return MatchDeck.new(_catalog.cards, _cards, _coach, _tendencies, match_seed)


## Save between matches. A decimal string preserves the full signed seed in JSON.
func to_dictionary() -> Dictionary:
	var data := snapshot()
	data["format"] = FORMAT
	data["seed"] = str(_seed)
	return data


static func from_dictionary(catalog: Dictionary, data: Dictionary) -> CoachingRun:
	if data.get("format") != FORMAT or not data.get("seed") is String \
			or not data.seed.is_valid_int() or str(data.seed.to_int()) != data.seed:
		return null
	if not data.get("coach") is String or data.coach not in catalog.coaches \
			or not data.get("cards") is Array or not data.get("tendencies") is Array:
		return null
	var count: Variant = data.get("matches")
	if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or count < 0 or count != int(count):
		return null
	var restored := CoachingRun.new(catalog, data.coach, data.seed.to_int())
	restored._matches = int(count)
	# Store earned copies as well as the original starters. Catalog edits to
	# coach grants affect new runs only. Reject unknown IDs instead of dropping them.
	restored._cards.clear()
	for id in data.cards:
		if not id is String or not restored.draft(id):
			return null
	for id in data.tendencies:
		if not id is String or not restored.award(id):
			return null
	return restored
