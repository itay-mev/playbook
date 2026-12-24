extends GutTest


func _stats_with(stat: PlayerStats.Stat, value: int) -> PlayerStats:
	var stats := PlayerStats.new()
	stats.set_value(stat, value)
	return stats


func _player(
	position: Player.Position, stats: PlayerStats = null, ability: Ability = null,
) -> Player:
	var player := Player.new()
	player.position = position
	player.stats = stats
	player.ability = ability
	player.exhaustion_make_penalty = 0.0
	return player


func _shot(stat: PlayerStats.Stat, chance: float = 0.50, points: int = 2) -> Play:
	var play := Play.new()
	play.shot_stat = stat
	play.make_chance = chance
	play.points = points
	return play


func _pass_play() -> Play:
	var play := Play.new()
	play.court_roles = Play.CourtRoles.PASS
	play.pass_lane = Play.PassLane.PERIMETER
	play.make_chance = 0.50
	play.points = 2
	return play


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _game(
	shooter: Player, play: Play, defender: Player = null, seed: int = 0,
) -> GameState:
	var defense: Array[Player] = []
	if defender != null:
		defense.append(defender)
	return GameState.new([shooter], _deck([play]), 1, seed, _deck([]), defense, false)


func _preview(shooter: Player, play: Play, defender: Player = null) -> PlayContext:
	return _game(shooter, play, defender).preview_call(0, shooter, null, defender)


func _pass_preview(
	passer: Player, receiver: Player, defender: Player, play: Play,
) -> PlayContext:
	var game := GameState.new(
		[passer, receiver], _deck([play]), 1, 0, _deck([]), [defender], false,
	)
	return game.preview_call(0, receiver, null, defender)


func _seed_for_roll(minimum: float, maximum: float) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in range(1000):
		rng.seed = seed
		var roll := rng.randf()
		if roll >= minimum and roll < maximum:
			return seed
	fail_test("Could not find a seed with a roll in [%f, %f)." % [minimum, maximum])
	return 0


func test_player_without_stats_reads_neutral_and_keeps_legacy_chances() -> void:
	var bare := _player(Player.Position.PG)
	assert_null(bare.stats)
	assert_eq(bare.stat_value(PlayerStats.Stat.CLOSE_SHOT), PlayerStats.NEUTRAL)
	assert_eq(bare.stat_value(PlayerStats.Stat.STAMINA), PlayerStats.NEUTRAL)
	assert_true(PlayerStats.new().is_neutral())

	var play := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.50, 3)
	var explicit := _player(Player.Position.PG, PlayerStats.new())
	var bare_preview := _preview(bare, play)
	var explicit_preview := _preview(explicit, play)
	assert_almost_eq(bare_preview.make_chance, 0.50, 0.0001)
	assert_almost_eq(explicit_preview.make_chance, 0.50, 0.0001)
	assert_almost_eq(bare_preview.turnover_chance, 0.0, 0.0001)
	assert_almost_eq(bare_preview.rebound_chance, 0.0, 0.0001)
	assert_null(bare_preview.offensive_rebounder)

	var bare_game := _game(bare, play, null, 11)
	var explicit_game := _game(explicit, play, null, 11)
	assert_eq(
		bare_game.call_play(0, bare),
		explicit_game.call_play(0, explicit),
		"A missing sheet and an all-50 sheet must resolve identically.",
	)
	assert_eq(bare_game.player_score, explicit_game.player_score)


func test_game_iq_appends_to_saved_ids_and_uses_the_standard_rating_scale() -> void:
	var names := ["CLOSE_SHOT", "DRIVING_LAYUP", "MID_RANGE_SHOT", "THREE_POINT_SHOT", "FREE_THROW",
		"PASS_ACCURACY", "BALL_HANDLE", "SPEED_WITH_BALL", "INTERIOR_DEFENSE", "PERIMETER_DEFENSE",
		"STEAL", "BLOCK", "OFFENSIVE_REBOUND", "DEFENSIVE_REBOUND", "SPEED", "STRENGTH",
		"VERTICAL", "STAMINA", "AGGRESSION", "GAME_IQ"]
	for index: int in names.size():
		assert_eq(PlayerStats.Stat[names[index]], index, names[index])
	var player := _player(Player.Position.SF)
	assert_eq(player.stat_value(PlayerStats.Stat.GAME_IQ), 50)
	player.stats = PlayerStats.new()
	player.stats.set_value(PlayerStats.Stat.GAME_IQ, -1)
	assert_eq(player.stat_value(PlayerStats.Stat.GAME_IQ), 0)
	assert_false(player.stats.is_neutral())
	player.stats.game_iq = 100
	assert_eq(player.stat_value(PlayerStats.Stat.GAME_IQ), 99)


