extends GutTest


const EXPECTED_CARD_IDS: Array[StringName] = [
	&"bully_ball", &"poster_attempt", &"ice_in_his_veins", &"captains_huddle",
	&"hero_ball", &"audible", &"quarterback", &"second_chance", &"workhorse",
	&"highlight_reel", &"dagger", &"instant_offense",
]


func test_catalog_defines_all_fifteen_specials_and_keeps_reaction_and_passive_distinct() -> void:
	var plays := SpecialPlayCatalog.all_defined_specials()
	assert_eq(plays.size(), 15)
	var ids: Array[StringName] = []
	for play: Play in plays:
		ids.append(play.id)
	assert_eq(ids.size(), ids.duplicate().size())
	assert_ne(SpecialPlayCatalog.find_play(&"logo_three"), null)
	assert_eq(SpecialPlayCatalog.find_play(&"hard_foul").special_mode, "reaction")
	assert_eq(SpecialPlayCatalog.find_play(&"intimidator").special_mode, "passive")
	for play_id: StringName in EXPECTED_CARD_IDS:
		assert_eq(SpecialPlayCatalog.find_play(play_id).special_mode, "card", str(play_id))


func test_roster_unlocks_add_one_card_per_unique_special_and_preserve_logo_three() -> void:
	var hot_headed := Player.new()
	hot_headed.traits = [TraitRules.find_trait(&"hot_headed")]
	var deck := Deck.new()
	var logo := load("res://resources/plays/logo_three.tres") as Play
	deck.plays = [logo]
	var unlocked := SpecialPlayCatalog.plays_unlocked_by([hot_headed, hot_headed], deck.plays)
	assert_eq(unlocked.size(), 2)
	assert_eq(unlocked[0].id, &"bully_ball")
	assert_eq(unlocked[1].id, &"poster_attempt")

	var gunner := Player.new()
	gunner.traits = [TraitRules.find_trait(&"gunner")]
	var gunner_unlock := SpecialPlayCatalog.plays_unlocked_by([gunner], deck.plays)
	assert_true(gunner_unlock.is_empty(), "Gunner access must reuse the authored Logo Three copy.")


func test_unlocked_card_requires_the_named_trait_to_be_present_on_resolved_role() -> void:
	var hot_headed := Player.new()
	hot_headed.traits = [TraitRules.find_trait(&"hot_headed")]
	var ordinary := Player.new()
	var play := SpecialPlayCatalog.find_play(&"poster_attempt")
	var context := PlayContext.new(play)
	context.actor = ordinary
	context.shooter = hot_headed
	assert_true(TraitRules.is_play_eligible_for_context(context))
	context.shooter = ordinary
	assert_false(TraitRules.is_play_eligible_for_context(context))
