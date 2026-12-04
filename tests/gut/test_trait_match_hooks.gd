extends GutTest


func test_stoic_ignores_negative_field_goal_state_and_free_throw_pressure() -> void:
	var stoic := _player_with_trait(&"stoic")
	var shot := Play.new()
	shot.make_chance = 0.8
	var deck := _deck([shot])
	var game := GameState.new([stoic], deck, 1, 7, null, [], false, 1, [], true)
	game.opponent_score = 1
	assert_almost_eq(game.preview_call(0, stoic).make_chance, 0.8, 0.0001)
	assert_eq(game.get_pressure_penalty(stoic), 0.0)
	stoic.traits.clear()
	assert_almost_eq(game.preview_call(0, stoic).make_chance, 0.75, 0.0001)
	assert_eq(game.get_pressure_penalty(stoic), 0.05)


func test_gunner_penalizes_defended_non_shooting_calls_and_doubles_turnover_risk() -> void:
	var gunner := _player_with_trait(&"gunner")
	var teammate := Player.new()
	var defender := Player.new()
	var helper := Player.new()
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	var setup_game := GameState.new([gunner, teammate], _deck([setup]), 1, 8,
		null, [defender], false, 1, [], true)
	var setup_preview := setup_game.preview_call(0, gunner, null, defender)
	assert_almost_eq(setup_preview.turnover_chance, 0.1, 0.0001)
	assert_true("Gunner: −10 percentage points on non-shooting plays" in setup_preview.trait_effect_notes)

	var shot := Play.new()
	shot.make_chance = 0.5
	var shot_game := GameState.new([gunner, teammate], _deck([shot]), 1, 8,
		null, [defender, helper], false, 1, [], true)
	assert_eq(shot_game.preview_call(0, gunner, null, defender).turnover_chance, 0.0,
		"A normal matched defender is not a double team")
	shot_game.possession_context.set_defensive_read(helper, teammate)
	assert_almost_eq(shot_game.preview_call(0, gunner, null, defender).turnover_chance,
		0.1, 0.0001, "A distinct matched and helping defender double the ball handler")


func test_enforcer_authored_foul_limit_controls_benching_threshold() -> void:
	var enforcer := _player_with_trait(&"enforcer")
	var game := GameState.new([enforcer], _deck([]), 1, 8, null, [], false, 1, [], true)
	for _foul in range(4):
		game._charge_personal_foul(enforcer)
	assert_true(game.can_player_enter(enforcer), "Enforcer's authored limit is five")
	game._charge_personal_foul(enforcer)
	assert_true(game.is_player_disqualified(enforcer), "The normal fifth-foul disqualification remains")
	assert_false(game.can_player_enter(enforcer))


func test_showman_flashy_make_reads_team_heat_effect_and_miss_hands_off_transition() -> void:
	var showman := _player_with_trait(&"showman")
	var flashy := Play.new()
	flashy.make_chance = 1.0
	flashy.tags = [&"flashy"]
	var make_game := GameState.new([showman], _deck([flashy]), 1, 6,
		null, [], false, 1, [], true)
	assert_eq(make_game.call_play(0, showman), GameState.PlayResult.MAKE)
	assert_eq(make_game.get_team_heat(GameState.Side.PLAYER), 1)

	var motivated_showman := _player_with_trait(&"showman")
	var motivated_game := GameState.new([motivated_showman], _deck([flashy]), 1, 6,
		null, [], false, 1, [], true, StringName(CoachCatalog.MOTIVATOR))
	assert_eq(motivated_game.call_play(0, motivated_showman), GameState.PlayResult.MAKE)
	assert_eq(motivated_game.get_team_heat(GameState.Side.PLAYER), 1,
		"Showman and Motivator triggers still award one point per made shot")

	var miss := Play.new()
	miss.make_chance = 0.0
	miss.tags = [&"flashy"]
	var control := Player.new()
	var control_cleaner := GlassCleaner.new()
	control_cleaner.rebound_chance = 1.0
	control.ability = control_cleaner
	var opponent := Player.new()
	var control_game := GameState.new([control], _deck([miss]), 1, 19,
		null, [opponent], false, 1, [], true)
	assert_eq(control_game.call_play(0, control, null, opponent), GameState.PlayResult.REBOUND,
		"Without Showman, the guaranteed offensive rebound retains the possession")

	var showman_cleaner := GlassCleaner.new()
	showman_cleaner.rebound_chance = 1.0
	showman.ability = showman_cleaner
	var miss_game := GameState.new([showman], _deck([miss]), 1, 19,
		null, [opponent], false, 1, [], true)
	assert_eq(miss_game.call_play(0, showman, null, opponent), GameState.PlayResult.MISS)
	assert_eq(miss_game.active_side, GameState.Side.OPPONENT)
	assert_true(miss_game.possession_context.transition_available,
		"The failed flashy play hands the opponent a live fast break")


func test_trait_unlocked_special_is_in_campaign_deck_and_can_be_called() -> void:
	var showman := _player_with_trait(&"showman")
	var game := AlphaMatch.start([showman, Player.new()], 8, false, [], true)
	var highlight := SpecialPlayCatalog.find_play(&"highlight_reel")
	var deck_has_unlock := false
	for play: Play in game.deck:
		deck_has_unlock = deck_has_unlock or play.id == highlight.id
	assert_true(deck_has_unlock,
		"The campaign match entry point inserts the trait-unlocked card")
	game._draw_piles[GameState.Side.PLAYER].push_front(highlight)
	game.resolve_end_possession()
	while game.active_side == GameState.Side.OPPONENT and not game.is_final:
		game.step_opponent()
	var special_index := -1
	for index: int in game.hand.size():
		if game.hand[index].id == &"highlight_reel":
			special_index = index
	assert_gte(special_index, 0, "Showman's unlocked play enters the campaign match deck")
	var selected: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.hand_index == special_index and offer.special_variant == &"alley_oop":
			selected = offer
	assert_not_null(selected, "Highlight Reel requires and offers an explicit distinct receiver.")
	var outcome := game.resolve_offer(selected)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_eq(outcome.events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(outcome.events[0].play_id, &"highlight_reel")


func _player_with_trait(trait_id: StringName) -> Player:
	var player := Player.new()
	player.traits = [TraitRules.find_trait(trait_id)]
	return player


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck
