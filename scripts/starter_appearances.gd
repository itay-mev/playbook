class_name StarterAppearances
extends RefCounted

const Catalog := preload("res://scripts/player_appearance_catalog.gd")
const DEFAULT_CATALOG_PATH := "res://resources/player_appearance_catalog.tres"
const STARTER_COUNT := 5

var catalog: Catalog
var _overrides: Array[Dictionary] = []


func _init(source: Catalog = null) -> void:
	catalog = source if source != null else load(DEFAULT_CATALOG_PATH) as Catalog
	for starter: int in STARTER_COUNT:
		_overrides.append({})


func get_id(starter: int, field: String) -> String:
	var defaults: Dictionary = {}
	if starter < catalog.starter_defaults.size():
		defaults = catalog.starter_defaults[starter]
	return catalog.resolve(field, _overrides[starter].get(field, ""), defaults.get(field, ""))


func get_override_id(starter: int, field: String) -> String:
	return _overrides[starter].get(field, "")


func set_id(starter: int, field: String, id: String) -> void:
	_overrides[starter][field] = id


func reset(starter: int) -> void:
	_overrides[starter].clear()


func copy() -> StarterAppearances:
	var snapshot := StarterAppearances.new(catalog)
	for starter: int in STARTER_COUNT:
		snapshot._overrides[starter] = _overrides[starter].duplicate()
	return snapshot
