extends Node2D

const RIM_INSIDE_DIAMETER := 46.0
const FLOOR := Rect2(40, 40, 700, 540)
const LANE := Rect2(275, 40, 230, 220)
const INK := Color("#f8e5be")
const PAINT_INK := Color("#eadfc5")
const WOOD := [
	Color("#c78b57"), Color("#cb905a"), Color("#cd945e"), Color("#d19a62"),
	Color("#d59f67"), Color("#d39a61"), Color("#c98e58"), Color("#ce955e"),
]
const PAINT := [
	Color("#4b6471"), Color("#4e6874"), Color("#506a76"), Color("#536c76"),
	Color("#536e7c"), Color("#516975"), Color("#4b6572"), Color("#4e6976"),
]
const PLANK_HEIGHT := 10
const PLANK_LENGTH := 104
const SEAM := Color("#76483c29")
const GRAIN := Color("#f5c28435")
const PAINT_SEAM := Color("#19293648")
const PAINT_GRAIN := Color("#9fb5b62d")


func _draw() -> void:
	_draw_surround()
	_draw_parquet(FLOOR, WOOD, SEAM, GRAIN)
	_draw_parquet(LANE, PAINT, PAINT_SEAM, PAINT_GRAIN)
	_draw_markings()
	_draw_backboard()


func _draw_surround() -> void:
	draw_rect(Rect2(6, 0, 768, 592), Color("#18232e"))
	draw_rect(Rect2(9, 8, 762, 28), Color("#253444"))
	draw_rect(Rect2(12, 33, 756, 557), Color("#101c29"))
	draw_rect(Rect2(27, 34, 726, 555), Color("#364e5b"))
	draw_rect(Rect2(31, 36, 718, 551), Color("#243946"))

	for row: int in range(3):
		var y := 7 + row * 8
		draw_rect(Rect2(13, y + 7, 754, 1), Color("#101d2a"))
		for seat: int in range(30):
			var x := 18 + seat * 25 + (row % 2) * 7
			var seat_color := Color("#415665") if (seat + row * 3) % 5 == 0 else Color("#303f51")
			draw_rect(Rect2(x, y, 16, 6), seat_color)
			draw_rect(Rect2(x + 2, y, 12, 1), Color("#66808b64"))

	for x: int in [19, 758]:
		for y: int in range(88, 540, 22):
			draw_rect(Rect2(x, y, 3, 13), Color("#506477"))
	draw_rect(Rect2(40, 36, 700, 4), Color("#ac7750"))
	draw_rect(Rect2(40, 580, 700, 4), Color("#835743"))


func _draw_parquet(bounds: Rect2, palette: Array, seam: Color, grain: Color) -> void:
	draw_rect(bounds, palette[0])
	for row: int in range(ceili(bounds.size.y / PLANK_HEIGHT)):
		var y := bounds.position.y + row * PLANK_HEIGHT
		var stagger := (row * 41) % PLANK_LENGTH
		for column: int in range(ceili(bounds.size.x / PLANK_LENGTH) + 1):
			var x := bounds.position.x + column * PLANK_LENGTH - stagger
			var tile := Rect2(x, y, PLANK_LENGTH, PLANK_HEIGHT).intersection(bounds)
			if not tile.has_area():
				continue
			var tone := posmod(row * 53 + column * 23 + ((row * column) % 13), palette.size())
			draw_rect(tile, palette[tone])
			draw_rect(Rect2(tile.position, Vector2(tile.size.x, 1)), seam)
			draw_rect(Rect2(tile.position, Vector2(1, tile.size.y)), seam)
			if tile.size.x > 38:
				var grain_x := tile.position.x + 8 + (row + column * 9) % 24
				draw_rect(Rect2(grain_x, y + 3, 11 + (row * 7) % 14, 1), grain)
				draw_rect(Rect2(grain_x + 13, y + 7, 9, 1), grain)


func _draw_markings() -> void:
	draw_rect(FLOOR, INK, false, 2.0)
	draw_rect(LANE, PAINT_INK, false, 2.0)
	draw_arc(Vector2(390, 260), 64.0, 0.0, PI, 44, INK, 2.0, true)
	for dash: int in 10:
		var start := PI + dash * PI / 10.0
		draw_arc(Vector2(390, 260), 64.0, start, start + 0.17, 4, PAINT_INK, 2.0, true)
	draw_arc(Vector2(390, 95), 285.0, 0.0, PI, 112, INK, 2.0, true)
	draw_arc(CourtView.HOOP, 65.0, 0.0, PI, 44, PAINT_INK, 2.0, true)
	for x: int in [105, 675]:
		draw_line(Vector2(x, 40), Vector2(x, 95), INK, 2.0)
	for y: int in [137, 172, 207, 242]:
		draw_rect(Rect2(264, y, 11, 3), INK)
		draw_rect(Rect2(505, y, 11, 3), INK)
	draw_arc(Vector2(390, 580), 64.0, PI, TAU, 44, INK, 2.0, true)
	# A low-contrast inlay marks midcourt while leaving white numbers and the gold carrier cue clear.
	var badge_ink := Color("#985e453f")
	draw_colored_polygon(PackedVector2Array([
		Vector2(390, 530), Vector2(421, 558), Vector2(405, 579),
		Vector2(375, 579), Vector2(359, 558),
	]), badge_ink)
	draw_line(Vector2(375, 563), Vector2(405, 563), Color("#f7dbc27d"), 2.0)
	draw_line(Vector2(390, 545), Vector2(390, 578), Color("#f7dbc27d"), 2.0)


func _draw_backboard() -> void:
	var center := CourtView.HOOP
	var radius := RIM_INSIDE_DIAMETER / 2.0
	var shadow := Color("#1c263874")
	draw_rect(Rect2(center.x - 8, 35, 16, 36), Color("#203343"))
	draw_rect(Rect2(center.x - 5, 39, 3, 21), Color("#607885"))
	draw_rect(Rect2(center.x - 53, 64, 106, 14), shadow)
	draw_rect(Rect2(center.x - 53, 59, 106, 11), Color("#243441"))
	draw_rect(Rect2(center.x - 51, 59, 102, 7), Color("#b7c8cb"))
	draw_rect(Rect2(center.x - 35, 60, 70, 3), Color("#e5e6da"))
	draw_rect(Rect2(center.x - 18, 61, 36, 5), Color("#fbf2d7"), false, 1.0)
	draw_rect(Rect2(center.x - 8, 66, 16, 7), Color("#bc5a38"))

	draw_circle(center + Vector2(3, 5), radius + 3, shadow, false, 5.0, true)
	for x: int in range(-16, 17, 8):
		draw_line(center + Vector2(x, -12), center + Vector2(x * 0.68, 15), Color("#e0e0ca68"), 1.0)
		draw_line(center + Vector2(x, 12), center + Vector2(x * 0.68, -15), Color("#e0e0ca68"), 1.0)
	draw_arc(center, radius + 2.0, 0.0, TAU, 60, Color("#522d2c"), 6.0, true)
	draw_arc(center, radius + 2.0, 0.0, TAU, 60, Color("#ec663b"), 4.0, true)
	draw_arc(center, radius + 2.0, PI + 0.2, TAU - 0.25, 30, Color("#ffad61"), 2.0, true)
