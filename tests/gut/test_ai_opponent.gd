extends GutTest


func _make_game(opponent_cards: Array[Play], player_card: Play = null) -> GameState:
	var player_deck := Deck.new()
	player_deck.plays = [player_card if player_card != null else Play.new()]
	var opponent_deck := Deck.new()
	opponent_deck.plays = opponent_cards
	var opponent := Player.new()
	opponent.exhaustion_make_penalty = 0.0
	return GameState.new(
		[], player_deck, 2, 0, opponent_deck, [opponent],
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
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(_opponent_plays_called(game), 0)
	var events := game.step_opponent()
	assert_eq(events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(events[0].play_id, &"baseline_reverse")
	assert_eq(events[0].actor, game.opponent_roster[0])
	assert_eq(events[0].defender, game.roster[0])
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_gt(_opponent_plays_called(game), 0)
	assert_eq(game.step_opponent(), [])


func test_opponent_calls_setup_then_scores_with_the_same_call_discount() -> void:
	var heat_check := Play.new()
	heat_check.is_heat_check = true
	var two_call_shot := Play.new()
	two_call_shot.call_cost = 2
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.call_cost = 2
	var game := _make_game([heat_check, setup, two_call_shot, Play.new()])
	var shooter := game.opponent_roster[0]
	shooter.ability = FloorGeneral.new()
	var events := game.resolve_end_possession()

	assert_eq(events.size(), 9)
	assert_eq(events[2].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(events[2].side, GameState.Side.OPPONENT)
	assert_eq(events[4].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(events[6].kind, GameState.EventKind.SHOT_MADE)
	assert_eq(events[6].actor, shooter)
	assert_eq(events[6].points, 2)
	assert_eq(events[8].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(events[8].side, GameState.Side.PLAYER)
	assert_eq(game.opponent_score, 2)
	assert_eq(game.get_player_heat(shooter, GameState.Side.OPPONENT), 1)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.player_score, 0)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_opponent_relinquishes_after_setup_when_the_rest_are_unaffordable() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.call_cost = 2
	var two_call_shot := Play.new()
	two_call_shot.call_cost = 2
	var game := _make_game([setup, two_call_shot])
	var rng_before := game._rng.state
	var events := game.resolve_end_possession()

	assert_eq(events[4].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(events[5].kind, GameState.EventKind.TURNOVER)
	assert_eq(events[5].reason, GameState.EndReason.NO_LEGAL_CALL)
	assert_eq(game.opponent_score, 0)
	assert_eq(game._rng.state, rng_before)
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


func test_opponent_relinquishes_at_its_two_call_limit() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	var game := _make_game([setup, setup, Play.new()])
	var events := game.resolve_end_possession()
	assert_eq(events[7].kind, GameState.EventKind.TURNOVER)
	assert_eq(events[7].reason, GameState.EndReason.AI_CALL_LIMIT)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.opponent_score, 0)
	assert_eq(game.active_side, GameState.Side.PLAYER)


func test_opponent_keeps_an_offensive_rebound_and_spends_the_remaining_call() -> void:
	var miss := Play.new()
	miss.make_chance = 0.0
	miss.call_cost = 2
	var shot := Play.new()
	var game := _make_game([miss, shot])
	var rebounder := game.opponent_roster[0]
	var ability := GlassCleaner.new()
	ability.rebound_chance = 1.0
	rebounder.ability = ability
	var events := game.resolve_end_possession()

	assert_eq(events.size(), 10)
	assert_eq(events[4].kind, GameState.EventKind.SHOT_MISSED)
	assert_eq(events[5].kind, GameState.EventKind.REBOUND)
	assert_eq(events[5].side, GameState.Side.OPPONENT)
	assert_eq(events[5].ball_handler, rebounder)
	assert_eq(events[5].possession_number, events[7].possession_number)
	assert_eq(events[7].kind, GameState.EventKind.SHOT_MADE)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.possession_number, 2)
	assert_eq(game.opponent_score, 2)


func test_defensive_boards_advance_the_loop_once_and_finish_at_the_buzzer() -> void:
	var missed_shot := Play.new()
	missed_shot.make_chance = 0.0
	var game := _make_game([missed_shot, Play.new()], missed_shot)

	var outcome := game.resolve_call(0)
	assert_eq(outcome.result, GameState.PlayResult.MISS)
	assert_eq(outcome.events.size(), 10)
	assert_eq(outcome.events[2].kind, GameState.EventKind.REBOUND)
	assert_eq(outcome.events[2].side, GameState.Side.OPPONENT)
	assert_eq(outcome.events[2].actor, game.opponent_roster[0])
	assert_eq(outcome.events[4].ball_handler, game.opponent_roster[0])
	assert_eq(outcome.events[7].kind, GameState.EventKind.REBOUND)
	assert_eq(outcome.events[7].side, GameState.Side.PLAYER)
	assert_eq(outcome.events[9].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.hand, [missed_shot])
	assert_eq(game.opponent_score, 0)
	assert_eq(_opponent_plays_called(game), 1)
	assert_false(game.is_final)

	var final_outcome := game.resolve_call(0)
	assert_eq(final_outcome.result, GameState.PlayResult.MISS)
	assert_eq(final_outcome.events.back().kind, GameState.EventKind.BUZZER)
	assert_true(game.is_final)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.play_calls, 0)


func test_seeded_alpha_match_reaches_the_buzzer_at_eight_possessions_each() -> void:
	var game := AlphaMatch.start([], 0)
	var replay := AlphaMatch.start([], 0)
	for possession in range(1, GameState.DEFAULT_POSSESSIONS_PER_SIDE + 1):
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.PLAYER)
		var opponent_plays_before := _opponent_plays_called(game)
		var hand_index := 0
		while hand_index < game.hand.size():
			if game.preview_call(hand_index).reason == PlayContext.IllegalReason.NONE:
				break
			hand_index += 1
		var result := game.call_play(hand_index)
		assert_eq(result, replay.call_play(hand_index))
		assert_ne(result, GameState.PlayResult.ILLEGAL)
		if not game.is_final and game.possession_number == possession:
			game.end_possession()
			replay.end_possession()
		assert_eq(game.player_score, replay.player_score)
		assert_eq(game.opponent_score, replay.opponent_score)
		assert_between(
			_opponent_plays_called(game) - opponent_plays_before, 1, GameState.MAX_OPPONENT_PLAYS,
		)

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
