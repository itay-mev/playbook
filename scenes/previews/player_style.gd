extends Node2D

const Sprite := preload("res://scenes/previews/player_sprite.gd")
const BG := Color("#101723")
const PANEL := Color("#182333")
const PANEL_LINE := Color("#334356")
const TITLE := Color("#fff4db")
const MUTED := Color("#b5c5d5")
const ACCENT := Color("#ffd674")
const HOME := Color("#7bb6e9")
const AWAY := Color("#e67f6b")
const COURT_LINE := Color("#e0b68a")
const CARRIER := Vector2(367, 383)
const LOOSE_BALL := Vector2(559, 460)

# Ground anchors chosen to show the silhouettes on open wood and over court markings.
const HOME_PLAYERS := [
	[Vector2(124, 275), 0, 1, false],
	[Vector2(220, 410), 12, 2, false],
	[CARRIER, 4, 0, false],
	[Vector2(514, 314), 33, 1, true],
	[Vector2(633, 253), 45, 2, true],
]
const AWAY_PLAYERS := [
	[Vector2(186, 314), 3, 0, true],
	[Vector2(286, 350), 11, 1, false],
	[Vector2(404, 273), 24, 2, true],
	[Vector2(498, 405), 32, 0, true],
	[Vector2(610, 373), 50, 1, false],
]


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1152, 648), BG)
	draw_rect(Rect2(44, 37, 4, 53), ACCENT)
	_label(Vector2(61, 54), "BASKETBALL PLAYBOOK", 13, ACCENT)
	_label(Vector2(59, 88), "Player style preview", 35, TITLE)
	_label(Vector2(894, 85), "Match viewport  1152 × 648", 16)

	draw_rect(Rect2(44, 114, 698, 484), PANEL)
	draw_rect(Rect2(44.5, 114.5, 697, 483), PANEL_LINE, false)
	_label(Vector2(65, 141), "Half-court at match scale", 16, TITLE)
	_draw_court()
	_draw_players()
	_draw_legend()


func _draw_court() -> void:
	const FLOOR := Rect2(65, 156, 656, 420)
	const BOARDS := [
		Color("#a37358"), Color("#a87558"), Color("#a16f55"), Color("#aa7859"),
	]
	draw_rect(FLOOR, BOARDS[0])
	for board: int in 41:
		var left := FLOOR.position.x + board * 16
		draw_rect(Rect2(left, FLOOR.position.y, 16, FLOOR.size.y), BOARDS[board % 4])
		for joint: int in 4:
			var top := FLOOR.position.y + 32 + (board % 3) * 25 + joint * 93
			draw_rect(Rect2(left, top, 16, 1), Color(0.35, 0.18, 0.15, 0.18))

	draw_rect(Rect2(299, 156, 188, 169), Color(0.34, 0.17, 0.22, 0.26))
	draw_rect(Rect2(67, 158, 652, 416), COURT_LINE, false, 2)
	draw_rect(Rect2(299, 158, 188, 167), COURT_LINE, false, 2)
	draw_arc(Vector2(393, 325), 53.0, 0.0, PI, 32, COURT_LINE, 2.0, true)
	draw_arc(Vector2(393, 201), 239.0, 0.0, PI, 68, COURT_LINE, 2.0, true)
	draw_line(Vector2(154, 158), Vector2(154, 201), COURT_LINE, 2.0)
	draw_line(Vector2(632, 158), Vector2(632, 201), COURT_LINE, 2.0)
	draw_arc(Vector2(393, 574), 47.0, PI, TAU, 32, COURT_LINE, 2.0, true)
	draw_rect(Rect2(375, 183, 36, 4), TITLE)
	draw_arc(Vector2(393, 196), 8.0, 0.0, TAU, 20, Color("#ffd19c"), 2.0, true)


func _draw_players() -> void:
	Sprite.draw_carrier(self, CARRIER)
	for entry: Array in HOME_PLAYERS:
		Sprite.draw_player(self, entry[0], 0, entry[1], entry[2], entry[3])
	for entry: Array in AWAY_PLAYERS:
		Sprite.draw_player(self, entry[0], 1, entry[1], entry[2], entry[3])
	Sprite.draw_ball(self, CARRIER + Vector2(15, -13), false)
	Sprite.draw_ball(self, LOOSE_BALL, true)


func _draw_legend() -> void:
	draw_rect(Rect2(762, 114, 346, 484), PANEL)
	draw_rect(Rect2(762.5, 114.5, 345, 483), PANEL_LINE, false)
	_label(Vector2(786, 152), "Uniforms", 21, TITLE)
	Sprite.draw_player(self, Vector2(805, 202), 0, 4, 0, false)
	_label(Vector2(834, 192), "Home", 17, HOME)
	_label(Vector2(834, 213), "Blue kit · No. 4", 14)
	Sprite.draw_player(self, Vector2(968, 202), 1, 24, 2, true)
	_label(Vector2(997, 192), "Away", 17, AWAY)
	_label(Vector2(997, 213), "Red kit · No. 24", 14)

	draw_line(Vector2(786, 240.5), Vector2(1084, 240.5), PANEL_LINE)
	_label(Vector2(786, 276), "Possession cues", 21, TITLE)
	Sprite.draw_carrier(self, Vector2(807, 324))
	Sprite.draw_player(self, Vector2(807, 324), 0, 4, 0, false)
	Sprite.draw_ball(self, Vector2(822, 311), false)
	_label(Vector2(850, 313), "Ball carrier", 17, TITLE)
	_label(Vector2(850, 334), "Gold brackets at the feet", 14)
	Sprite.draw_ball(self, Vector2(807, 375), true)
	_label(Vector2(850, 372), "Loose ball", 17, TITLE)
	_label(Vector2(850, 393), "Ball and floor shadow", 14)

	draw_line(Vector2(786, 423.5), Vector2(1084, 423.5), PANEL_LINE)
	_label(Vector2(786, 459), "Sprite geometry", 21, TITLE)
	_label(Vector2(786, 491), "16 × 18 px source cell · 2× draw", 16)
	_label(Vector2(786, 518), "Ground anchor at the feet", 16)
	_label(Vector2(786, 545), "Upright 3 × 5 digits", 16)


func _label(at: Vector2, content: String, size: int, color: Color = MUTED) -> void:
	draw_string(ThemeDB.fallback_font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
