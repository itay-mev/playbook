extends GutTest


func _make_game(opponent_cards: Array[Play], player_card: Play = null) -> GameState:
	var player_deck := Deck.new()
	player_deck.plays = [player_card if player_card != null else Play.new()]
	var opponent_deck := Deck.new()
	opponent_deck.plays = opponent_cards
	return GameState.new(
		[], player_deck, 2, 0, opponent_deck, [Player.new()],
	)


func test_main_scene_starts_the_alpha_matchup() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	add_child_autofree(scene)
	var game: GameState = scene.game
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.hand[0].id, &"pick_and_roll")
	var positions: Array[Player.Position] = []
	for player in game.opponent_roster:
		positions.append(player.position)
	assert_eq(positions, Player.Position.values())

	game.end_possession()
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_gt(_opponent_plays_called(game), 0)


func test_opponent_calls_two_plays_using_the_same_call_discount_and_scoring_rules() -> void:
	var heat_check := Play.new()
	heat_check.is_heat_check = true
	var two_call_shot := Play.new()
	two_call_shot.call_cost = 2
	var game := _make_game([heat_check, two_call_shot, two_call_shot, Play.new()])
	var shooter := game.opponent_roster[0]
	shooter.ability = FloorGeneral.new()
	game.end_possession()

	assert_eq(game.opponent_score, 4)
	assert_eq(game.get_player_heat(shooter, GameState.Side.OPPONENT), 2)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.player_score, 0)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_opponent_stops_after_one_play_when_the_rest_are_unaffordable() -> void:
	var two_call_shot := Play.new()
	two_call_shot.call_cost = 2
	var game := _make_game([two_call_shot, two_call_shot])
	game.end_possession()

	assert_eq(game.opponent_score, 2)
	assert_eq(_opponent_plays_called(game), 1)
	assert_eq(game.active_side, GameState.Side.PLAYER)


func test_opponent_ends_empty_or_heat_locked_possessions() -> void:
	var heat_check := Play.new()
	heat_check.is_heat_check = true
	var empty := _make_game([])
	var locked := _make_game([null, heat_check])
	for game: GameState in [empty, locked]:
		game.end_possession()
		assert_eq(game.active_side, GameState.Side.PLAYER)
		assert_eq(game.opponent_score, 0)
		assert_eq(_opponent_plays_called(game), 0)
		assert_false(game.is_final)


func test_miss_that_ends_either_possession_advances_the_loop_once() -> void:
	var missed_shot := Play.new()
	missed_shot.make_chance = 0.0
	missed_shot.ends_possession_on_miss = true
	var game := _make_game([missed_shot, Play.new()], missed_shot)

	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.hand, [missed_shot])
	assert_eq(game.opponent_score, 0)
	assert_eq(_opponent_plays_called(game), 1)
	assert_false(game.is_final)

	assert_eq(game.call_play(0), GameState.PlayResult.MISS)
	assert_true(game.is_final)
	assert_eq(game.opponent_score, 0)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.play_calls, 0)


func test_seeded_alpha_match_reaches_the_buzzer_at_eight_possessions_each() -> void:
	var game := GameState.start_alpha_game([], 23)
	var replay := GameState.start_alpha_game([], 23)
	for _possession in range(GameState.DEFAULT_POSSESSIONS_PER_SIDE):
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.PLAYER)
		var opponent_plays_before := _opponent_plays_called(game)
		var ends_on_miss := game.hand[0].ends_possession_on_miss
		var result := game.call_play(0)
		assert_eq(result, replay.call_play(0))
		assert_ne(result, GameState.PlayResult.ILLEGAL)
		if not (ends_on_miss and result == GameState.PlayResult.MISS):
			game.end_possession()
			replay.end_possession()
		assert_eq(game.player_score, replay.player_score)
		assert_eq(game.opponent_score, replay.opponent_score)
		assert_between(_opponent_plays_called(game) - opponent_plays_before, 1, 2)

	assert_true(game.is_final)
	assert_true(replay.is_final)
	assert_gt(game.opponent_score, 0)
	assert_eq(game.play_calls, 0)
	assert_eq(game.hand, [])


func _opponent_plays_called(game: GameState) -> int:
	var plays_called := 0
	for player in game.opponent_roster:
		plays_called += game.get_player_exhaustion(player, GameState.Side.OPPONENT)
	return plays_called
