class_name PlayContext
extends RefCounted

enum Role { SHOOTER, PARTNER, DEFENDER, HANDLER, PASSER, RECEIVER, SCREENER, REBOUNDER }
enum IllegalReason {
	NONE, GAME_OVER, NO_CARD, INELIGIBLE_PARTICIPANT, INELIGIBLE_PARTNER, INELIGIBLE_DEFENDER,
	WRONG_PHASE, NO_HANDLER, WRONG_HANDLER, NO_SCREENER, RECEIVER_REQUIRED, SELF_PASS,
	RECEIVER_NOT_SPACED, NO_HELP_READ, PASSING_LANE_CLOSED, WRONG_RETURN_TARGET,
	INSUFFICIENT_HEAT, INSUFFICIENT_CALLS, NO_TRANSITION, RECEIVER_NOT_IN_POST,
	PG_ALREADY_HAS_BALL, NO_AVAILABLE_PG, HANDOFF_TOO_LATE,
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
var defender: Player

var role: Role
var first_play_through: bool
var call_cost: int = -1
var make_chance: float
var points: int
var extra_exhaustion: Dictionary[Player, int] = {}
var turnover_chance: float = 0.0
var rebound_chance: float = 0.0
## Chance band carved from a missed shot by Block and Vertical contests.
var block_chance: float = 0.0
var offensive_rebounder: Player


func _init(called_play: Play = null) -> void:
	play = called_play
	if play != null:
		call_cost = play.call_cost
		make_chance = play.make_chance
		points = play.points
