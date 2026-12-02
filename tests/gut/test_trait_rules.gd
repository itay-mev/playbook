extends GutTest


const EXPECTED_IDS: Array[StringName] = [
	&"hot_headed", &"stoic", &"leader", &"ball_hog", &"coach_on_the_floor",
	&"hustler", &"gunner", &"iron_man", &"showman", &"enforcer",
	&"silent_assassin", &"spark_plug",
]


func test_catalog_has_all_baseline_traits_with_required_copy_and_both_sides() -> void:
	var traits := TraitRules.all_traits()
	assert_eq(traits.size(), 12)
	var copies := {
		&"hot_headed": "Plays angry. Finishes angry. Fouls angry.",
		&"stoic": "Nothing rattles him. Nothing fires him up either.",
		&"leader": "Makes everyone around him better.",
		&"ball_hog": "Give him the ball and get out of the way.",
		&"coach_on_the_floor": "Sees the play before it happens.",
		&"hustler": "First to every loose ball.",
		&"gunner": "If he can see the rim, he's shooting.",
		&"iron_man": "Plays every minute. Never gets tired. Never gets hot.",
		&"showman": "Every play is a poster waiting to happen.",
		&"enforcer": "Nobody scores easy on his watch.",
		&"silent_assassin": "Quiet all game. Loud at the buzzer.",
		&"spark_plug": "Changes the game the second he checks in.",
	}
	var seen: Array[StringName] = []
	for trait: PlayerTrait in traits:
		seen.append(trait.id)
		assert_ne(trait.display_name, "")
		assert_eq(trait.draft_copy, copies[trait.id])
		assert_ne(trait.upside_description, "")
		assert_ne(trait.drawback_description, "")
		assert_false(trait.upside_effects.is_empty())
		assert_false(trait.drawback_effects.is_empty())
	assert_eq(seen, EXPECTED_IDS)


func test_trait_catalog_names_and_special_play_unlock_counts_match_issue() -> void:
	var expected := {
		&"hot_headed": [&"bully_ball", &"poster_attempt"],
		&"stoic": [&"ice_in_his_veins"],
		&"leader": [&"captains_huddle"],
		&"ball_hog": [&"hero_ball"],
		&"coach_on_the_floor": [&"audible", &"quarterback"],
		&"hustler": [&"second_chance"],
		&"gunner": [&"logo_three_unlocked"],
		&"iron_man": [&"workhorse"],
		&"showman": [&"highlight_reel"],
		&"enforcer": [&"hard_foul", &"intimidator"],
		&"silent_assassin": [&"dagger"],
		&"spark_plug": [&"instant_offense"],
	}
	for trait: PlayerTrait in TraitRules.all_traits():
		assert_eq(trait.unlocked_play_ids, expected[trait.id], trait.display_name)
	assert_eq(TraitRules.all_special_play_names().size(), 15)
	for trait: PlayerTrait in TraitRules.all_traits():
		assert_eq(trait.unlocked_play_ids.size(), trait.unlocked_play_names.size(), trait.display_name)


