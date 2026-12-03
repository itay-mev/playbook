extends GutTest


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _player(position: Player.Position, ability: Ability = null) -> Player:
	var player := Player.new()
	player.position = position
	player.ability = ability
	player.exhaustion_make_penalty = 0.0
	return player


func _shot(chance: float, points: int = 2) -> Play:
	var play := Play.new()
	play.make_chance = chance
	play.points = points
	return play


func _seed_for_roll(minimum: float, maximum: float, preceding_rolls: int = 0) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in range(1000):
		rng.seed = seed
		for index in range(preceding_rolls):
			rng.randf()
		var roll := rng.randf()
		if roll >= minimum and roll < maximum:
			return seed
	fail_test("Could not find a seed with a roll in [%f, %f)." % [minimum, maximum])
	return 0


func test_floor_general_discounts_only_the_first_legal_call_each_possession() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var free_shot := _shot(1.0)
	free_shot.resolution = Play.Resolution.SETUP
	var three_calls := _shot(1.0)
	three_calls.resolution = Play.Resolution.SETUP
	three_calls.call_cost = 3
	three_calls.tags = [&"spent"]
	var game := GameState.new([guard], _deck([three_calls, three_calls, free_shot, free_shot]))
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 0)
	assert_eq(game.call_play(0, guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.hand, [three_calls, free_shot, free_shot])
	assert_eq(game.get_player_exhaustion(guard), 0)
	assert_eq(game.get_player_heat(guard), 0)
	assert_true(game.previous_play_has_tag(&"spent"))
	assert_eq(game.call_play(1, guard), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 0)
	assert_eq(game.call_play(1, guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.get_player_exhaustion(guard), 1)

	game.end_possession()
	game.end_possession()
	assert_eq(game.call_play(0, guard), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 1)


func test_sharpshooter_adds_fifteen_percentage_points_only_to_the_shooters_threes() -> void:
	var guard := _player(Player.Position.SG, Sharpshooter.new())
	var two := _shot(0.40)
	var three := _shot(0.40, 3)
	var seed := _seed_for_roll(0.54, 0.55)
	var game := GameState.new([guard], _deck([two, three]), 1, seed)
	assert_eq(game.call_play(0, guard), GameState.PlayResult.MISS)

	var three_game := GameState.new([guard], _deck([three]), 1, seed)
	assert_eq(three_game.call_play(0, guard), GameState.PlayResult.MAKE)
	assert_eq(three_game.player_score, 3)

	var near_miss := GameState.new([guard], _deck([three]), 1, _seed_for_roll(0.55, 0.56))
	assert_eq(near_miss.call_play(0, guard), GameState.PlayResult.MISS)

	var near_certain_three := _shot(0.96, 3)
	var capped := GameState.new([guard], _deck([near_certain_three]), 1, _seed_for_roll(0.99, 1.0))
	assert_eq(capped.call_play(0, guard), GameState.PlayResult.MAKE)
	assert_eq(near_certain_three.make_chance, 0.96)


func test_lockdown_turnover_uses_the_next_scheduled_possession_and_cannot_extend_the_game() -> void:
	var defender := _player(Player.Position.SF, Lockdown.new())
	var shot := _shot(1.0)
	shot.tags = [&"opponent"]
	var own_shot := _shot(1.0)
	var seed := _seed_for_roll(0.0, 0.35)
	var game := GameState.new([defender], _deck([own_shot]), 2, seed, _deck([shot]))
	game.end_possession()

	var stolen := game.resolve_call(0, null, null, defender)
	assert_eq(stolen.result, GameState.PlayResult.TURNOVER)
	assert_eq(stolen.events.size(), 4)
	assert_eq(stolen.events[1].kind, GameState.EventKind.TURNOVER)
	assert_eq(stolen.events[1].actor, defender)
	assert_eq(stolen.events[1].side, GameState.Side.PLAYER)
	assert_eq(stolen.events[3].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(game.ball_handler, defender)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.opponent_score, 0)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, [own_shot])
	assert_false(game.previous_play_has_tag(&"opponent"))
	assert_eq(game.get_player_exhaustion(defender), 1)
	assert_eq(game.get_player_heat(defender), 0)

	var final_game := GameState.new([defender], _deck([own_shot]), 1, seed, _deck([shot]))
	final_game.end_possession()
	# A tied game goes to overtime (#134), so lead before the final steal.
	final_game.player_score = 2
	assert_eq(final_game.call_play(0, null, null, defender), GameState.PlayResult.TURNOVER)
	assert_true(final_game.is_final)
	assert_eq(final_game.play_calls, 0)
	assert_eq(final_game.hand, [])

	var failed_steal := GameState.new([defender], _deck([shot]), 1, _seed_for_roll(0.35, 1.0))
	failed_steal.end_possession()
	assert_eq(failed_steal.call_play(0, null, null, defender), GameState.PlayResult.MAKE)
	assert_eq(failed_steal.opponent_score, 2)
	assert_eq(failed_steal.active_side, GameState.Side.OPPONENT)
	assert_true(failed_steal.is_final)
	assert_eq(failed_steal.play_calls, 0)


func test_glass_cleaner_rebounds_a_miss_without_resetting_calls_hand_or_chain() -> void:
	var rebounder := _player(Player.Position.PF, GlassCleaner.new())
	var shooter := _player(Player.Position.PG)
	var miss := _shot(0.0)
	miss.call_cost = 2
	miss.tags = [&"inside", &"pick_and_roll"]
	var follow_up := _shot(0.0)
	follow_up.previous_play_tag = &"inside"
	follow_up.chain_make_bonus = 1.0
	var game := GameState.new(
		[shooter, rebounder], _deck([miss, follow_up]), 1, _seed_for_roll(0.0, 0.35, 1),
	)
	assert_eq(game.ball_handler, shooter)
	var outcome := game.resolve_call(0, shooter, rebounder)
	assert_eq(outcome.result, GameState.PlayResult.REBOUND)
	assert_eq(outcome.events.size(), 3)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SHOT_MISSED)
	assert_eq(outcome.events[1].actor, shooter)
	assert_eq(outcome.events[2].kind, GameState.EventKind.REBOUND)
	assert_eq(outcome.events[2].actor, rebounder)
	assert_eq(outcome.events[2].ball_handler, rebounder)
	assert_eq(outcome.events[2].side, GameState.Side.PLAYER)
	assert_eq(game.ball_handler, rebounder)
	assert_eq(game.possession_number, 1)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, 1)
	assert_eq(game.hand, [follow_up])
	assert_eq(game.get_player_heat(rebounder), 0)
	assert_eq(game.get_player_exhaustion(rebounder), 1)
	assert_eq(game.player_score, 0)
	assert_eq(game.call_play(0), GameState.PlayResult.MAKE)
	assert_eq(game.play_calls, 3)
	assert_false(game.is_final)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	game.end_possession()
	assert_true(game.is_final)

	var no_rebound := GameState.new(
		[rebounder], _deck([miss]), 1, _seed_for_roll(0.35, 1.0, 1), _deck([follow_up]),
	)
	assert_eq(no_rebound.call_play(0, rebounder), GameState.PlayResult.MISS)
	assert_eq(no_rebound.active_side, GameState.Side.OPPONENT)
	assert_eq(no_rebound.hand, [follow_up])
	assert_false(no_rebound.previous_play_has_tag(&"inside"))


