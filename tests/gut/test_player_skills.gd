extends GutTest

const Skills := preload("res://scripts/player_skill.gd")
const Run := preload("res://scripts/campaign_run.gd")
const Alpha := preload("res://scripts/alpha_match.gd")
const ScreenPlay: Play = preload("res://resources/plays/pick_and_roll.tres")
const KickOutThree: Play = preload("res://resources/plays/kick_out_three.tres")


func _player(position: Player.Position = Player.Position.PG, skill_id: int = -1,
	plus := false, stats: PlayerStats = null) -> Player:
	var player := Player.new()
	player.position = position
	player.stats = stats
	player.exhaustion_make_penalty = 0.0
	if skill_id >= 0:
		player.skills = [Skills.create(skill_id, plus)]
	return player


func _shot(stat: PlayerStats.Stat = PlayerStats.Stat.THREE_POINT_SHOT,
	chance := 0.50, tags: Array[StringName] = []) -> Play:
	var play := Play.new()
	play.shot_stat = stat
	play.make_chance = chance
	play.points = 3 if stat == PlayerStats.Stat.THREE_POINT_SHOT else 2
	play.tags = tags
	return play


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _game(player: Player, play: Play, defender: Player = null,
	teammates: Array[Player] = [], seed := 0) -> GameState:
	var roster: Array[Player] = [player]
	roster.append_array(teammates)
	var defense: Array[Player] = []
	if defender != null:
		defense.append(defender)
	return GameState.new(roster, _deck([play]), 1, seed, _deck([]), defense, false)


func _preview(player: Player, play: Play, defender: Player = null) -> PlayContext:
	return _game(player, play, defender).preview_call(0, player, null, defender)


func _seed_for_first_roll_below(maximum: float) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in 10000:
		rng.seed = seed
		if rng.randf() < maximum:
			return seed
	fail_test("Could not find a seed below %f" % maximum)
	return 0


func _seed_for_first_roll_at_least(minimum: float) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in 10000:
		rng.seed = seed
		if rng.randf() >= minimum:
			return seed
	fail_test("Could not find a seed at least %f" % minimum)
	return 0


func _seed_for_miss_and_rebound(rebound_chance: float) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in 10000:
		rng.seed = seed
		if rng.randf() >= 0.0 and rng.randf() < rebound_chance:
			return seed
	fail_test("Could not find a miss followed by a rebound roll below %f" % rebound_chance)
	return 0


func test_shooting_skills_stack_and_stop_at_guaranteed_make() -> void:
	var catch_shoot := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.50, [&"catch_and_shoot"])
	assert_almost_eq(_preview(_player(Player.Position.SG, Skills.SkillId.SNIPER),
		catch_shoot).make_chance, 0.60, 0.0001)
	var sniper_plus := _preview(_player(Player.Position.SG, Skills.SkillId.SNIPER, true),
		catch_shoot)
	assert_almost_eq(sniper_plus.make_chance, 0.70, 0.0001)
	assert_eq(sniper_plus.skill_heat_on_make, 1)
	var capped := _preview(_player(Player.Position.SG, Skills.SkillId.SNIPER, true),
		_shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.95, [&"catch_and_shoot"]))
	assert_almost_eq(capped.make_chance, 1.0, 0.0001)
	assert_almost_eq(_preview(_player(Player.Position.SF, Skills.SkillId.SLASHER),
		_shot(PlayerStats.Stat.DRIVING_LAYUP, 0.50, [&"drive"])).make_chance, 0.60, 0.0001)
	var wall := _player(Player.Position.C, Skills.SkillId.SLASHER, true)
	var contesting_big := Player.new()
	contesting_big.stats = PlayerStats.new()
	contesting_big.stats.interior_defense = 99
	var contested_drive := _preview(wall,
		_shot(PlayerStats.Stat.DRIVING_LAYUP, 0.50, [&"drive"]), contesting_big)
	assert_almost_eq(contested_drive.make_chance, 0.70, 0.0001,
		"Slasher Plus removes the paint contest penalty")


