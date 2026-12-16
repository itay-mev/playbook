class_name PlayCallIndicator
extends Control
## Bottom-right play-call indicator (issue #187, approved mockups Dec 3,
## themed polish Dec 3 — Itay: the gray-on-gray look was unreadable).
##
## A basketball in the game's one card language — cream paper fill, thick
## ink seams and outline, card-style drop shadow — that depletes like a pie
## as Play Calls are used: the removed wedge is (used / total) * 360 degrees,
## sweeping clockwise from the top, with jagged ripped-paper cut edges and a
## very dark gray missing piece (#1C1C1C) so it is obvious a piece is gone.
## N/X text sits over the ball in ink with a thick paper outline, so it
## reads over the seams. The slice is computed from the percentage remaining,
## so it works for any total — including buffs that raise total calls.
##
## The normal draw uses the editable ball sprite. The procedural fallback
## preserves the original art when the exported PNG is unavailable.
##
## Fallback seams follow the basketball emoji (Twemoji geometry — the flat version of
## the same pattern Apple draws in 3D): a STRAIGHT vertical line and a
## STRAIGHT horizontal line, full diameter, plus four quadrant arcs. Each arc
## runs from the horizontal midline at ±0.50r out to (±0.767r, ∓0.641r) near
## the top/bottom edge, bowing toward its corner. Do NOT curve the straight
## lines, and do NOT let the side arcs bow to the center — the first mockup
## attempt did both and looked wrong. Geometry ported from
## ~/workspace/game-design/mockups/play-indicator-mockups.py (draw_ball).

## On-theme colors live in PlaybookTheme. Only the missing piece and the
## torn edge stay literals: the hole is a picture, not a UI surface.
const BALL_TEXTURE_PATH := "res://assets/sprites/play_calls/play_call_indicator.png"
const ART_SIZE := Vector2(102.0, 102.0)
const ART_CENTER := Vector2(50.0, 50.0)
const ART_RADIUS := 48.0

const BALL_FILL := PlaybookTheme.PAPER
const SEAM := PlaybookTheme.INK
const OUTLINE := PlaybookTheme.INK
const MISSING := Color("#1c1c1c")
const TORN_EDGE := Color("#2e2e2e")
const TEXT_COLOR := PlaybookTheme.INK
const TEXT_OUTLINE := PlaybookTheme.PAPER
## The removed wedge starts at the top and sweeps clockwise.
const WEDGE_START_DEGREES := -90.0
## Fixed seeds keep the ripped edges identical across redraws.
const JAG_SEED_A := 7
const JAG_SEED_B := 8
const JAG_STEPS := 9
const SEAM_WIDTH := 4.0
## Thick ink outline, the theme's construction width (cards use the same).
const OUTLINE_WIDTH := 3.0

var _remaining := 0
var _total := 1
var _count: Label
var _ball_texture: Texture2D


func _init(ball_texture_path: String = BALL_TEXTURE_PATH) -> void:
	_ball_texture = _load_ball_texture(ball_texture_path)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# ~20% smaller than the first pass (124): the old icon crowded the
	# corner and its N/X still didn't read.
	custom_minimum_size = Vector2(100, 100)
	_count = Label.new()
	_count.name = "Count"
	_count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.add_theme_color_override("font_color", TEXT_COLOR)
	_count.add_theme_color_override("font_outline_color", TEXT_OUTLINE)
	# Thick paper outline so the count reads over the seams underneath it.
	_count.add_theme_constant_override("outline_size", 6)
	_count.add_theme_font_size_override("font_size", 42)
	add_child(_count)
	_update_count_text()


## Use the fixed canvas so the texture and depletion geometry stay aligned.
static func _load_ball_texture(path: String) -> Texture2D:
	# Source PNGs are absent in packaged builds. In the editor, ignore a
	# cached import when the source has been deleted.
	if OS.has_feature("editor") and not FileAccess.file_exists(path):
		return null
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null or texture.get_size() != ART_SIZE:
		return null
	return texture


## Fraction of the ball torn away: 0.0 when full, 1.0 when empty.
static func used_fraction(remaining: int, total: int) -> float:
	if total <= 0:
		return 0.0
	return clampf(float(total - remaining) / float(total), 0.0, 1.0)


## Degrees of the circle removed, sweeping clockwise from the top.
static func wedge_angle_degrees(remaining: int, total: int) -> float:
	return used_fraction(remaining, total) * 360.0


func set_calls(remaining: int, total: int) -> void:
	_total = maxi(total, 1)
	_remaining = clampi(remaining, 0, _total)
	_update_count_text()
	queue_redraw()


