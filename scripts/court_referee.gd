class_name CourtReferee
extends Node2D
## Persistent, presentation-only official. Future foul-call and announcement roles belong here.

const STRIPE_BLACK := Color("#20232a")
const STRIPE_WHITE := Color("#f4eee2")
const SKIN := Color("#bd8060")

var home_position := Vector2(22.0, 300.0)
var handoff_active := false
var in_handoff := false


func _ready() -> void:
	position = home_position


func hand_position() -> Vector2:
	return to_global(Vector2(13.0, -2.0))


## Reserved role hook for future foul-call presentation.
func call_foul(_event: GameState.PossessionEvent) -> void:
	pass


## Reserved role hook for future announcements.
func announce(_message: String) -> void:
	pass


func _draw() -> void:
	draw_circle(Vector2(0.0, 3.0), 14.0, Color(0.05, 0.04, 0.06, 0.48))
	draw_rect(Rect2(-8.0, -13.0, 16.0, 23.0), STRIPE_BLACK)
	for stripe_y in [-11.0, -5.0, 1.0, 7.0]:
		draw_rect(Rect2(-8.0, stripe_y, 16.0, 3.0), STRIPE_WHITE)
	draw_circle(Vector2(0.0, -19.0), 7.0, SKIN)
	draw_arc(Vector2(0.0, -19.0), 7.0, PI, TAU, 16, STRIPE_BLACK, 2.0)
	draw_line(Vector2(4.0, -17.0), Vector2(9.0, -13.0), Color("#f4c85c"), 2.0)