func test_position_defaults_are_stored_on_the_player_and_fit_their_archetype() -> void:
	var guard := _player(Player.Position.PG, PlayerStats.for_position(Player.Position.PG))
	var wing := _player(Player.Position.SG, PlayerStats.for_position(Player.Position.SG))
	var big := _player(Player.Position.C, PlayerStats.for_position(Player.Position.C))
	for player: Player in [guard, wing, big]:
		assert_not_null(player.stats)
		for stat: int in PlayerStats.Stat.values():
			assert_between(player.stats.value_of(stat), 40, 90, "%s %s" % [player.position, stat])

	assert_gt(big.stats.interior_defense, guard.stats.interior_defense)
	assert_gt(big.stats.offensive_rebound, guard.stats.offensive_rebound)
	assert_gt(big.stats.defensive_rebound, guard.stats.defensive_rebound)
	assert_gt(big.stats.strength, guard.stats.strength)
	assert_gt(big.stats.block, guard.stats.block)
	assert_gt(guard.stats.pass_accuracy, big.stats.pass_accuracy)
	assert_gt(guard.stats.ball_handle, big.stats.ball_handle)
	assert_gt(guard.stats.speed, big.stats.speed)
	assert_gt(guard.stats.three_point_shot, big.stats.three_point_shot)

	var sheet := PlayerStats.for_position(Player.Position.C)
	var center := _player(Player.Position.C, sheet)
	var game := _game(center, _shot(PlayerStats.Stat.CLOSE_SHOT, 0.0))
	game.call_play(0, center)
	assert_same(center.stats, sheet, "Stats stay on the Player resource through resolution.")
	assert_eq(center.stats.close_shot, sheet.close_shot)


func test_each_shooting_stat_scales_its_shot_category() -> void:
	for stat: int in [
		PlayerStats.Stat.CLOSE_SHOT,
		PlayerStats.Stat.DRIVING_LAYUP,
		PlayerStats.Stat.MID_RANGE_SHOT,
		PlayerStats.Stat.THREE_POINT_SHOT,
		PlayerStats.Stat.FREE_THROW,
	]:
		var play := _shot(stat, 0.50)
		var low := _preview(_player(Player.Position.PG, _stats_with(stat, 40)), play)
		var high := _preview(_player(Player.Position.PG, _stats_with(stat, 90)), play)
		assert_gt(high.make_chance, low.make_chance, PlayerStats.Stat.keys()[stat])
		assert_between(high.make_chance, 0.0, 1.0, PlayerStats.Stat.keys()[stat])


func test_three_point_stat_turns_a_seeded_miss_into_a_make() -> void:
	var play := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.40, 3)
	# 40 scales 0.40 to 0.376, 90 scales it to 0.496.
	var seed := _seed_for_roll(0.376, 0.496)
	var low := _player(Player.Position.SG, _stats_with(PlayerStats.Stat.THREE_POINT_SHOT, 40))
	var high := _player(Player.Position.SG, _stats_with(PlayerStats.Stat.THREE_POINT_SHOT, 90))
	var low_game := _game(low, play, null, seed)
	var high_game := _game(high, play, null, seed)
	assert_eq(low_game.call_play(0, low), GameState.PlayResult.MISS)
	assert_eq(high_game.call_play(0, high), GameState.PlayResult.MAKE)
	assert_eq(low_game.player_score, 0)
	assert_eq(high_game.player_score, 3)


