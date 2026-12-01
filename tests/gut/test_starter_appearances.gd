extends GutTest

const Appearances := preload("res://scripts/starter_appearances.gd")
const Catalog := preload("res://scripts/player_appearance_catalog.gd")

const EXPECTED_IDS := {
	"skin": ["alabaster", "peach", "golden", "copper", "umber", "deep"],
	"hair": ["shaved", "crop", "fade", "curls", "coils", "braids"],
	"hair_color": ["ink", "espresso", "chestnut", "copper", "gold", "platinum", "silver", "violet"],
	"build": ["lean", "balanced", "broad"],
	"socks": ["no_show", "ankle", "crew", "striped"],
	"shoes": ["team", "ivory", "graphite", "amber", "mint", "sky", "rose", "violet"],
}


func test_stable_catalog_ids_and_defaults() -> void:
	var appearances := Appearances.new()
	var catalog := appearances.catalog
	for field: String in Catalog.FIELDS:
		for id: String in EXPECTED_IDS[field]:
			assert_has(catalog.options[field], id)
			assert_eq(catalog.resolve(field, id), id)
			assert_false(catalog.options[field][id][0].is_empty())
		assert_has(catalog.options[field], catalog.defaults[field])
		for starter: int in Appearances.STARTER_COUNT:
			assert_eq(appearances.get_id(starter, field), catalog.starter_defaults[starter][field])


func test_starters_edit_independently_and_reset_only_the_selected_starter() -> void:
	var appearances := Appearances.new()
	var original_hair: Array[String] = []
	for starter: int in Appearances.STARTER_COUNT:
		original_hair.append(appearances.get_id(starter, "hair"))
		appearances.set_id(starter, "shoes", EXPECTED_IDS["shoes"][starter])
		appearances.set_id(starter, "hair", "coils")
	for starter: int in Appearances.STARTER_COUNT:
		assert_eq(appearances.get_id(starter, "shoes"), EXPECTED_IDS["shoes"][starter])
		assert_eq(appearances.get_id(starter, "hair"), "coils")
	appearances.reset(2)
	assert_eq(appearances.get_id(2, "shoes"), "amber")
	assert_eq(appearances.get_id(2, "hair"), original_hair[2])
	assert_eq(appearances.get_id(1, "hair"), "coils")
	assert_eq(appearances.get_id(3, "shoes"), "amber")
	assert_eq(Appearances.new().get_id(1, "hair"), original_hair[1])


func test_missing_choice_falls_back_to_starter_then_catalog_default() -> void:
	var catalog := Appearances.new().catalog.duplicate(true) as Catalog
	catalog.starter_defaults = [{"hair": "braids"}, {"hair": "removed_default"}]
	var appearances := Appearances.new(catalog)
	appearances.set_id(0, "hair", "removed_choice")
	appearances.set_id(1, "hair", "removed_choice")
	assert_eq(appearances.get_id(0, "hair"), "braids")
	assert_eq(appearances.get_id(1, "hair"), "crop")
	assert_eq(appearances.get_id(4, "hair"), "crop")
	catalog.defaults["hair"] = "removed_default"
	assert_eq(appearances.get_id(4, "hair"), "shaved")
	appearances.set_id(0, "hair", "shaved")
	appearances.set_id(0, "hair_color", "platinum")
	assert_eq(appearances.get_id(0, "hair"), "shaved")
	assert_eq(appearances.get_id(0, "hair_color"), "platinum")


func test_catalog_masks_fit_shared_layer_slots() -> void:
	var catalog := Appearances.new().catalog
	for id: String in catalog.options["hair"]:
		var rows: PackedStringArray = catalog.value("hair", id)
		assert_lte(rows.size(), 7)
		for row: String in rows:
			assert_eq(row.length(), 12)
	for id: String in catalog.options["socks"]:
		var rows: PackedStringArray = catalog.value("socks", id)
		assert_lte(rows.size(), 3)
		for row: String in rows:
			assert_eq(row.length(), 4)
	for id: String in catalog.options["build"]:
		var rows: PackedInt32Array = catalog.value("build", id)
		assert_eq(rows.size(), 7)
		for chest_row: int in range(1, 6):
			assert_lte(rows[chest_row], 4, "Leave space for the two-digit jersey overlay")
