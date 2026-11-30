class_name CourtPlayer
extends Node2D

@export var ball_offset := Vector2(12.0, 0.0)


func ball_position() -> Vector2:
	return to_global(ball_offset)
