class_name PlayContext
extends RefCounted

enum Role { SHOOTER, PARTNER, DEFENDER, HANDLER, PASSER, RECEIVER, SCREENER, REBOUNDER }
enum IllegalReason {
	NONE, GAME_OVER, NO_CARD, INELIGIBLE_PARTICIPANT, INELIGIBLE_PARTNER, INELIGIBLE_DEFENDER,
	WRONG_PHASE, NO_HANDLER, WRONG_HANDLER, NO_SCREENER, RECEIVER_REQUIRED, SELF_PASS,
	RECEIVER_NOT_SPACED, NO_HELP_READ, PASSING_LANE_CLOSED, WRONG_RETURN_TARGET,
	INSUFFICIENT_HEAT, INSUFFICIENT_CALLS, NO_TRANSITION, RECEIVER_NOT_IN_POST,
	PG_ALREADY_HAS_BALL, NO_AVAILABLE_PG, HANDOFF_TOO_LATE,
	TRAIT_REQUIRED,
}

var play: Play
var reason: IllegalReason = IllegalReason.NONE
var effective_cost: int:
	get:
		return call_cost
var actor: Player
var partner: Player
var handler: Player
var screener: Player
var passer: Player
var receiver: Player
var shooter: Player
## Set only by resolution after the field-goal attempt occurs; previews leave it false.
var attempted_field_goal: bool = false
var defender: Player

var role: Role
var first_play_through: bool
var call_cost: int = -1
var make_chance: float
## True only when this preview received the live previous-play chain bonus.
var chain_make_bonus_applied := false
var release_feet := Vector2.INF
var points: int
var extra_exhaustion: Dictionary[Player, int] = {}
var turnover_chance: float = 0.0
var rebound_chance: float = 0.0
## Extra percentage points for shooting-foul chance from a play effect.
var shooting_foul_chance_bonus: float = 0.0
## Chance band carved from a missed shot by Block and Vertical contests.
var block_chance: float = 0.0
var offensive_rebounder: Player
## Pending skill effects are preview scratch data; resolution consumes them once.
var prevent_interception: bool = false
var contest_multiplier: float = 1.0
var turnover_multiplier: float = 1.0
var skill_rebound_bonus: float = 0.0
var skill_block_bonus: float = 0.0
var skill_turnover_on_contested_miss: float = 0.0
var skill_refund_on_make: int = 0
var skill_refund_on_block: int = 0
var skill_refund_on_offensive_rebound: int = 0
var skill_heat_on_make: int = 0
## Downstream traits can request one shared half-rate heat gain.
var half_heat_gain: bool = false
var skill_ignore_exhaustion: Dictionary[Player, bool] = {}
var skill_half_exhaustion: Dictionary[Player, bool] = {}
var skill_open_shot: bool = false
## Special-play effects are previewed here, then consumed exactly once at resolution.
var special_exhaustion_after_attempt: int = 0
var special_team_heat_on_make: int = 0
var special_heat_on_make: int = 0
var special_drain_hottest_opponent: bool = false
var special_variant: StringName = &""
var shot_stat: PlayerStats.Stat = PlayerStats.Stat.CLOSE_SHOT
## Human-readable notes for trait effects that altered this safe preview.
var trait_effect_notes: PackedStringArray = []


func _init(called_play: Play = null) -> void:
	play = called_play
	if play != null:
		call_cost = play.call_cost
		make_chance = play.make_chance
		points = play.points
		shot_stat = play.shot_stat
		if play.release_feet.is_finite():
			set_release(play.release_feet)


func set_release(feet: Vector2) -> void:
	release_feet = feet
	points = CourtGeometry.points(feet)
	shot_stat = play.shot_stat
	make_chance = clampf(play.make_chance + CourtGeometry.quality_adjustment(feet), 0.0, 1.0)
	if points == 3:
		shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	elif play.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT:
		shot_stat = PlayerStats.Stat.MID_RANGE_SHOT
