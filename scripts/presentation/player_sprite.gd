extends RefCounted

const Pixels := preload("res://scripts/presentation/pixel_drawing.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Sheet := preload("res://scripts/presentation/approved_player_sheet.gd")

enum Pose { READY, MOVING, SHOT, ONE_HAND_DUNK, TWO_HAND_DUNK }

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
var _inks: Dictionary[String, Color]
var _build: String
var _hair: Array
var _socks: Array
var _close_crop: bool
var _textures: Array
var _textures_loaded := false


func configure(appearances: Appearances, starter: int, kit: PlayerKit) -> void:
	var catalog := appearances.catalog
	var skin: PackedStringArray = catalog.value("skin", appearances.get_id(starter, "skin"))
	var hair_color: PackedStringArray = catalog.value("hair_color", appearances.get_id(starter, "hair_color"))
	var shoes: PackedStringArray = catalog.value("shoes", appearances.get_id(starter, "shoes"))
	_hair = Array(catalog.value("hair", appearances.get_id(starter, "hair")))
	_build = appearances.get_id(starter, "build")
	_close_crop = appearances.get_id(starter, "hair") == "crop"
	_textures = []
	_textures_loaded = false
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
	pixel: float = Pixels.PIXEL
) -> void:
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_textures()
	var origin := sprite_origin(anchor, pixel)
	var target := Rect2(origin, Vector2(CELL) * pixel)
	_draw_ground(canvas, anchor, pixel / Pixels.PIXEL, carries)
	if _textures.is_empty():
		var center := origin + Vector2(16.0, 16.5) * pixel
		canvas.draw_circle(center, 9.0 * pixel, Pixels.OUTLINE)
		canvas.draw_circle(center, 7.5 * pixel, _inks["M"])
		_draw_number(canvas, origin, number, pixel)
		return
	canvas.draw_texture_rect_region(_textures[0], target, Sheet.rect(pose, west))
	if not _close_crop:
		_draw_layer(canvas, origin, HAIR_OFFSET + Vector2i(0, 1), _hair, west, pixel)
	_draw_number(canvas, origin, number, pixel)
	if pose == Pose.TWO_HAND_DUNK:
		canvas.draw_texture_rect_region(_textures[1], target, Sheet.rect(pose, west))


static func sprite_origin(anchor: Vector2, pixel: float) -> Vector2:
	return anchor + GROUND_OFFSET * (pixel / Pixels.PIXEL) - Vector2(ANCHOR) * pixel


static func ball_grip_offset(pose: Pose, west: bool, pixel: float) -> Vector2:
	var center: Vector2 = Sheet.HELD_BALL_CENTERS[pose]
	if west:
		center.x = CELL.x - center.x
	return sprite_origin(Vector2.ZERO, pixel) + center * pixel


static func foreground_rect(pose: Pose, west: bool) -> Rect2:
	var frame := Sheet.rect(pose, west)
	if pose == Pose.READY:
		var hand := Rect2(24, 15, 4, 4)
		if west:
			hand.position.x = CELL.x - hand.end.x
		return Rect2(frame.position + hand.position, hand.size)
	return frame


func foreground_texture(pose: Pose) -> Texture2D:
	_load_textures()
	return null if _textures.is_empty() else _textures[0 if pose == Pose.READY else 1]


func _load_textures() -> void:
	if not _textures_loaded:
		_textures = Sheet.textures(_build, _inks, _socks, _close_crop)
		_textures_loaded = true


func draw_headshot(canvas: CanvasItem, center: Vector2, pixel: float = 3.0) -> void:
	var origin := center - Vector2(16.0, 6.0) * pixel
	_draw_head_layers(canvas, origin, false, pixel)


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
