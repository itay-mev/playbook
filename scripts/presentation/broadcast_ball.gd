extends Node2D

const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const BALL_PATH := "res://assets/sprites/effects/broadcast_ball.png"
const BALL_SIZE := Vector2i(12, 12)

const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")

## The 12 × 12 pixel cell draws at 2×, centered on the projected ball.
const DIAMETER := 24
const CELL := [
	"....OOOO....",
	"..OOHHLOOO..",
	".OHHLLLOFFO.",
	".OHLLLLLOFF.",
	"OOLLLLLLOFFO",
	"OLOOOLLOFFFO",
	"OLLLLOOOFFFO",
	"OLLLFOFFOOFO",
	".OFLFOFFFFO.",
	".OFAOFFFFAO.",
	"..OOFAAAOO..",
	"....OOOO....",
]
const INKS := {
	"O": Color("#482331"), "H": Color("#ffdc91"), "L": Color("#ffab53"),
	"F": Color("#ec783d"), "A": Color("#be4f34"),
}


var _grip_offset := Vector2.ZERO
var _grip_scale := 1.0
var _ball_texture: Texture2D


func _ready() -> void:
	_ball_texture = Sheet.load_texture(BALL_PATH, BALL_SIZE)


func set_grip_presentation(offset: Vector2, scale_ratio: float) -> void:
	if _grip_offset != offset or _grip_scale != scale_ratio:
		_grip_offset = offset
		_grip_scale = scale_ratio
		queue_redraw()


func _draw() -> void:
	if _grip_offset == Vector2.ZERO and _grip_scale == 1.0:
		draw_rect(Rect2(-8, 9, 16, 5), Color("#24192970"))
	draw_set_transform(_grip_offset, 0.0, Vector2.ONE * _grip_scale)
	var dimensions := Vector2.ONE * DIAMETER
	if _ball_texture != null:
		draw_texture_rect(_ball_texture, Rect2(-dimensions * 0.5, dimensions), false)
	else:
		Pixels.draw_pixels(self, -dimensions * 0.5, CELL, INKS)
