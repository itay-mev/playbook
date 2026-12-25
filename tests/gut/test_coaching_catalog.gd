extends GutTest

const Catalog := preload("res://scripts/coaching_catalog.gd")


func test_opening_pool_and_extra_copies() -> void:
	var data := Catalog.read()
	assert_false(data.is_empty())
	if data.is_empty():
		return
	assert_eq(data.cards.size(), 28)
	assert_eq(data.coaches.size(), 5)
	assert_eq(data.tendencies.size(), 5)
	assert_eq(data.base_deck, [
		"zone_3_2", "pressure_man", "pressure_man_press", "pick_and_roll", "isolation",
		"space_and_pace", "reset", "weak_link", "switch_on", "three_and_d",
	])
	var deck: Array = data.base_deck + data.coaches.kyro_austin.grants
	assert_eq(deck.count("pick_and_roll"), 2)
	assert_eq(deck.size(), 12)
	assert_eq(data.coaches.jozef_seweryn.name, "Józef Seweryn")
	assert_eq(data.coaches.jozef_seweryn.grants, ["paint_bullies"])
	var kinds := {}
	var tags := {}
	for card: Dictionary in data.cards.values():
		kinds[card.kind] = kinds.get(card.kind, 0) + 1
		for tag in card.tags:
			tags[tag] = tags.get(tag, 0) + 1
	assert_eq(kinds, {"offense": 8, "defense": 11, "assignment": 5, "adjustment": 4})
	assert_eq(tags.zone, 5)
	assert_eq(tags.press, 4)


func test_copy_tracks_values_and_exposes_precise_mechanic_spans() -> void:
	var data := Catalog.read()
	for section in ["cards", "coaches", "tendencies"]:
		for record: Dictionary in data[section].values():
			var copy := Catalog.describe(record)
			assert_false(copy.text.contains("{"))
			assert_false(copy.text.contains("["))
			for span in copy.spans:
				assert_eq(copy.text.substr(span.start, span.length), span.term)
	var record: Dictionary = data.cards.the_box
	record.name = "Stay Close"
	record["values"].defense = 8
	record.description = "Guard their scorer. {+defense} [Defense] for {possessions} trips."
	assert_eq(Catalog.validate(data), "")
	assert_eq(Catalog.describe(record).text, "Guard their scorer. +8 Defense for 3 trips.")
	assert_eq(Catalog.describe(data.tendencies.locker_room_issues).text, "All players get -1 Passing.")
	assert_eq(Catalog.read().cards.the_box.name, "The Box")


func test_reject_bad_references_targets_costs_and_unresolvable_copy() -> void:
	var original := Catalog.read()
	for change in [
		["coaches", "ike_joel", "grants", ["glue"]],
		["cards", "switch_on", "targets", ["ally", "opponent"]],
		["cards", "the_box", "cost", 1.5],
		["cards", "reset", "stoppage_discount", 3],
		["cards", "reset", "draw", 11],
		["cards", "reset", "description", "Draw two cards."],
		["cards", "weak_link", "values", {"driving": 5, "strength": "5"}],
		["cards", "pressure_man", "tags", ["screen"]],
		["cards", "paint_bullies", "description", "[color]paint[/color]"],
		["cards", "paint_bullies", "description", "{missing} [Rebound]"],
		["cards", "paint_bullies", "description", "[Rebound"],
		["tendencies", "glue", "cost", 1],
	]:
		var data: Dictionary = original.duplicate(true)
		data[change[0]][change[1]][change[2]] = change[3]
		assert_ne(Catalog.validate(data), "", str(change))
	original.cards.glue = original.cards.pressure_man
	assert_ne(Catalog.validate(original), "")
	assert_ne(Catalog.validate(null), "")