func test_post_technician_plus_reduces_exhaustion_and_normal_does_not() -> void:
	var post := _shot(PlayerStats.Stat.CLOSE_SHOT, 1.0, [&"post"])
	var normal := _player(Player.Position.C, Skills.SkillId.POST_TECHNICIAN)
	var plus := _player(Player.Position.C, Skills.SkillId.POST_TECHNICIAN, true)
	var normal_game := _game(normal, post)
	var plus_game := _game(plus, post)
	assert_eq(normal_game.resolve_call(0, normal).result, GameState.PlayResult.MAKE)
	assert_eq(plus_game.resolve_call(0, plus).result, GameState.PlayResult.MAKE)
	assert_eq(normal_game.get_player_exhaustion(normal), 1)
	assert_eq(plus_game.get_player_exhaustion(plus), 0)
	assert_almost_eq(_preview(normal, post).make_chance, 1.0, 0.0001)
	assert_almost_eq(_preview(plus, post).make_chance, 1.0, 0.0001)


func test_brick_wall_bonus_is_limited_to_handler_or_roll_man_and_banks_refund() -> void:
	var handler := _player()
	var normal_screener := _player(Player.Position.C, Skills.SkillId.BRICK_WALL)
	var screener := _player(Player.Position.C, Skills.SkillId.BRICK_WALL, true)
	var play := _shot(PlayerStats.Stat.DRIVING_LAYUP, 0.50, [&"pick_and_roll"])
	play.court_roles = Play.CourtRoles.SCREEN
	var game := _game(handler, play, null, [screener])
	var context := PlayContext.new(play)
	context.handler = handler
	context.actor = handler
	context.shooter = handler
	context.screener = screener
	assert_true(game._apply_player_skills(context))
	assert_almost_eq(context.make_chance, 0.65, 0.0001)
	assert_eq(context.skill_refund_on_make, 1)
	var normal_context := PlayContext.new(play)
	normal_context.handler = handler
	normal_context.actor = handler
	normal_context.shooter = handler
	normal_context.screener = normal_screener
	assert_true(game._apply_player_skills(normal_context))
	assert_almost_eq(normal_context.make_chance, 0.60, 0.0001)
	assert_eq(normal_context.skill_refund_on_make, 0)
	var unrelated := PlayContext.new(play)
	unrelated.handler = handler
	unrelated.actor = handler
	unrelated.shooter = _player(Player.Position.SF)
	unrelated.screener = screener
	assert_false(game._apply_player_skills(unrelated))
	assert_eq(unrelated.skill_refund_on_make, 0)
	var finish := _shot(PlayerStats.Stat.DRIVING_LAYUP, 1.0, [&"drive"])
	finish.required_phases = [PossessionContext.Phase.SCREEN]
	var live_game := GameState.new([handler, screener], _deck([ScreenPlay, finish]), 1, 0,
		_deck([]), [], false)
	var screen_index := live_game.hand.find(ScreenPlay)
	assert_gte(screen_index, 0)
	assert_eq(live_game.resolve_call(screen_index, handler, screener).result,
		GameState.PlayResult.SETUP)
	var finish_index := live_game.hand.find(finish)
	assert_eq(live_game.resolve_call(finish_index, handler).result, GameState.PlayResult.MAKE)
	assert_eq(live_game.get_pending_play_calls(GameState.Side.PLAYER), 1)


func test_dimer_applies_to_last_passer_and_plus_stops_interceptions() -> void:
	var normal_passer := _player(Player.Position.PG, Skills.SkillId.DIMER)
	var passer := _player(Player.Position.PG, Skills.SkillId.DIMER, true)
	var shooter := _player(Player.Position.SG)
	var game := _game(shooter, _shot(), null, [passer])
	game._possession_last_passer = normal_passer
	game._possession_last_pass_receiver = shooter
	assert_almost_eq(game.preview_call(0, shooter).make_chance, 0.60, 0.0001)
	game._possession_last_passer = passer
	game._possession_last_pass_receiver = shooter
	var preview := game.preview_call(0, shooter)
	assert_almost_eq(preview.make_chance, 0.70, 0.0001)
	game._possession_last_pass_receiver = passer
	assert_almost_eq(game.preview_call(0, shooter).make_chance, 0.50, 0.0001)
	var kick_out := preload("res://resources/plays/kick_out_pass.tres")
	var pass_context := PlayContext.new(kick_out)
	pass_context.actor = passer
	pass_context.passer = passer
	pass_context.receiver = shooter
	assert_true(game._apply_player_skills(pass_context))
	assert_true(pass_context.prevent_interception)
	var return_pass := preload("res://resources/plays/return_pass.tres")
	var return_context := PlayContext.new(return_pass)
	return_context.passer = passer
	return_context.receiver = shooter
	assert_false(game._apply_player_skills(return_context))
	assert_false(return_context.prevent_interception)
	var before := game._rng.state
	game.preview_call(0, shooter)
	assert_eq(game._rng.state, before, "Skill preview does not advance resolution RNG")


