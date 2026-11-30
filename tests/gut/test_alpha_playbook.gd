extends GutTest

const PLAY_DIRECTORY := "res://resources/plays/"
const STARTER_PLAYBOOK: Deck = preload("res://resources/decks/starter_playbook.tres")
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

	for play in STARTER_PLAYBOOK.plays:
		assert_eq(plays_by_id.get(play.id), play)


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
	assert_eq(chained.call_play(0, shooter), GameState.PlayResult.MAKE)
	assert_eq(chained.player_score, 3)

	assert_eq(across.call_play(0, handler, screener), GameState.PlayResult.SETUP)
	across.end_possession()
	assert_false(across.previous_play_has_tag(&"pick_and_roll"))
	assert_eq(across.active_side, GameState.Side.PLAYER)
	var kick_out_index := across.hand.find(KICK_OUT_THREE)
	assert_eq(across.preview_call(kick_out_index, shooter).reason, PlayContext.IllegalReason.WRONG_PHASE)
	assert_eq(across.call_play(kick_out_index, shooter), GameState.PlayResult.ILLEGAL)


func test_logo_three_uses_the_current_players_heat() -> void:
	var deck := Deck.new()
	deck.plays = [POST_UP, LOGO_THREE]
	var shooter := Player.new()
	shooter.heat_cap = 1
	shooter.exhaustion_make_penalty = 0.0
	var teammate := Player.new()
	var seed_for_make := _seed_for_roll(0.0, POST_UP.make_chance)

	var game := GameState.new([shooter, teammate], deck, 2, seed_for_make)
	assert_eq(game.call_play(1, shooter), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(shooter), shooter.heat_cap)

	game.end_possession()
	var logo_index := game.hand.find(LOGO_THREE)
	assert_eq(game.call_play(logo_index), GameState.PlayResult.ILLEGAL)
	assert_eq(game.call_play(logo_index, teammate), GameState.PlayResult.ILLEGAL)
	assert_ne(game.call_play(logo_index, shooter), GameState.PlayResult.ILLEGAL)
	assert_eq(game.active_side, GameState.Side.OPPONENT)


func test_starter_fast_break_adds_one_call_to_the_next_own_possession_even_after_a_miss() -> void:
	var seed_for_miss := _seed_for_roll(FAST_BREAK.make_chance, 1.0)
	var game := GameState.new([], STARTER_PLAYBOOK, 4, seed_for_miss)
	var base_calls := GameState.CALLS_PER_POSSESSION
	game.end_possession()
	game.end_possession()

	assert_eq(game.call_play(game.hand.find(FAST_BREAK)), GameState.PlayResult.MISS)
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.play_calls, base_calls)
	game.end_possession()
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, base_calls + 1)
	game.end_possession()
	game.end_possession()
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, base_calls)


func test_fast_break_duplicates_queue_one_call_per_side() -> void:
	var setup := FAST_BREAK.duplicate() as Play
	setup.resolution = Play.Resolution.SETUP
	var deck := Deck.new()
	deck.plays = [setup, setup]
	var game := GameState.new([], deck, 3)
	var base_calls := GameState.CALLS_PER_POSSESSION

	assert_ne(game.call_play(0), GameState.PlayResult.ILLEGAL)
	assert_ne(game.call_play(0), GameState.PlayResult.ILLEGAL)
	game.end_possession()
	assert_eq(game.active_side, GameState.Side.OPPONENT)
	assert_eq(game.play_calls, base_calls)
	assert_ne(game.call_play(0), GameState.PlayResult.ILLEGAL)
	assert_ne(game.call_play(0), GameState.PlayResult.ILLEGAL)
	game.end_possession()
	assert_eq(game.play_calls, base_calls + 1)
	game.end_possession()
	assert_eq(game.play_calls, base_calls + 1)
	game.end_possession()
	assert_eq(game.play_calls, base_calls)
	game.end_possession()
	assert_eq(game.play_calls, base_calls)


func test_rejected_fast_break_does_not_queue_a_call() -> void:
	var setup := Play.new()
	setup.resolution = Play.Resolution.SETUP
	setup.call_cost = 3
	var deck := Deck.new()
	deck.plays = [setup, FAST_BREAK]
	var game := GameState.new([], deck, 2)

	assert_eq(game.call_play(0), GameState.PlayResult.SETUP)
	assert_eq(game.play_calls, 0)
	assert_eq(game.call_play(0), GameState.PlayResult.ILLEGAL)
	game.end_possession()
	game.end_possession()
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_starter_corner_three_can_be_rebounded_through_the_power_forward() -> void:
	var forward := Player.new()
	forward.position = Player.Position.PF
	forward.ability = GlassCleaner.new()
	var seed_for_rebound := _seed_for_roll(CORNER_THREE.make_chance, 1.0, 0, 0.35)
	var game := GameState.new([forward], STARTER_PLAYBOOK, 2, seed_for_rebound)
	var unassisted := GameState.new([forward], STARTER_PLAYBOOK, 2, seed_for_rebound)
	var corner_index := game.hand.find(CORNER_THREE)

	assert_eq(game.call_play(corner_index, forward), GameState.PlayResult.REBOUND)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION - CORNER_THREE.call_cost)
	assert_eq(unassisted.call_play(corner_index), GameState.PlayResult.MISS)
	assert_eq(unassisted.active_side, GameState.Side.OPPONENT)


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
