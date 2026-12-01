class_name FullCourtArena
extends Node2D

const CameraProjection := preload("res://scripts/full_court_projection.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const BallArt := preload("res://scripts/presentation/broadcast_ball.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

const INK := Color("#211c26")
const COURT_LINE := Color("#fff2cf")
const SCARLET := Color("#a73140")
const RIM := Color("#ff8750")
const NET := Color("#ead9c0b0")
const RIM_RADIUS := 2.8
const LEFT_RIM := Vector2((CourtView.HOOP.y - CourtView.MIDCOURT.y) * (47.0 / 540.0), 0)
const RIGHT_RIM := -LEFT_RIM
const PLAYER_SCALE := 0.59
const BALL_SCALE := 0.61
const FOREGROUND := 720
const MAPLE := [
	Color("#dfb285"), Color("#e0b68b"), Color("#e2b88d"), Color("#deb083"),
	Color("#d9aa7e"), Color("#e6bd92"), Color("#dcb084"), Color("#e0b68b"),
]
const SEAT_TONES := [
	Color("#433743"), Color("#54434a"), Color("#665054"), Color("#79545a"), Color("#4a3c46"),
]
const SPECTATOR_TONES := [
	Color("#a47e70"), Color("#764950"), Color("#828185"), Color("#7a6760"), Color("#a96669"),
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
var _baskets: Array[Basket] = []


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


func _process(_delta: float) -> void:
	update_projection()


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
		art.position = camera.project(floor_point).round()
		art.scale = Vector2.ONE * PLAYER_SCALE * camera.scale_at(floor_point)
		art.z_index = _depth_layer(floor_point)
		if marker == court.final_rebounder:
			art.z_index = FOREGROUND
	var ball_floor := CameraProjection.to_floor(court.to_local(court.ball.global_position))
	var lift := court.ball.presentation_height
	ball_art.position = camera.project(ball_floor, lift).round()
	ball_art.scale = Vector2.ONE * BALL_SCALE * camera.scale_at(ball_floor, lift)
	ball_art.z_index = _depth_layer(ball_floor, lift) + 1
	var holder := court.ball.handler
	if holder != null:
		ball_art.z_index = maxi(ball_art.z_index, players[holder].z_index + 1)


func _depth_layer(at: Vector2, height: float = 0.0) -> int:
	return roundi((camera.depth(at, height) + 32.0) * 9.0)


func _draw() -> void:
	_draw_stands()
	_draw_apron()
	_draw_wood()
	_draw_end(LEFT_RIM, 1.0)
	_draw_end(RIGHT_RIM, -1.0)
	_ground_path(_rectangle(CameraProjection.FLOOR), COURT_LINE, 1.7, true)
	_ground_path([Vector2(0, -25), Vector2(0, 25)], COURT_LINE, 1.45)
	_ground_path(_arc(Vector2.ZERO, 6.0), COURT_LINE, 1.45)
	_draw_center_mark()


func _draw_stands() -> void:
	draw_rect(Rect2(0, 28, CameraProjection.FRAME_SIZE.x, 424), Color("#1f1b24"))
	draw_rect(Rect2(0, 29, CameraProjection.FRAME_SIZE.x, 108), Color("#2d242e"))
	for band: int in range(4):
		draw_rect(Rect2(0, 30 + band * 24, 606, 2), Color("#52404d"))
	for section: int in range(-1, 8):
		var left := section * 91 - 16 - roundi(camera.attack_direction * 9.0)
		for row: int in range(5):
			var y := 36 + row * 16
			draw_rect(Rect2(left, y + 10, 79, 4), Color("#201d25"))
			draw_rect(Rect2(left + 1, y + 10, 77, 1), Color("#65505c"))
			for seat: int in range(8):
				var x := left + seat * 10 + row % 2
				var seed := posmod(section * 23 + seat * 13 + row * 7 + seat * row * 11, 19)
				var tone: Color = SEAT_TONES[seed % SEAT_TONES.size()]
				draw_rect(Rect2(x, y + 1, 7, 9), tone)
				draw_rect(Rect2(x + 1, y + 1, 5, 1), tone.lightened(0.13))
				if seed < 9:
					var jersey: Color = SPECTATOR_TONES[seed % SPECTATOR_TONES.size()]
					draw_rect(Rect2(x + 2, y + 2, 3, 3), jersey)
					draw_rect(Rect2(x + 1, y + 5, 5, 4), jersey.darkened(0.23))
		draw_rect(Rect2(left + 82, 35, 4, 76), Color("#513f49"))
		for step: int in range(6):
			draw_rect(Rect2(left + 81, 40 + step * 12, 6, 1), Color("#78606a"))
	draw_rect(Rect2(0, 119, 606, 4), Color("#9b3749"))
	draw_rect(Rect2(0, 124, 606, 10), Color("#251b25"))
	draw_rect(Rect2(0, 413, 606, 5), Color("#56404e"))
	draw_rect(Rect2(0, 437, 606, 15), Color("#14131b"))
	for x: int in range(-4, 606, 15):
		draw_rect(Rect2(x, 421, 12, 11), Color("#35313c"))
		draw_rect(Rect2(x + 1, 421, 10, 2), Color("#5b4956"))


func _draw_apron() -> void:
	var surround := CameraProjection.FLOOR.grow(5.8)
	_ground_rect(surround, Color("#341f2c"))
	_ground_rect(CameraProjection.FLOOR.grow(4.4), Color("#20212a"))
	_ground_polygon([Vector2(-51.4, -29.4), Vector2(-15, -29.4), Vector2(-39, 29.4),
		Vector2(-51.4, 29.4)], Color("#922735"))
	_ground_polygon([Vector2(16, -29.4), Vector2(51.4, -29.4), Vector2(51.4, 29.4),
		Vector2(40, 29.4)], Color("#672330"))
	_ground_path(_rectangle(CameraProjection.FLOOR.grow(4.4)), Color("#a45459"), 1.2, true)
	_ground_path(_rectangle(surround), Color("#682e3c"), 1.0, true)
	_ground_rect(Rect2(-15, -30.5, 30, 2.6), Color("#271f2a"))
	_ground_path([Vector2(-15, -30.5), Vector2(15, -30.5)], Color("#b55c62"), 1.25)
	for bench_start: float in [-44.0, 22.0]:
		for i: int in range(8):
			var offset := bench_start + i * 2.5
			_ground_rect(Rect2(offset, -30.6, 1.9, 2), Color("#4a3d4a"))
			_ground_path([Vector2(offset, -30.5), Vector2(offset + 1.9, -30.5)], Color("#80616d"))
	var name_plate := camera.project(Vector2(0, 27.7)).round()
	draw_string(ThemeDB.fallback_font, name_plate + Vector2(-51, 5), "P L A Y B O O K",
		HORIZONTAL_ALIGNMENT_CENTER, 102, 11, Color("#dcc5af"))


func _draw_wood() -> void:
	var floor := CameraProjection.FLOOR
	_ground_rect(floor, MAPLE[0])
	const PLANK := Vector2(12.0, 1.45)
	for row: int in range(35):
		var y := floor.position.y + row * PLANK.y
		var start := floor.position.x - fposmod(row * 4.9, PLANK.x)
		for column: int in range(9):
			var board := Rect2(Vector2(start + column * PLANK.x, y), PLANK).intersection(floor)
			if not board.has_area():
				continue
			var tint: Color = MAPLE[(row * 13 + column * 7 + (row * column) % 13) % MAPLE.size()]
			_ground_rect(board, tint)
			_ground_path([board.position, Vector2(board.end.x, board.position.y)], Color("#98704c37"))
			_ground_path([board.position, Vector2(board.position.x, board.end.y)], Color("#98704c42"))
			if board.size.x > 7.5:
				var grain := board.position + Vector2(1.4 + (row + column) % 3, 0.86)
				_ground_path([grain, grain + Vector2(3.8, 0)], Color("#f9d6a958"))
	# Darker panels pick out each end while leaving the key and center floor lit.
	for x: float in [-47.0, 31.0]:
		_ground_rect(Rect2(x, -25, 16, 50), Color("#a46f5122"))


func _draw_end(rim: Vector2, inward: float) -> void:
	var baseline := -47.0 * inward
	var freethrow := baseline + 19.0 * inward
	var lane := Rect2(minf(baseline, freethrow), -8, 19, 16)
	var forward := 0.0 if inward > 0.0 else PI
	var lane_center := Vector2(freethrow, 0)
	_ground_rect(lane, Color("#482d38"))
	for row: int in range(10):
		var y := -7.6 + row * 1.6
		_ground_path([Vector2(lane.position.x, y), Vector2(lane.end.x, y)], Color("#b6727550"))
	_ground_path(_rectangle(lane), COURT_LINE, 1.4, true)
	_ground_path(_arc(lane_center, 6.0, forward - PI / 2.0, forward + PI / 2.0), COURT_LINE, 1.4)
	for dash: int in range(7):
		var angle := forward + PI / 2.0 + dash * PI / 7.0
		_ground_path(_arc(lane_center, 6.0, angle, angle + 0.23), COURT_LINE, 1.25)
	_ground_path(_arc(rim, 4.0, forward - PI / 2.0, forward + PI / 2.0), COURT_LINE, 1.25)
	for side: float in [-1.0, 1.0]:
		_ground_path([rim + Vector2(0, side * 4.0),
			rim + Vector2(-2.4 * inward, side * 4.0)], COURT_LINE, 1.25)
	const THREE_RADIUS := 23.75
	const CORNER_DISTANCE := 22.0
	var span := asin(CORNER_DISTANCE / THREE_RADIUS)
	var corner_x := rim.x + cos(span) * THREE_RADIUS * inward
	var three_line := _arc(rim, THREE_RADIUS, forward - span, forward + span)
	_ground_path(three_line, SCARLET, 1.9)
	for side: float in [-1.0, 1.0]:
		_ground_path([Vector2(baseline, side * CORNER_DISTANCE), Vector2(corner_x, side * CORNER_DISTANCE)],
			SCARLET, 1.9)
		for mark: float in [7.0, 11.0, 14.0, 17.0]:
			var x := baseline + mark * inward
			_ground_path([Vector2(x, side * 8.0), Vector2(x, side * 8.75)], COURT_LINE, 1.6)
		_ground_path([Vector2(baseline + 28.0 * inward, side * 25.0),
			Vector2(baseline + 28.0 * inward, side * 22.0)], COURT_LINE, 1.6)


func _draw_center_mark() -> void:
	_ground_polygon([Vector2(-4.8, -2.9), Vector2(0, -4.8), Vector2(4.8, -2.9),
		Vector2(4.8, 1.6), Vector2(0, 4.8), Vector2(-4.8, 1.6)], Color("#783549"))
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
	canvas.draw_line(footing, footing.lerp(top, 0.38), Color("#a63d4e"), 7.0)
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
