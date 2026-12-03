extends GutTest

const Coaches := preload("res://scripts/coach_catalog.gd")
const MatchScene := preload("res://scenes/full_court_match.tscn")
const Alpha := preload("res://scripts/alpha_match.gd")
const SpecialPlays := preload("res://scripts/special_play_catalog.gd")


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _game_with_coach(coach_id: StringName, cards: Array[Play], bench: Array[Player] = []) -> GameState:
	var roster: Array[Player] = []
	var opponents: Array[Player] = []
	for position: int in 5:
		var player := Player.new()
		player.position = Player.Position.values()[position]
		roster.append(player)
		var opponent := Player.new()
		opponent.position = Player.Position.values()[position]
		opponents.append(opponent)
	return GameState.new(
		roster, _deck(cards), 5, 2, _deck(cards), opponents, false, 4, bench, true, coach_id,
	)


func _play_seeded_match(coach_id: StringName) -> GameState:
	var game := Alpha.start([], 8192, true, [], true, coach_id)
	var steps := 0
	while not game.is_final and steps < 300:
		if game.active_side == GameState.Side.PLAYER:
			var offers := game.get_legal_call_offers()
			if offers.is_empty():
				game.resolve_end_possession()
			else:
				game.resolve_offer(offers[0])
		else:
			game.step_opponent()
		steps += 1
	return game


func test_math_guy_reduces_three_point_call_cost_for_the_home_team() -> void:
	var three := Play.new()
	three.id = &"coach_test_three"
	three.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	three.call_cost = 2
	var standard := _game_with_coach(&"", [three])
	var math_guy := _game_with_coach(StringName(Coaches.MATH_GUY), [three])
	assert_eq(standard.preview_call(0, standard.roster[0]).effective_cost, 2)
	assert_eq(math_guy.preview_call(0, math_guy.roster[0]).effective_cost, 1)


func test_math_guy_discounts_the_three_point_instant_offense_variant() -> void:
	var instant := SpecialPlays.find_play(&"instant_offense")
	var game := _game_with_coach(StringName(Coaches.MATH_GUY), [instant])
	var spark_plug := game.roster[0]
	spark_plug.traits = [TraitRules.find_trait(&"spark_plug")]
	game._instant_offense_available[spark_plug] = true
	var three_offer: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.special_variant == &"three":
			three_offer = offer
	assert_not_null(three_offer)
	assert_eq(three_offer.preview.points, 3)
	assert_eq(three_offer.preview.shot_stat, PlayerStats.Stat.THREE_POINT_SHOT)
	assert_eq(three_offer.cost, maxi(instant.call_cost - 1, 0))


func test_film_room_draws_one_extra_home_card_but_default_hand_stays_five() -> void:
	var cards: Array[Play] = []
	for index: int in 8:
		var play := Play.new()
		play.id = StringName("film_room_%d" % index)
		cards.append(play)
	var standard := _game_with_coach(&"", cards)
	var film_room := _game_with_coach(StringName(Coaches.FILM_ROOM), cards)
	assert_eq(standard.hand.size(), GameState.HAND_SIZE)
	assert_eq(film_room.hand.size(), GameState.HAND_SIZE + 1)


func test_paired_seeded_matches_with_and_without_film_room_reach_the_buzzer() -> void:
	var standard := _play_seeded_match(&"")
	var film_room := _play_seeded_match(StringName(Coaches.FILM_ROOM))
	assert_true(standard.is_final)
	assert_true(film_room.is_final)
	assert_lte(standard.player_score, 200)
	assert_lte(film_room.player_score, 200)
	assert_lte(standard.opponent_score, 200)
	assert_lte(film_room.opponent_score, 200)


func test_next_man_up_doubles_bench_recovery_and_refreshes_a_full_quarter_rest() -> void:
	var reserve := Player.new()
	reserve.position = Player.Position.PF
	var standard_reserve := Player.new()
	standard_reserve.position = Player.Position.PF
	var standard := _game_with_coach(&"", [], [standard_reserve])
	var standard_condition: GameState.PlayerCondition = standard._bench_conditions[standard_reserve]
	standard_condition.exhaustion = 5
	standard.recover_bench_exhaustion()
	assert_eq(standard_condition.exhaustion, 4)

	var game := _game_with_coach(StringName(Coaches.NEXT_MAN_UP), [], [reserve])
	var condition: GameState.PlayerCondition = game._bench_conditions[reserve]
	condition.exhaustion = 5
	game.recover_bench_exhaustion()
	assert_eq(condition.exhaustion, 3)

	condition.exhaustion = 5
	game._remaining_possessions = 11
	var events: Array[GameState.PossessionEvent] = []
	game._finish_possession(events, GameState.EndReason.COACH_ENDED)
	assert_eq(game.quarter, 4)
	assert_eq(condition.exhaustion, 0)

	var overtime_reserve := Player.new()
	overtime_reserve.position = Player.Position.C
	var tied := _game_with_coach(StringName(Coaches.NEXT_MAN_UP), [], [overtime_reserve])
	tied._bench_conditions[overtime_reserve].exhaustion = 5
	tied._remaining_possessions = 1
	tied.player_score = 70
	tied.opponent_score = 70
	var overtime_events: Array[GameState.PossessionEvent] = []
	tied._finish_possession(overtime_events, GameState.EndReason.COACH_ENDED)
	assert_true(tied.is_overtime)
	assert_eq(tied.quarter, 5)
	assert_eq(tied._bench_conditions[overtime_reserve].exhaustion, 0)


func test_next_man_up_does_not_count_quarter_break_substitutions_as_played() -> void:
	var first_reserve := Player.new()
	var second_reserve := Player.new()
	var game := _game_with_coach(
		StringName(Coaches.NEXT_MAN_UP), [], [first_reserve, second_reserve],
	)
	var roster := TeamRoster.new(game)
	roster.open_between_quarters()
	assert_true(roster.substitute(0, 0))
	assert_false(game._quarter_played_players.has(first_reserve))
	roster.close_window()
	assert_true(game.exchange_roster_players(1, 0))
	assert_true(game._quarter_played_players.has(game.roster[1]))


func test_campaign_match_keeps_the_selected_coach_and_shows_its_effect() -> void:
	var match_view := MatchScene.instantiate()
	match_view.campaign_mode = true
	match_view.campaign_coach_id = StringName(Coaches.FILM_ROOM)
	add_child_autofree(match_view)
	await get_tree().process_frame
	assert_eq(match_view.game.coach_id, StringName(Coaches.FILM_ROOM))
	var info: Label = match_view.get_node("%CoachInfo")
	assert_true(info.visible)
	assert_true(info.text.contains("The Film Room"))
	assert_true(info.text.contains("Extra Draw"))
	assert_true(info.tooltip_text.contains("additional play"))
