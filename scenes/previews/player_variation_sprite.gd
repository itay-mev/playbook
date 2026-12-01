extends RefCounted

const Sprite := preload("res://scenes/previews/player_sprite.gd")
const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

enum Pose { READY, MOVING, SHOT }

const CELL := Vector2i(16, 18)
const HEAD := ["OOOOO", "OSJSO", "OJSSO", "OSSsO", ".OsO."]
const LEG := ["OSsO", "OJSO", "OSsO", "OWwO", "OWWO", ".OO."]
const ARM_SHAPES := [
	[
		[Vector2i(1, 6), ["..OOL", ".OJLL", "OJSM.", "OSS..", ".OO.."]],
		[Vector2i(10, 6), ["LOO...", "MLJOO.", ".LSJOO", "..OSS.", "...OO."]],
	],
	[
		[Vector2i(1, 7), ["..OOL", ".OJLL", "OJSM.", "OSs..", ".OO.."]],
		[Vector2i(10, 5), ["..OOO.", ".OJSsO", "LJSSO.", "MLOO..", ".O...."]],
	],
	[
		[Vector2i(2, 3), [".OO.", "OJJO", "OSsO", "OSSO", ".OLL", "..OL"]],
		[Vector2i(10, 2), ["..OO.", ".OJJO", ".OSSs", ".OSSO", "LJOO.", "MLO.."]],
	],
]
const LEGS := [
	[Vector2i(3, 12), Vector2i(9, 12)],
	[Vector2i(2, 12), Vector2i(10, 11)],
	[Vector2i(3, 11), Vector2i(9, 11)],
]
const BALL_POSITIONS := [Vector2i(16, 7), Vector2i(16, 5), Vector2i(14, 0)]


static func draw_player(
	canvas: CanvasItem, anchor: Vector2, appearances: Appearances, starter: int,
	team: int, number: int, pose: Pose, west := false, carries := false, pixel := Sprite.PIXEL
) -> void:
	var kit: Array = Sprite.KIT[team]
	var catalog := appearances.catalog
	var skin: PackedStringArray = catalog.value("skin", appearances.get_id(starter, "skin"))
	var hair: PackedStringArray = catalog.value("hair", appearances.get_id(starter, "hair"))
	var hair_color: PackedStringArray = catalog.value("hair_color", appearances.get_id(starter, "hair_color"))
	var build: PackedInt32Array = catalog.value("build", appearances.get_id(starter, "build"))
	var socks: PackedStringArray = catalog.value("socks", appearances.get_id(starter, "socks"))
	var shoes: PackedStringArray = catalog.value("shoes", appearances.get_id(starter, "shoes"))
	var inks := {
		"O": Sprite.OUTLINE,
		"s": Color(skin[0]), "S": Color(skin[1]), "J": Color(skin[2]),
		"h": Color(hair_color[0]), "H": Color(hair_color[1]),
		"D": kit[0], "M": kit[1], "L": kit[2], "c": kit[3], "t": kit[2],
		"w": kit[2] if shoes.is_empty() else Color(shoes[0]),
		"W": kit[3] if shoes.is_empty() else Color(shoes[1]),
	}
	var origin := anchor - Vector2(Sprite.ANCHOR * pixel)
	Sprite.draw_shadow(canvas, anchor, pixel)
	if carries:
		Sprite.draw_carrier(canvas, anchor, pixel)
	for foot: Vector2i in LEGS[pose]:
		_draw_layer(canvas, origin, foot, LEG, inks, west, pixel)
		_draw_layer(canvas, origin, foot + Vector2i(1, 0), Array(socks), inks, west, pixel)
	for arm: Array in ARM_SHAPES[pose]:
		_draw_layer(canvas, origin, arm[0], arm[1], inks, west, pixel)
	_draw_kit(canvas, origin, build, inks, west, pixel)
	_draw_layer(canvas, origin, Vector2i(5, 1), HEAD, inks, west, pixel)
	_draw_layer(canvas, origin, Vector2i(5, 0), Array(hair), inks, west, pixel)
	Sprite.draw_number(canvas, origin, number, pixel)
	if carries:
		var ball: Vector2i = BALL_POSITIONS[pose]
		var ball_x := CELL.x - 1 - ball.x if west else ball.x
		Sprite.draw_ball(canvas, origin + Vector2(ball_x, ball.y) * pixel, false, pixel)


static func _draw_kit(
	canvas: CanvasItem, origin: Vector2, widths: PackedInt32Array, inks: Dictionary,
	west: bool, pixel: int
) -> void:
	for index: int in widths.size():
		var left := widths[index]
		var inner_width := CELL.x - 3 - left * 2
		var row := "OL" + "M".repeat(inner_width) + "DO"
		if index > 4:
			row = "OL" + "D".repeat(inner_width) + "DO"
		_draw_layer(canvas, origin, Vector2i(left, index + 5), [row], inks, west, pixel)
	_draw_layer(canvas, origin, Vector2i(7, 12), ["OO"], inks, west, pixel)


static func _draw_layer(
	canvas: CanvasItem, origin: Vector2, offset: Vector2i, rows: Array, inks: Dictionary,
	west: bool, pixel: int
) -> void:
	if rows.is_empty():
		return
	var first_row: String = rows[0]
	var left := CELL.x - offset.x - first_row.length() if west else offset.x
	var point := origin + Vector2(left, offset.y) * pixel
	Pixels.draw_pixels(canvas, point, rows, inks, west, pixel)
