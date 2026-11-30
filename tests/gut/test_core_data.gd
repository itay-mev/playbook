extends GutTest


func test_play_exposes_identity_and_limits_call_cost() -> void:
	var play := Play.new()
	play.id = &"pick_and_roll"
	play.display_name = "Pick and Roll"
	assert_eq(play.id, &"pick_and_roll")
	assert_eq(play.display_name, "Pick and Roll")
	assert_eq(play.call_cost, 1)

	play.call_cost = 2
	assert_eq(play.call_cost, 2)
	play.call_cost = 3
	assert_eq(play.call_cost, 3)
	play.call_cost = 4
	assert_eq(play.call_cost, 3)
	play.call_cost = 0
	assert_eq(play.call_cost, 1)


func test_player_exposes_identity_and_basketball_positions() -> void:
	var player := Player.new()
	player.id = &"starter"
	player.display_name = "Starter"
	assert_eq(player.id, &"starter")
	assert_eq(player.display_name, "Starter")
	assert_eq(Player.Position.keys(), ["PG", "SG", "SF", "PF", "C"])

	player.position = Player.Position.C
	assert_eq(player.position, Player.Position.C)


func test_deck_preserves_order_and_duplicate_plays() -> void:
	var first := Play.new()
	var second := Play.new()
	var deck := Deck.new()
	deck.plays = [first, second, first]

	assert_true(deck.plays.is_typed())
	assert_eq(deck.plays, [first, second, first])


func test_game_state_starts_with_zero_scores_and_snapshots() -> void:
	var starter := Player.new()
	var play := Play.new()
	var roster: Array[Player] = [starter]
	var deck := Deck.new()
	deck.plays = [play, play]
	var game := GameState.new(roster, deck)

	assert_eq(game.player_score, 0)
	assert_eq(game.opponent_score, 0)
	roster.clear()
	deck.plays.clear()
	assert_eq(game.roster, [starter])
	assert_eq(game.deck, [play, play])


func test_game_state_edits_leave_inputs_and_another_game_unchanged() -> void:
	var starter := Player.new()
	var first := Play.new()
	var second := Play.new()
	var roster: Array[Player] = [starter]
	var deck := Deck.new()
	deck.plays = [first, second, first]
	var game := GameState.new(roster, deck)
	var other_game := GameState.new(roster, deck)

	game.roster.clear()
	game.deck.remove_at(0)
	game.player_score = 2
	game.opponent_score = 3

	assert_eq(game.deck, [second, first])
	assert_eq(roster, [starter])
	assert_eq(deck.plays, [first, second, first])
	assert_eq(other_game.roster, [starter])
	assert_eq(other_game.deck, [first, second, first])
	assert_eq(other_game.player_score, 0)
	assert_eq(other_game.opponent_score, 0)