func test_defensive_rebound_uses_the_actual_defender_as_the_next_handler() -> void:
	var guard := _player(Player.Position.PG)
	var center := _player(Player.Position.C)
	var miss := _shot(0.0)
	var game := GameState.new([guard, center], _deck([Play.new()]), 2, 0, _deck([miss]))
	game.end_possession()
	var outcome := game.resolve_call(0, null, null, center)
	assert_eq(outcome.result, GameState.PlayResult.MISS)
	assert_eq(outcome.events.size(), 5)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SHOT_MISSED)
	assert_eq(outcome.events[2].kind, GameState.EventKind.REBOUND)
	assert_eq(outcome.events[2].actor, center)
	assert_eq(outcome.events[2].side, GameState.Side.PLAYER)
	assert_eq(outcome.events[3].kind, GameState.EventKind.POSSESSION_ENDED)
	assert_eq(outcome.events[4].kind, GameState.EventKind.POSSESSION_STARTED)
	assert_eq(outcome.events[4].ball_handler, center)
	assert_eq(game.ball_handler, center)
	assert_eq(game.possession_number, 2)


func test_rim_protector_reduces_contested_points_and_boosts_only_post_shots() -> void:
	var center := _player(Player.Position.C, RimProtector.new())
	var shot := _shot(1.0, 3)
	var one_point := _shot(1.0, 1)
	var miss := _shot(0.0, 3)
	var game := GameState.new([center], _deck([shot, one_point, miss]), 3)
	game.end_possession()
	var made := game.resolve_call(0, null, null, center)
	assert_eq(made.result, GameState.PlayResult.MAKE)
	assert_eq(made.events[1].points, 2)
	assert_eq(game.opponent_score, 2)
	game.end_possession()
	assert_eq(game.call_play(game.hand.find(one_point), null, null, center), GameState.PlayResult.MAKE)
	assert_eq(game.opponent_score, 2)
	game.end_possession()
	assert_eq(game.call_play(game.hand.find(miss), null, null, center), GameState.PlayResult.MISS)
	assert_eq(game.opponent_score, 2)
	assert_eq(game.get_player_exhaustion(center), 3)
	assert_eq(game.get_player_heat(center), 0)

	var post := _shot(0.50)
	post.tags = [&"post"]
	var jumper := _shot(0.50)
	var seed := _seed_for_roll(0.50, 0.70)
	var post_game := GameState.new([center], _deck([post]), 1, seed)
	assert_eq(post_game.call_play(0, center), GameState.PlayResult.MAKE)
	assert_eq(post_game.get_player_exhaustion(center), 2)
	assert_eq(post_game.get_player_heat(center), 1)
	var jump_game := GameState.new([center], _deck([jumper]), 1, seed)
	assert_eq(jump_game.call_play(0, center), GameState.PlayResult.MISS)
	assert_eq(jump_game.get_player_exhaustion(center), 1)


