extends Node2D

const Pixels := preload("res://scenes/previews/player_sprite.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

enum Pose { READY, MOVING, SHOT }

const CELL := Vector2i(32, 36)
const ANCHOR := Vector2i(16, 31)
const GROUND_OFFSET := Vector2(0, 11)

const HEAD := [
	"...OOOOO...", ".OOJJJSSO.", ".OJJJSSSO.", "OSJJSSSSsO", "OSJSSSSSsO",
	"OSSSsSSssO", ".OSSSSssO.", "..OSsssO..", "...OssO...",
]
const LEG := ["OSSSsO.", "OSSSsO.", "OSJSsO.", "OSSSsO.", "OSSSsO.", ".OssO.."]
const SHOE := [
	"..OOOO..", ".OWWWO..", ".OWTwOO.", "OWWwwwwO", "OTTTTTTO", ".OOOOOO.",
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
]
const FEET := [
	[Vector2i(7, 23), Vector2i(19, 24)],
	[Vector2i(5, 24), Vector2i(21, 21)],
	[Vector2i(8, 22), Vector2i(18, 22)],
]
const SHADOW := Color("#1f1a2c61")
const CARRIER := Color("#ffe084")
const KIT_SHADES := [Color("#244575"), Color("#792c45")]
const KIT_BASES := [Color("#3c69b6"), Color("#b84953")]
const KIT_HIGHLIGHTS := [Color("#6094d9"), Color("#e8796b")]
const KIT_TRIMS := [Color("#acd8f8"), Color("#ffb69c")]

var sideline_facing := false
var shooting := false:
	set(value):
		shooting = value
		queue_redraw()

var _marker: CourtPlayer
var _inks: Dictionary[String, Color]
var _build: PackedInt32Array
var _hair: PackedStringArray
var _sock_mask: String
var _previous_position: Vector2
var _moving := false
var _west := false
var _carrying := false
var _number := -1


func configure(marker: CourtPlayer, appearances: Appearances, starter: int) -> void:
	_marker = marker
	_previous_position = marker.position
	var catalog := appearances.catalog
	var skin: PackedStringArray = catalog.value("skin", appearances.get_id(starter, "skin"))
	var hair_color: PackedStringArray = catalog.value("hair_color", appearances.get_id(starter, "hair_color"))
	var shoes: PackedStringArray = catalog.value("shoes", appearances.get_id(starter, "shoes"))
	_hair = catalog.value("hair", appearances.get_id(starter, "hair"))
	_build = catalog.value("build", appearances.get_id(starter, "build"))
	var socks: PackedStringArray = catalog.value("socks", appearances.get_id(starter, "socks"))
	_sock_mask = socks[0] if not socks.is_empty() else ""
	var team := marker.team
	_inks = {
		"O": Pixels.OUTLINE, "s": Color(skin[0]), "S": Color(skin[1]), "J": Color(skin[2]),
		"h": Color(hair_color[0]), "H": Color(hair_color[1]),
		"D": KIT_SHADES[team], "M": KIT_BASES[team], "L": KIT_HIGHLIGHTS[team], "t": KIT_TRIMS[team],
		"c": Pixels.KIT[team][3],
		"w": KIT_TRIMS[team] if shoes.is_empty() else Color(shoes[0]),
		"W": Pixels.KIT[team][3] if shoes.is_empty() else Color(shoes[1]),
		"T": Color("#ded2ba"),
	}


func _process(_delta: float) -> void:
	var movement := _marker.position - _previous_position
	_previous_position = _marker.position
	var moving := movement.length_squared() > 0.015
	var west := _west
	var lateral := movement.y if sideline_facing else movement.x
	if shooting or _marker.has_ball:
		west = sideline_facing and _marker.team == CourtPlayer.Team.HOME
	elif absf(lateral) > 0.15:
		west = lateral < 0.0
	if moving != _moving or west != _west or _carrying != _marker.has_ball or _number != _marker.jersey_number:
		_moving = moving
		_west = west
		_carrying = _marker.has_ball
		_number = _marker.jersey_number
		queue_redraw()


func _draw() -> void:
	var pose := Pose.SHOT if shooting else (Pose.MOVING if _moving else Pose.READY)
	var origin := GROUND_OFFSET - Vector2(ANCHOR * Pixels.PIXEL)
	draw_rect(Rect2(-23, 5, 46, 15), SHADOW)
	draw_rect(Rect2(-18, 20, 36, 4), SHADOW)
	if _marker.has_ball:
		draw_rect(Rect2(-29, 15, 10, 3), CARRIER)
		draw_rect(Rect2(-29, 9, 3, 6), CARRIER)
		draw_rect(Rect2(19, 15, 10, 3), CARRIER)
		draw_rect(Rect2(26, 9, 3, 6), CARRIER)

	for foot: Vector2i in FEET[pose]:
		_draw_layer(origin, foot, LEG)
		for row: int in _sock_mask.length():
			if _sock_mask[row] != ".":
				_draw_layer(origin, foot + Vector2i(1, 3 + row), [_sock_mask[row].repeat(4)])
		_draw_layer(origin, foot + Vector2i(-1, 5), SHOE)
	for arm: Array in ARMS[pose]:
		_draw_layer(origin, arm[0], arm[1])
	_draw_kit(origin)
	_draw_layer(origin, Vector2i(10, 2), HEAD)
	_draw_hair(origin)
	_draw_number(origin, _marker.jersey_number)


func _draw_kit(origin: Vector2) -> void:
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
		_draw_layer(origin, Vector2i(left, 10 + row), [mask])


func _draw_hair(origin: Vector2) -> void:
	# Map the catalog's indexed mask to 2 px clusters over the independently drawn head.
	for row: int in _hair.size():
		var hair_row := ""
		for ink: String in _hair[row]:
			hair_row += ink.repeat(2)
		_draw_layer(origin, Vector2i(10, 2 + row * 2), [hair_row, hair_row])


func _draw_number(origin: Vector2, number: int) -> void:
	var digits := str(clampi(number, 0, 99))
	var width := digits.length() * 4 - 1
	var left := CELL.x - width
	var start := origin + Vector2(left, 28)
	draw_rect(Rect2(start + Vector2(-2, 0), Vector2(width * Pixels.PIXEL + 4, 11)), _inks["D"])
	for index: int in digits.length():
		var glyph := Pixels.DIGITS[digits[index].to_int()] as Array
		Pixels.draw_pixels(self, start + Vector2(index * 8, 0), glyph, {"1": Pixels.IVORY})


func _draw_layer(origin: Vector2, offset: Vector2i, rows: Array) -> void:
	# Rows may have different widths, so mirror each around the 32 px cell.
	for row: int in rows.size():
		var mask: String = rows[row]
		var x := CELL.x - offset.x - mask.length() if _west else offset.x
		Pixels.draw_pixels(self, origin + Vector2(x, offset.y + row) * Pixels.PIXEL, [mask], _inks, _west)
