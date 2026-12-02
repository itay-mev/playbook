class_name CampaignRun
extends RefCounted

const Appearances := preload("res://scripts/starter_appearances.gd")
const Stats := preload("res://scripts/player_stats.gd")
const AbilityTypes := [
	preload("res://scripts/abilities/floor_general.gd"),
	preload("res://scripts/abilities/sharpshooter.gd"),
	preload("res://scripts/abilities/lockdown.gd"),
	preload("res://scripts/abilities/glass_cleaner.gd"),
	preload("res://scripts/abilities/rim_protector.gd"),
]
const POSITIONS := [Player.Position.PG, Player.Position.SG, Player.Position.SF,
	Player.Position.PF, Player.Position.C]
# Three attributes gain five points (+15 total), offset by one across the other
# fifteen (-15). Clamping can leave at most 15 points of drift (<0.84 per stat).
const SPECIALTY_BOOST := 5
# Specialty groups, in order: shooter, playmaker, defender, rebounder, athlete.
const SPECIALTY_GROUPS := [
	[Stats.Stat.MID_RANGE_SHOT, Stats.Stat.THREE_POINT_SHOT, Stats.Stat.FREE_THROW],
	[Stats.Stat.PASS_ACCURACY, Stats.Stat.BALL_HANDLE, Stats.Stat.SPEED_WITH_BALL],
	[Stats.Stat.INTERIOR_DEFENSE, Stats.Stat.PERIMETER_DEFENSE, Stats.Stat.STEAL],
	[Stats.Stat.OFFENSIVE_REBOUND, Stats.Stat.DEFENSIVE_REBOUND, Stats.Stat.STRENGTH],
	[Stats.Stat.DRIVING_LAYUP, Stats.Stat.SPEED, Stats.Stat.VERTICAL],
]
const FIRST_NAMES := ["Jordan", "Casey", "Riley", "Morgan", "Avery", "Devin", "Kai", "Sam"]
const LAST_NAMES := ["Carter", "Brooks", "Hayes", "Price", "Bennett", "Reed", "Foster", "Cole"]
const SAVE_DIRECTORY := "user://campaign_slots"
const SLOT_COUNT := 3

var seed: int
var save_directory := SAVE_DIRECTORY
var roster: Array[Player] = []
var bench: Array[Player] = []
var starter_appearances: StarterAppearances
var appearance_overrides: Array[Dictionary] = []
var player_appearances: Dictionary = {}
var draft_candidates: Array[Dictionary] = []
var draft_pick_index := 0
var _candidate_index := 0


func _init(lineup: StarterAppearances = null, run_seed: int = 0) -> void:
	seed = run_seed if run_seed != 0 else randi()
	starter_appearances = lineup.copy() if lineup != null else Appearances.new()
	for index: int in 10:
		var appearance: Dictionary = {}
		if index < Appearances.STARTER_COUNT:
			for field: String in Appearances.Catalog.FIELDS:
				appearance[field] = starter_appearances.get_id(index, field)
		appearance_overrides.append(appearance)


