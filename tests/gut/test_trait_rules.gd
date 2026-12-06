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
	for player_trait: PlayerTrait in traits:
		seen.append(player_trait.id)
		assert_ne(player_trait.display_name, "")
		assert_eq(player_trait.draft_copy, copies[player_trait.id])
		assert_ne(player_trait.upside_description, "")
		assert_ne(player_trait.drawback_description, "")
		assert_false(player_trait.upside_effects.is_empty())
		assert_false(player_trait.drawback_effects.is_empty())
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
	for player_trait: PlayerTrait in TraitRules.all_traits():
		assert_eq(player_trait.unlocked_play_ids, expected[player_trait.id], player_trait.display_name)
	assert_eq(TraitRules.all_special_play_names().size(), 15)
	for player_trait: PlayerTrait in TraitRules.all_traits():
		assert_eq(player_trait.unlocked_play_ids.size(), player_trait.unlocked_play_names.size(), player_trait.display_name)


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
	for player_trait: PlayerTrait in TraitRules.all_traits():
		_assert_effects(player_trait.upside_effects, expected[player_trait.id][0], player_trait.display_name + " upside")
		_assert_effects(player_trait.drawback_effects, expected[player_trait.id][1], player_trait.display_name + " drawback")


func _assert_effects(effects: Array[Dictionary], expected: Array, context: String) -> void:
	assert_eq(effects.size(), expected.size(), context)
	for index: int in expected.size():
		var effect := effects[index]
		var descriptor: Array = expected[index]
		assert_eq(effect.get("kind"), descriptor[0], context)
		assert_almost_eq(float(effect.get("value", -999.0)), descriptor[1], 0.0001, context)
		assert_eq(effect.get("trigger"), descriptor[2], context)


func test_unlock_and_effect_queries_are_additive_and_do_not_mutate_catalog() -> void:
	var player_trait := TraitRules.find_trait(&"hot_headed")
	var play := Play.new()
	play.id = &"poster_attempt"
	play.trait_unlock_ids = [&"hot_headed"]
	assert_true(TraitRules.unlocks_play(player_trait, play))
	assert_true(TraitRules.is_play_eligible([player_trait], play))
	assert_false(TraitRules.is_play_eligible([], play))
	assert_true(TraitRules.is_play_eligible([], Play.new()), "Unrestricted legacy plays remain usable.")

	var effects := TraitRules.effects_for_trigger([player_trait], &"aggressive_finish")
	assert_eq(effects.size(), 1)
	assert_eq(effects[0].get("kind"), &"make_bonus")
	assert_almost_eq(effects[0].get("value"), 0.15, 0.0001)
	effects[0]["value"] = 0.0
	assert_almost_eq(
		TraitRules.effects_for_trigger([player_trait], &"aggressive_finish")[0].get("value"), 0.15,
		0.0001, "Callers cannot mutate authored trait data through query results.",
	)


func test_play_unlock_checks_the_required_player_role_instead_of_any_teammate() -> void:
	var player_trait := TraitRules.find_trait(&"hot_headed")
	var play := Play.new()
	play.trait_unlock_ids = [&"hot_headed"]
	play.trait_unlock_role = &"shooter"
	var context := PlayContext.new(play)
	var carrier := Player.new()
	carrier.traits = [player_trait]
	context.actor = Player.new()
	context.shooter = carrier
	assert_true(TraitRules.is_play_eligible_for_context(context))
	play.trait_unlock_role = &"actor"
	assert_false(TraitRules.is_play_eligible_for_context(context))


func test_play_unlocks_are_additive_and_gate_the_same_game_preview_as_resolution() -> void:
	var hot_headed := TraitRules.find_trait(&"hot_headed")
	var spark_plug := TraitRules.find_trait(&"spark_plug")
	var shooter := Player.new()
	shooter.traits = [spark_plug]
	var other := Player.new()
	var play := Play.new()
	play.id = &"trait_locked_test_play"
	play.trait_unlock_ids = [&"hot_headed", &"spark_plug"]
	var deck := Deck.new()
	deck.plays = [play]
	var game := GameState.new([shooter, other], deck, 2, 1, null, [], false, 1)

	assert_eq(game.preview_call(0, shooter).reason, PlayContext.IllegalReason.NONE)
	play.trait_unlock_ids = [&"hot_headed"]
	assert_eq(game.preview_call(0, shooter).reason, PlayContext.IllegalReason.TRAIT_REQUIRED)
	assert_eq(game.resolve_call(0, shooter).result, GameState.PlayResult.ILLEGAL)
	shooter.traits = [hot_headed]
	assert_eq(game.preview_call(0, shooter).reason, PlayContext.IllegalReason.NONE)


