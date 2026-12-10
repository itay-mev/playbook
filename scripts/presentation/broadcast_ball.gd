extends Node2D

const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")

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


func set_grip_presentation(offset: Vector2, scale_ratio: float) -> void:
	if _grip_offset != offset or _grip_scale != scale_ratio:
		_grip_offset = offset
		_grip_scale = scale_ratio
		queue_redraw()


func _draw() -> void:
	if _grip_offset == Vector2.ZERO and _grip_scale == 1.0:
		draw_rect(Rect2(-8, 9, 16, 5), Color("#24192970"))
	draw_set_transform(_grip_offset, 0.0, Vector2.ONE * _grip_scale)
	Pixels.draw_pixels(self, -Vector2.ONE * (DIAMETER / 2.0), CELL, INKS)
