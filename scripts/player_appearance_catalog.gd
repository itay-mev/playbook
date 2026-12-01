extends Resource

const FIELDS: Array[String] = ["skin", "hair", "hair_color", "build", "socks", "shoes"]

@export var options: Dictionary
@export var defaults: Dictionary
@export var starter_defaults: Array[Dictionary]


func resolve(field: String, requested: String, starter_default := "") -> String:
	var entries: Dictionary = options.get(field, {})
	for candidate: String in [requested, starter_default, defaults.get(field, "")]:
		if entries.has(candidate):
			return candidate
	return entries.keys()[0] if not entries.is_empty() else ""


func value(field: String, resolved_id: String) -> Variant:
	return options[field][resolved_id][1]
