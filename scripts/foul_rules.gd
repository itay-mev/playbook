class_name FoulRules
extends RefCounted
## Small deterministic rule helpers for foul chances and free-throw trips.

const ORDINARY_SHOOTING_FOUL_CHANCE := 0.05
const ENFORCER_SHOOTING_FOUL_CHANCE := 0.10
const HOT_HEADED_OFFENSIVE_FOUL_CHANCE := 0.10
const FOUL_TROUBLE_LIMIT := 4
const DISQUALIFICATION_LIMIT := 5
## Each Aggression point above/below neutral shifts defensive foul chance by 0.1 pp.
const AGGRESSION_FOUL_WEIGHT := 0.001
const DRIVE_FOUL_BASE_CHANCE := 0.08
const TEAM_BONUS_FOUL_LIMIT := 4
const HOT_HEADED_FOUL_MULTIPLIER := 2.0


static func shooting_foul_chance(defender: Player, extra_chance: float = 0.0) -> float:
	if defender == null:
		return clampf(extra_chance, 0.0, 1.0)
	var chance := ORDINARY_SHOOTING_FOUL_CHANCE
	if _has_trait(defender, &"enforcer"):
		chance = ENFORCER_SHOOTING_FOUL_CHANCE
	chance += float(defender.stat_value(PlayerStats.Stat.AGGRESSION) - PlayerStats.NEUTRAL) \
		* AGGRESSION_FOUL_WEIGHT
	if _has_trait(defender, &"hot_headed"):
		chance *= HOT_HEADED_FOUL_MULTIPLIER
	return clampf(chance + extra_chance, 0.0, 1.0)


static func offensive_foul_chance(shooter: Player, aggressive_finish: bool) -> float:
	if aggressive_finish and _has_trait(shooter, &"hot_headed"):
		return HOT_HEADED_OFFENSIVE_FOUL_CHANCE
	return 0.0


static func drive_foul_chance(defender: Player) -> float:
	if defender == null:
		return 0.0
	var aggression := float(defender.stat_value(PlayerStats.Stat.AGGRESSION) - PlayerStats.NEUTRAL)
	var multiplier := HOT_HEADED_FOUL_MULTIPLIER if _has_trait(defender, &"hot_headed") else 1.0
	return clampf((DRIVE_FOUL_BASE_CHANCE + aggression * AGGRESSION_FOUL_WEIGHT) * multiplier, 0.0, 1.0)


static func free_throw_count(points: int) -> int:
	return 3 if points >= 3 else 2


static func is_enforcer(player: Player) -> bool:
	return _has_trait(player, &"enforcer")


static func free_throw_make_chance(shooter: Player) -> float:
	if shooter == null:
		return 0.5
	return float(shooter.stat_value(PlayerStats.Stat.FREE_THROW)) / 100.0


static func can_enter(player: Player, personal_fouls: int, current_quarter: int,
	quarter_sat_out: int, disqualified: bool,
	foul_trouble_limit: int = FOUL_TROUBLE_LIMIT) -> bool:
	if player == null or disqualified or personal_fouls >= DISQUALIFICATION_LIMIT:
		return false
	return personal_fouls < foul_trouble_limit or quarter_sat_out < current_quarter


static func _has_trait(player: Player, trait_id: StringName) -> bool:
	return player != null and player.has_method("has_trait") \
		and bool(player.call("has_trait", trait_id))