func test_pass_accuracy_and_ball_handle_reduce_forced_turnovers() -> void:
	var pass_play := _pass_play()
	var receiver := _player(Player.Position.SG)
	var defender := _player(Player.Position.SF, PlayerStats.new(), Lockdown.new())
	var low_pass := _pass_preview(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.PASS_ACCURACY, 40)),
		receiver, defender, pass_play,
	)
	var high_pass := _pass_preview(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.PASS_ACCURACY, 90)),
		receiver, defender, pass_play,
	)
	var neutral_pass := _pass_preview(_player(Player.Position.PG), receiver, defender, pass_play)
	assert_almost_eq(neutral_pass.turnover_chance, 0.35, 0.0001)
	assert_lt(high_pass.turnover_chance, neutral_pass.turnover_chance)
	assert_gt(low_pass.turnover_chance, neutral_pass.turnover_chance)

	var drive := _shot(PlayerStats.Stat.DRIVING_LAYUP, 0.50)
	drive.court_roles = Play.CourtRoles.HANDLER
	drive.tags = [&"drive"]
	var low_handle := _player(
		Player.Position.PG, _stats_with(PlayerStats.Stat.BALL_HANDLE, 40),
	)
	var high_handle := _player(
		Player.Position.PG, _stats_with(PlayerStats.Stat.BALL_HANDLE, 90),
	)
	var low_drive := _game(low_handle, drive, defender).preview_call(0, low_handle, null, defender)
	var high_drive := _game(high_handle, drive, defender).preview_call(
		0, high_handle, null, defender,
	)
	assert_lt(high_drive.turnover_chance, low_drive.turnover_chance)


func test_steal_creates_and_scales_forced_turnover_pressure() -> void:
	var pass_play := _pass_play()
	var passer := _player(Player.Position.PG)
	var receiver := _player(Player.Position.SG)
	var low_defender := _player(Player.Position.SF, _stats_with(PlayerStats.Stat.STEAL, 40))
	var high_defender := _player(Player.Position.SF, _stats_with(PlayerStats.Stat.STEAL, 90))
	var low := _pass_preview(passer, receiver, low_defender, pass_play)
	var high := _pass_preview(passer, receiver, high_defender, pass_play)
	assert_almost_eq(low.turnover_chance, 0.0, 0.0001)
	assert_almost_eq(high.turnover_chance, 0.16, 0.0001)
	assert_gt(high.turnover_chance, low.turnover_chance)

	var lockdown_defender := _player(
		Player.Position.SF, _stats_with(PlayerStats.Stat.STEAL, 90), Lockdown.new(),
	)
	var stacked := _pass_preview(passer, receiver, lockdown_defender, pass_play)
	assert_gt(stacked.turnover_chance, high.turnover_chance, "Lockdown stacks on steal pressure.")


func test_interior_and_perimeter_defense_contest_the_right_shots() -> void:
	var shooter := _player(Player.Position.PG)
	var paint := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var jumper := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.50)
	var neutral_big := _player(Player.Position.C, PlayerStats.new())
	var interior_big := _player(
		Player.Position.C, _stats_with(PlayerStats.Stat.INTERIOR_DEFENSE, 90),
	)
	var paint_plain := _preview(shooter, paint, neutral_big)
	var paint_contested := _preview(shooter, paint, interior_big)
	var jumper_plain := _preview(shooter, jumper, neutral_big)
	var jumper_versus_big := _preview(shooter, jumper, interior_big)
	assert_lt(paint_contested.make_chance, paint_plain.make_chance)
	assert_almost_eq(jumper_versus_big.make_chance, jumper_plain.make_chance, 0.0001)

	var perimeter_wing := _player(
		Player.Position.SG, _stats_with(PlayerStats.Stat.PERIMETER_DEFENSE, 90),
	)
	assert_lt(
		_preview(shooter, jumper, perimeter_wing).make_chance,
		jumper_plain.make_chance,
	)
	assert_almost_eq(
		_preview(shooter, paint, perimeter_wing).make_chance,
		paint_plain.make_chance,
		0.0001,
	)


func test_block_vertical_and_strength_shift_paint_finishes() -> void:
	var paint := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var shooter := _player(Player.Position.PG)
	var base_preview := _preview(shooter, paint, _player(Player.Position.C, PlayerStats.new()))
	var blocked_preview := _preview(
		shooter, paint, _player(Player.Position.C, _stats_with(PlayerStats.Stat.BLOCK, 90)),
	)
	var tall_preview := _preview(
		shooter, paint, _player(Player.Position.C, _stats_with(PlayerStats.Stat.VERTICAL, 90)),
	)
	var strong_shooter := _player(
		Player.Position.PG, _stats_with(PlayerStats.Stat.STRENGTH, 90),
	)
	var strong := _preview(strong_shooter, paint, _player(Player.Position.C)).make_chance
	assert_lt(blocked_preview.make_chance, base_preview.make_chance)
	assert_lt(tall_preview.make_chance, base_preview.make_chance)
	assert_gt(blocked_preview.block_chance, base_preview.block_chance)
	assert_gt(tall_preview.block_chance, base_preview.block_chance)
	assert_gt(strong, base_preview.make_chance)


