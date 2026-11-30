extends Node2D
## Fixed presentation fixture using the live court's coordinate system.

const COURT_ORIGIN := Vector2(98, 134)
const LIVE_ORIGIN := Vector2(40, 40)
const COURT_SCALE := 0.84
const COURT := Rect2(98, 134, 588, 454)

const OUTLINE := Color("#191d2a")
const CREAM := Color("#fff4db")
const MARKS := Color("#f9dfa7")
const GOLD := Color("#ffd674")
const BALL := Color("#fa9f49")
const HOME := [Color("#274068"), Color("#4978b5"), Color("#7bb6e9")]
const AWAY := [Color("#6e2d38"), Color("#ae4a49"), Color("#e67f6b")]
const SKIN := [Color("#f1b88d"), Color("#bb7954"), Color("#985a47")]
const MAPLE := [Color("#bc865b"), Color("#c38c5e"), Color("#c99161"), Color("#ce9563")]
const KEY_MAPLE := [Color("#9e6853"), Color("#a66d53"), Color("#ad7356"), Color("#b47856")]
const SEATS := [Color("#354054"), Color("#3c4a5e"), Color("#465267")]
const CROWD := [Color("#a28c7c"), Color("#677a8f"), Color("#777485"), Color("#836a64")]
const DIGITS := [
	"111101101101111", "010110010010111", "111001111100111", "111001111001111",
	"101101111001001", "111100111001111", "111100111101111", "111001001001001",
	"111101111101111", "111101111001111",
]
const HANDLER := Vector2(390, 490)
const FORMATION := [
	[Vector2(463, 145), 50, true, 2], [Vector2(540, 200), 45, false, 1],
	[Vector2(283, 212), 32, true, 0], [Vector2(220, 245), 33, false, 2],
	[Vector2(210, 327), 24, true, 1], [Vector2(552, 331), 11, true, 0],
	[Vector2(150, 345), 21, false, 0], [Vector2(335, 352), 3, true, 2],
	[Vector2(625, 370), 12, false, 1], [HANDLER, 4, false, 2],
]


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1152, 648), Color("#101621"))
	_draw_stands()
	_draw_hardwood()
	_draw_markings()
	_draw_holder(_court_point(HANDLER))
	for player in FORMATION:
		_draw_player(_court_point(player[0]), player[1], player[2], player[3])
	_draw_ball(_court_point(HANDLER))


func _court_point(live_point: Vector2) -> Vector2:
	return (COURT_ORIGIN + (live_point - LIVE_ORIGIN) * COURT_SCALE).snapped(Vector2(2, 2))


func _draw_stands() -> void:
	draw_rect(Rect2(24, 108, 736, 502), Color("#313e51"))
	draw_rect(Rect2(26, 110, 732, 498), Color("#202939"))
	draw_rect(Rect2(30, 114, 724, 490), Color("#1a2230"))
	draw_rect(Rect2(82, 118, 620, 484), Color("#101722"))
	draw_rect(Rect2(88, 124, 608, 474), Color("#58454a"))
	draw_rect(Rect2(92, 128, 600, 466), Color("#384a5e"))
	draw_rect(Rect2(92, 128, 600, 4), Color("#6d7782"))
	draw_rect(Rect2(92, 590, 600, 4), Color("#263443"))

	for row in range(18):
		var y := 138 + row * 24 + floori(row / 6.0) * 4
		for column in range(3):
			var distance := column * 14
			_draw_seat(Vector2(66 - distance, y), row * 11 + column * 13)
			_draw_seat(Vector2(706 + distance, y), row * 17 + column * 7)

	for index in range(4):
		var y := 150 + index * 124
		for x in [82, 698]:
			draw_rect(Rect2(x, y, 4, 32), Color("#293645"))
			draw_rect(Rect2(x, y, 2, 32), Color("#8f745a"))
			draw_rect(Rect2(x, y + 8, 2, 16), Color("#e0aa73"))

	for x in [128, 212, 536, 620]:
		draw_rect(Rect2(x, 120, 36, 4), Color("#463e44"))
		draw_rect(Rect2(x + 8, 122, 20, 2), Color("#d29967"))
		draw_rect(Rect2(x, 598, 36, 2), Color("#4b718b"))


