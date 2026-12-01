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


func _draw() -> void:
	draw_rect(Rect2(-8, 9, 16, 5), Color("#24192970"))
	Pixels.draw_pixels(self, -Vector2.ONE * (DIAMETER / 2.0), CELL, INKS)
