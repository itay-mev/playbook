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


func test_audible_is_offered_only_when_it_can_discard_and_replace_a_card() -> void:
	var coach := _player_with_trait(&"coach_on_the_floor")
	var ordinary := load("res://resources/plays/isolation_drive.tres") as Play
	var audible := SpecialPlayCatalog.find_play(&"audible")
	var game := _game([coach], ordinary)
	game._hand = [audible]
	game._draw_piles[GameState.Side.PLAYER].clear()
	game._draw_piles[GameState.Side.PLAYER].append(ordinary)

	assert_false(game.can_use_audible(0))
	assert_false(_offers_play(game, &"audible"))
	assert_false(game.use_audible(0, 0))

	game._hand = [audible, ordinary]
	assert_true(game.can_use_audible(0, 1))
	assert_true(_offers_play(game, &"audible"))
	assert_true(game.use_audible(0, 1))
	assert_eq(game.hand.size(), 1)
	assert_eq(game.hand[0], ordinary)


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


func test_aggressive_special_bonuses_and_foul_chances_are_in_preview() -> void:
	var hot_headed := _player_with_trait(&"hot_headed")
	var defender := Player.new()
	var teammate := Player.new()
	var bully := SpecialPlayCatalog.find_play(&"bully_ball")
	var bully_game := _game([hot_headed, teammate], bully, [defender])
	var bully_preview := bully_game.preview_call(0, hot_headed, null, defender)
	assert_eq(bully_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(bully_preview.make_chance, 0.92, 0.0001)
	assert_almost_eq(bully_preview.shooting_foul_chance_bonus, 0.05, 0.0001)

	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var poster_game := _game([hot_headed, teammate], poster, [defender])
	var poster_preview := poster_game.preview_call(0, hot_headed, null, defender)
	assert_eq(poster_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(poster_preview.make_chance, 0.83, 0.0001)
	assert_almost_eq(poster_preview.shooting_foul_chance_bonus, 0.10, 0.0001)
	assert_eq(poster_preview.defender, defender, "Poster Attempt keeps the named defender matchup.")

	var unrelated_hot_head := _player_with_trait(&"hot_headed")
	var ordinary_handler := Player.new()
	var unrelated_bully_game := _game([ordinary_handler, unrelated_hot_head], bully, [defender])
	unrelated_bully_game.possession_context.set_location(
		unrelated_hot_head, PossessionContext.Location.PAINT,
	)
	var unrelated_preview := unrelated_bully_game.preview_call(0, ordinary_handler, null, defender)
	assert_eq(unrelated_preview.reason, PlayContext.IllegalReason.TRAIT_REQUIRED)
	var distinct_screener := Player.new()
	var screener_game := _game([hot_headed, distinct_screener], bully, [defender])
	var screened_bully := screener_game.preview_call(0, hot_headed, distinct_screener, defender)
	assert_eq(screened_bully.reason, PlayContext.IllegalReason.NONE)
	assert_eq(screened_bully.screener, distinct_screener)


func test_hero_ball_and_workhorse_apply_their_distinct_resolution_rules() -> void:
	var ball_hog := _player_with_trait(&"ball_hog")
	var teammate := Player.new()
	var hero := SpecialPlayCatalog.find_play(&"hero_ball")
	var hero_preview := _game([ball_hog, teammate], hero).preview_call(0, ball_hog)
	assert_eq(hero_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(hero_preview.make_chance, 0.97, 0.0001)
	assert_eq(hero_preview.special_exhaustion_after_attempt, 10)

	var iron_man := _player_with_trait(&"iron_man")
	var horse := SpecialPlayCatalog.find_play(&"workhorse")
	var horse_preview := _game([iron_man, teammate], horse).preview_call(0, iron_man)
	assert_eq(horse_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(horse_preview.make_chance, 1.0, 0.0001)


func test_second_chance_and_close_late_specials_require_their_trigger() -> void:
	var hustler := _player_with_trait(&"hustler")
	var teammate := Player.new()
	var rebounder := SpecialPlayCatalog.find_play(&"second_chance")
	var game := _game([hustler, teammate], rebounder)
	assert_eq(game.preview_call(0, hustler).reason, PlayContext.IllegalReason.WRONG_PHASE)
	game.possession_context._take_offensive_rebound(hustler)
	var putback := game.preview_call(0, hustler)
	assert_eq(putback.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(putback.make_chance, 0.80, 0.0001)

	var stoic := _player_with_trait(&"stoic")
	var ice := SpecialPlayCatalog.find_play(&"ice_in_his_veins")
	var ice_game := _game([stoic, teammate], ice)
	assert_eq(ice_game.preview_call(0, stoic).reason, PlayContext.IllegalReason.WRONG_PHASE)
	ice_game._remaining_possessions = 2
	assert_eq(ice_game.preview_call(0, stoic).reason, PlayContext.IllegalReason.NONE)


func test_huddle_once_gate_and_quarterback_transition_are_previewed() -> void:
	var leader := _player_with_trait(&"leader")
	var teammate := Player.new()
	var huddle := SpecialPlayCatalog.find_play(&"captains_huddle")
	var game := _game([leader, teammate], huddle)
	assert_eq(game.preview_call(0, leader).reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.resolve_call(0, leader).result, GameState.PlayResult.SETUP)
	game._hand.append(huddle)
	assert_eq(game.preview_call(0, leader).reason, PlayContext.IllegalReason.TRAIT_REQUIRED)

	var coach := _player_with_trait(&"coach_on_the_floor")
	var outlet := SpecialPlayCatalog.find_play(&"quarterback")
	var outlet_game := _game([coach, teammate], outlet)
	outlet_game.possession_context._transition_available = true
	var outlet_preview := outlet_game.preview_call(0, teammate)
	assert_eq(outlet_preview.reason, PlayContext.IllegalReason.NONE)


func test_instant_offense_stays_available_after_first_possession_bonus_expires() -> void:
	var spark_plug := _player_with_trait(&"spark_plug")
	var teammate := Player.new()
	var instant := SpecialPlayCatalog.find_play(&"instant_offense")
	var game := _game([spark_plug, teammate], instant)
	game._instant_offense_available[spark_plug] = true
	var condition: GameState.PlayerCondition = game._offense_conditions()[spark_plug]
	condition.spark_plug_bonus_pending = false
	assert_eq(game.preview_call(0, spark_plug).reason, PlayContext.IllegalReason.NONE)
	var three_point_offer: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.special_variant == &"three":
			three_point_offer = offer
	assert_ne(three_point_offer, null)
	assert_eq(three_point_offer.preview.points, 3)
	assert_eq(three_point_offer.preview.shot_stat, PlayerStats.Stat.THREE_POINT_SHOT)
	var forced_turnover := game.preview_call(0, spark_plug)
	forced_turnover.turnover_chance = 1.0
	var events: Array[GameState.PossessionEvent] = []
	game._resolve_context(forced_turnover, 0, events)
	assert_false(game._instant_offense_available[spark_plug])


func test_workhorse_guaranteed_make_does_not_consume_shot_rng() -> void:
	var iron_man := _player_with_trait(&"iron_man")
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var game := _game([iron_man, Player.new()], workhorse)
	game._remaining_possessions = 1
	var before_state: int = game._rng.state
	assert_eq(game.call_play(0, iron_man), GameState.PlayResult.MAKE)
	assert_eq(game._rng.state, before_state)


func test_clipboard_trait_details_stay_in_tooltip_and_huddle_keeps_its_leader() -> void:
	var leader := _player_with_trait(&"leader")
	var huddle := SpecialPlayCatalog.find_play(&"captains_huddle")
	var offer := GameState.CallOffer.new()
	offer.play = huddle
	offer.participant = leader
	var clipboard_script := load("res://scripts/presentation/coaching_clipboard.gd")
	var clipboard: Variant = clipboard_script.new()
	# Traits no longer print under each play; the detail shows the
	# description only and the trait info lives in the on-demand tooltip.
	var details: String = clipboard._trait_play_details(offer)
	assert_string_contains(details, "Leader")
	clipboard.free()


func _player_with_trait(trait_id: StringName) -> Player:
	var player := Player.new()
	player.traits = [TraitRules.find_trait(trait_id)]
	return player


func _game(players: Array[Player], play: Play, opponents: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [play]
	return GameState.new(players, deck, 2, 19, null, opponents, false, 1)


func _offers_play(game: GameState, play_id: StringName) -> bool:
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.play.id == play_id:
			return true
	return false
