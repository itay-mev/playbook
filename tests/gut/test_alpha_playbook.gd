extends GutTest

const PLAY_DIRECTORY := "res://resources/plays/"
const STARTER_PLAYBOOK: Deck = preload("res://resources/decks/starter_playbook.tres")
const OPPONENT_PLAYBOOK: Deck = preload("res://resources/decks/opponent_playbook.tres")
const HANDOFF: Play = preload("res://resources/plays/dribble_handoff.tres")
const FINISH_DRIVE: Play = preload("res://resources/plays/finish_drive.tres")
const REVERSE: Play = preload("res://resources/plays/baseline_reverse.tres")
const FADEAWAY: Play = preload("res://resources/plays/post_fadeaway.tres")
const POP: Play = preload("res://resources/plays/pick_and_pop.tres")
const TRAIL: Play = preload("res://resources/plays/trail_three.tres")
const PICK_AND_ROLL: Play = preload("res://resources/plays/pick_and_roll.tres")
const KICK_OUT_THREE: Play = preload("res://resources/plays/kick_out_three.tres")
const POST_UP: Play = preload("res://resources/plays/post_up.tres")
const CORNER_THREE: Play = preload("res://resources/plays/corner_three.tres")
const FAST_BREAK: Play = preload("res://resources/plays/fast_break.tres")
const LOGO_THREE: Play = preload("res://resources/plays/logo_three.tres")


func test_catalog_loads_unique_plays_with_valid_effects() -> void:
	var plays_by_id: Dictionary[StringName, Play] = {}
	var available_tags: Array[StringName] = []
	for filename in ResourceLoader.list_directory(PLAY_DIRECTORY):
		if not filename.ends_with(".tres"):
			continue
		var play := load(PLAY_DIRECTORY + filename) as Play
		assert_not_null(play, filename)
		if play == null:
			continue

		assert_eq(play.id, StringName(filename.get_basename()))
		assert_false(plays_by_id.has(play.id), "Duplicate play ID: %s" % play.id)
		assert_false(play.display_name.strip_edges().is_empty(), filename)
		assert_true(play.call_cost >= 1 and play.call_cost <= 3, filename)
		assert_true(play.points >= 1 and play.points <= 3, filename)
		assert_true(play.make_chance > 0.0 and play.make_chance <= 1.0, filename)
		assert_false(play.tags.is_empty(), filename)
		assert_false(play.tags.has(&""), filename)
		plays_by_id[play.id] = play
		available_tags.append_array(play.tags)

	assert_true(plays_by_id.size() >= 15)
	for play in plays_by_id.values():
		if play.previous_play_tag == &"":
			assert_eq(play.chain_make_bonus, 0.0, String(play.id))
		else:
			assert_true(available_tags.has(play.previous_play_tag), String(play.id))
			assert_true(play.chain_make_bonus > 0.0, String(play.id))
			assert_true(play.make_chance + play.chain_make_bonus <= 1.0, String(play.id))

	for deck in [STARTER_PLAYBOOK, OPPONENT_PLAYBOOK]:
		for play: Play in deck.plays:
			assert_eq(plays_by_id.get(play.id), play)
			assert_ne(play.court_roles, Play.CourtRoles.LEGACY, String(play.id))
			assert_false(play.required_phases.is_empty(), String(play.id))
			assert_false(play.id in [&"backdoor_cut", &"alley_oop"], String(play.id))


func test_campaign_opponent_roster_matches_requested_overall() -> void:
	for target: int in [60, 70, 80, 90]:
		var game := AlphaMatch.start([], 451, true, [], false, &"", [], null, target)
		var total := 0
		var count := 0
		for player: Player in game.opponent_roster:
			assert_eq(player.stat_value(PlayerStats.Stat.GAME_IQ),
				PlayerStats.generated_game_iq(451, String(player.id)), "Opponent scaling leaves IQ alone.")
			for stat: int in PlayerStats.LIVE_STAT_COUNT:
				total += player.stats.value_of(stat)
				count += 1
		assert_almost_eq(float(total) / float(count), float(target), 1.0,
			"Campaign opponent attributes should land at the requested roster overall.")


