extends Control
## Animated menu play diagram (#158): a cream-paper board that draws one
## play after another on a loop — pick-and-roll, pick-and-pop, kick-out
## three (questionnaire Q2: 2-3 visually distinct plays, implementer's pick).
## Each play draws itself over DRAW_DURATION, holds, then the next play
## starts; the ball rides the tip of the ball-carrying route and sits at the
## finish during the hold. Routes reuse the 100x60 half-court space from
## presentation/play_diagram.gd, restyled for the menu: ink court lines,
## maroon three-point arc, Deep Ember routes on cream paper.

const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const BOARD_PATH := "res://assets/sprites/backdrops/menu_board.png"
const BOARD_SIZE := Vector2i(525, 527)
# Registration preserves the centered outline and the lower-right shadow.
const BOARD_MARGIN := Vector2(2, 2)
const BOARD_OVERFLOW := Vector2(6, 7)

const PLAY_DURATION := 3.0
const DRAW_DURATION := 2.2
const NAME_STRIP := 62.0
const PLAY_DATA: Array = [
	{"name": "PICK AND ROLL", "routes": [
		["run", Vector2(49, 50), Vector2(57, 37), Vector2(61, 26)],
		["screen", Vector2(71, 34), Vector2(56, 39)],
		["run", Vector2(54, 37), Vector2(48, 24), Vector2(49, 16)],
	]},
	{"name": "PICK AND POP", "routes": [
		["run", Vector2(46, 50), Vector2(55, 39), Vector2(59, 27)],
		["screen", Vector2(68, 33), Vector2(54, 39)],
		["run", Vector2(56, 38), Vector2(74, 44), Vector2(83, 38)],
		["pass", Vector2(59, 27), Vector2(83, 38)],
	]},
	{"name": "KICK-OUT THREE", "routes": [
		["pass", Vector2(55, 31), Vector2(15, 42)],
		["shot", Vector2(15, 42), Vector2(48, 14)],
	]},
]

var elapsed := 0.0
@onready var _board_texture := OptionalSpriteSheet.load_texture(BOARD_PATH, BOARD_SIZE)


static func play_count() -> int:
	return PLAY_DATA.size()


static func play_name(index: int) -> String:
	return str(PLAY_DATA[index].get("name", ""))


static func play_routes(index: int) -> Array:
	return PLAY_DATA[index].get("routes", [])


func current_play_index() -> int:
	return int(elapsed / PLAY_DURATION) % PLAY_DATA.size()


func play_time() -> float:
	return fmod(elapsed, PLAY_DURATION)


## 0..1 across the draw window; 1.0 during the hold.
func reveal_progress() -> float:
	return clampf(play_time() / DRAW_DURATION, 0.0, 1.0)


## Ball position in court space. It follows the ball-carrying route being
## drawn (the opening dribble, then passes and shots); while the screen is
## set or the roller cuts, it waits where the handler left it, and during
## the hold it sits at the finish.
func ball_position() -> Vector2:
	var routes: Array = play_routes(current_play_index())
	var reveal := reveal_progress()
	var count := routes.size()
	var ball: Vector2 = routes[0][1]
	for index: int in count:
		var route: Array = routes[index]
		var kind: String = route[0]
		var is_ball_route := kind in ["pass", "shot"] or (kind == "run" and index == 0)
		var slice_start := float(index) / count
		var slice_end := float(index + 1) / count
		if reveal < slice_start:
			break
		if not is_ball_route:
			continue
		var fraction := clampf((reveal - slice_start) / (slice_end - slice_start), 0.0, 1.0)
		ball = _route_points(route, fraction)[-1]
		if reveal < slice_end:
			break
	if reveal >= 1.0:
		ball = _route_points(routes[count - 1], 1.0)[-1]
	return ball


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	_draw_board()
	draw_string(PlaybookTheme.DISPLAY_FONT, Vector2(0, 44), play_name(current_play_index()),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, PlaybookTheme.INK)
	draw_line(Vector2(24, 58), Vector2(size.x - 24, 58), PlaybookTheme.INK, 2.0)
	_draw_court()
	_draw_loop_dots()


func _draw_board() -> void:
	if _board_texture != null:
		draw_texture_rect(_board_texture, Rect2(-BOARD_MARGIN, size + BOARD_OVERFLOW), false)
		return
	draw_rect(Rect2(Vector2(4, 5), size), PlaybookTheme.SHADOW)
	draw_rect(Rect2(Vector2.ZERO, size), PlaybookTheme.PAPER)
	draw_rect(Rect2(Vector2.ZERO, size), PlaybookTheme.INK, false, PlaybookTheme.OUTLINE_THICK)


