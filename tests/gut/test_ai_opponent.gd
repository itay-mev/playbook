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
	assert_eq(events[0].play_id, &"post_up")
	assert_eq(events[0].actor, game.opponent_roster[Player.Position.PF])
	assert_eq(events[0].passer, game.opponent_roster[Player.Position.PG])
	assert_eq(events[0].defender, game.roster[Player.Position.PF])
	assert_eq(events[1].kind, GameState.EventKind.SETUP_RESOLVED)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	events = game.step_opponent()
	assert_eq(events[0].play_id, &"baseline_reverse")
	assert_eq(events[0].shooter, game.opponent_roster[Player.Position.PF])
	assert_eq(game.active_side, GameState.Side.PLAYER)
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

	# A tied game goes to overtime (#134), so lead before the final call.
	game.player_score = 2
	var final_outcome := game.resolve_call(0)
	assert_eq(final_outcome.result, GameState.PlayResult.MISS)
	assert_eq(final_outcome.events.back().kind, GameState.EventKind.BUZZER)
	assert_true(game.is_final)
	assert_eq(_opponent_plays_called(game), 2)
	assert_eq(game.play_calls, 0)


func test_seeded_alpha_match_has_consistent_events_to_the_buzzer() -> void:
	var events := _play_seeded_match(0)
	var replay := _play_seeded_match(0)
	assert_eq(events, replay)


func _play_seeded_match(seed: int) -> Array[String]:
	var game := AlphaMatch.start([], seed, false)
	var trace: Array[String] = []
	var score := [0, 0]
	var call_counts := [0, 0]
	var shot_counts := [0, 0]
	var quarter_ends := [[0, 0], [0, 0], [0, 0], [0, 0]]
	var event_side := GameState.Side.PLAYER
	var event_round := 1
	var holder := game.ball_handler
	var accepted: GameState.PossessionEvent
	var ended := false
	var buzzer := false
	assert_eq(game.possessions_per_side, 20)
	assert_eq(game.quarter_count, 4)
	assert_eq(game.possessions_per_side_per_quarter, 5)
	for _step in range(game.possessions_per_side * 2 * 6):
		if game.is_final:
			break
		assert_eq(game.active_side, event_side)
		assert_eq(game.possession_number, event_round)
		assert_eq(game.quarter, ceili(event_round / 5.0))
		assert_eq(game.quarter_possession_number, (event_round - 1) % 5 + 1)
		assert_eq(game.ball_handler, holder)
		var events := game.step_opponent() if event_side == GameState.Side.OPPONENT else _coach_call(game)
		assert_false(events.is_empty())
		for event in events:
			assert_eq(event.quarter, ceili(event.possession_number / 5.0))
			assert_eq(event.quarter_possession_number, (event.possession_number - 1) % 5 + 1)
			trace.append("%d/%d %d %s %s %d" % [
				event.possession_number, event.side, event.kind, event.play_id,
				event.actor.id if event.actor != null else &"", event.points,
			])
			match event.kind:
				GameState.EventKind.CALL_ACCEPTED:
					assert_false(ended)
					assert_eq(event.previous_handler, holder)
					assert_eq(event.ball_handler, holder)
					assert_eq(event.handler, holder)
					assert_eq(event.side, event_side)
					assert_eq(event.possession_number, event_round)
					assert_ne(event.play.court_roles, Play.CourtRoles.LEGACY)
					_assert_roles(event, game)
					call_counts[event_side] += 1
					accepted = event
				GameState.EventKind.SETUP_RESOLVED:
					assert_eq(event.play.resolution, Play.Resolution.SETUP)
					assert_eq(event.play_id, accepted.play_id)
					assert_eq(event.ball_handler, event.receiver if event.receiver != null else holder)
					assert_null(event.shooter)
					assert_eq(event.points, 0)
					holder = event.ball_handler
				GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED:
					assert_false(ended)
					assert_eq(event.play_id, accepted.play_id)
					assert_eq(event.actor, accepted.shooter)
					assert_eq(event.ball_handler, accepted.shooter)
					assert_eq(event.shooter, accepted.receiver if accepted.receiver != null else holder)
					shot_counts[event_side] += 1
					score[event_side] += event.points
					holder = event.ball_handler
				GameState.EventKind.REBOUND, GameState.EventKind.TURNOVER:
					assert_eq(event.ball_handler, event.actor)
					var roster := game.roster if event.side == GameState.Side.PLAYER else game.opponent_roster
					assert_has(roster, event.actor, "The team taking the ball owns the recipient.")
					holder = event.ball_handler
				GameState.EventKind.POSSESSION_ENDED:
					assert_false(ended)
					assert_eq(event.possession_number, event_round)
					assert_eq(event.side, event_side)
					quarter_ends[event.quarter - 1][event_side] += 1
					ended = true
				GameState.EventKind.POSSESSION_STARTED:
					assert_true(ended)
					event_round += int(event_side == GameState.Side.OPPONENT)
					event_side = GameState.Side.OPPONENT if event_side == GameState.Side.PLAYER else GameState.Side.PLAYER
					assert_eq(event.possession_number, event_round)
					assert_eq(event.side, event_side)
					if event.reason in [GameState.EndReason.DEFENSIVE_REBOUND, GameState.EndReason.FORCED_TURNOVER]:
						assert_eq(event.ball_handler, holder)
						assert_true(event.transition_available)
					else:
						assert_false(event.transition_available)
					holder = event.ball_handler
					ended = false
				GameState.EventKind.BUZZER:
					assert_true(ended)
					assert_false(buzzer)
					assert_eq(event.side, GameState.Side.OPPONENT)
					assert_eq(event.possession_number, 20)
					assert_null(event.ball_handler)
					buzzer = true
		assert_eq(game.player_score, score[0])
		assert_eq(game.opponent_score, score[1])
	assert_true(buzzer)
	assert_true(game.is_final)
	assert_eq(quarter_ends, [[5, 5], [5, 5], [5, 5], [5, 5]])
	assert_eq(game.resolve_end_possession(), [])
	assert_eq(game.step_opponent(), [])
	assert_eq(game.resolve_call(0).result, GameState.PlayResult.ILLEGAL)
	assert_gt(call_counts[0], 0)
	assert_gt(call_counts[1], 0)
	assert_gt(shot_counts[0], 0)
	assert_gt(shot_counts[1], 0)
	assert_gt(score[0], 0)
	assert_gt(score[1], 0)
	assert_eq(game.play_calls, 0)
	assert_eq(game.hand, [])
	assert_eq(game.possession_context.phase, PossessionContext.Phase.INACTIVE)
	assert_null(game.ball_handler)
	assert_false(game.possession_context.transition_available)
	return trace