func test_ankle_breaker_halves_steal_pressure_and_banks_made_iso_refund() -> void:
	var defender := Player.new()
	defender.stats = PlayerStats.new()
	defender.stats.steal = 99
	var iso := _shot(PlayerStats.Stat.DRIVING_LAYUP, 1.0, [&"isolation"])
	var normal := _preview(_player(Player.Position.PG, Skills.SkillId.ANKLE_BREAKER), iso, defender)
	var plus_game := _game(_player(Player.Position.PG, Skills.SkillId.ANKLE_BREAKER, true), iso,
		defender, [], _seed_for_first_roll_at_least(0.098))
	var plus := plus_game.preview_call(0, plus_game.roster[0], null, defender)
	assert_almost_eq(normal.turnover_chance, 0.098, 0.0001)
	assert_almost_eq(plus.turnover_chance, 0.098, 0.0001)
	assert_eq(plus.skill_refund_on_make, 1)
	assert_eq(plus_game.resolve_call(0, plus_game.roster[0], null, defender).result,
		GameState.PlayResult.MAKE)
	assert_eq(plus_game.get_pending_play_calls(GameState.Side.PLAYER), 1)


func test_clutch_is_late_close_and_plus_unlocks_heat_check_early() -> void:
	var play := _shot(PlayerStats.Stat.THREE_POINT_SHOT)
	var player := _player(Player.Position.SG, Skills.SkillId.CLUTCH)
	var game := _game(player, play)
	game._remaining_possessions = 3
	assert_almost_eq(game.preview_call(0, player).make_chance, 0.50, 0.0001)
	game._remaining_possessions = 2
	game.player_score = 4
	assert_almost_eq(game.preview_call(0, player).make_chance, 0.60, 0.0001)
	game.player_score = 6
	assert_almost_eq(game.preview_call(0, player).make_chance, 0.50, 0.0001)
	var heat_check := _shot()
	heat_check.is_heat_check = true
	var plus_player := _player(Player.Position.SG, Skills.SkillId.CLUTCH, true)
	var plus_game := _game(plus_player, heat_check)
	plus_game._player_conditions[plus_player].heat = plus_player.heat_cap - 1
	assert_eq(plus_game.preview_call(0, plus_player).reason, PlayContext.IllegalReason.NONE)
	var normal_game := _game(_player(Player.Position.SG, Skills.SkillId.CLUTCH), heat_check)
	assert_eq(normal_game.preview_call(0, normal_game.roster[0]).reason,
		PlayContext.IllegalReason.INSUFFICIENT_HEAT)


func test_board_crasher_and_eraser_add_event_contingent_calls() -> void:
	var rebound_stats := PlayerStats.new()
	rebound_stats.offensive_rebound = 80
	var board_player := _player(Player.Position.PF, Skills.SkillId.BOARD_CRASHER, true, rebound_stats)
	var normal_board := _player(Player.Position.PF, Skills.SkillId.BOARD_CRASHER, false, rebound_stats)
	var board_context := _preview(board_player, _shot(PlayerStats.Stat.CLOSE_SHOT))
	assert_true(board_context.rebound_chance >= 0.20)
	assert_eq(board_context.skill_refund_on_offensive_rebound, 1)
	var normal_board_context := _preview(normal_board, _shot(PlayerStats.Stat.CLOSE_SHOT))
	assert_true(normal_board_context.rebound_chance >= 0.10)
	assert_eq(normal_board_context.skill_refund_on_offensive_rebound, 0)
	var board_game := _game(board_player,
		_shot(PlayerStats.Stat.CLOSE_SHOT, 0.0), null, [], _seed_for_miss_and_rebound(0.396))
	assert_eq(board_game.resolve_call(0, board_player).result, GameState.PlayResult.REBOUND)
	assert_eq(board_game.get_pending_play_calls(GameState.Side.PLAYER), 1)

	var eraser_stats := PlayerStats.new()
	eraser_stats.block = 99
	eraser_stats.vertical = 99
	var eraser := _player(Player.Position.C, Skills.SkillId.ERASER, true, eraser_stats)
	var normal_eraser := _player(Player.Position.C, Skills.SkillId.ERASER, false, eraser_stats)
	var attacker := _player(Player.Position.PF)
	var paint := _shot(PlayerStats.Stat.CLOSE_SHOT, 0.0)
	var defense_game := _game(attacker, paint, eraser,
		[], _seed_for_first_roll_below(0.3715))
	var block_preview := defense_game.preview_call(0, attacker, null, eraser)
	assert_true(block_preview.block_chance >= 0.20)
	assert_eq(block_preview.skill_refund_on_block, 1)
	var normal_defense_game := _game(attacker, paint, normal_eraser)
	var normal_block_preview := normal_defense_game.preview_call(0, attacker, null, normal_eraser)
	assert_true(normal_block_preview.block_chance >= 0.10)
	assert_eq(normal_block_preview.skill_refund_on_block, 0)
	var missed := defense_game.resolve_call(0, attacker, null, eraser)
	assert_eq(missed.result, GameState.PlayResult.MISS)
	assert_eq(defense_game.active_side, GameState.Side.OPPONENT)
	assert_eq(defense_game.play_calls, GameState.CALLS_PER_POSSESSION + 1)


