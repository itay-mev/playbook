extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")


func test_fresh_game_has_one_timeout_in_the_first_quarter() -> void:
	var game := AlphaMatch.start([], 1, false)

	assert_eq(game.quarter, 1)
	assert_eq(game.timeouts_remaining(), 1)
	assert_true(game.can_call_timeout())


func test_timeout_can_be_called_once_per_quarter() -> void:
	var game := AlphaMatch.start([], 1, false)

	assert_true(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 0)
	assert_false(game.can_call_timeout())
	assert_false(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 0)


func test_timeout_rolls_80_percent_recovery_independently_for_each_starter() -> void:
	var saw_mixed_result := false
	for seed_value: int in range(1, 9):
		var game := AlphaMatch.start([], seed_value, false)
		var expected := RandomNumberGenerator.new()
		expected.state = game._rng.state
		var reserve := game.get_bench_roster()[0]
		game._bench_conditions[reserve].exhaustion = 2
		for starter: Player in game.roster:
			game._player_conditions[starter].exhaustion = 3

		assert_true(game.call_timeout())
		var recovered := game.get_last_timeout_recovery()
		var expected_starter_recoveries := 0
		for starter: Player in game.roster:
			var restored := int(expected.randf() < 0.8)
			expected_starter_recoveries += restored
			assert_eq(game.get_player_exhaustion(starter), 3 - restored)
			assert_eq(int(recovered.get(starter, 0)), restored)
		if expected_starter_recoveries > 0 and expected_starter_recoveries < game.roster.size():
			saw_mixed_result = true
		assert_eq(game.get_player_exhaustion(reserve), 1)
		assert_eq(int(recovered.get(reserve, 0)), 1)
	assert_true(saw_mixed_result)


func test_timeout_is_available_again_next_quarter_and_does_not_carry_over() -> void:
	var game := AlphaMatch.start([], 1, false)
	assert_true(game.call_timeout())
	for _possession: int in range(game.possessions_per_side_per_quarter * 2):
		game.resolve_end_possession()
	assert_eq(game.quarter, 2)
	assert_eq(game.timeouts_remaining(), 1)
	assert_true(game.can_call_timeout())

	# An unused timeout from the previous quarter does not stack.
	var fresh := AlphaMatch.start([], 1, false)
	for _possession: int in range(fresh.possessions_per_side_per_quarter * 2):
		fresh.resolve_end_possession()
	assert_eq(fresh.quarter, 2)
	assert_eq(fresh.timeouts_remaining(), 1)


func test_timeout_is_unavailable_once_the_match_is_final() -> void:
	var initial := AlphaMatch.start([], 1, false)
	var game := GameState.new(
		initial.roster, Deck.new(), 1, 0, null, initial.opponent_roster, false, 1, [],
	)
	# A tied game goes to overtime (#134), so lead before the final possessions.
	game.player_score = 2
	game.resolve_end_possession()
	game.resolve_end_possession()
	assert_true(game.is_final)
	assert_false(game.can_call_timeout())
	assert_false(game.call_timeout())


func test_timeout_window_allows_a_substitution_that_takes_effect() -> void:
	var game := AlphaMatch.start([], 1, false)
	var roster := TeamRoster.new(game)
	var starter := game.roster[0]
	var reserve := game.get_bench_roster()[0]

	assert_false(roster.substitute(0, 0))
	assert_true(game.call_timeout())
	roster.open_for_timeout()
	assert_true(roster.substitution_window_open)
	assert_true(roster.substitute(0, 0))
	assert_same(game.roster[0], reserve)
	assert_same(game.get_bench_roster()[0], starter)
	roster.close_window()
	assert_false(roster.substitution_window_open)
	assert_false(roster.substitute(0, 0))


func test_timeout_button_opens_the_panel_and_is_spent_afterwards() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)

	var button: Button = match_scene.get_node("%TimeoutButton")
	assert_true(button.visible)
	assert_eq(button.text, "Timeout (1 left)")
	assert_false(button.disabled)
	var game: GameState = match_scene.game
	var reserve := game.get_bench_roster()[0]
	game._bench_conditions[reserve].exhaustion = 1

	match_scene._on_timeout_pressed()
	assert_true(match_scene._roster_panel.is_open)
	assert_eq(match_scene._roster_panel._title_label.text, "Timeout · Roster")
	# Recovery now shows per player: the bench box carries its "-1 EXH" badge
	# (the old TimeoutRecovery summary label is gone — see #162).
	var bench: HFlowContainer = match_scene._roster_panel.get_node(
		"Frame/ContentScroll/Content/BenchScroll/BenchBoxes")
	assert_string_contains((bench.get_child(0) as RosterPanel.PlayerBox).text, "-1 EXH")
	assert_true(match_scene.team_roster.substitution_window_open)
	assert_eq(button.text, "Timeout (0 left)")
	assert_true(button.disabled)

	# Resume through the real Continue path, then a second timeout in the
	# same quarter is not available.
	match_scene.continue_after_timeout()
	assert_false(match_scene._roster_panel.is_open)
	assert_false(match_scene.team_roster.substitution_window_open)
	match_scene._on_timeout_pressed()
	assert_false(match_scene._roster_panel.is_open)
	assert_false(match_scene.team_roster.substitution_window_open)
