class_name CourtPlayer
extends Node2D

enum Team { HOME, AWAY }

const HOME_COLOR := Color("#174d87")
const AWAY_COLOR := Color("#9a2639")
const CARRIER_COLOR := Color("#fff096")
const MARKER_RADIUS := 20.0
const FOREGROUND_Z_INDEX := 1

@export var team: Team = Team.HOME
@export_range(0, 99) var jersey_number: int
@export var ball_offset := Vector2(25.0, -12.0)

var has_ball := false:
	set(value):
		has_ball = value
		z_index = FOREGROUND_Z_INDEX if value else 0
		queue_redraw()

## Temporary vertical lift used by signature finish presentations. This is
## projected by the full-court renderer without changing the player's floor spot.
var presentation_height := 0.0
var dunk_pose: StringName = &""
var dunk_progress := 0.0


func ball_position() -> Vector2:
	return to_global(ball_offset)


func _draw() -> void:
	draw_circle(Vector2(0.0, 3.0), MARKER_RADIUS + 2.0,
		Color(0.06, 0.05, 0.08, 0.55), true, -1.0, true)
	draw_circle(Vector2.ZERO, MARKER_RADIUS, HOME_COLOR if team == Team.HOME else AWAY_COLOR,
		true, -1.0, true)
	draw_arc(Vector2.ZERO, MARKER_RADIUS, 0.0, TAU, 48, Color.WHITE, 1.5, true)
	if has_ball:
		draw_arc(Vector2.ZERO, MARKER_RADIUS + 4.0, 0.0, TAU, 48, CARRIER_COLOR, 3.0, true)

	var font := ThemeDB.fallback_font
	var number := str(jersey_number)
	const FONT_SIZE := 22
	var baseline := (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) / 2.0
	var left := -font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x / 2.0
	draw_string(font, Vector2(left, baseline), number, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