func test_blocked_misses_keep_the_rebound_contract_and_use_no_extra_rng() -> void:
	var shot := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var neutral_shooter := _player(Player.Position.PG)
	var blocked_shooter := _player(Player.Position.PG)
	var neutral_defender := _player(Player.Position.C, PlayerStats.new())
	var block_sheet := _stats_with(PlayerStats.Stat.BLOCK, 90)
	block_sheet.vertical = 90
	var blocker := _player(Player.Position.C, block_sheet)
	var blocked_preview := _preview(blocked_shooter, shot, blocker)
	var seed := _seed_for_roll(
		blocked_preview.make_chance,
		blocked_preview.make_chance + blocked_preview.block_chance,
	)
	var neutral_game := _game(neutral_shooter, shot, neutral_defender, seed)
	var blocked_game := _game(blocked_shooter, shot, blocker, seed)
	var neutral_outcome := neutral_game.resolve_call(0, neutral_shooter, null, neutral_defender)
	var blocked_outcome := blocked_game.resolve_call(0, blocked_shooter, null, blocker)

	assert_eq(neutral_outcome.result, GameState.PlayResult.MAKE)
	assert_eq(blocked_outcome.result, GameState.PlayResult.MISS)
	assert_eq(neutral_outcome.events[1].kind, GameState.EventKind.SHOT_MADE)
	assert_false(neutral_outcome.events[1].blocked)
	assert_eq(blocked_outcome.events[1].kind, GameState.EventKind.SHOT_MISSED)
	assert_true(blocked_outcome.events[1].blocked)
	assert_eq(blocked_outcome.events[2].kind, GameState.EventKind.REBOUND)
	assert_eq(neutral_game._rng.state, blocked_game._rng.state)


func test_strength_changes_shipped_screen_and_post_contact_chances() -> void:
	var pick_and_pop := load("res://resources/plays/pick_and_pop.tres") as Play
	var post_fadeaway := load("res://resources/plays/post_fadeaway.tres") as Play
	var defender := _player(Player.Position.C, PlayerStats.new())
	var handler := _player(Player.Position.PG)
	var neutral_screener := _player(Player.Position.C, PlayerStats.new())
	var strong_screener := _player(
		Player.Position.C, _stats_with(PlayerStats.Stat.STRENGTH, 90),
	)
	var neutral_screen_game := GameState.new(
		[handler, neutral_screener], _deck([pick_and_pop]), 1, 0, _deck([]), [defender], false,
	)
	var strong_screen_game := GameState.new(
		[handler, strong_screener], _deck([pick_and_pop]), 1, 0, _deck([]), [defender], false,
	)
	var neutral_screen := neutral_screen_game.preview_call(
		0, handler, neutral_screener, defender,
	)
	var strong_screen := strong_screen_game.preview_call(
		0, handler, strong_screener, defender,
	)
	assert_eq(strong_screen.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(neutral_screen.make_chance, pick_and_pop.make_chance, 0.0001)
	assert_gt(strong_screen.make_chance, neutral_screen.make_chance)

	var neutral_post := _player(Player.Position.C, PlayerStats.new())
	var strong_post := _player(Player.Position.C, _stats_with(PlayerStats.Stat.STRENGTH, 90))
	var neutral_post_game := _game(neutral_post, post_fadeaway, defender)
	var strong_post_game := _game(strong_post, post_fadeaway, defender)
	neutral_post_game.possession_context._enter_post(neutral_post)
	strong_post_game.possession_context._enter_post(strong_post)
	var neutral_post_chance := neutral_post_game.preview_call(0, neutral_post, null, defender).make_chance
	var strong_post_chance := strong_post_game.preview_call(0, strong_post, null, defender).make_chance
	assert_almost_eq(neutral_post_chance, post_fadeaway.make_chance, 0.0001)
	assert_gt(strong_post_chance, neutral_post_chance)


func test_speed_with_ball_and_speed_boost_drive_and_transition_finishes() -> void:
	var drive := _shot(PlayerStats.Stat.DRIVING_LAYUP, 0.50)
	var slow := _preview(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.SPEED_WITH_BALL, 40)), drive,
	)
	var fast := _preview(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.SPEED_WITH_BALL, 90)), drive,
	)
	assert_gt(fast.make_chance, slow.make_chance)

	var transition := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	transition.requires_transition = true
	var slow_game := _game(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.SPEED, 40)), transition,
	)
	var fast_game := _game(
		_player(Player.Position.PG, _stats_with(PlayerStats.Stat.SPEED, 90)), transition,
	)
	slow_game.possession_context._transition_available = true
	fast_game.possession_context._transition_available = true
	var slow_transition := slow_game.preview_call(0, slow_game.roster[0])
	var fast_transition := fast_game.preview_call(0, fast_game.roster[0])
	assert_eq(slow_transition.reason, PlayContext.IllegalReason.NONE)
	assert_gt(fast_transition.make_chance, slow_transition.make_chance)