func test_trait_make_bonuses_stack_with_existing_play_chance_without_traits_as_noop() -> void:
	var shooter := Player.new()
	var teammate := Player.new()
	var play := Play.new()
	play.make_chance = 0.4
	play.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	play.tags = [&"iso"]
	var deck := Deck.new()
	deck.plays = [play]
	var game := GameState.new([shooter, teammate], deck, 2, 2, null, [], false, 1)
	var baseline := game.preview_call(0, shooter).make_chance
	assert_almost_eq(baseline, 0.4, 0.0001, "Unassigned traits preserve the existing make chance.")
	shooter.traits = [TraitRules.find_trait(&"ball_hog"), TraitRules.find_trait(&"gunner")]
	var stacked := game.preview_call(0, shooter)
	assert_almost_eq(stacked.make_chance, baseline + 0.25, 0.0001)
	assert_eq(stacked.trait_effect_notes.size(), 2)


func test_trait_heat_and_exhaustion_rates_accumulate_fractionally() -> void:
	var iron_man := Player.new()
	iron_man.traits = [TraitRules.find_trait(&"iron_man")]
	var play := Play.new()
	play.resolution = Play.Resolution.SHOT
	play.make_chance = 1.0
	var deck := Deck.new()
	deck.plays = [play]
	var game := GameState.new([iron_man], deck, 2, 3, null, [], false, 1)
	var condition: GameState.PlayerCondition = game._player_conditions[iron_man]

	game._record_heat_gain(iron_man, condition, play, 1)
	assert_eq(game.get_player_heat(iron_man), 0)
	assert_almost_eq(condition.heat_fraction, 0.5, 0.0001)
	game._record_heat_gain(iron_man, condition, play, 1)
	assert_eq(game.get_player_heat(iron_man), 1)
	assert_almost_eq(condition.heat_fraction, 0.0, 0.0001)

	var hustler := Player.new()
	hustler.traits = [TraitRules.find_trait(&"hustler")]
	var hustler_game := _play_four_shots(hustler, play)
	var hustler_condition: GameState.PlayerCondition = hustler_game._player_conditions[hustler]
	assert_eq(hustler_game.get_player_exhaustion(hustler), 5)
	assert_almost_eq(hustler_condition.exhaustion_fraction, 0.0, 0.0001)

	var neutral := Player.new()
	var neutral_game := _play_four_shots(neutral, play)
	var neutral_condition: GameState.PlayerCondition = neutral_game._player_conditions[neutral]
	assert_eq(neutral_game.get_player_exhaustion(neutral), 4)
	assert_almost_eq(neutral_condition.exhaustion_fraction, 0.0, 0.0001)
	assert_eq(_play_four_shots(iron_man, play).get_player_exhaustion(iron_man), 2)


func _play_four_shots(player: Player, play: Play) -> GameState:
	player.stats = PlayerStats.new()
	player.stats.stamina = 0
	var deck := Deck.new()
	deck.plays = [play, play, play, play]
	var game := GameState.new([player], deck, 4, 4, null, [], false, 1)
	for attempt in range(4):
		assert_eq(game.call_play(0, player), GameState.PlayResult.MAKE)
		if attempt < 3:
			game.end_possession()
	return game


func test_spark_plug_substitution_bonus_expires_and_hustler_boosts_rebounds() -> void:
	var starter := Player.new()
	var teammate := Player.new()
	var spark_plug := Player.new()
	spark_plug.traits = [TraitRules.find_trait(&"spark_plug")]
	var play := Play.new()
	play.make_chance = 0.4
	var deck := Deck.new()
	deck.plays = [play]
	var game := GameState.new([starter, teammate], deck, 2, 6, null, [], false, 1, [spark_plug])
	assert_true(game.exchange_roster_players(0, 0))
	var spark_preview := game.preview_call(0, spark_plug)
	assert_almost_eq(spark_preview.make_chance, 0.55, 0.0001)
	game._clear_spark_plug_bonus_for_side(GameState.Side.PLAYER)
	assert_almost_eq(game.preview_call(0, spark_plug).make_chance, 0.4, 0.0001)

	var rebounder := Player.new()
	rebounder.traits = [TraitRules.find_trait(&"hustler")]
	var rebound_game := GameState.new([starter, rebounder], deck, 2, 7, null, [], false, 1)
	var rebound_preview := rebound_game.preview_call(0, starter)
	assert_eq(rebound_preview.offensive_rebounder, rebounder)
	assert_almost_eq(rebound_preview.rebound_chance, 0.15, 0.0001)
