extends GutTest


func test_team_heat_stages_cap_and_round_attributes() -> void:
	var heat := TeamHeat.new()
	assert_eq(heat.stage, 0)
	assert_eq(heat.scale_attribute(50), 50)
	assert_eq(heat.add(), 1)
	assert_eq(heat.scale_attribute(50), 53)
	assert_eq(heat.scale_attribute(99), 99)
	assert_eq(heat.add(8), TeamHeat.MAX_STAGE)
	assert_eq(heat.scale_attribute(50), 58)
	assert_eq(heat.add(-9), 0)


func test_pressure_and_close_late_thresholds_are_shared() -> void:
	assert_eq(MatchContext.pressure_penalty(10, 9, 2), 0.0)
	assert_eq(MatchContext.pressure_penalty(9, 10, 2), 0.05)
	assert_eq(MatchContext.pressure_penalty(10, 9, 0), 0.05)
	assert_eq(MatchContext.pressure_penalty(9, 10, 0), 0.05)
	assert_eq(MatchContext.pressure_penalty(9, 10, 0, true), 0.0)
	assert_true(MatchContext.is_close_and_late(55, 50, 2))
	assert_false(MatchContext.is_close_and_late(56, 50, 2))
	assert_false(MatchContext.is_close_and_late(55, 50, 3))


func test_campaign_pressure_is_opt_in_and_stoic_is_exempt() -> void:
	var shooter := Player.new()
	shooter.traits.append(load("res://resources/traits/stoic.tres") as PlayerTrait)
	var play := Play.new()
	play.make_chance = 0.8
	var standalone := GameState.new([shooter], _deck([play]), 1, 4, _deck([]), [], false)
	standalone.opponent_score = 1
	standalone.add_player_heat(shooter, 1)
	assert_eq(standalone.get_pressure_penalty(shooter), 0.0)
	var campaign := GameState.new([shooter], _deck([play]), 1, 4, _deck([]), [], false, 1, [], true)
	campaign.opponent_score = 1
	campaign.add_player_heat(shooter, 1)
	assert_eq(campaign.get_pressure_penalty(shooter), 0.0)
	shooter.traits.clear()
	assert_eq(campaign.get_pressure_penalty(shooter), 0.05)


func test_slowed_individual_heat_carries_half_steps_and_clears_at_cap() -> void:
	var player := Player.new()
	player.heat_cap = 2
	var game := GameState.new([player], _deck([]), 1, 1, _deck([]), [], false, 1, [], true)
	assert_eq(game.add_player_heat(player, 1, GameState.Side.PLAYER, true), 0)
	assert_eq(game.add_player_heat(player, 1, GameState.Side.PLAYER, true), 1)
	assert_eq(game.add_player_heat(player, 1, GameState.Side.PLAYER), 2)
	assert_eq(game.get_player_heat(player), 2)


func test_free_throw_resolution_uses_staged_attribute_and_pressure_override() -> void:
	var shooter := _ft_player(60)
	var defender := _enforcer()
	var shot := Play.new()
	shot.points = 2
	var stage_seed := _seed_for_roll(0.60, 0.63)
	var staged := _foul_game(shooter, defender, shot, stage_seed)
	staged.add_player_heat(shooter, 1)
	staged.add_team_heat(GameState.Side.PLAYER)
	assert_eq(staged._stat(shooter, PlayerStats.Stat.FREE_THROW), 63)
	var staged_trip := staged.resolve_forced_shooting_foul(0, shooter, null, defender)
	assert_eq(_first_free_throw(staged_trip), GameState.EventKind.FREE_THROW_MADE)

	var pressure_seed := _seed_for_roll(0.85, 0.90)
	var regular_shooter := _ft_player(90)
	var regular := _foul_game(regular_shooter, defender, shot, pressure_seed)
	regular.opponent_score = 1
	regular.add_player_heat(regular_shooter, 1)
	var pressured_trip := regular.resolve_forced_shooting_foul(0, regular_shooter, null, defender)
	assert_eq(_first_free_throw(pressured_trip), GameState.EventKind.FREE_THROW_MISSED)

	var stoic_shooter := _ft_player(90)
	stoic_shooter.traits.append(load("res://resources/traits/stoic.tres") as PlayerTrait)
	var stoic := _foul_game(stoic_shooter, defender, shot, pressure_seed)
	stoic.opponent_score = 1
	stoic.add_player_heat(stoic_shooter, 1)
	var stoic_trip := stoic.resolve_forced_shooting_foul(0, stoic_shooter, null, defender)
	assert_eq(_first_free_throw(stoic_trip), GameState.EventKind.FREE_THROW_MADE)


func test_team_heat_scales_live_active_shooting_stats_and_is_team_local() -> void:
	var shooter := Player.new()
	shooter.exhaustion_make_penalty = 0.0
	var play := Play.new()
	play.make_chance = 0.5
	play.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	var game := GameState.new([shooter], _deck([play]), 1, 3, _deck([]), [], false, 1, [], true)
	game.add_player_heat(shooter, 1)
	var base_chance := game.preview_call(0, shooter).make_chance
	game.add_team_heat(GameState.Side.PLAYER)
	var boosted_chance := game.preview_call(0, shooter).make_chance
	assert_gt(boosted_chance, base_chance)
	assert_eq(game.get_team_heat(GameState.Side.PLAYER), 1)
	assert_eq(game.get_team_heat(GameState.Side.OPPONENT), 0)