func test_every_catalogued_trait_has_the_authored_upside_and_drawback_numbers() -> void:
	var expected := {
		&"hot_headed": [[[&"make_bonus", 0.15, &"aggressive_finish"]],
			[[&"foul_chance_multiplier", 2.0, &"foul_check"]]],
		&"stoic": [[[&"ignore_negative_state", 1.0, &"play_effectiveness"],
			[&"ignore_pressure", 1.0, &"free_throw"]],
			[[&"heat_gain_multiplier", 0.5, &"heat_gain"]]],
		&"leader": [[[&"make_bonus", 0.05, &"teammate_play"]],
			[[&"exhaustion_multiplier", 1.25, &"exhaustion_gain"]]],
		&"ball_hog": [[[&"make_bonus", 0.15, &"iso_through_player"],
			[&"heat_gain_bonus", 1.0, &"score"]],
			[[&"chain_bonus_multiplier", 0.0, &"pass_chain_through_player"],
			[&"turnover_bonus", 0.1, &"pass_chain_through_player"]]],
		&"coach_on_the_floor": [[[&"swap_card_once", 1.0, &"audible"]],
			[[&"make_penalty", -0.1, &"own_scoring"]]],
		&"hustler": [[[&"rebound_bonus", 0.15, &"rebound_chance"]],
			[[&"exhaustion_multiplier", 1.25, &"exhaustion_gain"]]],
		&"gunner": [[[&"make_bonus", 0.1, &"three_point_shot"],
			[&"ignore_deep_three_penalty", 1.0, &"deep_three"]],
			[[&"make_penalty", -0.1, &"non_shooting_play"],
			[&"turnover_bonus", 0.1, &"doubled"]]],
		&"iron_man": [[[&"exhaustion_multiplier", 0.5, &"exhaustion_gain"]],
			[[&"heat_gain_multiplier", 0.5, &"heat_gain"]]],
		&"showman": [[[&"heat_gain_multiplier", 2.0, &"flashy_play"],
			[&"team_heat_gain", 1.0, &"flashy_make"]],
			[[&"turnover_chance_multiplier", 2.0, &"flashy_play"],
			[&"opponent_transition", 1.0, &"flashy_miss"]]],
		&"enforcer": [[[&"make_penalty", -0.15, &"matched_scoring_play"]],
			[[&"foul_chance_multiplier", 2.0, &"foul_check"],
			[&"foul_limit", 5.0, &"foul_trouble"]]],
		&"silent_assassin": [[[&"make_bonus", 0.15, &"late_close_game_shot"]],
			[[&"make_penalty", -0.1, &"first_quarter"],
			[&"heat_gain_multiplier", 0.5, &"early_heat_gain"]]],
		&"spark_plug": [[[&"make_bonus", 0.15, &"first_possession_after_substitution"]],
			[[&"exhaustion_multiplier", 1.25, &"starter_exhaustion_gain"]]],
	}
	for trait: PlayerTrait in TraitRules.all_traits():
		_assert_effects(trait.upside_effects, expected[trait.id][0], trait.display_name + " upside")
		_assert_effects(trait.drawback_effects, expected[trait.id][1], trait.display_name + " drawback")


func _assert_effects(effects: Array[Dictionary], expected: Array, context: String) -> void:
	assert_eq(effects.size(), expected.size(), context)
	for index: int in expected.size():
		var effect := effects[index]
		var descriptor: Array = expected[index]
		assert_eq(effect.get("kind"), descriptor[0], context)
		assert_almost_eq(float(effect.get("value", -999.0)), descriptor[1], 0.0001, context)
		assert_eq(effect.get("trigger"), descriptor[2], context)


func test_unlock_and_effect_queries_are_additive_and_do_not_mutate_catalog() -> void:
	var trait := TraitRules.find_trait(&"hot_headed")
	var play := Play.new()
	play.id = &"poster_attempt"
	play.trait_unlock_ids = [&"hot_headed"]
	assert_true(TraitRules.unlocks_play(trait, play))
	assert_true(TraitRules.is_play_eligible([trait], play))
	assert_false(TraitRules.is_play_eligible([], play))
	assert_true(TraitRules.is_play_eligible([], Play.new()), "Unrestricted legacy plays remain usable.")

	var effects := TraitRules.effects_for_trigger([trait], &"aggressive_finish")
	assert_eq(effects.size(), 1)
	assert_eq(effects[0].get("kind"), &"make_bonus")
	assert_almost_eq(effects[0].get("value"), 0.15, 0.0001)
	effects[0]["value"] = 0.0
	assert_almost_eq(
		TraitRules.effects_for_trigger([trait], &"aggressive_finish")[0].get("value"), 0.15,
		0.0001, "Callers cannot mutate authored trait data through query results.",
	)


func test_play_unlock_checks_the_required_player_role_instead_of_any_teammate() -> void:
	var trait := TraitRules.find_trait(&"hot_headed")
	var play := Play.new()
	play.trait_unlock_ids = [&"hot_headed"]
	play.trait_unlock_role = &"shooter"
	var context := PlayContext.new(play)
	var carrier := Player.new()
	carrier.traits = [trait]
	context.actor = Player.new()
	context.shooter = carrier
	assert_true(TraitRules.is_play_eligible_for_context(context))
	play.trait_unlock_role = &"actor"
	assert_false(TraitRules.is_play_eligible_for_context(context))
