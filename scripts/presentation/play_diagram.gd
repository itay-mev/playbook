extends Control
## A half-court chalkboard diagram: circles attack, crosses defend.

const LINE := Color("#b2956d")
const DEFENSE := Color("#934d42")
const OFFENSE := Color("#315775")
const PAPER := PlaybookTheme.PAPER

var play_id: StringName


func _draw() -> void:
	var scale_factor := minf(size.x / 100.0, size.y / 60.0)
	draw_set_transform((size - Vector2(100, 60) * scale_factor) * 0.5, 0.0, Vector2.ONE * scale_factor)
	draw_rect(Rect2(3, 3, 94, 54), LINE, false, 1.0)
	draw_rect(Rect2(36, 3, 28, 19), LINE, false, 1.0)
	draw_arc(Vector2(50, 22), 10, 0, PI, 12, LINE, 1.0)
	draw_arc(Vector2(50, 4), 42, 0, PI, 22, LINE, 1.0)
	draw_line(Vector2(44, 8), Vector2(56, 8), LINE, 1.0)
	draw_arc(Vector2(50, 12), 3, 0, TAU, 8, LINE, 1.0)

	var routes: Array = _routes()
	for route: Array in routes:
		_draw_route(route)
	for spot: Vector2 in [Vector2(26, 24), Vector2(66, 29), Vector2(51, 20)]:
		draw_line(spot - Vector2(2, 2), spot + Vector2(2, 2), DEFENSE, 1.3)
		draw_line(spot + Vector2(-2, 2), spot + Vector2(2, -2), DEFENSE, 1.3)
	for route: Array in routes:
		var start: Vector2 = route[1]
		_draw_offense(start)
		if route[0] == "pass" and start.distance_to(route[-1]) > 12:
			_draw_offense(route[-1])


func _draw_offense(spot: Vector2) -> void:
	draw_circle(spot, 3.5, PAPER)
	draw_arc(spot, 3.5, 0.0, TAU, 10, OFFENSE, 1.4)


func _draw_route(route: Array) -> void:
	var kind: String = route[0]
	var points := PackedVector2Array(route.slice(1))
	var target: Vector2 = points[-1]
	var direction := points[-2].direction_to(target)
	if kind in ["pass", "shot"]:
		draw_dashed_line(points[0], target, OFFENSE, 1.35, 3.0, false)
	else:
		draw_polyline(points, OFFENSE, 1.6)
	if kind == "screen":
		draw_line(target - direction.orthogonal() * 4, target + direction.orthogonal() * 4, OFFENSE, 2.0)
	else:
		var tail := target - direction * 5
		draw_polyline(PackedVector2Array([tail - direction.orthogonal() * 3, target,
			tail + direction.orthogonal() * 3]), OFFENSE, 1.5)


func _routes() -> Array:
	match play_id:
		&"pick_and_roll":
			return [["run", Vector2(49, 50), Vector2(57, 37), Vector2(61, 26)],
				["screen", Vector2(71, 34), Vector2(56, 39)],
				["run", Vector2(54, 37), Vector2(48, 24), Vector2(49, 16)]]
		&"pick_and_pop":
			return [["run", Vector2(46, 50), Vector2(55, 39), Vector2(59, 27)],
				["screen", Vector2(68, 33), Vector2(54, 39)],
				["run", Vector2(56, 38), Vector2(74, 44), Vector2(83, 38)],
				["pass", Vector2(59, 27), Vector2(83, 38)]]
		&"kick_out_three":
			return [["pass", Vector2(55, 31), Vector2(15, 42)],
				["shot", Vector2(15, 42), Vector2(48, 14)]]
		&"kick_out_pass":
			return [["pass", Vector2(55, 31), Vector2(15, 42)]]
		&"catch_and_shoot":
			return [["pass", Vector2(42, 48), Vector2(80, 34)],
				["shot", Vector2(80, 34), Vector2(52, 14)]]
		&"corner_three":
			return [["pass", Vector2(50, 43), Vector2(11, 13)],
				["shot", Vector2(11, 13), Vector2(46, 12)]]
		&"fast_break":
			return [["run", Vector2(17, 53), Vector2(34, 38), Vector2(44, 28), Vector2(49, 15)]]
		&"trail_three":
			return [["run", Vector2(35, 54), Vector2(63, 24)],
				["run", Vector2(68, 54), Vector2(75, 45)],
				["pass", Vector2(63, 24), Vector2(75, 45)], ["shot", Vector2(75, 45), Vector2(53, 14)]]
		&"isolation_drive":
			return [["run", Vector2(38, 49), Vector2(43, 38), Vector2(36, 27), Vector2(48, 15)]]
		&"mid_range_pullup":
			return [["run", Vector2(38, 49), Vector2(44, 40), Vector2(47, 31)],
				["shot", Vector2(47, 31), Vector2(50, 14)]]
		&"finish_drive":
			return [["run", Vector2(57, 38), Vector2(63, 25), Vector2(53, 15)]]
		&"post_up":
			return [["pass", Vector2(21, 37), Vector2(39, 19)]]
		&"post_fadeaway":
			return [["run", Vector2(41, 22), Vector2(36, 29)],
				["shot", Vector2(36, 29), Vector2(47, 14)]]
		&"baseline_reverse":
			return [["run", Vector2(28, 18), Vector2(39, 12), Vector2(52, 9), Vector2(58, 14)]]
		&"logo_three":
			return [["shot", Vector2(50, 52), Vector2(50, 15)]]
		&"dribble_handoff":
			return [["run", Vector2(47, 49), Vector2(61, 40)],
				["run", Vector2(82, 31), Vector2(63, 40), Vector2(57, 33)],
				["pass", Vector2(61, 40), Vector2(64, 38)]]
		&"return_pass":
			return [["pass", Vector2(17, 40), Vector2(56, 31)]]
		&"handoff_to_pg":
			return [["pass", Vector2(28, 35), Vector2(49, 51)]]
		&"reset_offense":
			return [["run", Vector2(50, 28), Vector2(60, 40), Vector2(51, 51)],
				["run", Vector2(25, 25), Vector2(15, 39)], ["run", Vector2(75, 24), Vector2(85, 39)]]
		&"outlet_jumper":
			return [["shot", Vector2(18, 37), Vector2(47, 15)]]
		&"alley_oop":
			return [["run", Vector2(75, 35), Vector2(55, 18)],
				["pass", Vector2(32, 40), Vector2(53, 16)]]
		&"backdoor_cut":
			return [["run", Vector2(79, 27), Vector2(82, 17), Vector2(54, 15)],
				["pass", Vector2(44, 46), Vector2(54, 15)]]
	return [["shot", Vector2(66, 39), Vector2(53, 14)]]
