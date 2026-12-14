class_name FullCourtArena
extends Node2D

const CameraProjection := preload("res://scripts/full_court_projection.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const BallArt := preload("res://scripts/presentation/broadcast_ball.gd")
const RefereeArt := preload("res://scripts/court_referee.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

const INK := Color("#211c26")
const COURT_LINE := Color("#fff2cf")
## One outline width for every court marking (#159) — the same thick
## construction as the UI cards. 1.7 court units render at ~3 screen
## pixels at 1152x648 (the arena scale there is ~1.9x).
const COURT_OUTLINE_WIDTH := 1.7
const SCARLET := Color("#963e4a")
const RIM := Color("#ff8750")
const NET := Color("#ead9c0b0")
const RIM_RADIUS := 2.8
const LEFT_RIM := Vector2((CourtView.HOOP.y - CourtView.MIDCOURT.y) * (47.0 / 540.0), 0)
const RIGHT_RIM := -LEFT_RIM
const PLAYER_SCALE := 0.59
const BALL_SCALE := 0.61
const FOREGROUND := 720
const CROWD_REACTION_INTERVAL := 0.16
const MAPLE := [
	Color("#dfb285"), Color("#e2b68a"), Color("#dcb084"), Color("#e6bd92"),
	Color("#d9aa7e"), Color("#e1b589"), Color("#e4b88e"),
]
const SEAT := Color("#40343e")
const TIER := Color("#302831")
const AISLE := Color("#241f29")
const STAIR_EDGE := Color("#514149")
const RAIL := Color("#59444b")
const CROWD_SHIRTS := [
	Color("#624b52"), Color("#474d59"), Color("#654641"), Color("#45434d"),
	Color("#584050"), Color("#5d5156"), Color("#4c5050"), Color("#725756"),
]
const CROWD_FACES := [
	Color("#7d6459"), Color("#624a49"), Color("#8a6c62"), Color("#55424b"),
]

class Basket extends Node2D:
	var arena: FullCourtArena
	var rim: Vector2

	func _draw() -> void:
		arena._draw_basket(self, rim)


var court: CourtView
var home_kit: PlayerKit
var away_kit: PlayerKit
var camera := CameraProjection.new()
var players: Dictionary[CourtPlayer, PlayerArt] = {}
var ball_art: BallArt
var _foreground_hand: Sprite2D
var referee_art: CourtReferee
var referee_hand_art: Polygon2D
var _baskets: Array[Basket] = []
var _crowd_reacting := false
var _crowd_time := 0.0
var _crowd_frame := 0


func _ready() -> void:
	for rim: Vector2 in [LEFT_RIM, RIGHT_RIM]:
		var basket := Basket.new()
		basket.arena = self
		basket.rim = rim
		add_child(basket)
		_baskets.append(basket)
	ball_art = BallArt.new()
	ball_art.name = "BroadcastBall"
	add_child(ball_art)
	_foreground_hand = Sprite2D.new()
	_foreground_hand.name = "ForegroundDunkHand"
	_foreground_hand.region_enabled = true
	_foreground_hand.region_filter_clip_enabled = true
	_foreground_hand.centered = false
	_foreground_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_foreground_hand.hide()
	add_child(_foreground_hand)
	referee_art = RefereeArt.new()
	referee_art.name = "BroadcastReferee"
	add_child(referee_art)
	referee_hand_art = Polygon2D.new()
	referee_hand_art.name = "RefereeHandoffHand"
	referee_hand_art.polygon = PackedVector2Array([
		Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(1.8, 1.8), Vector2(-1.8, 1.8),
	])
	referee_hand_art.color = Color("#f4c85c")
	referee_hand_art.visible = false
	add_child(referee_hand_art)


func add_player(marker: CourtPlayer, appearances: Appearances, index: int) -> void:
	var art := players.get(marker) as PlayerArt
	if art == null:
		art = PlayerArt.new()
		art.name = "Broadcast" + String(marker.name)
		art.sideline_facing = true
	var kit := home_kit if marker.team == CourtPlayer.Team.HOME else away_kit
	art.configure(marker, appearances, index, kit)
	if art.get_parent() == null:
		add_child(art)
		players[marker] = art
	art.queue_redraw()


func _process(delta: float) -> void:
	update_projection()
	if _crowd_reacting:
		_crowd_time += delta
		if _crowd_time >= CROWD_REACTION_INTERVAL:
			_crowd_time = fmod(_crowd_time, CROWD_REACTION_INTERVAL)
			_crowd_frame = (_crowd_frame + 1) % 6
			queue_redraw()


func set_crowd_reacting(active: bool) -> void:
	_crowd_reacting = active
	_crowd_time = 0.0
	_crowd_frame = 0
	queue_redraw()


func update_projection() -> void:
	if camera.attack_direction != court.attack_direction:
		camera.attack_direction = court.attack_direction
		queue_redraw()
		for basket in _baskets:
			basket.queue_redraw()
	for basket in _baskets:
		basket.z_index = _depth_layer(basket.rim, CourtBall.RIM_HEIGHT)
	for marker in players:
		var art := players[marker]
		var floor_point := CameraProjection.to_floor(marker.position)
		art.position = camera.project(floor_point, marker.presentation_height).round()
		art.scale = Vector2.ONE * PLAYER_SCALE * camera.scale_at(floor_point, marker.presentation_height)
		art.z_index = _depth_layer(floor_point, marker.presentation_height)
		if marker == court.final_rebounder:
			art.z_index = FOREGROUND
	var referee_floor := CameraProjection.to_floor(court.referee.position)
	referee_art.pose = court.referee.pose
	referee_art.position = camera.project(referee_floor).round()
	referee_art.scale = Vector2.ONE * PLAYER_SCALE * camera.scale_at(referee_floor)
	referee_art.z_index = FOREGROUND if court.referee.in_handoff else _depth_layer(referee_floor)
	var hand := court.referee.hand_position(true, court.attack_direction)
	var hand_floor := CameraProjection.to_floor(court.to_local(hand))
	referee_hand_art.position = camera.project(hand_floor, CourtBall.HAND_HEIGHT).round()
	referee_hand_art.z_index = _depth_layer(hand_floor, CourtBall.HAND_HEIGHT) + 2
	referee_hand_art.visible = court.referee.handoff_active
	var ball_floor := CameraProjection.to_floor(court.to_local(court.ball.global_position))
	var lift := court.ball.presentation_height
	ball_art.position = camera.project(ball_floor, lift).round()
	ball_art.scale = Vector2.ONE * BALL_SCALE * camera.scale_at(ball_floor, lift)
	ball_art.z_index = _depth_layer(ball_floor, lift) + 1
	var holder := court.ball.handler
	if holder != null:
		ball_art.z_index = maxi(ball_art.z_index, players[holder].z_index + 1)
	if court.referee.handoff_active:
		ball_art.z_index = maxi(ball_art.z_index, FOREGROUND + 1)
	_update_ball_grip(holder)


func _update_ball_grip(holder: CourtPlayer) -> void:
	_foreground_hand.hide()
	var grip_player := court.ball.grip_holder
	var weight := court.ball.grip_weight
	if holder != null:
		grip_player = holder
		weight = 1.0
	var art: PlayerArt = players.get(grip_player) if grip_player != null else null
	if art == null:
		ball_art.set_grip_presentation(Vector2.ZERO, 1.0)
		return
	var pose := art.current_pose()
	if pose == PlayerArt.Sprite.Pose.READY:
		# Blend away from the palm as a stationary player bounces the ball.
		weight = smoothstep(CourtBall.HAND_HEIGHT - 1.0, CourtBall.HAND_HEIGHT,
			court.ball.presentation_height) if holder == grip_player else 0.0
	if weight <= 0.0 or not PlayerArt.Sprite.Sheet.HELD_BALL_CENTERS.has(pose):
		ball_art.set_grip_presentation(Vector2.ZERO, 1.0)
		return
	var grip := art.position + art.grip_offset() * art.scale
	var offset := (grip - ball_art.position) * weight / ball_art.scale
	var scale_ratio := lerpf(1.0, art.scale.x / ball_art.scale.x, weight)
	ball_art.set_grip_presentation(offset, scale_ratio)
	ball_art.z_index = maxi(ball_art.z_index, art.z_index + 1)
	if pose in [PlayerArt.Sprite.Pose.READY, PlayerArt.Sprite.Pose.TWO_HAND_DUNK] and weight > 0.5:
		art.place_foreground_hand(_foreground_hand)
		_foreground_hand.z_index = ball_art.z_index + 1
		_foreground_hand.show()


func _depth_layer(at: Vector2, height: float = 0.0) -> int:
	return roundi((camera.depth(at, height) + 32.0) * 9.0)


func _draw() -> void:
	_draw_stands()
	_draw_apron()
	_draw_wood()
	_draw_end(LEFT_RIM, 1.0)
	_draw_end(RIGHT_RIM, -1.0)
	_ground_path(_rectangle(CameraProjection.FLOOR), COURT_LINE, COURT_OUTLINE_WIDTH, true)
	_ground_path([Vector2(0, -25), Vector2(0, 25)], COURT_LINE, COURT_OUTLINE_WIDTH)
	_ground_path(_arc(Vector2.ZERO, 6.0), COURT_LINE, COURT_OUTLINE_WIDTH)
	_draw_center_mark()


func _draw_stands() -> void:
	var width := CameraProjection.FRAME_SIZE.x
	draw_rect(Rect2(Vector2.ZERO, CameraProjection.FRAME_SIZE), INK)
	draw_rect(Rect2(0, 19, width, 123), TIER)
	draw_rect(Rect2(0, 19, width, 2), AISLE)
	_draw_seating_tier(27, 4, 10, 8, 12, false)
	draw_rect(Rect2(0, 67, width, 13), AISLE)
	draw_rect(Rect2(0, 67, width, 2), RAIL)
	draw_rect(Rect2(0, 77, width, 1), Color("#49323b"))
	_draw_seating_tier(83, 4, 13, 10, 10, true)
	draw_rect(Rect2(0, 134, width, 2), RAIL)
	draw_rect(Rect2(0, 136, width, 5), Color("#382a35"))

	# The foreground is the unlit back of the lower bowl, under the apron.
	draw_rect(Rect2(0, 398, width, 60), Color("#1b1922"))
	_draw_seating_tier(428, 2, 14, 11, 9, false, true)
	draw_rect(Rect2(0, 423, width, 2), Color("#423541"))


func _draw_seating_tier(top: int, rows: int, rise: int, seat_pitch: int, seats: int,
		front: bool, foreground := false) -> void:
	var shift := roundi(camera.attack_direction * (8.0 if front or foreground else 4.0))
	var section_width := seat_pitch * seats
	var section_pitch := section_width + 11
	var first_center := roundi(CameraProjection.FRAME_SIZE.x / 2.0) - shift
	for section: int in range(-3, 4):
		var left := first_center + section * section_pitch - section_width / 2.0
		for row: int in range(rows):
			var y := top + row * rise
			_draw_stand_strip(left, y, section_width, rise - 2, AISLE if foreground else TIER)
			_draw_stand_strip(left, y + rise - 3, section_width, 1, TIER if foreground else RAIL)
			_draw_stand_strip(left + section_width, y - 1, 10, rise, INK if foreground else AISLE)
			_draw_stand_strip(left + section_width + 1, y + rise - 4, 8, 1,
				TIER if foreground else STAIR_EDGE)
			for seat: int in range(seats):
				var x := roundi(left) + seat * seat_pitch + seat_pitch / 2.0
				x += row % 2 - 1
				if x < 5 or x > CameraProjection.FRAME_SIZE.x - 6:
					continue
				# Stable across pans. A little empty space separates groups of fans.
				var seed := posmod(section * 53 + row * 29 + seat * 17 + seat * row * 7 + top, 97)
				_draw_fan(roundi(x), y + rise - 5, seed, front or foreground, foreground)


func _draw_stand_strip(x: float, y: int, width: int, height: int, tint: Color) -> void:
	var left := maxf(0.0, x)
	var right := minf(x + width, CameraProjection.FRAME_SIZE.x)
	if left < right:
		draw_rect(Rect2(left, y, right - left, height), tint)


func _draw_fan(x: int, y: int, seed: int, wide: bool, foreground: bool) -> void:
	var shoulder := 3 if wide else 2
	var seat_color := SEAT.darkened(0.27) if foreground else SEAT
	draw_rect(Rect2(x - shoulder, y, shoulder * 2 + 1, 2), seat_color)
	if seed % 19 < 4:
		return
	var shade := 0.44 if foreground else (0.0 if wide else 0.14)
	var shirt: Color = CROWD_SHIRTS[seed % CROWD_SHIRTS.size()].darkened(shade)
	var face: Color = CROWD_FACES[floori(seed / 8.0) % CROWD_FACES.size()].darkened(shade)
	var head_x := x + seed % 3 - 1
	var head_y := y - (6 if seed % 7 != 0 else 7)
	var cheering := _crowd_reacting and not foreground and seed % 5 == 0 \
		and (_crowd_frame + seed) % 6 < 3
	if cheering:
		head_y -= 2
	draw_rect(Rect2(x - shoulder, y - 2, shoulder * 2 + 1, 3), shirt)
	draw_rect(Rect2(x - shoulder + 1, y - 3, shoulder * 2 - 1, 1), shirt.lightened(0.05))
	draw_rect(Rect2(head_x - 1, head_y + 1, 3, 3), face)
	draw_rect(Rect2(head_x - 1, head_y, 3, 1), AISLE)
	if seed % 7 == 0 and not foreground:
		draw_rect(Rect2(head_x - 2, head_y, 5, 1), shirt.lightened(0.08))
	if cheering or (seed % 11 == 0 and wide and not foreground):
		draw_rect(Rect2(x + shoulder, y - 5, 1, 3), shirt)
		draw_rect(Rect2(x + shoulder, y - 6, 1, 1), face)


func _draw_apron() -> void:
	var surround := CameraProjection.FLOOR.grow(5.8)
	var trim := CameraProjection.FLOOR.grow(4.4)
	_ground_rect(CameraProjection.FLOOR.grow(7.0), Color("#171722"))
	_ground_rect(surround, Color("#43303a"))
	_ground_rect(trim, Color("#28232d"))
	# Paired diagonal panels echo the scarlet and charcoal of the sideline.
	_ground_polygon([Vector2(-51.4, -29.4), Vector2(-27, -29.4), Vector2(-44, 29.4),
		Vector2(-51.4, 29.4)], Color("#793d49"))
	_ground_polygon([Vector2(-24, -29.4), Vector2(-22.5, -29.4), Vector2(-39.5, 29.4),
		Vector2(-41, 29.4)], Color("#5e3b46"))
	_ground_polygon([Vector2(22.5, -29.4), Vector2(51.4, -29.4), Vector2(51.4, 29.4),
		Vector2(39.5, 29.4)], Color("#653541"))
	_ground_path(_rectangle(trim), Color("#82505a"), 1.0, true)
	_ground_path(_rectangle(surround), Color("#593944"), 1.0, true)

	# The court-side table stays bright enough to read as furniture beneath the stands.
	_ground_rect(Rect2(-15, -31.0, 30, 3.2), Color("#211c26"))
	_ground_rect(Rect2(-14.5, -30.6, 29, 0.8), Color("#724951"))
	for panel: int in range(3):
		_ground_rect(Rect2(-14.0 + panel * 9.7, -29.6, 9.0, 1.4), Color("#44343e"))
	for bench_start: float in [-43.5, 22.0]:
		_ground_rect(Rect2(bench_start - 0.6, -31.0, 20.6, 3.3), Color("#201c26"))
		for seat: int in range(8):
			var x := bench_start + seat * 2.5
			_ground_rect(Rect2(x, -30.4, 1.8, 1.4), Color("#54414c"))
			_ground_rect(Rect2(x, -30.4, 1.8, 0.35), Color("#6b5058"))

	var name_plate := camera.project(Vector2(0, 27.7)).round()
	draw_string(ThemeDB.fallback_font, name_plate + Vector2(-51, 5), "P L A Y B O O K",
		HORIZONTAL_ALIGNMENT_CENTER, 102, 11, Color("#c6ad99"))


func _draw_wood() -> void:
	var floor := CameraProjection.FLOOR
	_ground_rect(floor, MAPLE[0])
	const PLANK := Vector2(12.0, 1.6)
	for row: int in range(32):
		var y := floor.position.y + row * PLANK.y
		var start := floor.position.x - fposmod(row * 4.9, PLANK.x)
		for column: int in range(9):
			var board := Rect2(Vector2(start + column * PLANK.x, y), PLANK).intersection(floor)
			if not board.has_area():
				continue
			var seed := row * 13 + column * 7 + (row * column) % 13
			var stain: Color = MAPLE[seed % MAPLE.size()]
			_ground_rect(board, stain)
			_ground_path([board.position, Vector2(board.end.x, board.position.y)], Color("#b985615a"))
			_ground_path([board.position, Vector2(board.position.x, board.end.y)], Color("#b985616e"))
			if board.size.x > 7.5 and seed % 3 == 0:
				var grain := board.position + Vector2(1.4 + seed % 5, 0.9)
				_ground_path([grain, grain + Vector2(2.6, 0)], Color("#f0c99c9c"))

	# Broad, layered light leaves the floor bright and the surrounding bowl dim.
	_ground_rect(Rect2(-47, -25, 11, 50), Color("#955d4822"))
	_ground_rect(Rect2(36, -25, 11, 50), Color("#955d4822"))
	_ground_rect(Rect2(-47, 17, 94, 8), Color("#955d4818"))
	_ground_rect(Rect2(-47, 21, 94, 4), Color("#955d481a"))
	_ground_rect(Rect2(-36, -17, 72, 31), Color("#fff2cf18"))
	_ground_rect(Rect2(-27, -14, 54, 25), Color("#fff2cf12"))


func _draw_end(rim: Vector2, inward: float) -> void:
	var baseline := -47.0 * inward
	var freethrow := baseline + 19.0 * inward
	var lane := Rect2(minf(baseline, freethrow), -8, 19, 16)
	var forward := 0.0 if inward > 0.0 else PI
	var lane_center := Vector2(freethrow, 0)
	_ground_rect(lane, Color("#6a3b46"))
	for row: int in range(10):
		var y := -7.6 + row * 1.6
		_ground_path([Vector2(lane.position.x, y), Vector2(lane.end.x, y)], Color("#ae6c7059"))
	_ground_path(_rectangle(lane), COURT_LINE, COURT_OUTLINE_WIDTH, true)
	_ground_path(_arc(lane_center, 6.0, forward - PI / 2.0, forward + PI / 2.0), COURT_LINE, COURT_OUTLINE_WIDTH)
	for dash: int in range(7):
		var angle := forward + PI / 2.0 + dash * PI / 7.0
		_ground_path(_arc(lane_center, 6.0, angle, angle + 0.23), COURT_LINE, COURT_OUTLINE_WIDTH)
	_ground_path(_arc(rim, 4.0, forward - PI / 2.0, forward + PI / 2.0), COURT_LINE, COURT_OUTLINE_WIDTH)
	for side: float in [-1.0, 1.0]:
		_ground_path([rim + Vector2(0, side * 4.0),
			rim + Vector2(-2.4 * inward, side * 4.0)], COURT_LINE, COURT_OUTLINE_WIDTH)
	const THREE_RADIUS := 23.75
	const CORNER_DISTANCE := 22.0
	var span := asin(CORNER_DISTANCE / THREE_RADIUS)
	var corner_x := rim.x + cos(span) * THREE_RADIUS * inward
	var three_line := _arc(rim, THREE_RADIUS, forward - span, forward + span)
	_ground_path(three_line, SCARLET, COURT_OUTLINE_WIDTH)
	for side: float in [-1.0, 1.0]:
		_ground_path([Vector2(baseline, side * CORNER_DISTANCE), Vector2(corner_x, side * CORNER_DISTANCE)],
			SCARLET, COURT_OUTLINE_WIDTH)
		for mark: float in [7.0, 11.0, 14.0, 17.0]:
			var x := baseline + mark * inward
			_ground_path([Vector2(x, side * 8.0), Vector2(x, side * 8.75)], COURT_LINE, COURT_OUTLINE_WIDTH)
		_ground_path([Vector2(baseline + 28.0 * inward, side * 25.0),
			Vector2(baseline + 28.0 * inward, side * 22.0)], COURT_LINE, COURT_OUTLINE_WIDTH)


func _draw_center_mark() -> void:
	_ground_polygon([Vector2(-4.8, -2.9), Vector2(0, -4.8), Vector2(4.8, -2.9),
		Vector2(4.8, 1.6), Vector2(0, 4.8), Vector2(-4.8, 1.6)], Color("#793d49"))
	_ground_path([Vector2(-2.8, 1.5), Vector2(-1.1, -1.6), Vector2(1.1, 0.8),
		Vector2(2.8, -1.7)], Color("#f4ce9f"), 1.8)
	_ground_path(_arc(Vector2(-2.8, 1.5), 0.55), Color("#f4ce9f"), 1.5)
	_ground_path([Vector2(2.2, -2.1), Vector2(3.3, -2.1), Vector2(3.3, -1.0)], Color("#f4ce9f"), 1.5)


func _draw_basket(canvas: Basket, rim: Vector2) -> void:
	var inward := 1.0 if rim.x < 0.0 else -1.0
	var base := rim - Vector2(8.3 * inward, 0)
	var board := rim - Vector2(2.8 * inward, 0)
	var footing := camera.project(base)
	var top := camera.project(base, 13.6)
	var arm := camera.project(board, 12.4)
	canvas.draw_line(footing + Vector2(1, 1), top, INK, 10.0)
	canvas.draw_line(footing, top, Color("#57404b"), 6.0)
	canvas.draw_line(top, arm, INK, 7.0)
	canvas.draw_line(top, arm, Color("#83727b"), 3.4)
	canvas.draw_line(footing, footing.lerp(top, 0.38), Color("#793d49"), 7.0)
	var glass := PackedVector2Array([
		camera.project(board + Vector2(0, -3.6), 9.2),
		camera.project(board + Vector2(0, -3.6), 14.0),
		camera.project(board + Vector2(0, 3.6), 14.0),
		camera.project(board + Vector2(0, 3.6), 9.2),
	])
	canvas.draw_colored_polygon(glass, Color("#647680bb"))
	glass.append(glass[0])
	canvas.draw_polyline(glass, INK, 3.7, true)
	canvas.draw_polyline(glass, Color("#f0ddc7"), 1.4, true)
	canvas.draw_line(camera.project(board + Vector2(0, -1.1), 11.8),
		camera.project(board + Vector2(0, 1.1), 11.8), COURT_LINE, 1.2, true)
	var ring := _project_points(_arc(rim, RIM_RADIUS), CourtBall.RIM_HEIGHT)
	var net := _project_points(_arc(rim, RIM_RADIUS * 0.51), CourtBall.RIM_HEIGHT - 2.8)
	for strand: int in range(0, 32, 4):
		canvas.draw_line(ring[strand], net[strand + 1], NET, 1.0, true)
	canvas.draw_polyline(net, NET, 1.0, true)
	canvas.draw_polyline(ring, Color("#522e30"), 4.2, true)
	canvas.draw_polyline(ring, RIM, 2.35, true)


func _ground_rect(rect: Rect2, tint: Color) -> void:
	_ground_polygon(_rectangle(rect), tint)


func _ground_polygon(points: Array[Vector2], tint: Color) -> void:
	draw_colored_polygon(_project_points(points), tint)


func _ground_path(points: Array[Vector2], color: Color, width: float = 1.0, closed := false) -> void:
	var path := _project_points(points)
	if closed:
		path.append(path[0])
	draw_polyline(path, color, width, true)


func _project_points(points: Array[Vector2], height: float = 0.0) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point in points:
		projected.append(camera.project(point, height))
	return projected


func _rectangle(rect: Rect2) -> Array[Vector2]:
	return [rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)]


func _arc(center: Vector2, radius: float, start: float = 0.0, end: float = TAU) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for index: int in range(33):
		points.append(center + Vector2.from_angle(lerpf(start, end, index / 32.0)) * radius)
	return points
