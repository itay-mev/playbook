class_name CourtBall
extends Node2D

var handler: CourtPlayer
var _pass_origin: Vector2


func attach_to(player: CourtPlayer) -> void:
	handler = player
	if get_parent() != player:
		reparent(player)
	position = player.ball_offset


func begin_pass(court: Node2D) -> void:
	_pass_origin = global_position
	reparent(court)
	handler = null


func advance_pass(progress: float, receiver: CourtPlayer) -> void:
	global_position = _pass_origin.lerp(receiver.ball_position(), progress)
