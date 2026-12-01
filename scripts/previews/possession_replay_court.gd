extends Node2D
## Code-native preview court and poses. The timeline owns all sampled playback state.

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Action := Timeline.Action

const SIZE := Vector2(936, 416)
const LEFT_RIM := Vector2(94, 208)
const RIGHT_RIM := Vector2(842, 208)
const FLOOR := Rect2(58, 42, 820, 332)
const COURT_LINE := Color("#f8d5a0")
const INK := Color("#191d2a")
const DIGITS := Color("#fff4db")
const BALL := Color("#fa9f49")
const HOLDER := Color("#ffd674")
const HOME := [Color("#274068"), Color("#4978b5"), Color("#7bb6e9")]
const AWAY := [Color("#6e2d38"), Color("#ae4a49"), Color("#e67f6b")]
const NUMBER_PIXELS := [
	["111", "101", "101", "101", "111"], ["010", "110", "010", "010", "111"],
	["111", "001", "111", "100", "111"], ["111", "001", "111", "001", "111"],
	["101", "101", "111", "001", "001"], ["111", "100", "111", "001", "111"],
	["111", "100", "111", "101", "111"], ["111", "001", "010", "010", "010"],
	["111", "101", "111", "101", "111"], ["111", "101", "111", "001", "111"],
]

var replay: Timeline
var jersey_numbers: Dictionary[StringName, int]


func _draw() -> void:
	_draw_court()
	if replay == null:
		return

	var ids := replay.positions.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		return replay.positions[a].y < replay.positions[b].y)
	var beat := replay.current_beat()
	for id in ids:
		_draw_player(id, beat)
	_draw_ball()


func _draw_court() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#171e2e"))
	draw_rect(FLOOR.grow(10), Color("#674344"))
	for i in range(42):
		var x := 54.0 + i * 20.0
		draw_rect(Rect2(x, 17, 13, 8), Color("#303b50" if i % 3 == 0 else "#263247"))
		draw_rect(Rect2(x, 391, 13, 8), Color("#303b50" if i % 3 == 0 else "#263247"))
	draw_rect(FLOOR, Color("#b78156"))
	for i in range(41):
		var x := FLOOR.position.x + i * 20.0
		var board := Color("#be895e") if i % 2 == 0 else Color("#b78156")
		draw_rect(Rect2(x, 42, 20, 332), board)
		draw_line(Vector2(x, 43), Vector2(x, 373), Color("#aa7450"), 1.0)
		for y in range(66 + (i % 4) * 18, 371, 74):
			draw_line(Vector2(x, y), Vector2(x + 19.0, y), Color("#ad7855"), 1.0)
	draw_rect(FLOOR, COURT_LINE, false, 2.0)
	draw_line(Vector2(468, 42), Vector2(468, 374), COURT_LINE, 2.0)
	draw_arc(Vector2(468, 208), 43, 0.0, TAU, 48, COURT_LINE, 2.0)
	_draw_end(LEFT_RIM, 1.0)
	_draw_end(RIGHT_RIM, -1.0)


func _draw_end(rim: Vector2, inward: float) -> void:
	var baseline := rim.x - 36.0 * inward
	var lane_end := rim.x + 106.0 * inward
	var angle := 0.0 if inward > 0.0 else PI
	var paint := Rect2(minf(baseline, lane_end), 155, 142, 106)
	draw_rect(paint, Color("#93604c"))
	draw_rect(paint, COURT_LINE, false, 2.0)
	draw_arc(Vector2(lane_end, 208), 37, angle - PI / 2.0, angle + PI / 2.0, 32, COURT_LINE, 2.0)
	var arc_span := acos(-36.0 / 151.0)
	draw_arc(rim, 151, angle - arc_span, angle + arc_span, 64, COURT_LINE, 2.0)
	var board_x := rim.x - 12.0 * inward
	draw_line(Vector2(board_x, 188), Vector2(board_x, 228), INK, 6.0)
	draw_line(Vector2(board_x, 188), Vector2(board_x, 228), DIGITS, 2.0)
	draw_circle(rim, 8, INK)
	draw_circle(rim, 6, Color("#d56b40"), false, 2.0)


func _draw_player(id: StringName, beat: Timeline.Beat) -> void:
	_draw_player_at(id, beat, replay.positions[id].round())


