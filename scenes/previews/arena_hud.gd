extends Node2D
## Representative broadcast overlay and coaching hand for the frozen arena fixture.

const INK := Color("#111b28")
const PANEL := Color("#1b2535")
const RAIL := Color("#344254")
const TEXT := Color("#f8eddb")
const MUTED := Color("#acbacb")
const HOME := Color("#7bb6e9")
const AWAY := Color("#e67f6b")
const GOLD := Color("#ffd674")
const ACTION := Color("#e9c5a3")
const CARDS := [
	["Pick and Roll", "Screen action", 1],
	["Corner Three", "Perimeter shot", 2],
	["Isolation Drive", "Attack the rim", 1],
	["Post Up", "Interior shot", 1],
	["Alley-Oop", "Rim finish", 2],
]

var _strong := FontVariation.new()


func _ready() -> void:
	_strong.base_font = ThemeDB.fallback_font
	_strong.variation_embolden = 0.65


func _draw() -> void:
	_draw_scoreboard()
	_draw_coaching_panel()
	_text("ARENA PREVIEW  /  FROZEN POSSESSION", Vector2(24, 632), 12, MUTED, true)


func _draw_scoreboard() -> void:
	_box(Rect2(24, 20, 1104, 72), PANEL)
	draw_rect(Rect2(24, 20, 378, 4), HOME)
	draw_rect(Rect2(750, 20, 378, 4), AWAY)
	draw_rect(Rect2(402, 24, 348, 68), INK)
	draw_rect(Rect2(402, 24, 2, 66), RAIL)
	draw_rect(Rect2(748, 24, 2, 66), RAIL)

	_team_tag(Vector2(40, 34), HOME, false)
	_text("HOME", Vector2(96, 48), 12, HOME, true)
	_text("Harbor", Vector2(96, 76), 25, TEXT, true)
	_right("08", Vector2(382, 76), 38, TEXT)
	_team_tag(Vector2(1072, 34), AWAY, true)
	_right("AWAY", Vector2(1056, 48), 12, AWAY)
	_right("Foundry", Vector2(1056, 76), 25, TEXT)
	_text("06", Vector2(768, 76), 38, TEXT, true)

	_center("POSSESSION  4 / 8", Vector2(576, 48), 14, MUTED)
	draw_rect(Rect2(516, 56, 120, 24), Color("#3b342a"))
	draw_rect(Rect2(524, 65, 6, 6), GOLD)
	_center("HOME BALL", Vector2(581, 74), 14, GOLD)


func _team_tag(point: Vector2, color: Color, away: bool) -> void:
	var dark := Color("#6e2d38") if away else Color("#274068")
	draw_rect(Rect2(point, Vector2(40, 44)), dark)
	draw_rect(Rect2(point + Vector2(0, 40), Vector2(40, 4)), color)
	if away:
		draw_rect(Rect2(point + Vector2(13, 9), Vector2(14, 22)), color)
		draw_rect(Rect2(point + Vector2(10, 14), Vector2(20, 12)), color)
		draw_rect(Rect2(point + Vector2(17, 9), Vector2(6, 9)), dark)
		draw_rect(Rect2(point + Vector2(18, 18), Vector2(4, 8)), dark)
	else:
		for offset in [0, 6, 12]:
			draw_rect(Rect2(point + Vector2(9 + offset, 23 - offset), Vector2(10, 4)), color)
		draw_rect(Rect2(point + Vector2(9, 28), Vector2(22, 3)), color)


func _draw_coaching_panel() -> void:
	_box(Rect2(776, 108, 352, 502), PANEL)
	draw_rect(Rect2(777, 109, 350, 76), Color("#202c40"))
	_text("Playbook", Vector2(794, 145), 25, TEXT, true)
	_text("Choose a play", Vector2(795, 170), 15, MUTED)
	_right("PLAY CALLS", Vector2(1110, 140), 12, MUTED)
	_right("2 / 3", Vector2(1110, 170), 19, ACTION)
	for index in range(3):
		var x := 1006 + index * 18
		draw_rect(Rect2(x, 159, 14, 8), RAIL)
		if index < 2:
			draw_rect(Rect2(x + 1, 160, 12, 6), ACTION)

	for index in range(CARDS.size()):
		_draw_card(CARDS[index], 194 + 49 * index, index == 0)

	_draw_role(Rect2(793, 446, 151, 52), "SHOOTER", "PG  ·  #4")
	_draw_role(Rect2(959, 446, 151, 52), "SCREENER", "C  ·  #45")
	_button(Rect2(793, 514, 317, 40), "Call Play", ACTION, INK)
	_button(Rect2(793, 562, 317, 32), "End Possession", INK, TEXT)


func _draw_card(card: Array, y: int, selected: bool) -> void:
	var border := HOME if selected else RAIL
	var fill := Color("#253952") if selected else Color("#172131")
	draw_rect(Rect2(793, y, 317, 44), border)
	draw_rect(Rect2(795, y + 1, 314, 42), fill)
	draw_rect(Rect2(804, y + 8, 28, 28), Color("#101927"))
	_center(str(card[2]), Vector2(818, y + 28), 17, ACTION)
	_text(card[0], Vector2(845, y + 20), 17, TEXT, true)
	_text(card[1], Vector2(845, y + 37), 13, MUTED)
	if selected:
		for step in range(4):
			draw_rect(Rect2(1090 + step * 2, y + 14 + step * 2, 2, 14 - step * 4), HOME)


func _draw_role(area: Rect2, caption: String, player: String) -> void:
	_box(area, INK)
	_text(caption, area.position + Vector2(10, 18), 11, MUTED, true)
	_text(player, area.position + Vector2(10, 40), 17, TEXT, true)
	draw_rect(Rect2(area.end.x - 20, area.position.y + 28, 9, 2), HOME)
	draw_rect(Rect2(area.end.x - 18, area.position.y + 30, 5, 2), HOME)
	draw_rect(Rect2(area.end.x - 16, area.position.y + 32, 1, 2), HOME)


func _button(area: Rect2, caption: String, fill: Color, ink: Color) -> void:
	_box(area, fill)
	_center(caption, area.get_center() + Vector2(0, 6), 17, ink)


func _box(area: Rect2, fill: Color) -> void:
	draw_rect(area, fill)
	draw_rect(area, RAIL, false, 2.0)


func _text(value: String, point: Vector2, size: int, ink: Color, bold := false) -> void:
	var font: Font = _strong if bold else ThemeDB.fallback_font
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


func _center(value: String, point: Vector2, size: int, ink: Color) -> void:
	var width := _strong.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(value, point - Vector2(roundf(width * 0.5), 0), size, ink, true)


func _right(value: String, point: Vector2, size: int, ink: Color) -> void:
	var width := _strong.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(value, point - Vector2(roundf(width), 0), size, ink, true)
