extends GutTest


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _kinds(events: Array[GameState.PossessionEvent]) -> Array[GameState.EventKind]:
	var kinds: Array[GameState.EventKind] = []
	for event in events:
		kinds.append(event.kind)
	return kinds


func test_possession_draws_five_and_recycles_played_and_unused_cards() -> void:
	var cards: Array[Play] = []
	for index in range(7):
		var play := Play.new()
		play.id = StringName("play_%d" % index)
		cards.append(play)

	var game := GameState.new([], _deck(cards))
	assert_eq(game.hand, cards.slice(0, 5))
	assert_eq(game.call_play(1), GameState.PlayResult.MAKE)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.hand, cards.slice(0, 5))
	assert_eq(game.play_calls, 3)
	game.end_possession()

	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.hand, [cards[5], cards[6], cards[1], cards[0], cards[2]])
	assert_eq(game.play_calls, 3)


func test_made_shot_awards_actual_points_and_heat_then_hands_over_once() -> void:
	var scorer := Player.new()
	var shot := Play.new()
	shot.id = &"three"
	shot.points = 3
	var other_shot := Play.new()
	var game := GameState.new([scorer], _deck([shot, shot]), 2, 0, _deck([other_shot]))
	var outcome := game.resolve_call(0, scorer)

	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	assert_eq(_kinds(outcome.events), [
		GameState.EventKind.CALL_ACCEPTED, GameState.EventKind.SHOT_MADE,
		GameState.EventKind.POSSESSION_ENDED, GameState.EventKind.POSSESSION_STARTED,
	])
	assert_eq(outcome.events[1].play_id, &"three")
	assert_eq(outcome.events[1].actor, scorer)
	assert_eq(outcome.events[1].points, 3)
	assert_eq(game.player_score, 3)
	assert_eq(game.get_player_heat(scorer), 1)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.hand, [other_shot])
	assert_eq(game.call_play(0, scorer), GameState.PlayResult.ILLEGAL)
	assert_eq(game.player_score, 3)


func test_setup_and_rejected_calls_do_not_advance_the_seeded_rng() -> void:
	var setup := Play.new()
	setup.id = &"screen"
	setup.resolution = Play.Resolution.SETUP
	setup.tags = [&"screen"]
	var expensive := Play.new()
	expensive.call_cost = 3
	var shot := Play.new()
	shot.make_chance = 0.5
	var shooter := Player.new()
	var outsider := Player.new()
	var game := GameState.new([shooter], _deck([setup, expensive, shot]), 2, 7)
	var control := GameState.new([shooter], _deck([shot]), 2, 7)
	var rng_before := game._rng.state

	var outcome := game.resolve_call(0)
	assert_eq(outcome.result, GameState.PlayResult.SETUP)
	assert_eq(_kinds(outcome.events), [
		GameState.EventKind.CALL_ACCEPTED, GameState.EventKind.SETUP_RESOLVED,
	])
	assert_eq(game._rng.state, rng_before)
	for invalid in [
		game.resolve_call(-1), game.resolve_call(2), game.resolve_call(0, shooter),
		game.resolve_call(1, outsider),
	]:
		assert_eq(invalid.result, GameState.PlayResult.ILLEGAL)
		assert_eq(invalid.events, [])
	assert_eq(game._rng.state, rng_before)
	assert_eq(game.hand, [expensive, shot])
	assert_eq(game.play_calls, 2)
	assert_eq(game.player_score, 0)
	assert_eq(game.get_player_heat(shooter), 0)
	assert_eq(game.get_player_exhaustion(shooter), 0)
	assert_eq(game.ball_handler, shooter)
	assert_true(game.previous_play_has_tag(&"screen"))
	assert_eq(game.call_play(1, shooter), control.call_play(0, shooter))
	assert_eq(game._rng.state, control._rng.state)


