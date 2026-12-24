extends GutTest

const Reason := PlayContext.IllegalReason
const Phase := PossessionContext.Phase
const Location := PossessionContext.Location


func _player(id: StringName, position: Player.Position) -> Player:
	var player := Player.new()
	player.id = id
	player.position = position
	return player


func _lineup() -> Array[Player]:
	return [
		_player(&"wing", Player.Position.SG),
		_player(&"point", Player.Position.PG),
		_player(&"forward", Player.Position.SF),
		_player(&"big", Player.Position.PF),
		_player(&"center", Player.Position.C),
	]


func _game(with_card: bool = false) -> GameState:
	var deck := Deck.new()
	if with_card:
		deck.plays.append(OffensivePlan.SCREEN)
	return GameState.new(_lineup(), deck, 5, 123, null, _lineup(), false)


func _snapshot(game: GameState) -> Array:
	return [
		game.hand, game.play_calls, game.active_side, game.possession_number,
		game._remaining_possessions, game.ball_handler, game.possession_context.phase,
		game._rng.state, game._exhaustion_rng.state,
	]


func test_default_entry_needs_no_cards_or_calls() -> void:
	var game := _game()
	var plan := OffensivePlan.new(GameState.Side.PLAYER)
	game._play_calls = 0
	assert_true(game.hand.is_empty())
	var before := _snapshot(game)
	var entry := plan.begin_trip(game)
	assert_eq(entry.reason, Reason.NONE)
	assert_eq(entry.phase, Phase.SET)
	assert_same(entry.handler, game.roster[1])
	assert_true(entry.screener in game.roster)
	assert_ne(entry.handler, entry.screener)
	assert_eq(_snapshot(game), before)


func test_high_screen_fills_only_missing_roles() -> void:
	var game := _game(true)
	var before := _snapshot(game)
	for targets in [[&"", &""], [&"forward", &""], [&"", &"point"], [&"forward", &"center"]]:
		var plan := OffensivePlan.new(GameState.Side.PLAYER)
		assert_eq(plan.call_high_screen(game, targets[0], targets[1]), Reason.NONE)
		var entry := plan.begin_trip(game)
		assert_eq(entry.phase, Phase.SCREEN)
		assert_eq(entry.reason, Reason.NONE)
		assert_true(entry.handler in game.roster)
		assert_true(entry.screener in game.roster)
		assert_ne(entry.handler, entry.screener)
		if targets[0] != &"":
			assert_eq(entry.handler.id, targets[0])
		elif targets[1] != &"point":
			assert_same(entry.handler, game.roster[1])
		if targets[1] != &"":
			assert_eq(entry.screener.id, targets[1])
		else:
			assert_eq(game.possession_context.location_of(entry.screener), Location.PAINT)
	assert_eq(_snapshot(game), before)


func test_rejection_preserves_previous_choice_budget_hand_counter_and_rng() -> void:
	var game := _game(true)
	var plan := OffensivePlan.new(GameState.Side.PLAYER)
	assert_true(game.possession_context.set_location(game.roster[4], Location.UNAVAILABLE))
	game._disqualified_players[game.roster[2]] = true
	var before := _snapshot(game)
	assert_eq(plan.call_high_screen(game, &"wing", &"big"), Reason.NONE)
	assert_eq(plan.call_high_screen(game, &"wing", &"wing"), Reason.INELIGIBLE_PARTNER)
	assert_eq(plan.call_high_screen(game, &"missing"), Reason.INELIGIBLE_PARTICIPANT)
	assert_eq(plan.call_high_screen(game, &"forward"), Reason.INELIGIBLE_PARTICIPANT)
	assert_eq(plan.call_high_screen(game, &"", &"center"), Reason.INELIGIBLE_PARTNER)
	var entry := plan.preview(game)
	var card := game.preview_call(0, game.roster[0], game.roster[3])
	assert_eq(card.reason, Reason.NONE)
	assert_same(entry.handler, card.handler)
	assert_same(entry.screener, card.screener)
	assert_eq(_snapshot(game), before)


func test_substitution_invalidates_target_but_preserves_lineup_slot() -> void:
	var plan := OffensivePlan.new(GameState.Side.PLAYER)
	var reserve := _player(&"reserve", Player.Position.SF)
	var game := GameState.new(_lineup(), Deck.new(), 5, 123, null, [], false, 1, [reserve])
	assert_eq(plan.call_high_screen(game, &"point", &"center"), Reason.NONE)
	assert_true(game.call_timeout())
	var roster := TeamRoster.new(game)
	roster.open_for_timeout()
	assert_true(roster.substitute(1, 0))
	roster.close_window()
	var before := _snapshot(game)
	assert_eq(plan.begin_trip(game).reason, Reason.INELIGIBLE_PARTICIPANT)
	assert_eq(_snapshot(game), before)
	var entry := plan.begin_trip(game)
	assert_same(entry.handler, reserve)
	assert_eq(entry.phase, Phase.SET)


func test_a_preview_is_repeatable_and_the_call_expires_on_one_commit() -> void:
	var game := _game()
	var home := OffensivePlan.new(GameState.Side.PLAYER)
	var away := OffensivePlan.new(GameState.Side.OPPONENT)
	assert_eq(home.call_high_screen(game, &"point", &"center"), Reason.NONE)
	assert_eq(home.preview(game).phase, Phase.SCREEN)
	assert_true(game.call_timeout())
	assert_eq(home.preview(game).phase, Phase.SCREEN)
	assert_eq(home.begin_trip(game).phase, Phase.SCREEN)
	assert_eq(home.begin_trip(game).reason, Reason.WRONG_PHASE)
	game.end_possession()
	assert_eq(home.preview(game).reason, Reason.WRONG_PHASE)
	assert_eq(away.call_high_screen(game, &"point", &"center"), Reason.NONE)
	var entry := away.begin_trip(game)
	assert_same(entry.handler, game.opponent_roster[1])
	assert_same(entry.screener, game.opponent_roster[4])
	game.end_possession()
	assert_eq(home.begin_trip(game).phase, Phase.SET)


func test_unused_override_cannot_leak_into_later_trip() -> void:
	var game := _game()
	var plan := OffensivePlan.new(GameState.Side.PLAYER)
	assert_eq(plan.call_high_screen(game), Reason.NONE)
	game.end_possession()
	game.end_possession()
	assert_eq(plan.preview(game).phase, Phase.SET)


func test_no_eligible_partner_cannot_create_a_self_screen() -> void:
	var game := _game()
	var plan := OffensivePlan.new(GameState.Side.PLAYER)
	for player: Player in game.roster:
		if player != game.ball_handler:
			assert_true(game.possession_context.set_location(player, Location.UNAVAILABLE))
	assert_eq(plan.call_high_screen(game), Reason.NO_SCREENER)
	assert_eq(plan.preview(game).reason, Reason.NO_SCREENER)