func _draw_seat(point: Vector2, pattern: int) -> void:
	draw_rect(Rect2(point, Vector2(10, 18)), Color("#121a26"))
	draw_rect(Rect2(point + Vector2(2, 2), Vector2(8, 12)), SEATS[pattern % 3])
	draw_rect(Rect2(point + Vector2(2, 2), Vector2(2, 12)), Color("#596171"))
	if pattern % 7 < 5:
		var shirt: Color = CROWD[pattern % CROWD.size()]
		draw_rect(Rect2(point + Vector2(2, 8), Vector2(8, 6)), shirt)
		draw_rect(Rect2(point + Vector2(4, 4), Vector2(4, 6)), Color("#ba927b"))


func _draw_hardwood() -> void:
	_draw_planks(COURT, MAPLE, Color("#b78459"))
	var key_origin := _court_point(Vector2(275, 40))
	var key := Rect2(key_origin, _court_point(Vector2(505, 260)) - key_origin)
	_draw_planks(key, KEY_MAPLE, Color("#9a6651"))

	# Discrete side light falloff preserves the legibility of the lane and markings.
	for band in [Rect2(100, 136, 18, 450), Rect2(666, 136, 18, 450)]:
		draw_rect(band, Color("#744c50", 0.16))
	for band in [Rect2(118, 136, 22, 450), Rect2(644, 136, 22, 450)]:
		draw_rect(band, Color("#744c50", 0.08))


func _draw_planks(area: Rect2, shades: Array, seam: Color) -> void:
	const HEIGHT := 8
	const LENGTH := 76
	for row in range(ceili(area.size.y / HEIGHT)):
		var y: float = area.position.y + row * HEIGHT
		var height := minf(HEIGHT, area.end.y - y)
		var x: float = area.position.x - (row * 26) % LENGTH
		var column := 0
		while x < area.end.x:
			var left := maxf(x, area.position.x)
			var width := minf(x + LENGTH, area.end.x) - left
			var pattern := (row * 11 + column * 7 + row * column * 5) % shades.size()
			draw_rect(Rect2(left, y, width, height), shades[pattern])
			draw_rect(Rect2(left, y, width, 2), seam)
			draw_rect(Rect2(left, y, 2, height), seam)
			if width >= 28 and height >= 6 and pattern % 2 == 0:
				draw_rect(Rect2(left + 8 + pattern * 2, y + 4, 12, 2), seam)
			x += LENGTH
			column += 1


func _draw_markings() -> void:
	draw_rect(COURT, MARKS, false, 2.0)
	_court_line(Vector2(275, 40), Vector2(275, 260))
	_court_line(Vector2(505, 40), Vector2(505, 260))
	_court_line(Vector2(275, 260), Vector2(505, 260))
	_court_line(Vector2(105, 40), Vector2(105, 95))
	_court_line(Vector2(675, 40), Vector2(675, 95))
	_court_arc(Vector2(390, 95), 285.0, 0.0, PI, MARKS)
	_court_arc(Vector2(390, 260), 64.0, 0.0, PI, MARKS)
	_court_arc(Vector2(390, 580), 64.0, PI, TAU, MARKS)

	for y in [130, 160, 190, 220]:
		_court_line(Vector2(263, y), Vector2(275, y))
		_court_line(Vector2(505, y), Vector2(517, y))

	# Stepped backboard and rim keep the basket distinct from both markings and ball.
	var board := _court_point(Vector2(365, 77))
	draw_rect(Rect2(board + Vector2(-2, -6), Vector2(46, 8)), Color("#493736"))
	draw_rect(Rect2(board + Vector2(0, -4), Vector2(42, 4)), CREAM)
	_court_arc(Vector2(390, 95), 11.0, 0.0, TAU, Color("#673944"))
	_court_arc(Vector2(390, 95), 8.0, 0.0, TAU, Color("#fc8c69"))


func _court_line(from: Vector2, to: Vector2) -> void:
	draw_line(_court_point(from), _court_point(to), MARKS, 2.0)