func test_fixed_starter_playbook_draws_a_legal_opening_hand() -> void:
	var game := AlphaMatch.start()
	var expected_ids: Array[StringName] = [
		&"pick_and_roll", &"kick_out_three", &"finish_drive", &"corner_three", &"reset_offense",
	]
	var actual_ids: Array[StringName] = []
	for play in game.hand:
		actual_ids.append(play.id)
		assert_true(play.call_cost <= game.play_calls)
		assert_false(play.is_heat_check)

	assert_eq(game.hand.size(), GameState.HAND_SIZE)
	assert_eq(actual_ids, expected_ids)
	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SCREEN)
	assert_ne(game.call_play(0, game.roster[1]), GameState.PlayResult.ILLEGAL)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.possession_number, 2)


func test_pick_and_roll_boosts_kick_out_three_only_in_the_same_possession() -> void:
	var deck := Deck.new()
	deck.plays = [PICK_AND_ROLL, KICK_OUT_THREE]

	# Use the first shot roll in the gap between the base and boosted odds.
	var seed_for_chain := _seed_for_roll(
		KICK_OUT_THREE.make_chance,
		KICK_OUT_THREE.make_chance + KICK_OUT_THREE.chain_make_bonus,
	)

	var handler := Player.new()
	var shooter := Player.new()
	shooter.position = Player.Position.SG
	var screener := Player.new()
	screener.position = Player.Position.C
	var helper := Player.new()
	helper.position = Player.Position.SG
	var opponent_deck := Deck.new()
	var chained := GameState.new([handler, shooter, screener], deck, 2, seed_for_chain, opponent_deck, [helper])
	var across := GameState.new([handler, shooter, screener], deck, 2, seed_for_chain, opponent_deck, [helper])
	assert_eq(chained.call_play(0, handler, screener), GameState.PlayResult.SETUP)
	var live_kick_out: GameState.CallOffer
	for offer: GameState.CallOffer in chained.get_legal_call_offers():
		if offer.play.id == KICK_OUT_THREE.id:
			live_kick_out = offer
	assert_not_null(live_kick_out)
	assert_true(live_kick_out.chain_make_bonus_applied,
		"An active pick-and-roll chain is carried by its preview offer.")
	assert_eq(chained.call_play(0, shooter), GameState.PlayResult.MAKE)
	assert_eq(chained.player_score, 3)

	assert_eq(across.call_play(0, handler, screener), GameState.PlayResult.SETUP)
	across.end_possession()
	assert_false(across.previous_play_has_tag(&"pick_and_roll"))
	assert_eq(across.active_side, GameState.Side.PLAYER)
	var kick_out_index := across.hand.find(KICK_OUT_THREE)
	assert_eq(across.preview_call(kick_out_index, shooter).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(across.call_play(kick_out_index, shooter), GameState.PlayResult.ILLEGAL)


func test_corner_card_scores_by_release_even_when_moved_inside_the_line() -> void:
	for width: float in [21.99, 22.0, 22.01]:
		var guard := _player(Player.Position.PG)
		var wing := _player(Player.Position.SG)
		var shot := CORNER_THREE.duplicate() as Play
		shot.release_feet = Vector2(width, 3)
		shot.make_chance = 1.0
		var game := _game([shot], [guard, wing])
		var expected := 3 if width > 22 else 2
		assert_eq(game.preview_call(0, wing).points, expected)
		assert_eq(game.call_play(0, wing), GameState.PlayResult.MAKE)
		assert_eq(game.player_score, expected)


func test_logo_three_requires_full_heat_on_the_actual_ball_handler() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var wing := _player(Player.Position.SG, Sharpshooter.new())
	wing.heat_cap = 1
	var corner := CORNER_THREE.duplicate() as Play
	corner.make_chance = 1.0
	var logo := LOGO_THREE.duplicate() as Play
	logo.make_chance = 1.0
	var game := _game([corner, HANDOFF, logo], [guard, wing])
	assert_eq(game.preview_call(2).reason, PlayContext.IllegalReason.INSUFFICIENT_HEAT)
	assert_eq(game.call_play(0, wing), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(wing), 1)
	assert_eq(game.get_player_heat(guard), 0)

	game.end_possession()
	var logo_index := game.hand.find(logo)
	assert_eq(game.preview_call(logo_index, wing).reason, PlayContext.IllegalReason.WRONG_HANDLER)
	assert_eq(game.preview_call(logo_index, guard).reason, PlayContext.IllegalReason.INSUFFICIENT_HEAT)
	var rng_before := game._rng.state
	assert_eq(game.call_play(game.hand.find(HANDOFF), wing), GameState.PlayResult.SETUP)
	assert_eq(game._rng.state, rng_before)
	assert_eq(game.ball_handler, wing)
	var outcome := game.resolve_call(game.hand.find(logo))
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	assert_eq(outcome.events[1].shooter, wing)
	assert_eq(game.player_score, 6)


func test_fast_break_needs_a_first_call_transition_and_banks_one_call_after_a_miss() -> void:
	var fast_break := FAST_BREAK.duplicate() as Play
	fast_break.make_chance = 0.0
	var guard := _player(Player.Position.PG)
	var wing := _player(Player.Position.SG)
	var center := _player(Player.Position.C)
	var game := _game([fast_break, TRAIL, HANDOFF], [guard, wing], [center])
	assert_eq(game.preview_call(0).reason, PlayContext.IllegalReason.NO_TRANSITION)
	game.end_possession()
	var board := game.resolve_call(0, center, null, guard)
	assert_eq(board.result, GameState.PlayResult.MISS)
	assert_eq(board.events.back().ball_handler, guard)
	assert_true(board.events.back().transition_available)
	assert_true(game.possession_context.transition_available)
	assert_eq(game.preview_call(game.hand.find(TRAIL), wing).shooter, wing)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)

	var runout := game.resolve_call(game.hand.find(fast_break), guard)
	assert_eq(runout.result, GameState.PlayResult.MISS)
	assert_eq(runout.events[1].shooter, guard)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)
	game.end_possession()
	assert_false(game.possession_context.transition_available)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION + 1)
	game.end_possession()
	game.end_possession()
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_transition_closes_after_a_set_call_and_a_stolen_break_does_not_bank_a_call() -> void:
	var guard := _player(Player.Position.PG)
	var wing := _player(Player.Position.SG)
	var steal := Lockdown.new()
	steal.turnover_chance = 1.0
	var center := _player(Player.Position.C, steal)
	for take_break in [false, true]:
		var game := _game([FAST_BREAK, TRAIL, HANDOFF], [guard, wing], [center])
		game.end_possession()
		game.resolve_call(0, center, null, guard)
		assert_true(game.possession_context.transition_available)
		if take_break:
			var outcome := game.resolve_call(game.hand.find(FAST_BREAK), guard, null, center)
			assert_eq(outcome.result, GameState.PlayResult.TURNOVER)
			assert_eq(outcome.events[1].actor, center)
			assert_eq(outcome.events.back().ball_handler, center)
			assert_true(outcome.events.back().transition_available)
		else:
			assert_eq(game.call_play(game.hand.find(HANDOFF), wing), GameState.PlayResult.SETUP)
			assert_false(game.possession_context.transition_available)
			assert_eq(game.preview_call(game.hand.find(FAST_BREAK)).reason, PlayContext.IllegalReason.NO_TRANSITION)
			assert_eq(game.preview_call(game.hand.find(TRAIL), guard).reason, PlayContext.IllegalReason.NO_TRANSITION)
			game.end_possession()
		game.end_possession()
		assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_post_entry_resolves_a_paint_receiver_and_a_post_shooter() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var wing := _player(Player.Position.SG)
	var center := _player(Player.Position.C, RimProtector.new())
	var defender := _player(Player.Position.C, RimProtector.new())
	for card: Play in [FADEAWAY, REVERSE]:
		var finish := card.duplicate() as Play
		finish.make_chance = 0.80
		var game := _game([POST_UP, finish], [guard, wing, center], [defender])
		assert_eq(game.preview_call(0, wing).reason, PlayContext.IllegalReason.RECEIVER_NOT_IN_POST)
		var rng_before := game._rng.state
		assert_eq(game.call_play(0, center), GameState.PlayResult.SETUP)
		assert_eq(game._rng.state, rng_before)
		assert_eq(game.ball_handler, center)
		assert_eq(game.possession_context.phase, PossessionContext.Phase.POST)
		assert_eq(game.preview_call(0, guard).reason, PlayContext.IllegalReason.WRONG_HANDLER)
		var shot := game.resolve_call(0, center, null, defender)
		assert_eq(shot.result, GameState.PlayResult.MAKE)
		assert_eq(shot.events[1].shooter, center)
		assert_eq(shot.events[1].defender, defender)
		assert_eq(shot.events[1].points, 1)
		assert_eq(game.get_player_heat(center), 1)


