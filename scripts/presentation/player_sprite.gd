extends RefCounted

const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

enum Pose { READY, MOVING, SHOT, ONE_HAND_DUNK, TWO_HAND_DUNK,
	TOMAHAWK_WINDUP, TOMAHAWK_DUNK, WINDMILL_WINDUP, WINDMILL_DUNK }

const CELL := Vector2i(32, 36)
const PIXEL := Pixels.PIXEL
const ANCHOR := Vector2i(16, 31)
const GROUND_OFFSET := Vector2(0, 11)
const SHADOW := Color("#1f1a2c61")
const CARRIER := Color("#ffe084")
const NUMBER_INK := {"1": Pixels.IVORY}
const HEAD_OFFSET := Vector2i(10, 2)
const HAIR_OFFSET := Vector2i(10, 0)
const HEAD := [
	"...OOOOOO...", "..OJJSSSsO..", ".OJSSSSSSsO.", ".OJSSSSSssO.", ".OSSSSSSssO.",
	"..OSSSSssO..", "...OSSSsO...", "...OSsssO...", "....OOOO....",
]
const LEG := ["OSSSsO", "OSSSsO", "OSJSsO", "OSSSsO", "OSSSsO", "OSSSsO"]
const SHOE := [
	".OOOOO..", ".OWWWO..", "OWWwwwwO", "OTTTTTTO", ".OOOOOO.",
]
const ARMS := [
	[
		[Vector2i(3, 13), ["...OOOL", "..OJSSO", ".OJSSsO", "OJSSsO.", "OSSSsO.", "OSssO..", ".OOO..."]],
		[Vector2i(21, 12), ["DOOO.....", "MSJsO....", "DSJSsO...", ".OSSJsO..", "..OSSJsO.", "...OSSsO.", "....OssO.", ".....OO.."]],
	],
	[
		[Vector2i(2, 16), ["....OOOL", "...OJSSO", "..OJSSsO", ".OJSSsO.", "OSSSsO..", "OSssO...", ".OOO...."]],
		[Vector2i(21, 11), [".....OOO.", "....OJssO", "...OJJSSO", "DOOJSSsO.", "MSSSSsO..", "DSSssO...", ".OOOO...."]],
	],
	[
		[Vector2i(5, 6), [".OOO...", "OJSSO..", "OJSSsO.", "OJSSsO.", ".OSSsO.", ".OJSssO", "..OSSsO", "...OssO", "....OLD"]],
		[Vector2i(21, 3), ["...OOO...", "..OJssO..", "..OJSSsO.", ".OJSSsO..", ".OJSSsO..", ".OJSsO...", "OJSSsO...", "OSSsO....", "OSSsO....", "LDsO....."]],
	],
	[
		[Vector2i(2, 16), ["....OOOL", "...OJSSO", "..OJSSsO", ".OJSSsO.", "OSSSsO..", "OSssO...", ".OOO...."]],
		[Vector2i(21, 3), ["...OOO...", "..OJssO..", "..OJSSsO.", ".OJSSsO..", ".OJSSsO..", ".OJSsO...", "OJSSsO...", "OSSsO....", "OSSsO....", "LDsO....."]],
	],
	[
		[Vector2i(5, 6), [".OOO...", "OJSSO..", "OJSSsO.", "OJSSsO.", ".OSSsO.", ".OJSssO", "..OSSsO", "...OssO", "....OLD"]],
		[Vector2i(21, 3), ["...OOO...", "..OJssO..", "..OJSSsO.", ".OJSSsO..", ".OJSSsO..", ".OJSsO...", "OJSSsO...", "OSSsO....", "OSSsO....", "LDsO....."]],
	],
]
const FEET := [
	[Vector2i(7, 23), Vector2i(19, 24)],
	[Vector2i(5, 24), Vector2i(21, 21)],
	[Vector2i(8, 22), Vector2i(18, 22)],
]

var _inks: Dictionary[String, Color]
var _build: PackedInt32Array
var _hair: Array
var _socks: Array


func configure(appearances: Appearances, starter: int, kit: PlayerKit) -> void:
	var catalog := appearances.catalog
	var skin: PackedStringArray = catalog.value("skin", appearances.get_id(starter, "skin"))
	var hair_color: PackedStringArray = catalog.value("hair_color", appearances.get_id(starter, "hair_color"))
	var shoes: PackedStringArray = catalog.value("shoes", appearances.get_id(starter, "shoes"))
	_hair = Array(catalog.value("hair", appearances.get_id(starter, "hair")))
	_build = catalog.value("build", appearances.get_id(starter, "build"))
	_socks = Array(catalog.value("socks", appearances.get_id(starter, "socks")))
	_inks = {
		"O": Pixels.OUTLINE, "s": Color(skin[0]), "S": Color(skin[1]), "J": Color(skin[2]),
		"h": Color(hair_color[0]), "H": Color(hair_color[1]),
		"D": kit.shade, "M": kit.jersey, "L": kit.highlight, "t": kit.trim,
		"c": Color("#e9e1d1"), "k": Color("#a89d91"), "b": kit.highlight,
		"w": kit.trim if shoes.is_empty() else Color(shoes[0]),
		"W": kit.footwear if shoes.is_empty() else Color(shoes[1]),
		"T": Color("#ded2ba"),
	}