func test_clamps_deadeye_and_relocator_modify_contest_math() -> void:
	var defender_stats := PlayerStats.new()
	defender_stats.perimeter_defense = 99
	var defender := _player(Player.Position.SF, Skills.SkillId.CLAMPS, true, defender_stats)
	var jumper := _shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.80)
	var clamps := _preview(_player(), jumper, defender)
	assert_almost_eq(clamps.make_chance, 0.4285, 0.0001)
	assert_almost_eq(clamps.skill_turnover_on_contested_miss, 0.20, 0.0001)
	var plain_defender := _player(Player.Position.SF)
	plain_defender.stats = defender_stats
	var normal_clamps_defender := _player(Player.Position.SF, Skills.SkillId.CLAMPS)
	normal_clamps_defender.stats = defender_stats
	var normal_clamps := _preview(_player(), jumper, normal_clamps_defender)
	var plain_clamps_control := _preview(_player(), jumper, plain_defender)
	assert_almost_eq(normal_clamps.make_chance, plain_clamps_control.make_chance - 0.10, 0.0001)
	assert_eq(normal_clamps.skill_turnover_on_contested_miss, 0.0)
	var deadeye := _preview(_player(Player.Position.SG, Skills.SkillId.DEADEYE), jumper,
		plain_defender)
	var deadeye_plus := _preview(_player(Player.Position.SG, Skills.SkillId.DEADEYE, true), jumper,
		plain_defender)
	assert_almost_eq(deadeye.make_chance, 0.71425, 0.0001)
	assert_almost_eq(deadeye_plus.make_chance, 0.80, 0.0001)
	var relocator := _preview(_player(Player.Position.SG, Skills.SkillId.RELOCATOR, true),
		_shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.80, [&"spot_up"]), plain_defender)
	assert_almost_eq(relocator.make_chance, 1.0, 0.0001)
	assert_true(relocator.skill_open_shot)
	var normal_relocator := _preview(_player(Player.Position.SG, Skills.SkillId.RELOCATOR),
		_shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.80, [&"spot_up"]), plain_defender)
	var plain_relocator := _preview(_player(Player.Position.SG),
		_shot(PlayerStats.Stat.THREE_POINT_SHOT, 0.80, [&"spot_up"]), plain_defender)
	assert_almost_eq(normal_relocator.make_chance, plain_relocator.make_chance + 0.10, 0.0001)
	assert_false(normal_relocator.skill_open_shot)


