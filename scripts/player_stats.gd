class_name PlayerStats
extends Resource
## A 2K-style attribute sheet. Every attribute uses the 0-99 scale.
##
## 50 is the neutral value: a player without a stats resource, or one whose
## attribute is 50, leaves the legacy play chance untouched. Resolution reads
## these values through [method Player.stat_value].

## Numeric IDs are keys in campaign saves. Append new ratings at the end.
enum Stat {
	CLOSE_SHOT, DRIVING_LAYUP, MID_RANGE_SHOT, THREE_POINT_SHOT, FREE_THROW,
	PASS_ACCURACY, BALL_HANDLE, SPEED_WITH_BALL,
	INTERIOR_DEFENSE, PERIMETER_DEFENSE, STEAL, BLOCK,
	OFFENSIVE_REBOUND, DEFENSIVE_REBOUND,
	SPEED, STRENGTH, VERTICAL, STAMINA, AGGRESSION,
	GAME_IQ,
}

const NEUTRAL: int = 50
## Only IDs through Aggression affect live balance, training and stat displays.
const LIVE_STAT_COUNT: int = Stat.AGGRESSION + 1

## The six 2K attribute categories, as [category name, stat indices]. The
## draft screen carries the same grouping in its own STAT_GROUPS constant;
## this is the shared home for screens that did not originate it (the roster
## popup shows the selected player's attributes grouped this way, never as
## a raw dump). Every live stat appears exactly once.
const STAT_GROUPS: Array = [
	["Shooting", [0, 1, 2, 3, 4]], ["Playmaking", [5, 6, 7]],
	["Defense", [8, 9, 10, 11, 18]], ["Rebounding", [12, 13]],
	["Athleticism", [14, 15, 16]], ["Stamina", [17]],
]
## Short labels for the grouped display, in Stat enum order.
const STAT_SHORT_LABELS: Array[String] = ["Close", "Layup", "Mid", "3PT", "FT", "Pass", "Handle",
	"Speed w/ball", "Interior", "Perimeter", "Steal", "Block", "Off. reb.", "Def. reb.",
	"Speed", "Strength", "Vertical", "Stamina", "Aggression"]


