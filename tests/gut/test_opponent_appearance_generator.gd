extends GutTest

const Generator := preload("res://scripts/opponent_appearance_generator.gd")
const Catalog := preload("res://scripts/player_appearance_catalog.gd")
const DEFAULT_CATALOG := preload("res://resources/player_appearance_catalog.tres")
const PLAYER_IDS: Array[String] = ["arc", "elbow", "corner", "wing", "rim"]
const VISIBLE_FIELDS: Array[String] = ["skin", "hair", "build", "socks", "shoes"]


func test_same_seed_team_and_player_produce_a_read_only_catalog_profile() -> void:
	var initial := Generator.generate(42, "visitors", "arc", DEFAULT_CATALOG)
	var repeated := Generator.generate(42, "visitors", "arc", DEFAULT_CATALOG)
	assert_eq(initial, repeated)
	assert_true(initial.is_read_only())
	assert_eq(initial.size(), Catalog.FIELDS.size())
	for field: String in Catalog.FIELDS:
		assert_has(DEFAULT_CATALOG.options[field], initial[field], field)


func test_seeds_and_team_ids_produce_visibly_distinct_lineups() -> void:
	var initial := _lineup(42, "visitors", PLAYER_IDS)
	var another_seed := _lineup(314, "visitors", PLAYER_IDS)
	var another_team := _lineup(42, "rivals", PLAYER_IDS)

	assert_gte(_count_visible_changes(initial, another_seed), PLAYER_IDS.size())
	assert_gte(_count_visible_changes(initial, another_team), PLAYER_IDS.size())
	assert_ne(initial["arc"], initial["wing"])


func test_player_mapping_and_sampling_survive_iteration_order_changes() -> void:
	var reversed_ids := PLAYER_IDS.duplicate()
	reversed_ids.reverse()
	assert_eq(_lineup(42, "visitors", PLAYER_IDS), _lineup(42, "visitors", reversed_ids))

	var catalog := DEFAULT_CATALOG.duplicate(true) as Catalog
	var reversed_hair_options: Dictionary = {}
	var hair_ids: Array = catalog.options["hair"].keys()
	hair_ids.reverse()
	for id: String in hair_ids:
		reversed_hair_options[id] = catalog.options["hair"][id]
	catalog.options["hair"] = reversed_hair_options
	assert_eq(
		Generator.generate(42, "visitors", "arc", DEFAULT_CATALOG),
		Generator.generate(42, "visitors", "arc", catalog),
	)


func test_removed_variants_use_available_options_and_empty_fields_use_the_empty_id() -> void:
	var catalog := DEFAULT_CATALOG.duplicate(true) as Catalog
	var initial := Generator.generate(42, "visitors", "arc", catalog)
	var remaining_hair: Dictionary = catalog.options["hair"]
	remaining_hair.erase(initial["hair"])
	catalog.options["shoes"] = {"team": catalog.options["shoes"]["team"]}
	catalog.options["build"] = {}
	catalog.options.erase("socks")
	var options_before_generation := catalog.options.duplicate(true)

	var changed := Generator.generate(42, "visitors", "arc", catalog)

	assert_ne(changed["hair"], initial["hair"])
	assert_has(remaining_hair, changed["hair"])
	assert_eq(changed["shoes"], "team")
	assert_eq(changed["build"], "")
	assert_eq(changed["socks"], "")
	assert_eq(changed["skin"], initial["skin"])
	assert_eq(catalog.options, options_before_generation)


func test_generation_does_not_advance_global_random_draws() -> void:
	seed(111)
	var expected := [randi(), randi(), randi()]
	seed(111)
	var actual := [randi()]
	_lineup(42, "visitors", PLAYER_IDS)
	actual.append(randi())
	actual.append(randi())
	randomize()

	assert_eq(actual, expected)


func _lineup(campaign_seed: int, team_id: String, player_ids: Array[String]) -> Dictionary:
	var profiles: Dictionary = {}
	for player_id: String in player_ids:
		profiles[player_id] = Generator.generate(campaign_seed, team_id, player_id, DEFAULT_CATALOG)
	return profiles


func _count_visible_changes(initial: Dictionary, another: Dictionary) -> int:
	var changed := 0
	for player_id: String in initial:
		for field: String in VISIBLE_FIELDS:
			if initial[player_id][field] != another[player_id][field]:
				changed += 1
	return changed