func _coach_call(game: GameState) -> Array[GameState.PossessionEvent]:
	for index in range(game.hand.size()):
		for player in game.roster:
			var preview := game.preview_matchup(index, player)
			if preview.reason != PlayContext.IllegalReason.NONE:
				continue
			var outcome := game.resolve_call(index, player, preview.partner, preview.defender)
			assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
			if outcome.result == GameState.PlayResult.SETUP and game.possession_context.phase == PossessionContext.Phase.SCREEN:
				AlphaMatch.apply_demo_screen_coverage(game)
			return outcome.events
	return game.resolve_end_possession()


func _assert_roles(event: GameState.PossessionEvent, game: GameState) -> void:
	var offense := game.roster if event.side == GameState.Side.PLAYER else game.opponent_roster
	var defense := game.opponent_roster if event.side == GameState.Side.PLAYER else game.roster
	assert_has(offense, event.actor, "Every accepted call has an acting player.")
	if event.play_id != GameState.PG_HANDOFF_ID \
		and event.play.court_roles != Play.CourtRoles.RESET:
		assert_has(defense, event.defender, "Every resolved matchup has a defending player.")
	for player in [event.handler, event.screener, event.passer, event.receiver, event.shooter]:
		if player != null:
			assert_has(offense, player, "Every offensive role must belong to the active team.")
	if event.passer != null:
		assert_eq(event.passer, event.handler)
		assert_ne(event.passer, event.receiver)
	if event.screener != null:
		assert_ne(event.screener, event.handler)


func _opponent_plays_called(game: GameState) -> int:
	var plays_called := 0
	for player in game.opponent_roster:
		plays_called += game.get_player_exhaustion(player, GameState.Side.OPPONENT)
	return plays_called
