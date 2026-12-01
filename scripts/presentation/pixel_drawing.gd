extends RefCounted

const PIXEL := 2
const OUTLINE := Color("#191d2a")
const IVORY := Color("#fff4db")
const DIGITS := [
	["111", "101", "101", "101", "111"],
	["010", "110", "010", "010", "111"],
	["111", "001", "111", "100", "111"],
	["111", "001", "111", "001", "111"],
	["101", "101", "111", "001", "001"],
	["111", "100", "111", "001", "111"],
	["111", "100", "111", "101", "111"],
	["111", "001", "010", "010", "010"],
	["111", "101", "111", "101", "111"],
	["111", "101", "111", "001", "111"],
]


static func draw_pixels(
	canvas: CanvasItem, origin: Vector2, rows: Array, inks: Dictionary, mirror := false,
	pixel_size: float = PIXEL
) -> void:
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var pixel := row[x]
			if inks.has(pixel):
				var column := row.length() - 1 - x if mirror else x
				var point := origin + Vector2(column, y) * pixel_size
				canvas.draw_rect(Rect2(point, Vector2.ONE * pixel_size), inks[pixel])
