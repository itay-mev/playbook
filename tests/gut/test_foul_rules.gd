extends GutTest


func test_foul_chances_and_free_throw_count_are_deterministic() -> void:
	var defender := Player.new()
	assert_almost_eq(FoulRules.shooting_foul_chance(defender), 0.05, 0.0001)
	var stats := PlayerStats.new()
	stats.aggression = 99
	defender.stats = stats
	assert_almost_eq(FoulRules.shooting_foul_chance(defender), 0.099, 0.0001)
	assert_almost_eq(FoulRules.shooting_foul_chance(defender, 0.10), 0.199, 0.0001)
	stats.aggression = PlayerStats.NEUTRAL
	var enforcer_trait := PlayerTrait.new()
	enforcer_trait.id = &"enforcer"
	defender.traits = [enforcer_trait]
	assert_almost_eq(FoulRules.shooting_foul_chance(defender), 0.10, 0.0001)
	assert_eq(FoulRules.free_throw_count(2), 2)
	assert_eq(FoulRules.free_throw_count(3), 3)


func test_drive_foul_chance_rewards_hot_headed_and_high_aggression_defenders() -> void:
	var ordinary := Player.new()
	var hot_headed := Player.new()
	var hot_trait := PlayerTrait.new()
	hot_trait.id = &"hot_headed"
	hot_headed.traits = [hot_trait]
	var aggressive := Player.new()
	var stats := PlayerStats.new()
	stats.aggression = 99
	aggressive.stats = stats
	assert_almost_eq(FoulRules.drive_foul_chance(ordinary), 0.08, 0.0001)
	assert_almost_eq(FoulRules.drive_foul_chance(hot_headed), 0.16, 0.0001)
	assert_almost_eq(FoulRules.drive_foul_chance(aggressive), 0.129, 0.0001)
	assert_gt(FoulRules.shooting_foul_chance(hot_headed), FoulRules.ORDINARY_SHOOTING_FOUL_CHANCE)
	var shooter := Player.new()
	var shooter_stats := PlayerStats.new()
	shooter_stats.free_throw = 87
	shooter.stats = shooter_stats
	assert_almost_eq(FoulRules.free_throw_make_chance(shooter), 0.87, 0.0001)
	var hot_headed_trait := PlayerTrait.new()
	hot_headed_trait.id = &"hot_headed"
	shooter.traits = [hot_headed_trait]
	assert_almost_eq(FoulRules.offensive_foul_chance(shooter, true), 0.10, 0.0001)
	assert_eq(FoulRules.offensive_foul_chance(shooter, false), 0.0)


func test_substitution_eligibility_respects_foul_trouble_and_disqualification() -> void:
	var player := Player.new()
	assert_true(FoulRules.can_enter(player, 3, 2, 0, false))
	assert_false(FoulRules.can_enter(player, 4, 2, 2, false))
	assert_true(FoulRules.can_enter(player, 4, 3, 2, false))
	assert_false(FoulRules.can_enter(player, 5, 3, 0, false))
	assert_false(FoulRules.can_enter(player, 2, 3, 0, true))