func test_pick_and_pop_passes_to_the_screener_and_counts_each_role_once() -> void:
	var guard := _player(Player.Position.PG, FloorGeneral.new())
	var shooter := _player(Player.Position.SG, Sharpshooter.new())
	var pop := POP.duplicate() as Play
	pop.make_chance = 0.90
	var game := _game([pop], [guard, shooter])
	assert_true(game.possession_context.set_passing_lane_blocked(shooter, true))
	assert_eq(game.preview_call(0, guard, shooter).reason, PlayContext.IllegalReason.PASSING_LANE_CLOSED)
	assert_true(game.possession_context.set_passing_lane_blocked(shooter, false))
	var preview := game.preview_call(0, guard, shooter)
	assert_eq(preview.effective_cost, pop.call_cost - 1)
	assert_almost_eq(preview.make_chance, 1.05, 0.0001)
	var shot := game.resolve_call(0, guard, shooter)
	assert_eq(shot.result, GameState.PlayResult.MAKE)
	assert_eq(shot.events[0].ball_handler, guard)
	assert_eq(shot.events[1].passer, guard)
	assert_eq(shot.events[1].screener, shooter)
	assert_eq(shot.events[1].receiver, shooter)
	assert_eq(shot.events[1].shooter, shooter)
	assert_eq(shot.events[1].ball_handler, shooter)
	assert_eq(game.get_player_exhaustion(shooter), 1)
	assert_eq(game.get_player_exhaustion(guard), 1)
	assert_eq(game.get_player_heat(shooter), 1)
	assert_eq(game.get_player_heat(guard), 0)


