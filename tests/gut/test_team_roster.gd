extends GutTest


func test_default_alpha_roster_has_five_starters_and_five_bench_players() -> void:
	var game := AlphaMatch.start([], 1, false)

	assert_eq(game.roster.size(), 5)
	assert_eq(game.get_bench_roster().size(), 5)
	for player: Player in game.roster:
		assert_false(player in game.get_bench_roster())


func test_substitution_is_gated_and_preserves_player_condition_while_bench_recovers() -> void:
	var game := AlphaMatch.start([], 1, false)
	var roster := TeamRoster.new(game)
	var starter := game.roster[0]
	var reserve := game.get_bench_roster()[0]
	game._player_conditions[starter].exhaustion = 3
	game._bench_conditions[reserve].exhaustion = 2

	assert_false(roster.substitute(0, 0))
	roster.open_between_quarters()
	assert_true(roster.substitution_window_open)
	assert_eq(game.get_player_exhaustion(reserve), 1)
	assert_true(roster.substitute(0, 0))
	assert_same(game.roster[0], reserve)
	assert_same(game.get_bench_roster()[0], starter)
	assert_eq(game.get_player_exhaustion(reserve), 1)
	assert_eq(game.get_player_exhaustion(starter), 3)

	roster.close_window()
	assert_false(roster.substitution_window_open)
	assert_same(game.ball_handler, game.roster[0])
	assert_false(roster.substitute(0, 0))


func test_bench_roster_caps_at_five_and_skips_active_or_duplicate_players() -> void:
	var base := AlphaMatch.start([], 1, false)
	var candidates: Array[Player] = [base.roster[0]]
	var duplicate := Player.new()
	candidates.append(duplicate)
	candidates.append(duplicate)
	for index in 6:
		candidates.append(Player.new())
	var game := GameState.new(base.roster, Deck.new(), 1, 1, null, [], false, 1, candidates)

	assert_eq(game.get_bench_roster().size(), 5)
	assert_false(base.roster[0] in game.get_bench_roster())
	assert_eq(game.get_bench_roster().count(duplicate), 1)