func _court_arc(center: Vector2, radius: float, start: float, finish: float, ink: Color) -> void:
	# Stamping snapped pixels gives circles stepped edges throughout the viewport.
	var steps := ceili(radius * (finish - start))
	for index in range(steps + 1):
		var angle := lerpf(start, finish, float(index) / steps)
		var point := _court_point(center + Vector2.from_angle(angle) * radius)
		draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), ink)


func _draw_player(foot: Vector2, number: int, away: bool, complexion: int) -> void:
	var kit := AWAY if away else HOME
	var skin: Color = SKIN[complexion]
	var origin := foot - Vector2(16, 30)
	var shadow := Color("#2a1f30", 0.42)
	_cells(origin, Rect2(1, 14, 14, 2), shadow)
	_cells(origin, Rect2(3, 16, 10, 1), shadow)

	_cells(origin, Rect2(3, 7, 10, 7), OUTLINE)
	_cells(origin, Rect2(4, 12, 3, 4), OUTLINE)
	_cells(origin, Rect2(9, 12, 3, 4), OUTLINE)
	_cells(origin, Rect2(5, 13, 2, 2), kit[0])
	_cells(origin, Rect2(9, 13, 2, 2), kit[0])
	_cells(origin, Rect2(5, 15, 2, 1), CREAM)
	_cells(origin, Rect2(9, 15, 2, 1), CREAM)

	_cells(origin, Rect2(2, 6, 12, 5), OUTLINE)
	_cells(origin, Rect2(3, 7, 2, 3), skin)
	_cells(origin, Rect2(11, 7, 2, 3), skin)
	_cells(origin, Rect2(4, 5, 8, 8), kit[0])
	_cells(origin, Rect2(5, 6, 6, 6), kit[1])
	_cells(origin, Rect2(4, 6, 2, 1), kit[2])
	_cells(origin, Rect2(10, 6, 2, 1), kit[2])

	_cells(origin, Rect2(5, 1, 6, 6), OUTLINE)
	_cells(origin, Rect2(6, 0, 4, 7), OUTLINE)
	_cells(origin, Rect2(6, 2, 4, 4), skin)
	_cells(origin, Rect2(6, 1, 4, 2), Color("#39272b"))
	_cells(origin, Rect2(8, 4, 2, 1), skin.lightened(0.18))
	_draw_jersey(origin + Vector2(16, 14), number, kit[0])


func _draw_jersey(center: Vector2, number: int, ink: Color) -> void:
	var numeral := str(number)
	var width := numeral.length() * 4 - 1
	var start := center - Vector2(width, 0)
	_cells(start, Rect2(-1, 0, width + 2, 5), ink)
	for index in range(numeral.length()):
		var glyph: String = DIGITS[int(numeral[index])]
		for pixel in range(glyph.length()):
			if glyph[pixel] == "1":
				_cells(start, Rect2(index * 4 + pixel % 3, floori(pixel / 3.0), 1, 1), CREAM)


func _draw_holder(foot: Vector2) -> void:
	for x in [-10, 6]:
		_cells(foot, Rect2(x, -3, 4, 5), OUTLINE)
		_cells(foot, Rect2(x, 1, 4, 1), GOLD)
	_cells(foot, Rect2(-10, -3, 1, 4), GOLD)
	_cells(foot, Rect2(9, -3, 1, 4), GOLD)


func _draw_ball(foot: Vector2) -> void:
	var origin := foot + Vector2(18, -24)
	_cells(origin, Rect2(1, 0, 6, 8), OUTLINE)
	_cells(origin, Rect2(0, 1, 8, 6), OUTLINE)
	_cells(origin, Rect2(1, 1, 6, 6), BALL)
	_cells(origin, Rect2(2, 1, 2, 1), Color("#ffe0a0"))
	_cells(origin, Rect2(1, 4, 6, 1), Color("#874a36"))
	_cells(origin, Rect2(4, 2, 1, 5), Color("#874a36"))


func _cells(origin: Vector2, area: Rect2, ink: Color) -> void:
	draw_rect(Rect2(origin + area.position * 2, area.size * 2), ink)