func test_roller_on_the_glass_owns_the_rebound_of_the_handlers_miss() -> void:
	var guard := _player(Player.Position.PG)
	var ability := GlassCleaner.new()
	ability.rebound_chance = 1.0
	var forward := _player(Player.Position.PF, ability)
	var finish := FINISH_DRIVE.duplicate() as Play
	finish.make_chance = 0.0
	var game := _game([PICK_AND_ROLL, finish], [guard, forward])
	assert_eq(game.call_play(0, guard, forward), GameState.PlayResult.SETUP)
	var shot := game.resolve_call(0)
	assert_eq(shot.result, GameState.PlayResult.REBOUND)
	assert_eq(shot.events[1].shooter, guard)
	assert_eq(shot.events[2].actor, forward)
	assert_eq(shot.events[2].ball_handler, forward)
	assert_eq(game.ball_handler, forward)
	assert_eq(game.possession_number, 1)
	assert_eq(game.possession_context.phase, PossessionContext.Phase.SET)
	assert_false(game.possession_context.transition_available)
	assert_eq(game.play_calls, 1)


func _player(position: Player.Position, ability: Ability = null) -> Player:
	var player := Player.new()
	player.position = position
	player.ability = ability
	player.exhaustion_make_penalty = 0.0
	return player


func _game(plays: Array[Play], roster: Array[Player], opponents: Array[Player] = []) -> GameState:
	var home := Deck.new()
	home.plays = plays
	var away := Deck.new()
	var miss := Play.new()
	miss.make_chance = 0.0
	away.plays = [miss]
	return GameState.new(roster, home, 4, 0, away, opponents, false)


func _seed_for_roll(
	minimum: float, maximum: float, preceding_rolls: int = 0, following_roll_maximum: float = 1.0,
) -> int:
	var rng := RandomNumberGenerator.new()
	for candidate in range(128):
		rng.seed = candidate
		for index in range(preceding_rolls):
			rng.randf()
		var roll := rng.randf()
		if roll >= minimum and roll < maximum and rng.randf() < following_roll_maximum:
			return candidate
	fail_test("No seed matched the requested outcomes.")
	return 0