func test_offensive_and_defensive_rebound_stats_decide_the_board() -> void:
	var shot := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var weak := _player(
		Player.Position.C, _stats_with(PlayerStats.Stat.OFFENSIVE_REBOUND, 40),
	)
	var strong := _player(
		Player.Position.C, _stats_with(PlayerStats.Stat.OFFENSIVE_REBOUND, 90),
	)
	var soft_defense := _player(Player.Position.PG, PlayerStats.new())
	var weak_preview := _preview(weak, shot, soft_defense)
	var strong_preview := _preview(strong, shot, soft_defense)
	assert_almost_eq(weak_preview.rebound_chance, 0.0, 0.0001)
	assert_null(weak_preview.offensive_rebounder)
	assert_same(strong_preview.offensive_rebounder, strong)
	assert_almost_eq(strong_preview.rebound_chance, 0.16, 0.0001)

	var elite_rebounder := _player(
		Player.Position.PG, _stats_with(PlayerStats.Stat.DEFENSIVE_REBOUND, 90),
	)
	var tall_defender := _player(
		Player.Position.PG, _stats_with(PlayerStats.Stat.VERTICAL, 90),
	)
	assert_lt(
		_preview(strong, shot, elite_rebounder).rebound_chance,
		strong_preview.rebound_chance,
	)
	assert_lt(
		_preview(strong, shot, tall_defender).rebound_chance,
		strong_preview.rebound_chance,
	)


func test_stamina_99_avoids_about_seven_in_ten_exhaustion_rolls() -> void:
	var player := _player(Player.Position.PG, _stats_with(PlayerStats.Stat.STAMINA, 99))
	var game := _game(player, _shot(PlayerStats.Stat.CLOSE_SHOT, 0.0))
	game._rng.seed = _seed_for_roll(0.0, 0.70)
	assert_false(game._stamina_allows_exhaustion(player))
	game._rng.seed = _seed_for_roll(0.70, 1.0)
	assert_true(game._stamina_allows_exhaustion(player))
	player.stats.stamina = PlayerStats.NEUTRAL
	assert_true(game._stamina_allows_exhaustion(player))


func test_sharpshooter_stacks_on_top_of_the_three_point_stat() -> void:
	var play := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.40, 3)
	var sheet := _stats_with(PlayerStats.Stat.THREE_POINT_SHOT, 90)
	var without := _preview(_player(Player.Position.SG, sheet), play)
	var with_ability := _preview(
		_player(Player.Position.SG, sheet, Sharpshooter.new()), play,
	)
	var neutral := _preview(_player(Player.Position.SG, PlayerStats.new()), play)
	assert_gt(without.make_chance, neutral.make_chance)
	assert_almost_eq(
		with_ability.make_chance - without.make_chance,
		Sharpshooter.THREE_POINT_BONUS,
		0.0001,
	)


func test_lockdown_turnover_chance_scales_with_defender_steal() -> void:
	var pass_play := _pass_play()
	var passer := _player(Player.Position.PG)
	var receiver := _player(Player.Position.SG)
	var low := _pass_preview(
		passer, receiver,
		_player(Player.Position.SF, _stats_with(PlayerStats.Stat.STEAL, 40), Lockdown.new()),
		pass_play,
	)
	var neutral := _pass_preview(
		passer, receiver,
		_player(Player.Position.SF, PlayerStats.new(), Lockdown.new()),
		pass_play,
	)
	var high := _pass_preview(
		passer, receiver,
		_player(Player.Position.SF, _stats_with(PlayerStats.Stat.STEAL, 90), Lockdown.new()),
		pass_play,
	)
	assert_almost_eq(neutral.turnover_chance, 0.35, 0.0001)
	assert_lt(low.turnover_chance, neutral.turnover_chance)
	assert_gt(high.turnover_chance, neutral.turnover_chance)