func make_draft() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_candidate_index = 0
	var draft: Array[Dictionary] = []
	var shuffled_positions := POSITIONS.duplicate()
	for index: int in range(shuffled_positions.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var position_to_swap: int = shuffled_positions[index]
		shuffled_positions[index] = shuffled_positions[swap_index]
		shuffled_positions[swap_index] = position_to_swap
	for position: Player.Position in shuffled_positions:
		draft.append({"role": "starter", "position": position,
			"candidates": [_candidate(position, rng), _candidate(position, rng)]})
	for _pick: int in 2:
		var candidates: Array[Dictionary] = []
		for _option: int in 2:
			var position: Player.Position = POSITIONS[rng.randi_range(0, POSITIONS.size() - 1)]
			candidates.append(_candidate(position, rng))
		draft.append({"role": "bench", "candidates": candidates})
	return draft


func begin_draft() -> void:
	roster.clear()
	bench.clear()
	draft_candidates = make_draft()
	draft_pick_index = 0


func choose_draft_candidate(candidate_index: int) -> Error:
	if draft_pick_index >= draft_candidates.size() or candidate_index < 0 or candidate_index > 1:
		return ERR_INVALID_PARAMETER
	var candidates: Array = draft_candidates[draft_pick_index].get("candidates", [])
	if candidates.size() != 2 or not candidates[candidate_index] is Dictionary:
		return ERR_INVALID_DATA
	var selected: Dictionary = candidates[candidate_index]
	var player := _player_from_data(selected)
	if draft_pick_index < 5:
		roster.append(player)
		_set_appearance(int(player.position), selected.get("appearance", {}))
		player_appearances[String(player.id)] = selected.get("appearance", {}).duplicate(true)
		if roster.size() == 5:
			roster.sort_custom(func(a: Player, b: Player) -> bool: return a.position < b.position)
	else:
		bench.append(player)
		player_appearances[String(player.id)] = selected.get("appearance", {}).duplicate(true)
	draft_pick_index += 1
	return OK


func set_player_appearance(player_index: int, field: String, id: String) -> void:
	if player_index < 0 or player_index >= roster.size() or not _valid_appearance_value(field, id):
		return
	set_player_appearance_by_id(String(roster[player_index].id), field, id)


func set_player_appearance_by_id(player_id: String, field: String, id: String) -> void:
	if player_appearances.has(player_id) and _valid_appearance_value(field, id):
		player_appearances[player_id][field] = id
		var player := _find_player(player_id)
		if player != null and player.position < Appearances.STARTER_COUNT:
			starter_appearances.set_id(int(player.position), field, id)


func save_to_slot(slot: int, overwrite := false) -> Error:
	if slot < 0 or slot >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	if roster.size() != 5 or bench.size() != 2:
		return ERR_INVALID_DATA
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_directory))
	var path := _slot_path(slot)
	if FileAccess.file_exists(path) and not overwrite:
		return ERR_ALREADY_EXISTS
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dictionary()))
	file.close()
	var backup_path := path + ".bak"
	var had_previous_save := FileAccess.file_exists(path)
	if had_previous_save:
		if not overwrite:
			DirAccess.remove_absolute(path + ".tmp")
			return ERR_ALREADY_EXISTS
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		var backup_error := DirAccess.rename_absolute(path, backup_path)
		if backup_error != OK:
			DirAccess.remove_absolute(path + ".tmp")
			return backup_error
	var save_error := DirAccess.rename_absolute(path + ".tmp", path)
	if save_error != OK and had_previous_save:
		DirAccess.rename_absolute(backup_path, path)
		return save_error
	if had_previous_save:
		DirAccess.remove_absolute(backup_path)
	return save_error


