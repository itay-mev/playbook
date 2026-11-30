extends GutTest


func _make_deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func test_possession_draws_five_and_recycles_played_and_unused_cards() -> void:
	var cards: Array[Play] = []
	for index in range(7):
		var play := Play.new()
		play.id = StringName("play_%d" % index)
		cards.append(play)

	var game := GameState.new([], _make_deck(cards))
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, cards.slice(0, 5))
	assert_eq(game.call_play(1), GameState.PlayResult.MAKE)
	game.end_possession()

	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.hand, cards.slice(0, 5))
	assert_eq(game.play_calls, 3)
	game.end_possession()

	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.hand, [cards[5], cards[6], cards[1], cards[0], cards[2]])
	assert_eq(game.play_calls, 3)


func test_short_and_empty_decks_start_playable_possessions() -> void:
	var play := Play.new()
	var game := GameState.new([], _make_deck([play, play]), 2, 0, _make_deck([]))
	assert_eq(game.hand, [play, play])
	assert_eq(game.call_play(1), GameState.PlayResult.MAKE)
	assert_eq(game.hand, [play])
	game.end_possession()

	assert_eq(game.hand, [])
	assert_eq(game.play_calls, 3)
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	game.end_possession()

	assert_eq(game.hand, [play, play])
	assert_eq(game.play_calls, 3)


func test_play_spends_calls_and_only_a_make_scores_for_the_active_side() -> void:
	var make := Play.new()
	make.call_cost = 2
	make.points = 3
	var miss := Play.new()
	miss.make_chance = 0.0
	var game := GameState.new([], _make_deck([make, miss]))

	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
	assert_eq(game.play_calls, 1)
	assert_eq(game.hand, [miss])
	assert_eq(game.player_score, 3)
	assert_eq(game.opponent_score, 0)

	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_eq(game.hand, [])
	assert_eq(game.play_calls, 0)
	assert_eq(game.player_score, 3)

	game.end_possession()
	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
	assert_eq(game.player_score, 3)
	assert_eq(game.opponent_score, 3)


func test_illegal_plays_preserve_hand_calls_scores_and_previous_tags() -> void:
	var setup := Play.new()
	setup.tags = [&"screen"]
	var expensive := Play.new()
	expensive.call_cost = 3
	var game := GameState.new([], _make_deck([setup, expensive]))
	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)

	assert_eq(game.call_play(-1), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(1), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	assert_eq(game.hand, [expensive])
	assert_eq(game.play_calls, 2)
	assert_eq(game.player_score, 2)
	assert_eq(game.opponent_score, 0)
	assert_true(game.previous_play_has_tag(&"screen"))


func test_follow_up_uses_the_preceding_play_and_resets_at_side_change() -> void:
	var setup := Play.new()
	setup.make_chance = 0.0
	setup.tags = [&"screen"]
	var follow_up := Play.new()
	follow_up.make_chance = 0.0
	follow_up.previous_play_tag = &"screen"
	follow_up.chain_make_bonus = 1.0
	var game := GameState.new([], _make_deck([setup, follow_up, setup]))

	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
	assert_eq(game.player_score, 2)
	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_true(game.previous_play_has_tag(&"screen"))

	game.end_possession()
	assert_false(game.previous_play_has_tag(&"screen"))
	assert_eq(game.call_play(1), GameState.PlayResult.MISS)
	assert_eq(game.opponent_score, 0)


func test_follow_up_does_not_use_a_tag_from_two_plays_ago() -> void:
	var setup := Play.new()
	setup.tags = [&"screen"]
	var interruption := Play.new()
	interruption.make_chance = 0.0
	var follow_up := Play.new()
	follow_up.make_chance = 0.0
	follow_up.previous_play_tag = &"screen"
	follow_up.chain_make_bonus = 1.0
	var game := GameState.new([], _make_deck([setup, interruption, follow_up]))

	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_false(game.previous_play_has_tag(&"screen"))
	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_eq(game.player_score, 2)


func test_seeded_games_resolve_same_sequence_of_non_certain_shots() -> void:
	var play := Play.new()
	play.make_chance = 0.5
	var deck := _make_deck([play, play, play])
	var first := GameState.new([], deck, 2, 23)
	var second := GameState.new([], deck, 2, 23)
	var results: Array[GameState.PlayResult] = []

	for possession in range(4):
		for index in range(3):
			assert_eq(first.call_play(-1), GameState.PlayResult.ILLEGAL)
			var result := first.call_play(0)
			results.append(result)
			assert_eq(result, second.call_play(0))
		first.end_possession()
		second.end_possession()

	assert_true(GameState.PlayResult.MAKE in results)
	assert_true(GameState.PlayResult.MISS in results)


func test_buzzer_finalizes_after_the_configured_possessions() -> void:
	var play := Play.new()
	play.tags = [&"screen"]
	var game := GameState.new([], _make_deck([play, play]), 2)
	var sides := [
		GameState.Side.PLAYER,
		GameState.Side.OPPONENT,
		GameState.Side.PLAYER,
		GameState.Side.OPPONENT,
	]

	for side in sides:
		assert_false(game.is_final)
		assert_eq(game.active_side, side)
		assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
		game.end_possession()

	assert_true(game.is_final)
	assert_eq(game.hand, [])
	assert_eq(game.play_calls, 0)
	assert_false(game.previous_play_has_tag(&"screen"))
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	game.end_possession()
	game.player_score = 99
	game.opponent_score = 99
	assert_eq(game.player_score, 4)
	assert_eq(game.opponent_score, 4)


func test_default_game_gives_eight_possessions_to_each_side() -> void:
	var game := GameState.new([], _make_deck([]))
	for round_number in range(8):
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.PLAYER)
		game.end_possession()
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.OPPONENT)
		game.end_possession()

	assert_true(game.is_final)
