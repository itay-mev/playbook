class_name PlayContext
extends RefCounted

enum Role { SHOOTER, PARTNER, DEFENDER }

var play: Play
var role: Role
var first_play_through: bool
var call_cost: int
var make_chance: float
var points: int
var extra_exhaustion: Dictionary[Player, int] = {}
var turnover_chance: float = 0.0
var rebound_chance: float = 0.0
var offensive_rebounder: Player


func _init(called_play: Play) -> void:
	play = called_play
	call_cost = play.call_cost
	make_chance = play.make_chance
	points = play.points