func test_generated_dimer_candidate_enters_a_match_and_fires_on_a_live_kick_out() -> void:
	var seed_with_pg_dimer := -1
	var pg_pick := -1
	var pg_candidate := -1
	for seed in range(1, 129):
		var generated_run := Run.new(null, seed)
		var generated_draft := generated_run.make_draft()
		for pick_index in 5:
			if generated_draft[pick_index].position != Player.Position.PG:
				continue
			for candidate_index in 2:
				for skill_data: Dictionary in generated_draft[pick_index].candidates[candidate_index].skills:
					if int(skill_data.id) == Skills.SkillId.DIMER and not bool(skill_data.plus):
						seed_with_pg_dimer = seed
						pg_pick = pick_index
						pg_candidate = candidate_index
						break
				if seed_with_pg_dimer >= 0:
					break
			if seed_with_pg_dimer >= 0:
				break
		if seed_with_pg_dimer >= 0:
			break
	assert_gte(seed_with_pg_dimer, 1, "A deterministic generated PG draft candidate has normal Dimer")
	assert_gte(pg_pick, 0, "The generated Dimer candidate belongs to a PG draft pick")
	assert_gte(pg_candidate, 0, "The generated Dimer candidate has a candidate index")
	if seed_with_pg_dimer < 1 or pg_pick < 0 or pg_candidate < 0:
		return
	var run := Run.new(null, seed_with_pg_dimer)
	run.begin_draft()
	for pick_index in 5:
		assert_eq(run.choose_draft_candidate(pg_candidate if pick_index == pg_pick else 0), OK)
	var point_guard: Player
	for player: Player in run.roster:
		if player.position == Player.Position.PG:
			point_guard = player
	assert_not_null(point_guard)
	var has_normal_dimer := false
	for skill: PlayerSkill in point_guard.skills:
		if skill.skill_id == Skills.SkillId.DIMER and not skill.is_plus:
			has_normal_dimer = true
	assert_true(has_normal_dimer)
	var game := Alpha.start(run.roster, seed_with_pg_dimer, false, run.bench)
	var roller: Player
	for player: Player in run.roster:
		if player.position == Player.Position.C:
			roller = player
			break
	assert_eq(game.resolve_call(game.hand.find(ScreenPlay), point_guard, roller).result,
		GameState.PlayResult.SETUP)
	var kick_out_index := game.hand.find(KickOutThree)
	assert_gte(kick_out_index, 0)
	var receiver: Player = run.roster[Player.Position.SG]
	var preview := game.preview_call(kick_out_index, receiver)
	assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	var control_players: Array[Player] = []
	for player: Player in run.roster:
		var control := player.duplicate(true) as Player
		if control.position == Player.Position.PG:
			var control_skills: Array[PlayerSkill] = []
			for skill: PlayerSkill in control.skills:
				if skill.skill_id != Skills.SkillId.DIMER:
					control_skills.append(skill)
			control.skills = control_skills
		control_players.append(control)
	var control_game := Alpha.start(control_players, seed_with_pg_dimer, false, [], false)
	var control_roller: Player
	for player: Player in control_players:
		if player.position == Player.Position.C:
			control_roller = player
			break
	assert_eq(control_game.resolve_call(control_game.hand.find(ScreenPlay), control_players[Player.Position.PG], control_roller).result,
		GameState.PlayResult.SETUP)
	var control_preview := control_game.preview_call(control_game.hand.find(KickOutThree), control_players[Player.Position.SG])
	assert_almost_eq(preview.make_chance, minf(control_preview.make_chance + 0.10, 1.0), 0.0001)
	var outcome := game.resolve_call(kick_out_index, receiver)
	assert_true(outcome.events[1].kind in [GameState.EventKind.SHOT_MADE,
		GameState.EventKind.SHOT_MISSED])


func test_candidate_skills_are_seeded_unique_and_limited_to_two() -> void:
	var first := Run.new(null, 93217).make_draft()
	var second := Run.new(null, 93217).make_draft()
	assert_eq(first, second)
	var skill_count := 0
	var plus_count := 0
	var normal_count := 0
	var empty_count := 0
	for pick: Dictionary in first:
		for candidate: Dictionary in pick.candidates:
			var skills: Array = candidate.skills
			assert_true(skills.size() <= 2)
			var ids: Array[int] = []
			for skill: Dictionary in skills:
				ids.append(int(skill.id))
				skill_count += 1
				if skill.plus:
					plus_count += 1
				else:
					normal_count += 1
			assert_eq(ids.size(), ids.duplicate().size(), "One player never rolls a duplicate skill")
			if skills.is_empty():
				empty_count += 1
	assert_gt(empty_count, 0)
	assert_gt(skill_count, 0)
	assert_lte(plus_count, normal_count, "Plus appears less often than normal")
	assert_eq(Skills.CATALOG.size(), 12)


