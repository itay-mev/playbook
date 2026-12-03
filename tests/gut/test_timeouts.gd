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


func test_timeout_rests_exhausted_players() -> void:
	var game := AlphaMatch.start([], 1, false)
	var starter := game.roster[0]
	var reserve := game.get_bench_roster()[0]
	game._player_conditions[starter].exhaustion = 3
	game._bench_conditions[reserve].exhaustion = 2

	assert_true(game.call_timeout())
	assert_eq(game.get_player_exhaustion(starter), 2)
	assert_eq(game.get_player_exhaustion(reserve), 1)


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

	match_scene._on_timeout_pressed()
	assert_true(match_scene._roster_panel.is_open)
	assert_eq(match_scene._roster_panel._title_label.text, "Timeout · Roster")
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
