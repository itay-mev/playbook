extends GutTest


func _make_deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func test_public_shot_resolution_applies_the_shooter_gain_once_and_preview_is_pure() -> void:
	var player := Player.new()
	player.exhaustion_per_play = 1
	player.stats = PlayerStats.new()
	player.stats.stamina = 0
	var play := Play.new()
	play.make_chance = 1.0
	var game := GameState.new([player], _make_deck([play]), 1, 0)
	var fatigue_rng_before := game._exhaustion_rng.state
	var preview := game.preview_call(0, player)
	assert_false(preview.attempted_field_goal)
	assert_eq(game.get_player_exhaustion(player), 0)
	assert_eq(game._exhaustion_rng.state, fatigue_rng_before)
	var outcome := game.resolve_call(0, player)
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	assert_true(outcome.events[1].kind == GameState.EventKind.SHOT_MADE)
	assert_eq(game.get_player_exhaustion(player), 1, "The resolved shooter gains exactly one authored pip.")
	assert_almost_eq(game._play_exhaustion_chance(false, true, player), 0.5, 0.0001)
	assert_almost_eq(game._play_exhaustion_chance(true, true, player), 1.0, 0.0001)


func test_scoring_caps_heat_and_player_condition_is_local_to_the_game() -> void:
	var shooter := Player.new()
	shooter.heat_cap = 2
	shooter.exhaustion_per_play = 2
	shooter.exhaustion_make_penalty = 0.0
	shooter.stats = PlayerStats.new()
	shooter.stats.stamina = 0
	var teammate := Player.new()
	teammate.exhaustion_per_play = 0
	teammate.stats = PlayerStats.new()
	teammate.stats.stamina = 0
	var shot := Play.new()
	var game := GameState.new([shooter, teammate], _make_deck([shot, shot, shot]))
	var other_game := GameState.new([shooter, teammate], _make_deck([shot]))

	for shot_index in range(3):
		assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
		assert_eq(game.get_player_heat(shooter), mini(shot_index + 1, 2))
		assert_eq(game.call_play(0), GameState.PlayResult.MAKE)

	assert_eq(game.get_player_heat(shooter), 2)
	assert_gt(game.get_player_exhaustion(shooter), 0)
	assert_eq(game.get_player_heat(teammate), 0)
	assert_eq(game.get_player_exhaustion(teammate), 0)
	assert_eq(other_game.get_player_heat(shooter), 0)
	assert_eq(other_game.get_player_exhaustion(shooter), 0)


func test_repeated_use_reduces_make_chance_and_a_miss_adds_only_exhaustion() -> void:
	var shooter := Player.new()
	shooter.exhaustion_make_penalty = 1.0
	shooter.stats = PlayerStats.new()
	shooter.stats.stamina = 0
	var teammate := Player.new()
	teammate.exhaustion_per_play = 0
	var shot := Play.new()
	var game := GameState.new([shooter, teammate], _make_deck([shot, shot, shot]))

	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	game.end_possession()
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MISS)
	game.end_possession()
	assert_eq(game.call_play(0, teammate), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(shooter), 1)
	assert_eq(game.get_player_exhaustion(shooter), 3,
		"An attempted miss still uses the shooter's full gain chance.")
	assert_eq(game.get_player_heat(teammate), 1)
	assert_eq(game.get_player_exhaustion(teammate), 0)


func test_heat_check_requires_the_named_roster_player_to_be_full() -> void:
	var shooter := Player.new()
	shooter.heat_cap = 1
	shooter.exhaustion_make_penalty = 0.0
	var teammate := Player.new()
	var outsider := Player.new()
	var shot := Play.new()
	shot.tags = [&"shot"]
	var heat_check := Play.new()
	heat_check.is_heat_check = true
	heat_check.points = 3
	var game := GameState.new([shooter, teammate], _make_deck([shot, heat_check]))

	assert_eq(game.call_play(1, shooter), GameState.PlayResult.ILLEGAL)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, [shot, heat_check])
	assert_eq(game.get_player_exhaustion(shooter), 0)
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	game.end_possession()
	var index := game.hand.find(heat_check)
	assert_eq(game.call_play(index), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(index, teammate), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(index, outsider), GameState.PlayResult.ILLEGAL)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, [shot, heat_check])
	assert_eq(game.player_score, 2)
	assert_eq(game.get_player_exhaustion(teammate), 0)
	assert_false(game.previous_play_has_tag(&"shot"))

	assert_eq(game.call_play(index, shooter), GameState.PlayResult.MAKE)
	assert_eq(game.play_calls, 3)
	assert_eq(game.player_score, 5)
	assert_eq(game.get_player_heat(shooter), 1)
	assert_eq(game.get_player_exhaustion(shooter), 2)
	assert_eq(game.call_play(game.hand.find(heat_check), shooter), GameState.PlayResult.ILLEGAL)
	game.end_possession()
	assert_eq(game.play_calls, 3)
	assert_has(game.hand, heat_check)


func test_attempted_heat_checks_spend_full_heat_on_a_make_or_a_miss() -> void:
	var shooter := Player.new()
	shooter.heat_cap = 2
	shooter.exhaustion_make_penalty = 0.0
	var shot := Play.new()
	var made_check := Play.new()
	made_check.is_heat_check = true
	var missed_check := Play.new()
	missed_check.is_heat_check = true
	missed_check.make_chance = 0.0
	var deck := _make_deck([shot, shot, made_check, missed_check])
	var game := GameState.new([shooter], deck)
	var miss_game := GameState.new([shooter], deck)

	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	game.end_possession()
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	game.end_possession()
	assert_eq(game.call_play(game.hand.find(made_check), shooter), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(shooter), 1)

	assert_eq(miss_game.call_play(0, shooter), GameState.PlayResult.MAKE)
	miss_game.end_possession()
	assert_eq(miss_game.call_play(0, shooter), GameState.PlayResult.MAKE)
	miss_game.end_possession()
	assert_eq(miss_game.call_play(miss_game.hand.find(missed_check), shooter), GameState.PlayResult.MISS)
	assert_eq(miss_game.get_player_heat(shooter), 0)
	assert_eq(miss_game.get_player_exhaustion(shooter), 3)
	assert_eq(miss_game.player_score, 4)