func test_glass_cleaner_stacks_on_the_offensive_rebound_stat() -> void:
	var play := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var defender := _player(Player.Position.PG, PlayerStats.new())
	var neutral := _player(Player.Position.PF, PlayerStats.new(), GlassCleaner.new())
	var high := _player(
		Player.Position.PF, _stats_with(PlayerStats.Stat.OFFENSIVE_REBOUND, 90),
		GlassCleaner.new(),
	)
	var low := _player(
		Player.Position.PF, _stats_with(PlayerStats.Stat.OFFENSIVE_REBOUND, 40),
		GlassCleaner.new(),
	)
	var neutral_preview := _preview(neutral, play, defender)
	var high_preview := _preview(high, play, defender)
	var low_preview := _preview(low, play, defender)
	assert_almost_eq(neutral_preview.rebound_chance, 0.35, 0.0001)
	assert_same(neutral_preview.offensive_rebounder, neutral)
	assert_gt(high_preview.rebound_chance, neutral_preview.rebound_chance)
	assert_lt(low_preview.rebound_chance, neutral_preview.rebound_chance)


func test_rim_protector_stacks_on_interior_defense_and_block() -> void:
	var play := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.50)
	var shooter := _player(Player.Position.PG)
	var sheet := _stats_with(PlayerStats.Stat.INTERIOR_DEFENSE, 90)
	sheet.set_value(PlayerStats.Stat.BLOCK, 90)
	var plain := _preview(shooter, play, _player(Player.Position.C, sheet))
	var protecting := _preview(
		shooter, play, _player(Player.Position.C, sheet, RimProtector.new()),
	)
	assert_lt(protecting.make_chance, plain.make_chance)
	assert_eq(protecting.points, plain.points - RimProtector.CONTEST_POINT_REDUCTION)
	assert_almost_eq(
		plain.make_chance - protecting.make_chance,
		40 * RimProtector.INTERIOR_CONTEST_BONUS + 40 * RimProtector.BLOCK_CONTEST_BONUS,
		0.0001,
	)

	var neutral := _preview(
		shooter, play, _player(Player.Position.C, PlayerStats.new(), RimProtector.new()),
	)
	assert_almost_eq(neutral.make_chance, 0.50, 0.0001)


func test_shipped_shot_plays_declare_their_shooting_stat() -> void:
	var expected: Dictionary[StringName, PlayerStats.Stat] = {
		&"finish_drive": PlayerStats.Stat.DRIVING_LAYUP,
		&"isolation_drive": PlayerStats.Stat.DRIVING_LAYUP,
		&"fast_break": PlayerStats.Stat.DRIVING_LAYUP,
		&"baseline_reverse": PlayerStats.Stat.CLOSE_SHOT,
		&"alley_oop": PlayerStats.Stat.CLOSE_SHOT,
		&"backdoor_cut": PlayerStats.Stat.CLOSE_SHOT,
		&"post_fadeaway": PlayerStats.Stat.MID_RANGE_SHOT,
		&"kick_out_three": PlayerStats.Stat.THREE_POINT_SHOT,
		&"corner_three": PlayerStats.Stat.THREE_POINT_SHOT,
		&"catch_and_shoot": PlayerStats.Stat.THREE_POINT_SHOT,
		&"logo_three": PlayerStats.Stat.THREE_POINT_SHOT,
		&"trail_three": PlayerStats.Stat.THREE_POINT_SHOT,
		&"pick_and_pop": PlayerStats.Stat.THREE_POINT_SHOT,
	}
	for id: StringName in expected:
		var play := load("res://resources/plays/%s.tres" % id) as Play
		assert_not_null(play, String(id))
		assert_eq(play.shot_stat, expected[id], String(id))

	var outlet := load("res://resources/situational/outlet_jumper.tres") as Play
	assert_not_null(outlet)
	assert_eq(outlet.shot_stat, PlayerStats.Stat.THREE_POINT_SHOT)