func test_made_flashy_play_awards_one_team_heat_point() -> void:
	var shooter := Player.new()
	shooter.exhaustion_make_penalty = 0.0
	var play := Play.new()
	play.make_chance = 1.0
	play.grants_team_heat_on_make = true
	var game := GameState.new([shooter], _deck([play]), 1, 3, _deck([]), [], false, 1, [], true)
	game.add_player_heat(shooter, 1)
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	assert_eq(game.get_team_heat(GameState.Side.PLAYER), 1)


func test_captains_huddle_hook_is_once_per_leader_per_match() -> void:
	var leader_one := Player.new()
	leader_one.traits.append(load("res://resources/traits/leader.tres") as PlayerTrait)
	var leader_two := Player.new()
	leader_two.traits.append(load("res://resources/traits/leader.tres") as PlayerTrait)
	var disqualified_leader := Player.new()
	disqualified_leader.traits.append(load("res://resources/traits/leader.tres") as PlayerTrait)
	var game := GameState.new(
		[leader_one, leader_two, disqualified_leader], _deck([]), 1, 1, _deck([]), [], false, 1, [], true,
	)
	assert_true(game.use_captains_huddle(leader_one, GameState.Side.PLAYER))
	assert_false(game.use_captains_huddle(leader_one, GameState.Side.PLAYER))
	assert_true(game.use_captains_huddle(leader_two, GameState.Side.PLAYER))
	assert_eq(game.get_team_heat(GameState.Side.PLAYER), 2)
	for _foul in range(FoulRules.DISQUALIFICATION_LIMIT):
		game._charge_personal_foul(disqualified_leader)
	assert_false(game.use_captains_huddle(disqualified_leader, GameState.Side.PLAYER))


func test_foul_ineligible_enforcer_does_not_slow_opponent_heat() -> void:
	var shooter := Player.new()
	var defender := _enforcer()
	var game := GameState.new([shooter], _deck([]), 1, 8, _deck([]), [defender], false, 1, [], true)
	assert_true(game._has_opposing_intimidator(GameState.Side.PLAYER))
	for _foul in range(FoulRules.DISQUALIFICATION_LIMIT):
		game._charge_personal_foul(defender)
	assert_true(game._opponent_conditions.has(defender), "The foul-out player remains on a shorthanded court.")
	assert_false(game._can_enter_game(defender))
	assert_false(game._has_opposing_intimidator(GameState.Side.PLAYER))


func test_deep_shot_gunner_gate_is_opt_in_and_logo_three_stays_eligible() -> void:
	var logo := load("res://resources/plays/logo_three.tres") as Play
	assert_true(logo.is_deep_range)
	assert_false(logo.requires_gunner_for_deep_range)
	assert_true(MatchContext.deep_shot_is_eligible(logo, false))
	var gated := Play.new()
	gated.is_deep_range = true
	gated.requires_gunner_for_deep_range = true
	assert_false(MatchContext.deep_shot_is_eligible(gated, false))
	assert_true(MatchContext.deep_shot_is_eligible(gated, true))
	var shooter := Player.new()
	var game := GameState.new([shooter], _deck([gated]), 1, 7, _deck([]), [], false, 1, [], true)
	assert_eq(
		game.preview_call(0, shooter).reason,
		PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT,
	)
	shooter.traits.append(load("res://resources/traits/gunner.tres") as PlayerTrait)
	assert_eq(game.preview_call(0, shooter).reason, PlayContext.IllegalReason.NONE)


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _ft_player(free_throw: int) -> Player:
	var shooter := Player.new()
	var stats := PlayerStats.new()
	stats.free_throw = free_throw
	shooter.stats = stats
	return shooter


func _enforcer() -> Player:
	var defender := Player.new()
	var enforcer_trait := PlayerTrait.new()
	enforcer_trait.id = &"enforcer"
	defender.traits.append(enforcer_trait)
	return defender


func _foul_game(shooter: Player, defender: Player, play: Play, seed: int) -> GameState:
	return GameState.new(
		[shooter], _deck([play]), 1, seed, _deck([play]), [defender], false, 1, [], true,
	)


func _first_free_throw(outcome: GameState.CallOutcome) -> GameState.EventKind:
	for event: GameState.PossessionEvent in outcome.events:
		if event.kind in [GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED]:
			return event.kind
	return GameState.EventKind.BUZZER


func _seed_for_roll(minimum: float, maximum: float) -> int:
	var rng := RandomNumberGenerator.new()
	for seed in range(1000):
		rng.seed = seed
		var roll := rng.randf()
		if roll >= minimum and roll < maximum:
			return seed
	fail_test("Could not find a seeded roll in [%f, %f)." % [minimum, maximum])
	return 0
