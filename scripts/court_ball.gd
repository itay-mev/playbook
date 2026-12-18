class_name CourtBall
extends Node2D

const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const BALL_PATH := "res://assets/sprites/effects/court_ball.png"
const BALL_SIZE := Vector2i(24, 24)

const FLOOR_BALL_HEIGHT := 1.6
const HAND_HEIGHT := 4.5
const SHOT_HAND_HEIGHT := 6.8
const RIM_HEIGHT := 10.0

var handler: CourtPlayer
var uses_floor_projection := false
var presentation_height := 0.0
var grip_holder: CourtPlayer
var grip_weight := 0.0
var _flight_origin: Vector2
var _flight_height: float
var _ball_texture: Texture2D


func _ready() -> void:
	_ball_texture = Sheet.load_texture(BALL_PATH, BALL_SIZE)


func attach_to(player: CourtPlayer) -> void:
	grip_holder = null
	grip_weight = 0.0
	if get_parent() != player:
		reparent(player)
	position = player.ball_offset
	presentation_height = HAND_HEIGHT
	_set_handler(player)


func begin_flight(court: Node2D) -> void:
	grip_holder = handler if uses_floor_projection and presentation_height == SHOT_HAND_HEIGHT else null
	grip_weight = 1.0 if grip_holder != null else 0.0
	_flight_origin = global_position
	_flight_height = presentation_height
	if get_parent() != court:
		reparent(court)
	_set_handler(null)


func begin_dunk(court: Node2D, shooter: CourtPlayer) -> void:
	begin_flight(court)
	grip_holder = shooter
	grip_weight = 1.0


func raise_for_shot(offset: Vector2) -> void:
	position = offset
	presentation_height = SHOT_HAND_HEIGHT


func advance_dribble(progress: float) -> void:
	var bounce := sin(progress * PI)
	if uses_floor_projection:
		presentation_height = lerpf(HAND_HEIGHT, 0.7, bounce)
	else:
		position = handler.ball_offset + Vector2.DOWN * bounce * 15.0


func advance_pass(progress: float, receiver: CourtPlayer) -> void:
	global_position = _flight_origin.lerp(receiver.ball_position(), progress)
	presentation_height = lerpf(_flight_height, HAND_HEIGHT, progress) + sin(progress * PI) * 2.3


func advance_lob(progress: float, receiver: CourtPlayer) -> void:
	global_position = _flight_origin.lerp(receiver.ball_position(), progress)
	presentation_height = lerpf(_flight_height, HAND_HEIGHT, progress) + sin(progress * PI) * 13.0


func advance_shot(progress: float, destination: Vector2) -> void:
	grip_weight = 1.0 - smoothstep(0.0, 0.22, progress)
	var arc := sin(progress * PI)
	var floor_position := _flight_origin.lerp(destination, progress)
	if uses_floor_projection:
		global_position = floor_position
		presentation_height = lerpf(_flight_height, RIM_HEIGHT, progress) + arc * 12.0
	else:
		global_position = floor_position + Vector2.UP * arc * 80.0


## Moves an attached finish from the player's hand into the projected rim.
func advance_dunk(progress: float, destination: Vector2, hang_height: float) -> void:
	grip_weight = 1.0 - smoothstep(0.30, 1.0, progress)
	global_position = _flight_origin.lerp(destination, progress)
	presentation_height = lerpf(_flight_height, hang_height, progress)


func drop_through_rim(progress: float) -> void:
	grip_holder = null
	grip_weight = 0.0
	presentation_height = lerpf(RIM_HEIGHT, FLOOR_BALL_HEIGHT, progress)


func advance_miss(progress: float, destination: Vector2) -> void:
	global_position = _flight_origin.lerp(destination, progress)
	presentation_height = lerpf(_flight_height, HAND_HEIGHT, progress) + sin(progress * PI) * 2.0


func _set_handler(player: CourtPlayer) -> void:
	if handler != null:
		handler.has_ball = false
	handler = player
	if handler != null:
		handler.has_ball = true


func _draw() -> void:
	if _ball_texture != null:
		draw_texture(_ball_texture, -Vector2(BALL_SIZE) * 0.5)
		return
	const OUTLINE := Color("#321b16")
	draw_circle(Vector2.ZERO, 10.0, OUTLINE, true, -1.0, true)
	draw_circle(Vector2.ZERO, 8.0, Color("#ff9e38"), true, -1.0, true)
	draw_line(Vector2(-7.0, 0.0), Vector2(7.0, 0.0), OUTLINE, 1.5, true)
	draw_arc(Vector2(5.0, 0.0), 7.0, PI * 0.65, PI * 1.35, 12, OUTLINE, 1.5, true)