func load_from_slot(slot: int) -> Error:
	if slot < 0 or slot >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(_slot_path(slot), FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return ERR_PARSE_ERROR
	return from_dictionary(parsed)


func to_dictionary() -> Dictionary:
	var players: Array[Dictionary] = []
	for player: Player in roster:
		players.append(_player_to_data(player))
	var reserves: Array[Dictionary] = []
	for player: Player in bench:
		reserves.append(_player_to_data(player))
	return {"version": 1, "seed": seed, "roster": players, "bench": reserves,
		"appearances": appearance_overrides.duplicate(true),
		"player_appearances": player_appearances.duplicate(true)}


func from_dictionary(data: Dictionary) -> Error:
	if int(data.get("version", 0)) != 1:
		return ERR_PARSE_ERROR
	var loaded_roster: Array[Player] = []
	var loaded_bench: Array[Player] = []
	for item: Variant in data.get("roster", []):
		if not item is Dictionary:
			return ERR_PARSE_ERROR
		loaded_roster.append(_player_from_data(item))
	for item: Variant in data.get("bench", []):
		if not item is Dictionary:
			return ERR_PARSE_ERROR
		loaded_bench.append(_player_from_data(item))
	if loaded_roster.size() != 5 or loaded_bench.size() != 2:
		return ERR_PARSE_ERROR
	var raw_appearances: Variant = data.get("appearances", null)
	if not raw_appearances is Array or raw_appearances.size() != 10:
		return ERR_PARSE_ERROR
	var loaded_appearances: Array[Dictionary] = []
	for appearance: Variant in raw_appearances:
		if not appearance is Dictionary:
			return ERR_PARSE_ERROR
		loaded_appearances.append(appearance.duplicate(true))
	var raw_player_appearances: Variant = data.get("player_appearances", {})
	if not raw_player_appearances is Dictionary:
		return ERR_PARSE_ERROR
	var expected_ids: Dictionary = {}
	for player: Player in loaded_roster + loaded_bench:
		expected_ids[String(player.id)] = true
	if raw_player_appearances.size() != expected_ids.size():
		return ERR_PARSE_ERROR
	for player_id: String in expected_ids:
		var appearance: Variant = raw_player_appearances.get(player_id, null)
		if not appearance is Dictionary:
			return ERR_PARSE_ERROR
		for field: String in appearance:
			if not _valid_appearance_value(field, str(appearance[field])):
				return ERR_PARSE_ERROR
	seed = int(data.get("seed", 0))
	roster = loaded_roster
	bench = loaded_bench
	appearance_overrides = loaded_appearances
	player_appearances = raw_player_appearances.duplicate(true)
	for starter: int in Appearances.STARTER_COUNT:
		starter_appearances.reset(starter)
		for field: String in appearance_overrides[starter]:
			starter_appearances.set_id(starter, field, appearance_overrides[starter][field])
	return OK


func _candidate(position: Player.Position, rng: RandomNumberGenerator) -> Dictionary:
	var stats := Stats.for_position(position)
	for stat: int in Stats.Stat.values():
		stats.set_value(stat, clampi(stats.value_of(stat) + rng.randi_range(-12, 12), 35, 95))
	_apply_specialty(stats, rng.randi_range(0, SPECIALTY_GROUPS.size() - 1))
	var first: String = FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)]
	var last: String = LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)]
	var appearance: Dictionary = {}
	for field: String in Appearances.Catalog.FIELDS:
		var keys: Array = starter_appearances.catalog.options[field].keys()
		appearance[field] = keys[rng.randi_range(0, keys.size() - 1)]
	_candidate_index += 1
	return {"id": "draft_%d_%d" % [seed, _candidate_index], "display_name": first + " " + last,
		"position": position, "ability_index": position, "stats": _stats_to_data(stats),
		"appearance": appearance}


func _apply_specialty(stats: PlayerStats, specialty_index: int) -> void:
	var boosted: Array = SPECIALTY_GROUPS[specialty_index]
	for stat: int in Stats.Stat.values():
		var adjustment := SPECIALTY_BOOST if boosted.has(stat) else -1
		stats.set_value(stat, clampi(stats.value_of(stat) + adjustment, 35, 95))


func _player_from_data(data: Dictionary) -> Player:
	var player := Player.new()
	player.id = StringName(str(data.get("id", "")))
	player.display_name = str(data.get("display_name", "Player"))
	player.position = int(data.get("position", 0))
	var ability_index := clampi(int(data.get("ability_index", player.position)), 0, AbilityTypes.size() - 1)
	player.ability = AbilityTypes[ability_index].new()
	player.stats = _stats_from_data(data.get("stats", {}))
	return player


func _player_to_data(player: Player) -> Dictionary:
	var ability_index := clampi(int(player.position), 0, AbilityTypes.size() - 1)
	return {"id": String(player.id), "display_name": player.display_name,
		"position": int(player.position), "ability_index": ability_index,
		"stats": _stats_to_data(player.stats)}


func _stats_to_data(stats: PlayerStats) -> Dictionary:
	var values: Dictionary = {}
	for stat: int in Stats.Stat.values():
		values[str(stat)] = stats.value_of(stat)
	return values


func _stats_from_data(data: Dictionary) -> PlayerStats:
	var stats := PlayerStats.new()
	for stat: int in Stats.Stat.values():
		stats.set_value(stat, int(data.get(str(stat), Stats.NEUTRAL)))
	return stats


func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_directory, slot + 1]


func _set_appearance(player_index: int, appearance: Dictionary) -> void:
	if player_index < 0 or player_index >= appearance_overrides.size():
		return
	appearance_overrides[player_index] = appearance.duplicate(true)
	if player_index < Appearances.STARTER_COUNT:
		for field: String in appearance:
			starter_appearances.set_id(player_index, field, str(appearance[field]))


func _find_player(player_id: String) -> Player:
	for player: Player in roster + bench:
		if String(player.id) == player_id:
			return player
	return null


func _valid_appearance_value(field: String, id: String) -> bool:
	return Appearances.Catalog.FIELDS.has(field) \
		and starter_appearances.catalog.options.get(field, {}).has(id)
