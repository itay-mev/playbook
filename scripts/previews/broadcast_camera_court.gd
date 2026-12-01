extends "res://scripts/previews/possession_replay_court.gd"
## Draws the same fixture and player poses through the broadcast projection.

const CameraProjection := preload("res://scripts/previews/broadcast_projection.gd")
const BACKDROP := Color("#141e2c")
const MAPLE := Color("#bf8d61")
const MAPLE_LIGHT := Color("#c59264")
const MAPLE_SEAM := Color("#b4835c")
const PAINT := Color("#34546a")
const APRON := Color("#283e52")
const TRIM := Color("#e9cf9a")
const FRAME := Color("#656f7e")
const GLASS := Color("#95c1c9b8")
const RIM := Color("#f88446")
const NET := Color("#e3e2d8c9")
const CROWD := [Color("#4d6076"), Color("#3b5069"), Color("#667180"), Color("#554e64")]

enum Layer { PLAYER, HOOP, BALL }

class DrawItem:
	var layer: Layer
	var depth: float
	var id: StringName
	var at: Vector2
	var height: float

	func _init(kind: Layer, floor_point: Vector2, lift: float = 0.0, actor := &"") -> void:
		layer = kind
		depth = CameraProjection.depth(floor_point, lift)
		id = actor
		at = floor_point
		height = lift


func _draw() -> void:
	_draw_arena()
	_draw_end_markings(LEFT_RIM, 1.0)
	_draw_end_markings(RIGHT_RIM, -1.0)
	_draw_ground_path(_rect_points(FLOOR), COURT_LINE, 2.0, true)
	_draw_ground_path([Vector2(468, 42), Vector2(468, 374)], COURT_LINE, 2.0)
	_draw_ground_path(_arc_points(CameraProjection.COURT_CENTER, Vector2(43, 43)), COURT_LINE, 2.0)
	_draw_action()


func _draw_arena() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), BACKDROP)
	draw_rect(Rect2(0, 0, SIZE.x, 110), Color("#1b2839"))
	draw_rect(Rect2(0, 23, SIZE.x, 2), Color("#364962"))
	draw_rect(Rect2(0, 101, SIZE.x, 6), Color("#101926"))
	for section in 10:
		var left := 34 + section * 88
		for row in 4:
			var y := 30 + row * 17
			draw_rect(Rect2(left - row, y + 11, 72 + row * 2, 3), Color("#23354a"))
			for seat in 7:
				var x := left + seat * 10 + (row % 2) * 3
				var tint: Color = CROWD[(seat + row + section * 7) % CROWD.size()]
				draw_rect(Rect2(x - 1, y + 6, 8, 5), tint.darkened(0.22))
				draw_rect(Rect2(x + 1, y + 3, 4, 4), tint)

	_draw_ground_rect(Rect2(-34, -24, 1004, 448), Color("#223245"))
	_draw_ground_rect(FLOOR.grow(24), APRON)
	_draw_ground_path(_rect_points(FLOOR.grow(23)), Color("#5e7180"), 2.0, true)
	_draw_ground_rect(FLOOR, MAPLE)
	for board in 41:
		var x := FLOOR.position.x + board * 20.0
		_draw_ground_rect(Rect2(x, FLOOR.position.y, 20, FLOOR.size.y),
			MAPLE_LIGHT if board % 2 == 0 else MAPLE)
		_draw_ground_path([Vector2(x, FLOOR.position.y), Vector2(x, FLOOR.end.y)], MAPLE_SEAM)
		for seam in range(70 + (board % 4) * 17, 370, 92):
			_draw_ground_path([Vector2(x, seam), Vector2(x + 20, seam)], MAPLE_SEAM)

	_draw_ground_rect(Rect2(353, 388, 230, 10), Color("#405d70"))
	_draw_ground_path([Vector2(358, 389), Vector2(578, 389)], TRIM, 1.0)
	for left in [155.0, 670.0]:
		for marker in 6:
			var x: float = left + marker * 19
			_draw_ground_rect(Rect2(x, 389, 14, 10), Color("#3f566e"))
			_draw_ground_rect(Rect2(x, 393, 14, 2), Color("#688196"))


func _draw_end_markings(rim: Vector2, inward: float) -> void:
	var baseline := rim.x - 36.0 * inward
	var lane_end := rim.x + 106.0 * inward
	var lane := Rect2(minf(baseline, lane_end), 155, 142, 106)
	var angle := 0.0 if inward > 0.0 else PI
	_draw_ground_rect(lane, PAINT)
	_draw_ground_path(_rect_points(lane), COURT_LINE, 2.0, true)
	_draw_ground_path(_arc_points(Vector2(lane_end, 208), Vector2(37, 37),
		angle - PI / 2.0, angle + PI / 2.0), COURT_LINE, 2.0)
	var arc_span := acos(-36.0 / 151.0)
	_draw_ground_path(_arc_points(rim, Vector2(151, 151), angle - arc_span, angle + arc_span),
		COURT_LINE, 2.0)
	_draw_ground_path(_arc_points(rim, Vector2(28, 28),
		angle - PI / 2.0, angle + PI / 2.0), COURT_LINE, 1.6)
	for section in [31.0, 58.0, 84.0]:
		var x: float = rim.x + section * inward
		_draw_ground_path([Vector2(x, lane.position.y), Vector2(x, lane.position.y - 7)], TRIM, 2.0)
		_draw_ground_path([Vector2(x, lane.end.y), Vector2(x, lane.end.y + 7)], TRIM, 2.0)


