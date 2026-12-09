extends Label
## Keep the score as readable Label text for accessibility and replay updates.
## The visible glyphs are seven-segment lamps, independent of the UI font.

const LAMP := Color("#ffdf29")
# Clockwise from the top bar, then the middle bar.
const DIGITS := [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
const STARTS := [
	Vector2(2, 2), Vector2(18, 2), Vector2(18, 18), Vector2(2, 34),
	Vector2(2, 18), Vector2(2, 2), Vector2(2, 18),
]

@export var away := false
var timeouts := 0:
	set(value):
		timeouts = value
		queue_redraw()


func _ready() -> void:
	add_theme_color_override("font_color", Color.TRANSPARENT)


func _draw() -> void:
	var pitch := minf(24.0, (size.x - 24.0) / maxi(text.length(), 1))
	var x := roundf((size.x - text.length() * pitch) * 0.5) + 2
	for digit in text:
		var mask: int = DIGITS[digit.to_int()]
		var origin := Vector2(x, 1)
		for index in STARTS.size():
			var lit := (mask & (1 << index)) != 0
			var vertical := index in [1, 2, 4, 5]
			draw_set_transform(origin + STARTS[index], PI / 2 if vertical else 0.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(1, 0), Vector2(3, -2), Vector2(13, -2),
				Vector2(15, 0), Vector2(13, 2), Vector2(3, 2),
			]), LAMP if lit else LAMP.darkened(0.9))
		x += pitch
	draw_set_transform(Vector2.ZERO)
	for index in timeouts:
		var y := size.y / 2 + (index - (timeouts - 1) / 2.0) * 19
		var center := Vector2(size.x - 11 if away else 11, y)
		_draw_whistle(center)


func _draw_whistle(center: Vector2) -> void:
	draw_rect(Rect2(center - Vector2(10, 8), Vector2(20, 16)), PlaybookTheme.PAPER)
	draw_set_transform(center, -0.35)
	draw_circle(Vector2(-3, 1), 5, Color.BLACK)
	draw_rect(Rect2(-3, -4, 11, 4), Color.BLACK)
	draw_rect(Rect2(1, -4, 2, 2), PlaybookTheme.PAPER)
	draw_circle(Vector2(-3, 1), 2, PlaybookTheme.PAPER)
	draw_set_transform(Vector2.ZERO)