func _draw_player_at(id: StringName, beat: Timeline.Beat, at: Vector2) -> void:
	var home := replay.team_of(id) == Timeline.Team.HOME
	var palette := HOME if home else AWAY
	var side := 1 if home else -1
	var active := beat != null and replay.has_started_beat() and beat.actor == id
	var moving := beat != null and replay.has_started_beat() and beat.destinations.has(id)
	var stride := roundi(sin(replay.progress() * TAU * 3.0) * 2.0) if moving else 0
	var pose: int = beat.action if active else -1
	var hands := Vector2i(2, 4)
	var lift := 0
	match pose:
		Action.SCREEN:
			stride = -2
			hands = Vector2i(3, 3)
		Action.ROLL:
			hands = Vector2i(3 + stride, 4 - stride)
		Action.DRIBBLE:
			hands = Vector2i(6 - roundi(replay.ball_height / 4.0), 3)
		Action.PASS:
			hands = Vector2i(2, 1)
		Action.CATCH, Action.REBOUND, Action.HANDOFF:
			hands = Vector2i(0, 0)
			lift = roundi(sin(replay.progress() * PI) * 2.0)
		Action.SHOT:
			hands = Vector2i(-1, -1)
			lift = roundi(sin(replay.progress() * PI) * 3.0)

	draw_rect(Rect2(at + Vector2(-13, -1), Vector2(26, 5)), Color("#372e3b"))
	if replay.holder == id:
		draw_rect(Rect2(at + Vector2(-16, 5), Vector2(32, 2)), HOLDER)
	elif active:
		draw_rect(Rect2(at + Vector2(-12, 5), Vector2(24, 2)), DIGITS)
	var origin := at - Vector2(8, 15 + lift) * 2
	_pixels(origin, 4, 11, 8, 3, INK)
	_pixels(origin, 4, 12, 3, 3 + stride, palette[0])
	_pixels(origin, 9, 12, 3, 3 - stride, palette[0])
	_pixels(origin, 3, 14 + stride, 4, 2, INK)
	_pixels(origin, 9, 14 - stride, 4, 2, INK)

	for arm in [-side, side]:
		var arm_x := 1 if arm < 0 else 12
		var arm_y := hands.x if arm == side else hands.y
		_pixels(origin, arm_x, 5 + arm_y, 3, 5, INK)
		_pixels(origin, arm_x + 1, 6 + arm_y, 1, 3, Color("#d89570"))

	_pixels(origin, 2, 5, 12, 7, INK)
	_pixels(origin, 3, 6, 10, 6, palette[1])
	_pixels(origin, 3, 6, 10, 1, palette[2])
	_pixels(origin, 3, 11, 10, 1, palette[0])
	_pixels(origin, 6 + side, 1, 5, 5, INK)
	_pixels(origin, 7 + side, 2, 3, 3, Color("#d89570"))
	_pixels(origin, 7 + side, 2, 3, 1, Color("#966148"))
	_draw_number(origin, jersey_numbers[id])


func _pixels(origin: Vector2, x: int, y: int, w: int, h: int, tint: Color) -> void:
	draw_rect(Rect2(origin + Vector2(x, y) * 2, Vector2(w, h) * 2), tint)


func _draw_number(origin: Vector2, number: int) -> void:
	var text := str(number)
	var left := 7 if text.length() == 1 else 5
	for digit_index in text.length():
		var rows: Array = NUMBER_PIXELS[int(text[digit_index])]
		for y in rows.size():
			for x in 3:
				if rows[y][x] == "1":
					_pixels(origin, left + digit_index * 4 + x, 7 + y, 1, 1, DIGITS)


func _draw_ball() -> void:
	var at := replay.ball_floor.round()
	var lift := roundf(replay.ball_height)
	draw_rect(Rect2(at + Vector2(-5, 1), Vector2(10, 3)), Color("#624445"))
	_draw_ball_at(at - Vector2(0, lift))


func _draw_ball_at(center: Vector2) -> void:
	draw_rect(Rect2(center + Vector2(-5, -6), Vector2(10, 12)), INK)
	draw_rect(Rect2(center + Vector2(-6, -5), Vector2(12, 10)), INK)
	draw_rect(Rect2(center + Vector2(-4, -4), Vector2(8, 8)), BALL)
	draw_line(center + Vector2(-4, 1), center + Vector2(4, 1), Color("#ad4f35"), 2.0)
