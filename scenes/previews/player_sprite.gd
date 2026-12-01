extends RefCounted

const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")

const PIXEL := Pixels.PIXEL
const ANCHOR := Vector2i(8, 15)
const OUTLINE := Pixels.OUTLINE
const CARRIER := Color("#ffd674")
const SHADOW := Color(0.14, 0.09, 0.13, 0.38)
const KIT := [
	[Color("#274068"), Color("#4978b5"), Color("#7bb6e9"), Color("#d4e5f3")],
	[Color("#6e2d38"), Color("#ae4a49"), Color("#e67f6b"), Color("#f2d9cb")],
]
const SKIN := [
	[Color("#a75c43"), Color("#db9870")],
	[Color("#703e36"), Color("#ad644f")],
	[Color("#b87659"), Color("#efb48e")],
]

# Transparent, outline, hair, skin, lit skin, kit trim, kit base, kit shade, and shoes.
const BODY := [
	"................",
	".......OOO......",
	"......OHHHO.....",
	"......OHHHO.....",
	"......OSSSO.....",
	"....OOJLJLOOO...",
	"...OLLMMMMMHSO..",
	"..OHMMMMMMMSSO..",
	"..OSMMMMMMMOO...",
	"...ODMMMMMDLO...",
	"....ODDDDDDO....",
	"....ODDOODDO....",
	"....ODDOODDO....",
	"...OHSO..OSHO...",
	"...OWWO..OWWO...",
	"..OWWWO..OWWO...",
	"...OOO....OO....",
	"................",
]
const BALL := [
	"..OOO..",
	".OHLLO.",
	"OHLOFLO",
	"OOOFFOO",
	"OFLOFLO",
	".OLFFO.",
	"..OOO..",
]


static func draw_player(
	canvas: CanvasItem, anchor: Vector2, team: int, number: int, skin: int, west: bool
) -> void:
	var kit: Array = KIT[team]
	var skin_tones: Array = SKIN[skin]
	var inks: Dictionary[String, Color] = {
		"O": OUTLINE,
		"H": Color("#302431"),
		"S": skin_tones[0],
		"J": skin_tones[1],
		"L": kit[2],
		"M": kit[1],
		"D": kit[0],
		"W": kit[3],
	}
	draw_shadow(canvas, anchor)
	var origin := anchor - Vector2(ANCHOR * PIXEL)
	Pixels.draw_pixels(canvas, origin, BODY, inks, west)
	draw_number(canvas, origin, number)


static func draw_shadow(canvas: CanvasItem, anchor: Vector2, pixel := PIXEL) -> void:
	var unit := float(pixel)
	canvas.draw_rect(Rect2(anchor + Vector2(-7, 0) * unit, Vector2(14, 3) * unit), SHADOW)
	canvas.draw_rect(Rect2(anchor + Vector2(-5, 3) * unit, Vector2(10, 1) * unit), SHADOW)


static func draw_carrier(canvas: CanvasItem, anchor: Vector2, pixel := PIXEL) -> void:
	var unit := float(pixel) / PIXEL
	for side: int in [-1, 1]:
		var left := -22 if side == -1 else 16
		var cap := -22 if side == -1 else 20
		canvas.draw_rect(Rect2(anchor + Vector2(left, 6) * unit, Vector2(6, 2) * unit), CARRIER)
		canvas.draw_rect(Rect2(anchor + Vector2(cap, 2) * unit, Vector2(2, 4) * unit), CARRIER)


static func draw_ball(
	canvas: CanvasItem, anchor: Vector2, loose: bool, pixel := PIXEL
) -> void:
	const BALL_INKS := {
		"O": Color("#46272a"),
		"F": Color("#d16b36"),
		"L": Color("#fa9f49"),
		"H": Color("#ffcf82"),
	}
	if loose:
		canvas.draw_rect(Rect2(anchor + Vector2(-6, 5), Vector2(12, 4)), SHADOW)
	Pixels.draw_pixels(canvas, anchor - Vector2.ONE * 3.5 * pixel, BALL, BALL_INKS, false, pixel)


static func draw_number(canvas: CanvasItem, origin: Vector2, number: int, pixel := PIXEL) -> void:
	var digits := str(clampi(number, 0, 99))
	var start := 6 if digits.length() == 1 else 4
	for index: int in digits.length():
		var glyph_origin := origin + Vector2(start + index * 4, 6) * pixel
		Pixels.draw_pixels(canvas, glyph_origin, Pixels.DIGITS[digits[index].to_int()], {"1": Pixels.IVORY}, false, pixel)