## Roll separately so IQ never advances the draft, offer or match RNG.
static func generated_game_iq(run_seed: int, player_id: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:game_iq:%s" % [run_seed, player_id]).hash()
	return NEUTRAL + rng.randi_range(-12, 12)


## Overall remains the rounded mean of the 19 live attributes.
static func overall_for(player: Player) -> int:
	if player == null:
		return NEUTRAL
	var total := 0
	for stat: int in LIVE_STAT_COUNT:
		total += player.stat_value(stat)
	return roundi(float(total) / LIVE_STAT_COUNT)

@export_range(0, 99, 1) var close_shot: int = NEUTRAL:
	set(value):
		close_shot = clampi(value, 0, 99)
@export_range(0, 99, 1) var driving_layup: int = NEUTRAL:
	set(value):
		driving_layup = clampi(value, 0, 99)
@export_range(0, 99, 1) var mid_range_shot: int = NEUTRAL:
	set(value):
		mid_range_shot = clampi(value, 0, 99)
@export_range(0, 99, 1) var three_point_shot: int = NEUTRAL:
	set(value):
		three_point_shot = clampi(value, 0, 99)
@export_range(0, 99, 1) var free_throw: int = NEUTRAL:
	set(value):
		free_throw = clampi(value, 0, 99)
@export_range(0, 99, 1) var pass_accuracy: int = NEUTRAL:
	set(value):
		pass_accuracy = clampi(value, 0, 99)
@export_range(0, 99, 1) var ball_handle: int = NEUTRAL:
	set(value):
		ball_handle = clampi(value, 0, 99)
@export_range(0, 99, 1) var speed_with_ball: int = NEUTRAL:
	set(value):
		speed_with_ball = clampi(value, 0, 99)
@export_range(0, 99, 1) var interior_defense: int = NEUTRAL:
	set(value):
		interior_defense = clampi(value, 0, 99)
@export_range(0, 99, 1) var perimeter_defense: int = NEUTRAL:
	set(value):
		perimeter_defense = clampi(value, 0, 99)
@export_range(0, 99, 1) var steal: int = NEUTRAL:
	set(value):
		steal = clampi(value, 0, 99)
@export_range(0, 99, 1) var block: int = NEUTRAL:
	set(value):
		block = clampi(value, 0, 99)
@export_range(0, 99, 1) var aggression: int = NEUTRAL:
	set(value):
		aggression = clampi(value, 0, 99)
@export_range(0, 99, 1) var offensive_rebound: int = NEUTRAL:
	set(value):
		offensive_rebound = clampi(value, 0, 99)
@export_range(0, 99, 1) var defensive_rebound: int = NEUTRAL:
	set(value):
		defensive_rebound = clampi(value, 0, 99)
@export_range(0, 99, 1) var speed: int = NEUTRAL:
	set(value):
		speed = clampi(value, 0, 99)
@export_range(0, 99, 1) var strength: int = NEUTRAL:
	set(value):
		strength = clampi(value, 0, 99)
@export_range(0, 99, 1) var vertical: int = NEUTRAL:
	set(value):
		vertical = clampi(value, 0, 99)
@export_range(0, 99, 1) var stamina: int = NEUTRAL:
	set(value):
		stamina = clampi(value, 0, 99)
@export_range(0, 99, 1) var game_iq: int = NEUTRAL:
	set(value):
		game_iq = clampi(value, 0, 99)


func value_of(stat: Stat) -> int:
	match stat:
		Stat.CLOSE_SHOT:
			return close_shot
		Stat.DRIVING_LAYUP:
			return driving_layup
		Stat.MID_RANGE_SHOT:
			return mid_range_shot
		Stat.THREE_POINT_SHOT:
			return three_point_shot
		Stat.FREE_THROW:
			return free_throw
		Stat.PASS_ACCURACY:
			return pass_accuracy
		Stat.BALL_HANDLE:
			return ball_handle
		Stat.SPEED_WITH_BALL:
			return speed_with_ball
		Stat.INTERIOR_DEFENSE:
			return interior_defense
		Stat.PERIMETER_DEFENSE:
			return perimeter_defense
		Stat.STEAL:
			return steal
		Stat.BLOCK:
			return block
		Stat.AGGRESSION:
			return aggression
		Stat.OFFENSIVE_REBOUND:
			return offensive_rebound
		Stat.DEFENSIVE_REBOUND:
			return defensive_rebound
		Stat.SPEED:
			return speed
		Stat.STRENGTH:
			return strength
		Stat.VERTICAL:
			return vertical
		Stat.STAMINA:
			return stamina
		Stat.GAME_IQ:
			return game_iq
	return NEUTRAL


## Store one attribute by enum, for tests, debug tools, and future draft logic.
func set_value(stat: Stat, value: int) -> void:
	match stat:
		Stat.CLOSE_SHOT:
			close_shot = value
		Stat.DRIVING_LAYUP:
			driving_layup = value
		Stat.MID_RANGE_SHOT:
			mid_range_shot = value
		Stat.THREE_POINT_SHOT:
			three_point_shot = value
		Stat.FREE_THROW:
			free_throw = value
		Stat.PASS_ACCURACY:
			pass_accuracy = value
		Stat.BALL_HANDLE:
			ball_handle = value
		Stat.SPEED_WITH_BALL:
			speed_with_ball = value
		Stat.INTERIOR_DEFENSE:
			interior_defense = value
		Stat.PERIMETER_DEFENSE:
			perimeter_defense = value
		Stat.STEAL:
			steal = value
		Stat.BLOCK:
			block = value
		Stat.AGGRESSION:
			aggression = value
		Stat.OFFENSIVE_REBOUND:
			offensive_rebound = value
		Stat.DEFENSIVE_REBOUND:
			defensive_rebound = value
		Stat.SPEED:
			speed = value
		Stat.STRENGTH:
			strength = value
		Stat.VERTICAL:
			vertical = value
		Stat.STAMINA:
			stamina = value
		Stat.GAME_IQ:
			game_iq = value


func is_neutral() -> bool:
	for stat: int in Stat.values():
		if value_of(stat) != NEUTRAL:
			return false
	return true


## Sensible alpha defaults. Each value stays in 40-90 so no archetype is capped.
static func for_position(position: Player.Position) -> PlayerStats:
	var stats := PlayerStats.new()
	match position:
		Player.Position.PG:
			stats.close_shot = 64
			stats.driving_layup = 74
			stats.mid_range_shot = 70
			stats.three_point_shot = 78
			stats.free_throw = 86
			stats.pass_accuracy = 88
			stats.ball_handle = 90
			stats.speed_with_ball = 86
			stats.interior_defense = 42
			stats.perimeter_defense = 70
			stats.steal = 50
			stats.block = 40
			stats.offensive_rebound = 42
			stats.defensive_rebound = 48
			stats.speed = 88
			stats.strength = 56
			stats.vertical = 58
			stats.stamina = 84
			stats.aggression = 48
		Player.Position.SG:
			stats.close_shot = 62
			stats.driving_layup = 70
			stats.mid_range_shot = 76
			stats.three_point_shot = 86
			stats.free_throw = 84
			stats.pass_accuracy = 72
			stats.ball_handle = 78
			stats.speed_with_ball = 76
			stats.interior_defense = 44
			stats.perimeter_defense = 78
			stats.steal = 50
			stats.block = 42
			stats.offensive_rebound = 44
			stats.defensive_rebound = 50
			stats.speed = 84
			stats.strength = 58
			stats.vertical = 62
			stats.stamina = 82
			stats.aggression = 54
		Player.Position.SF:
			stats.close_shot = 70
			stats.driving_layup = 76
			stats.mid_range_shot = 72
			stats.three_point_shot = 74
			stats.free_throw = 78
			stats.pass_accuracy = 74
			stats.ball_handle = 74
			stats.speed_with_ball = 72
			stats.interior_defense = 64
			stats.perimeter_defense = 76
			stats.steal = 50
			stats.block = 58
			stats.offensive_rebound = 58
			stats.defensive_rebound = 64
			stats.speed = 78
			stats.strength = 72
			stats.vertical = 72
			stats.stamina = 82
			stats.aggression = 62
		Player.Position.PF:
			stats.close_shot = 78
			stats.driving_layup = 72
			stats.mid_range_shot = 60
			stats.three_point_shot = 56
			stats.free_throw = 70
			stats.pass_accuracy = 60
			stats.ball_handle = 56
			stats.speed_with_ball = 56
			stats.interior_defense = 80
			stats.perimeter_defense = 58
			stats.steal = 44
			stats.block = 72
			stats.offensive_rebound = 80
			stats.defensive_rebound = 82
			stats.speed = 66
			stats.strength = 84
			stats.vertical = 78
			stats.stamina = 78
			stats.aggression = 70
		Player.Position.C:
			stats.close_shot = 86
			stats.driving_layup = 74
			stats.mid_range_shot = 50
			stats.three_point_shot = 44
			stats.free_throw = 62
			stats.pass_accuracy = 54
			stats.ball_handle = 48
			stats.speed_with_ball = 46
			stats.interior_defense = 90
			stats.perimeter_defense = 48
			stats.steal = 40
			stats.block = 88
			stats.offensive_rebound = 88
			stats.defensive_rebound = 90
			stats.speed = 56
			stats.strength = 88
			stats.vertical = 84
			stats.stamina = 74
			stats.aggression = 76
	return stats