func test_selected_skills_persist_and_legacy_saves_load_without_them() -> void:
	var save_directory := "user://gut_player_skill_save_%d" % Time.get_ticks_usec()
	var run := Run.new(null, 93218)
	run.save_directory = save_directory
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	run.roster[0].skills = [
		Skills.create(Skills.SkillId.SNIPER, true),
		Skills.create(Skills.SkillId.POST_TECHNICIAN),
	]
	assert_eq(run.save_to_slot(0, true), OK)
	var loaded := Run.new(null, 1)
	loaded.save_directory = save_directory
	assert_eq(loaded.load_from_slot(0), OK)
	assert_eq(loaded.roster[0].skills.size(), 2)
	assert_eq(loaded.roster[0].skills[0].skill_id, Skills.SkillId.SNIPER)
	assert_true(loaded.roster[0].skills[0].is_plus)
	assert_eq(loaded.roster[0].skills[1].skill_id, Skills.SkillId.POST_TECHNICIAN)
	var legacy := loaded.to_dictionary()
	for player: Dictionary in legacy.roster + legacy.bench:
		player.erase("skills")
	var old_loaded := Run.new(null, 2)
	assert_eq(old_loaded.from_dictionary(legacy), OK)
	assert_true(old_loaded.roster[0].skills.is_empty())
	var path := ProjectSettings.globalize_path("%s/slot_1.json" % save_directory)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_directory))


func test_next_possession_call_bank_caps_each_side_at_one() -> void:
	var game := _game(_player(Player.Position.PG), _shot())
	game._bank_next_possession_call(GameState.Side.PLAYER, 2)
	game._bank_next_possession_call(GameState.Side.PLAYER, 1)
	assert_eq(game.get_pending_play_calls(GameState.Side.PLAYER), 1)
	assert_eq(game.get_pending_play_calls(GameState.Side.OPPONENT), 0)
	game._start_possession()
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION + 1)
	assert_eq(game.get_pending_play_calls(GameState.Side.PLAYER), 0)


func test_opening_exchange_costs_one_call_and_updates_only_the_selected_slot() -> void:
	var first := _shot()
	var stock := _shot()
	var game := _game(_player(Player.Position.PG), first)
	game._draw_piles[GameState.Side.PLAYER].append(stock)
	var before := game._rng.state
	assert_true(game.can_swap_opening_card(0, 1))
	assert_eq(game._rng.state, before)
	assert_eq(game.hand[0], first)
	assert_true(game.swap_opening_card(0, 1))
	assert_eq(game.hand[0], stock)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION - 1)
	assert_has(game._discard_piles[GameState.Side.PLAYER], first)
	assert_false(game.swap_opening_card(0, 1))


func test_opening_exchange_requires_a_replacement_and_preserves_the_hand_when_illegal() -> void:
	var first := _shot()
	var game := _game(_player(Player.Position.PG), first)
	assert_false(game.can_swap_opening_card(0, 1))
	assert_false(game.swap_opening_card(0, 1))
	assert_eq(game.hand[0], first)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)


func test_offensive_rebound_context_is_cleared_by_the_next_accepted_call() -> void:
	var rebounder := _player(Player.Position.PG)
	var game := _game(rebounder, _shot())
	game.possession_context._take_offensive_rebound(rebounder)
	assert_same(game.possession_context.last_offensive_rebounder, rebounder)
	var context := game.preview_call(0, rebounder)
	assert_same(game.possession_context.last_offensive_rebounder, rebounder)
	var events: Array[GameState.PossessionEvent] = []
	game._accept_call(context, events)
	assert_null(game.possession_context.last_offensive_rebounder)


func test_outlet_setup_carries_transition_to_the_new_handler() -> void:
	var passer := _player(Player.Position.PG)
	var receiver := _player(Player.Position.SG)
	var game := _game(passer, _shot(), null, [receiver])
	var outlet := Play.new()
	outlet.resolution = Play.Resolution.SETUP
	outlet.grants_transition_after_setup = true
	var context := PlayContext.new(outlet)
	context.passer = passer
	context.receiver = receiver
	var events: Array[GameState.PossessionEvent] = []
	game._resolve_setup(context, events)
	assert_same(game.ball_handler, receiver)
	assert_true(game.possession_context.transition_available)
	assert_true(events[0].transition_available)