func _draw_court() -> void:
	var court_size := Vector2(100, 60)
	var available := Vector2(size.x - 56.0, size.y - NAME_STRIP - 40.0)
	var scale_factor := minf(available.x / court_size.x, available.y / court_size.y)
	var origin := Vector2(
		(size.x - court_size.x * scale_factor) * 0.5,
		NAME_STRIP + (available.y - court_size.y * scale_factor) * 0.5)
	draw_set_transform(origin, 0.0, Vector2.ONE * scale_factor)
	var ink := PlaybookTheme.INK
	draw_rect(Rect2(3, 3, 94, 54), ink, false, 0.9)
	draw_rect(Rect2(36, 3, 28, 19), ink, false, 0.9)
	draw_arc(Vector2(50, 22), 10, 0, PI, 12, ink, 0.9)
	draw_arc(Vector2(50, 4), 42, 0, PI, 22, PlaybookTheme.MAROON, 1.1)
	draw_line(Vector2(44, 8), Vector2(56, 8), ink, 0.9)
	draw_arc(Vector2(50, 12), 3, 0, TAU, 8, ink, 0.9)
	_draw_routes()
	_draw_ball()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_routes() -> void:
	var routes: Array = play_routes(current_play_index())
	var reveal := reveal_progress()
	var count := routes.size()
	for index: int in count:
		var slice_start := float(index) / count
		if reveal <= slice_start:
			break
		var route: Array = routes[index]
		var fraction := clampf((reveal - slice_start) / (1.0 / count), 0.0, 1.0)
		_draw_route(route, fraction)
		_draw_offense(route[1], index == 0)
		if route[0] in ["pass", "shot"] and fraction >= 1.0:
			_draw_offense(route[-1], false)


func _draw_route(route: Array, fraction: float) -> void:
	if fraction <= 0.0:
		return
	var kind: String = route[0]
	var points := _route_points(route, fraction)
	var target: Vector2 = points[-1]
	var accent := PlaybookTheme.ACCENT
	if kind in ["pass", "shot"]:
		draw_dashed_line(route[1], target, accent, 1.35, 3.0, false)
	else:
		draw_polyline(points, accent, 1.6)
	if fraction < 1.0:
		return
	var direction := points[-2].direction_to(target)
	if kind == "screen":
		draw_line(target - direction.orthogonal() * 4, target + direction.orthogonal() * 4,
			accent, 2.0)
	else:
		var tail := target - direction * 5
		draw_polyline(PackedVector2Array([tail - direction.orthogonal() * 3, target,
			tail + direction.orthogonal() * 3]), accent, 1.5)


func _draw_offense(spot: Vector2, is_ball_handler: bool) -> void:
	if is_ball_handler:
		draw_circle(spot, 3.5, PlaybookTheme.ACCENT)
		draw_arc(spot, 3.5, 0.0, TAU, 10, PlaybookTheme.INK, 1.2)
	else:
		draw_circle(spot, 3.5, PlaybookTheme.PAPER)
		draw_arc(spot, 3.5, 0.0, TAU, 10, PlaybookTheme.INK, 1.4)


func _draw_ball() -> void:
	var spot := ball_position()
	draw_circle(spot, 3.2, PlaybookTheme.ACCENT)
	draw_arc(spot, 3.2, 0.0, TAU, 10, PlaybookTheme.INK, 1.2)


func _draw_loop_dots() -> void:
	var y := size.y - 18.0
	for index: int in PLAY_DATA.size():
		var center := Vector2(size.x * 0.5 + (index - 1) * 26.0, y)
		if index == current_play_index():
			draw_circle(center, 5.0, PlaybookTheme.ACCENT)
		else:
			draw_arc(center, 5.0, 0.0, TAU, 12, PlaybookTheme.INK, 2.0)


## First `fraction` of the route's length, as a polyline starting at the
## route's first point.
func _route_points(route: Array, fraction: float) -> PackedVector2Array:
	var points := PackedVector2Array(route.slice(1))
	if fraction <= 0.0:
		return PackedVector2Array([points[0]])
	if fraction >= 1.0:
		return points
	var total := 0.0
	var lengths: Array[float] = []
	for index: int in range(points.size() - 1):
		var segment := points[index].distance_to(points[index + 1])
		lengths.append(segment)
		total += segment
	var target := total * fraction
	var out := PackedVector2Array([points[0]])
	var walked := 0.0
	for index: int in range(points.size() - 1):
		if walked + lengths[index] >= target:
			var along := (target - walked) / lengths[index] if lengths[index] > 0.0 else 0.0
			out.append(points[index].lerp(points[index + 1], along))
			return out
		walked += lengths[index]
		out.append(points[index + 1])
	return out
