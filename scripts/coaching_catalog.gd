extends RefCounted
## The preview uses string IDs, independent of localized labels and legacy play IDs.

const PATH := "res://resources/coaching.json"
const KEYWORDS := [
	"Assignments", "Block", "Defense", "Driving", "Mid-Range", "Passing", "Press",
	"Rebound", "Screen", "Speed with Ball", "Stamina", "Steal", "Stoppage",
	"Strength", "Three-Point", "Zone",
]
# A new instruction needs a resolver before it can become a legal card.
const ORDERS := {
	"the_box": ["assignment", ["ally"], ["defense", "possessions"]],
	"weak_link": ["assignment", ["ally", "opponent"], ["driving", "strength"]],
	"reset": ["assignment", [], []],
	"shut_down": ["assignment", ["opponent"], []],
	"interim_point_guard": ["assignment", ["ally"], ["passing"]],
	"chauffeur": ["adjustment", ["ally"], []],
	"paint_bullies": ["adjustment", [], []],
	"three_and_d": ["adjustment", ["ally", "opponent"], []],
	"switch_on": ["adjustment", ["ally", "ally"], []],
}
const PASSIVES := {
	"coaches": {
		"jozef_seweryn": ["stamina", "strength", "per_rebound"],
		"ike_joel": ["three_point", "multiplier"],
		"terance_caelan": ["steal", "defense", "block"],
		"harley_ramsey": ["stamina", "defense"],
		"kyro_austin": ["speed_with_ball", "three_point", "strength"],
	},
	"tendencies": {
		"locker_room_issues": ["passing"],
		"glue": ["passing"],
		"winning_culture": ["stamina"],
		"game_time": ["three_point"],
		"off_the_dribble": ["three_point", "mid_range"],
	},
}


static func read() -> Dictionary:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Missing coaching catalog ", PATH)
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		push_error("Coaching catalog line ", parser.get_error_line(), " ", parser.get_error_message())
		return {}
	var problem := validate(parser.data)
	if not problem.is_empty():
		push_error("Invalid coaching catalog. ", problem)
		return {}
	return parser.data


static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and value >= low and value <= high and value == floor(value)


static func _references(ids: Variant, cards: Dictionary) -> bool:
	if not ids is Array:
		return false
	for id in ids:
		if not id is String or not cards.has(id):
			return false
	return true


## Return the first authoring error without partially loading a deck.
static func validate(data: Variant) -> String:
	if not data is Dictionary or not _integer(data.get("version"), 1, 1):
		return "Expected version 1."
	var seen := {}
	for section in ["cards", "coaches", "tendencies"]:
		if not data.get(section) is Dictionary or data[section].is_empty():
			return "Missing " + section
		for id in data[section]:
			if not id is String or id.is_empty() or not id.is_valid_ascii_identifier() \
					or id != id.to_lower() or seen.has(id):
				return "Invalid or reused ID " + str(id)
			seen[id] = true
			var record: Variant = data[section][id]
			if not record is Dictionary or not record.get("name") is String \
					or record.name.strip_edges().is_empty() or not record.get("values") is Dictionary:
				return "Missing name or values for " + id
			var keys: Array = []
			if section == "cards":
				var error := _card_error(id, record)
				if not error.is_empty():
					return id + " " + error
				if ORDERS.has(id):
					keys = ORDERS[id][2]
			else:
				if not PASSIVES[section].has(id):
					return "Unknown passive " + id
				keys = PASSIVES[section][id]
				if record.has("cost") or record.has("kind"):
					return "Passives cannot be played. Check " + id
				if section == "coaches" and not _references(record.get("grants"), data.cards):
					return "Invalid starting cards for " + id
			if record["values"].size() != keys.size():
				return "Unexpected values for " + id
			for key in keys:
				var low := 1 if key in ["possessions", "multiplier"] else -99
				if not _integer(record["values"].get(key), low, 99):
					return "Invalid %s for %s" % [key, id]
			if describe(record).is_empty():
				return "Invalid description for " + id
	if not _references(data.get("base_deck"), data.cards) or data.base_deck.is_empty():
		return "Invalid base_deck."
	return ""


static func _card_error(id: String, card: Dictionary) -> String:
	if not _integer(card.get("cost"), 0, 3) or not card.get("targets") is Array \
			or not card.get("tags") is Array:
		return "needs cost, targets and tags."
	if card.has("stoppage_discount") and not _integer(card.stoppage_discount, 0, int(card.cost)):
		return "has an invalid stoppage discount."
	if id == "reset":
		if not _integer(card.get("draw"), 1, 10):
			return "needs a draw count."
	elif card.has("draw"):
		return "cannot draw."
	if ORDERS.has(id):
		var rule: Array = ORDERS[id]
		if card.get("kind") != rule[0] or card.targets != rule[1] or not card.tags.is_empty():
			return "has incompatible targets or type."
	else:
		if card.get("kind") not in ["offense", "defense"] or not card.targets.is_empty() \
				or card.cost != 1 or card.has("stoppage_discount") or card.tags.size() != 1:
			return "is not a valid scheme."
		var defense := ["zone", "press", "man"]
		var offense := ["screen", "pace", "isolation", "cut", "react", "drive"]
		if card.tags[0] not in (defense if card.kind == "defense" else offense):
			return "has an invalid scheme tag."
	return ""


## Spans use character offsets into the plain text. No user-provided BBCode is executed.
static func describe(record: Dictionary) -> Dictionary:
	if not record.get("description") is String or not record.get("values") is Dictionary:
		return {}
	var text: String = record.description.strip_edges()
	if text.is_empty():
		return {}
	var numbers: Dictionary = record["values"].duplicate()
	for key in ["stoppage_discount", "draw"]:
		if record.has(key):
			numbers[key] = record[key]
	for key in numbers:
		var plain := "{%s}" % key
		var signed_number := "{+%s}" % key
		if not text.contains(plain) and not text.contains(signed_number):
			return {}
		var number := int(numbers[key])
		text = text.replace(plain, str(number)).replace(signed_number, "%+d" % number)
	if text.contains("{") or text.contains("}"):
		return {}
	var result := ""
	var spans: Array[Dictionary] = []
	var index := 0
	while index < text.length():
		if text[index] == "]":
			return {}
		if text[index] != "[":
			result += text[index]
			index += 1
			continue
		var end := text.find("]", index + 1)
		if end < 0:
			return {}
		var term := text.substr(index + 1, end - index - 1)
		if term not in KEYWORDS:
			return {}
		spans.append({"start": result.length(), "length": term.length(), "term": term})
		result += term
		index = end + 1
	return {"text": result, "spans": spans}