func draw(
	canvas: CanvasItem, anchor: Vector2, number: int, pose: Pose, west: bool, carries: bool,
	pixel: float = Pixels.PIXEL, gesture_progress: float = 0.0
) -> void:
	var origin := anchor + GROUND_OFFSET * (pixel / Pixels.PIXEL) - Vector2(ANCHOR) * pixel
	_draw_ground(canvas, anchor, pixel / Pixels.PIXEL, carries)

	var foot_pose := 2 if pose in [Pose.SHOT, Pose.TWO_HAND_DUNK, Pose.TOMAHAWK_WINDUP,
		Pose.TOMAHAWK_DUNK, Pose.WINDMILL_WINDUP, Pose.WINDMILL_DUNK] else 1 if pose == Pose.ONE_HAND_DUNK else pose
	for foot: Vector2i in FEET[foot_pose]:
		_draw_layer(canvas, origin, foot, LEG, west, pixel)
		_draw_layer(canvas, origin, foot + Vector2i(1, LEG.size() - _socks.size()), _socks, west, pixel)
		_draw_layer(canvas, origin, foot + Vector2i(-1, LEG.size()), SHOE, west, pixel)
	var arms_pose := pose
	if pose == Pose.TOMAHAWK_WINDUP:
		arms_pose = Pose.SHOT
	elif pose in [Pose.TOMAHAWK_DUNK, Pose.WINDMILL_WINDUP, Pose.WINDMILL_DUNK]:
		arms_pose = Pose.ONE_HAND_DUNK
	for arm_index: int in ARMS[arms_pose].size():
		var arm: Array = ARMS[arms_pose][arm_index]
		if pose in [Pose.WINDMILL_WINDUP, Pose.WINDMILL_DUNK] and arm_index == 1:
			var pivot := origin + Vector2(16.0, 14.0) * pixel
			canvas.draw_set_transform(pivot, windmill_arm_rotation(gesture_progress), Vector2.ONE)
			_draw_layer(canvas, origin - pivot, arm[0], arm[1], west, pixel)
			canvas.draw_set_transform(Vector2.ZERO)
		else:
			_draw_layer(canvas, origin, arm[0], arm[1], west, pixel)
	_draw_kit(canvas, origin, pixel)
	_draw_head_layers(canvas, origin, west, pixel)
	_draw_number(canvas, origin, number, pixel)


func draw_headshot(canvas: CanvasItem, center: Vector2, pixel: float = 3.0) -> void:
	var origin := center - Vector2(16.0, 6.0) * pixel
	_draw_head_layers(canvas, origin, false, pixel)


static func windmill_arm_rotation(progress: float) -> float:
	return clampf(progress, 0.0, 1.0) * TAU


func _draw_head_layers(canvas: CanvasItem, origin: Vector2, west: bool, pixel: float) -> void:
	_draw_layer(canvas, origin, HEAD_OFFSET, HEAD, false, pixel)
	_draw_layer(canvas, origin, HAIR_OFFSET, _hair, west, pixel)


func _draw_ground(canvas: CanvasItem, anchor: Vector2, scale: float, carries: bool) -> void:
	canvas.draw_rect(Rect2(anchor + Vector2(-23, 5) * scale, Vector2(46, 15) * scale), SHADOW)
	canvas.draw_rect(Rect2(anchor + Vector2(-18, 20) * scale, Vector2(36, 4) * scale), SHADOW)
	if carries:
		canvas.draw_rect(Rect2(anchor + Vector2(-29, 15) * scale, Vector2(10, 3) * scale), CARRIER)
		canvas.draw_rect(Rect2(anchor + Vector2(-29, 9) * scale, Vector2(3, 6) * scale), CARRIER)
		canvas.draw_rect(Rect2(anchor + Vector2(19, 15) * scale, Vector2(10, 3) * scale), CARRIER)
		canvas.draw_rect(Rect2(anchor + Vector2(26, 9) * scale, Vector2(3, 6) * scale), CARRIER)


func _draw_kit(canvas: CanvasItem, origin: Vector2, pixel: float) -> void:
	for row: int in range(15):
		var left := _build[mini(row >> 1, _build.size() - 1)] * 2
		var width := CELL.x - left * 2
		var side := "t" if row in [1, 9] else "L"
		var body := "M" if row < 10 else "D"
		var color_stitch := "L" if row < 5 else "D"
		var stripe := "t" if row == 14 else color_stitch
		var mask := "O" + side + stripe + body.repeat(width - 5) + "DO"
		if row >= 12:
			var middle := width >> 1
			mask = mask.left(middle - 1) + "OO" + mask.substr(middle + 1)
		_draw_layer(canvas, origin, Vector2i(left, 10 + row), [mask], false, pixel)


func _draw_number(canvas: CanvasItem, origin: Vector2, number: int, pixel: float) -> void:
	var digits := str(clampi(number, 0, 99))
	var width := digits.length() * 4 - 1
	var left := (CELL.x - width) >> 1
	for index: int in digits.length():
		var glyph_origin := origin + Vector2(left + index * 4, 14) * pixel
		Pixels.draw_pixels(canvas, glyph_origin, Pixels.DIGITS[digits[index].to_int()], NUMBER_INK, false, pixel)


func _draw_layer(
	canvas: CanvasItem, origin: Vector2, offset: Vector2i, rows: Array, west: bool, pixel: float
) -> void:
	for row: int in rows.size():
		var mask: String = rows[row]
		var x := CELL.x - offset.x - mask.length() if west else offset.x
		Pixels.draw_pixels(canvas, origin + Vector2(x, offset.y + row) * pixel, [mask], _inks, west, pixel)