func test_replacing_ability_on_a_player_changes_its_effect() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var three := _shot(0.40, 3)
	var seed := _seed_for_roll(0.40, 0.55)
	var discounted := GameState.new([guard], _deck([three]), 1, seed)
	var boosted := GameState.new([guard], _deck([three]), 1, seed)
	assert_eq(discounted.call_play(0, guard), GameState.PlayResult.MISS)
	assert_eq(discounted.play_calls, 3)
	guard.ability = Sharpshooter.new()
	assert_eq(boosted.call_play(0, guard), GameState.PlayResult.MAKE)
	assert_eq(boosted.play_calls, 3)


func test_two_eligible_pick_and_roll_pairs_resolve_differently() -> void:
	var point_guard := _player(Player.Position.PG, FloorGeneral.new())
	var shooting_guard := _player(Player.Position.SG, Sharpshooter.new())
	var forward := _player(Player.Position.PF, GlassCleaner.new())
	var center := _player(Player.Position.C, RimProtector.new())
	var play := _shot(1.0)
	play.call_cost = 2
	play.tags = [&"pick_and_roll"]
	var roster: Array[Player] = [point_guard, shooting_guard, forward, center]
	var game := GameState.new(roster, _deck([play]))
	var other_game := GameState.new(roster, _deck([play]))
	assert_eq(game.call_play(0, point_guard, forward), GameState.PlayResult.MAKE)
	assert_eq(other_game.call_play(0, shooting_guard, center), GameState.PlayResult.MAKE)
	assert_eq(game.play_calls, 3)
	assert_eq(other_game.play_calls, 3)
	assert_eq(game.get_player_exhaustion(forward), 1)
	assert_eq(other_game.get_player_exhaustion(center), 1)
	assert_eq(game.get_player_heat(point_guard), 1)
	assert_eq(game.get_player_heat(forward), 0)

	var second_play := _shot(0.0)
	second_play.tags = [&"pick_and_roll"]
	var screener := GameState.new(roster, _deck([second_play]), 1, _seed_for_roll(0.0, 0.35, 1))
	assert_eq(screener.call_play(0, shooting_guard, forward), GameState.PlayResult.REBOUND)


func test_ineligible_participants_leave_resolution_state_and_rng_unchanged() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var teammate := _player(Player.Position.SG, Sharpshooter.new())
	var outsider := _player(Player.Position.PF, GlassCleaner.new())
	var ordinary := _shot(1.0)
	var pair := _shot(0.5)
	pair.tags = [&"pick_and_roll"]
	var game := GameState.new([guard, teammate], _deck([ordinary, pair]), 2, 7)
	var control := GameState.new([guard, teammate], _deck([ordinary, pair]), 2, 7)

	assert_eq(game.call_play(0, guard, teammate), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(1, guard, guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(1, guard, outsider), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(1, null, teammate), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(1, null, null, teammate), GameState.PlayResult.ILLEGAL)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, [ordinary, pair])
	assert_eq(game.get_player_exhaustion(guard), 0)
	assert_eq(game.get_player_exhaustion(teammate), 0)
	assert_eq(game.call_play(1, guard, teammate), control.call_play(1, guard, teammate))
	assert_eq(game.play_calls, 3)
	if game.active_side == GameState.Side.PLAYER:
		game.end_possession()
	assert_eq(game.call_play(0, guard), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(0, null, null, outsider), GameState.PlayResult.ILLEGAL)
	assert_eq(game.play_calls, 3)
	assert_eq(game.hand, [ordinary, pair])