func _draw_action() -> void:
	if replay != null and _ball_is_visible():
		var shadow := CameraProjection.project(replay.ball_floor).round()
		draw_rect(Rect2(shadow + Vector2(-5, 0), Vector2(10, 3)), Color("#3a323754"))
	var beat := replay.current_beat() if replay != null else null
	for item in _draw_items():
		match item.layer:
			Layer.PLAYER:
				var factor := CameraProjection.scale_at(item.at)
				draw_set_transform(CameraProjection.project(item.at).round(), 0.0, Vector2.ONE * factor)
				_draw_player_at(item.id, beat, Vector2.ZERO)
				draw_set_transform(Vector2.ZERO)
			Layer.HOOP:
				_draw_hoop(item.at)
			Layer.BALL:
				_draw_ball_at(CameraProjection.project(item.at, item.height).round())


func _draw_items() -> Array[DrawItem]:
	var items: Array[DrawItem] = [
		DrawItem.new(Layer.HOOP, LEFT_RIM, CameraProjection.RIM_HEIGHT),
		DrawItem.new(Layer.HOOP, RIGHT_RIM, CameraProjection.RIM_HEIGHT),
	]
	if replay != null:
		for id in replay.positions:
			items.append(DrawItem.new(Layer.PLAYER, replay.positions[id], 0.0, id))
		if _ball_is_visible():
			items.append(DrawItem.new(Layer.BALL, replay.ball_floor, _ball_display_height()))
	items.sort_custom(func(a: DrawItem, b: DrawItem) -> bool:
		if a.depth != b.depth:
			return a.depth < b.depth
		if a.layer != b.layer:
			return a.layer < b.layer
		return String(a.id) < String(b.id))
	return items


func _draw_hoop(rim: Vector2) -> void:
	var inward := 1.0 if rim == LEFT_RIM else -1.0
	var base := rim + Vector2(-65.0 * inward, 0)
	var board := rim + Vector2(-13.0 * inward, 0)
	var low := CameraProjection.RIM_HEIGHT - 5.0
	var high := CameraProjection.RIM_HEIGHT + 23.0
	var post_bottom := CameraProjection.project(base, 0)
	var post_top := CameraProjection.project(base, high)
	var arm_end := CameraProjection.project(board, high - 6.0)
	draw_line(post_bottom, post_top, INK, 9.0)
	draw_line(post_bottom, post_top, FRAME, 5.0)
	draw_line(post_top, arm_end, INK, 7.0)
	draw_line(post_top, arm_end, FRAME, 3.0)

	var board_face := PackedVector2Array([
		CameraProjection.project(board + Vector2(0, -23), low),
		CameraProjection.project(board + Vector2(0, -23), high),
		CameraProjection.project(board + Vector2(0, 23), high),
		CameraProjection.project(board + Vector2(0, 23), low),
	])
	draw_colored_polygon(board_face, GLASS)
	board_face.append(board_face[0])
	draw_polyline(board_face, INK, 4.0)
	draw_polyline(board_face, DIGITS, 1.8)

	var rim_outline := _project_points(_arc_points(rim, Vector2(9, 9)), CameraProjection.RIM_HEIGHT)
	var net_outline := _project_points(_arc_points(rim, Vector2(5, 5)), CameraProjection.RIM_HEIGHT - 13)
	for strand in [0, 8, 16, 24]:
		draw_line(rim_outline[strand], net_outline[strand], NET, 1.0)
	draw_polyline(net_outline, NET, 1.0)
	draw_polyline(rim_outline, INK, 4.0)
	draw_polyline(rim_outline, RIM, 2.0)


func _ball_display_height() -> float:
	var beat := replay.current_beat()
	var last := replay.beats[replay.index - 1] if replay.index > 0 else null
	var height := CameraProjection.HAND_HEIGHT
	if last != null and last.action == Action.SHOT:
		height = CameraProjection.RIM_HEIGHT
	if beat != null and replay.has_started_beat():
		match beat.action:
			Action.DRIBBLE:
				return replay.ball_height
			Action.SHOT:
				height = lerpf(CameraProjection.HAND_HEIGHT, CameraProjection.RIM_HEIGHT, replay.progress())
			Action.REBOUND, Action.HANDOFF:
				height = lerpf(height, CameraProjection.HAND_HEIGHT, replay.progress())
	return height + replay.ball_height


func _ball_is_visible() -> bool:
	return replay.ball_floor != Vector2.ZERO


func _draw_ground_rect(rect: Rect2, tint: Color) -> void:
	draw_colored_polygon(_project_points(_rect_points(rect)), tint)


func _draw_ground_path(points: Array[Vector2], tint: Color, width: float = 1.0, closed := false) -> void:
	var projected := _project_points(points)
	if closed:
		projected.append(projected[0])
	draw_polyline(projected, tint, width, true)


func _project_points(points: Array[Vector2], height: float = 0.0) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point in points:
		projected.append(CameraProjection.project(point, height))
	return projected


func _rect_points(rect: Rect2) -> Array[Vector2]:
	return [rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)]


func _arc_points(center: Vector2, radius: Vector2, from := 0.0, to := TAU) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for sample in 33:
		points.append(center + Vector2.from_angle(lerpf(from, to, sample / 32.0)) * radius)
	return points
