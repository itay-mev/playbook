class_name CourtBall
extends Node2D

var handler: CourtPlayer
var _flight_origin: Vector2


func attach_to(player: CourtPlayer) -> void:
	if get_parent() != player:
		reparent(player)
	position = player.ball_offset
	_set_handler(player)


func begin_flight(court: Node2D) -> void:
	_flight_origin = global_position
	reparent(court)
	_set_handler(null)


func advance_pass(progress: float, receiver: CourtPlayer) -> void:
	global_position = _flight_origin.lerp(receiver.ball_position(), progress)


func advance_shot(progress: float, destination: Vector2) -> void:
	var lift := Vector2.UP * sin(progress * PI) * 80.0
	global_position = _flight_origin.lerp(destination, progress) + lift


func _set_handler(player: CourtPlayer) -> void:
	if handler != null:
		handler.has_ball = false
	handler = player
	if handler != null:
		handler.has_ball = true


func _draw() -> void:
	const OUTLINE := Color("#321b16")
	draw_circle(Vector2.ZERO, 10.0, OUTLINE, true, -1.0, true)
	draw_circle(Vector2.ZERO, 8.0, Color("#ff9e38"), true, -1.0, true)
	draw_line(Vector2(-7.0, 0.0), Vector2(7.0, 0.0), OUTLINE, 1.5, true)
	draw_arc(Vector2(5.0, 0.0), 7.0, PI * 0.65, PI * 1.35, 12, OUTLINE, 1.5, true)