func test_follow_up_uses_only_the_preceding_call_and_resets_at_side_change() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.tags = [&"screen"]
	var interruption := Play.new()
	interruption.resolution = Play.Resolution.SETUP
	var follow_up := Play.new()
	follow_up.make_chance = 0.0
	follow_up.previous_play_tag = &"screen"
	follow_up.chain_make_bonus = 1.0
	var deck := _deck([setup, interruption, follow_up])
	var game := GameState.new([], deck)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.call_play(1), GameState.PlayResult.MAKE)
	assert_eq(game.player_score, 2)
	assert_false(game.previous_play_has_tag(&"screen"))
	assert_eq(game.call_play(2), GameState.PlayResult.MISS)
	assert_eq(game.opponent_score, 0)

	var interrupted := GameState.new([], deck)
	assert_eq(interrupted.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(interrupted.call_play(0), GameState.PlayResult.SETUP)
	assert_false(interrupted.previous_play_has_tag(&"screen"))
	assert_eq(interrupted.call_play(0), GameState.PlayResult.MISS)
	assert_eq(interrupted.player_score, 0)


func test_buzzer_finalizes_the_last_shot_without_starting_another_possession() -> void:
	var shot := Play.new()
	var game := GameState.new([], _deck([shot]), 2)
	var sides := [
		GameState.Side.PLAYER, GameState.Side.OPPONENT,
		GameState.Side.PLAYER, GameState.Side.OPPONENT,
	]

	for index in range(sides.size()):
		assert_false(game.is_final)
		assert_eq(game.active_side, sides[index])
		var outcome := game.resolve_call(0)
		assert_eq(outcome.result, GameState.PlayResult.MAKE)
		# A tied game goes to overtime (#134), so break the tie before the last shot.
		if index == 2:
			game.player_score = 6
		var last := outcome.events.back() as GameState.PossessionEvent
		assert_eq(last.kind, (
			GameState.EventKind.BUZZER if index == 3 else GameState.EventKind.POSSESSION_STARTED
		))

	assert_true(game.is_final)
	assert_eq(game.hand, [])
	assert_eq(game.play_calls, 0)
	assert_null(game.ball_handler)
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	assert_eq(game.resolve_end_possession(), [])
	game.player_score = 99
	game.opponent_score = 99
	assert_eq(game.player_score, 6)
	assert_eq(game.opponent_score, 4)


func test_unaffordable_hand_relinquishes_without_a_final_shot_or_refill() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	var expensive := Play.new()
	expensive.call_cost = 3
	var game := GameState.new([], _deck([setup, expensive]), 1, 0, _deck([]))
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	var rng_before := game._rng.state
	var events := game.resolve_end_possession()
	assert_eq(_kinds(events), [
		GameState.EventKind.TURNOVER, GameState.EventKind.POSSESSION_ENDED,
		GameState.EventKind.POSSESSION_STARTED,
	])
	assert_eq(events[0].reason, GameState.EndReason.NO_LEGAL_CALL)
	assert_eq(events[0].side, GameState.Side.OPPONENT)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.hand, [])
	assert_eq(game._rng.state, rng_before)
	# A tied game goes to overtime (#134), so lead before the final possession.
	game.player_score = 2
	var final_events := game.resolve_end_possession()
	assert_eq(final_events[0].reason, GameState.EndReason.NO_LEGAL_CALL)
	assert_eq(final_events.back().kind, GameState.EventKind.BUZZER)
	assert_eq(game._rng.state, rng_before)


func test_default_game_gives_eight_possessions_to_each_side() -> void:
	var game := GameState.new([], _deck([]))
	# A tied game goes to overtime (#134), so lead up front.
	game.player_score = 2
	for round_number in range(8):
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.PLAYER)
		assert_eq(game.possession_number, round_number + 1)
		game.end_possession()
		assert_false(game.is_final)
		assert_eq(game.active_side, GameState.Side.OPPONENT)
		game.end_possession()

	assert_true(game.is_final)


func test_a_rebound_only_advances_the_quarter_if_the_defense_collects_it() -> void:
	var miss := Play.new()
	miss.make_chance = 0.0
	for offensive_board: bool in [true, false]:
		var home := Player.new()
		var away := Player.new()
		var glass_cleaner := GlassCleaner.new()
		glass_cleaner.rebound_chance = 1.0 if offensive_board else 0.0
		away.ability = glass_cleaner
		var game := GameState.new([home], Deck.new(), 5, 0, _deck([miss]), [away], false, 4)
		for _possession in range(9):
			game.resolve_end_possession()
		assert_eq(game.active_side, GameState.Side.OPPONENT)
		assert_eq(game.quarter, 1)
		assert_eq(game.quarter_possession_number, 5)

		var outcome := game.resolve_call(0, away)
		assert_eq(outcome.events[2].kind, GameState.EventKind.REBOUND)
		assert_eq(outcome.events[2].quarter, 1)
		assert_eq(outcome.events[2].quarter_possession_number, 5)
		if offensive_board:
			assert_eq(outcome.result, GameState.PlayResult.REBOUND)
			assert_eq(outcome.events.size(), 3)
			assert_eq(game.active_side, GameState.Side.OPPONENT)
			assert_eq(game.quarter, 1)
			assert_eq(game.quarter_possession_number, 5)
			assert_eq(game.ball_handler, away)
		else:
			assert_eq(outcome.result, GameState.PlayResult.MISS)
			assert_eq(outcome.events[3].kind, GameState.EventKind.POSSESSION_ENDED)
			assert_eq(outcome.events[3].quarter, 1)
			assert_eq(outcome.events[4].kind, GameState.EventKind.POSSESSION_STARTED)
			assert_eq(outcome.events[4].quarter, 2)
			assert_eq(outcome.events[4].quarter_possession_number, 1)
			assert_eq(game.active_side, GameState.Side.PLAYER)
			assert_eq(game.ball_handler, home)
			assert_true(game.possession_context.transition_available)