func _update_count_text() -> void:
	if _count != null:
		_count.text = "%d/%d" % [_remaining, _total]


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	if radius <= 0.0:
		return
	var used := used_fraction(_remaining, _total)
	var cut_radius := radius
	if _ball_texture != null:
		var art_scale := radius / ART_RADIUS
		draw_texture_rect(_ball_texture, Rect2(
			center - ART_CENTER * art_scale, ART_SIZE * art_scale), false)
		# The sprite includes the outer half of the outline. Cover that ink
		# along with the paper where a piece has been torn away.
		cut_radius += OUTLINE_WIDTH * 0.5 * art_scale
	else:
		draw_circle(center + Vector2(2, 3), radius, PlaybookTheme.SHADOW)
		draw_circle(center, radius, BALL_FILL)
		_draw_seams(center, radius)
	if used >= 1.0:
		# A full-circle wedge would produce a degenerate polygon.
		draw_circle(center, cut_radius, MISSING)
		return

	var a0 := WEDGE_START_DEGREES
	var a1 := a0 + used * 360.0
	if used > 0.0:
		_draw_torn_wedge(center, cut_radius, a0, a1)
	if _ball_texture == null:
		draw_arc(center, radius, deg_to_rad(a1), deg_to_rad(a0 + 360.0), 96, OUTLINE, OUTLINE_WIDTH)


func _draw_torn_wedge(center: Vector2, radius: float, a0: float, a1: float) -> void:
	var edge_a := _jagged_radial(center, radius, a0, JAG_SEED_A)
	var edge_b := _jagged_radial(center, radius, a1, JAG_SEED_B)
	# Each shared endpoint appears exactly once for Godot's triangulator.
	var wedge := PackedVector2Array([center])
	wedge.append_array(edge_a.slice(1))
	wedge.append_array(_arc_points(center, radius, a0, a1, 64).slice(1))
	var reversed_b := edge_b.duplicate()
	reversed_b.reverse()
	wedge.append_array(reversed_b.slice(1, -1))
	draw_colored_polygon(wedge, MISSING)
	draw_polyline(edge_a, TORN_EDGE, OUTLINE_WIDTH)
	draw_polyline(edge_b, TORN_EDGE, OUTLINE_WIDTH)


func _draw_seams(center: Vector2, radius: float) -> void:
	var width := maxf(SEAM_WIDTH, radius / 18.0)
	draw_line(center + Vector2(0, -radius), center + Vector2(0, radius), SEAM, width)
	draw_line(center + Vector2(-radius, 0), center + Vector2(radius, 0), SEAM, width)
	# Top-right arc centerline, traced from the Twemoji SVG path data, in
	# units of r; mirrored for the other three quadrants.
	var base_arc := [
		Vector2(0.500, 0.000), Vector2(0.512, -0.361),
		Vector2(0.609, -0.572), Vector2(0.767, -0.641),
	]
	for sx in [1.0, -1.0]:
		for sy in [1.0, -1.0]:
			var points := PackedVector2Array()
			for unit in base_arc:
				points.append(center + Vector2(sx * unit.x, sy * unit.y) * radius)
			draw_polyline(_cubic_points(points[0], points[1], points[2], points[3]), SEAM, width)


func _cubic_points(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps := 40) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		points.append(
			(1.0 - t) * (1.0 - t) * (1.0 - t) * p0
			+ 3.0 * (1.0 - t) * (1.0 - t) * t * p1
			+ 3.0 * (1.0 - t) * t * t * p2
			+ t * t * t * p3
		)
	return points


func _arc_points(center: Vector2, radius: float, a0_deg: float, a1_deg: float, steps := 64) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps + 1):
		var a := deg_to_rad(a0_deg + (a1_deg - a0_deg) * float(i) / float(steps))
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points


## Jagged line from the center to the circle edge at angle_deg — the ripped
## paper cut. Seeded, so the same angle always tears the same way.
func _jagged_radial(center: Vector2, radius: float, angle_deg: float, seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var a := deg_to_rad(angle_deg)
	var edge := center + Vector2(cos(a), sin(a)) * radius
	var perp := Vector2(-sin(a), cos(a))
	var jag := radius * 9.0 / 155.0
	var points := PackedVector2Array()
	for i in range(JAG_STEPS + 1):
		var t := float(i) / float(JAG_STEPS)
		var offset := rng.randf_range(-jag, jag) * sin(PI * t)
		points.append(center + (edge - center) * t + perp * offset)
	return points
