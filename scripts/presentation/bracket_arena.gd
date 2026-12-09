extends "res://scripts/full_court_arena.gd"

# Frame the baskets below the final matchup, with room for another seating deck.
class BracketCamera extends "res://scripts/full_court_projection.gd":
	func project(floor_point: Vector2, height: float = 0.0) -> Vector2:
		return super.project(floor_point, height) + Vector2(0, 66)


func _ready() -> void:
	# Keep the match scenery without spawning or tracking live actors.
	set_process(false)
	camera = BracketCamera.new()
	camera.attack_direction = 0.0
	for rim: Vector2 in [LEFT_RIM, RIGHT_RIM]:
		var basket := Basket.new()
		basket.arena = self
		basket.rim = rim
		add_child(basket)


func _draw_stands() -> void:
	super._draw_stands()
	_draw_seating_tier(148, 4, 13, 10, 10, true)
	draw_rect(Rect2(0, 201, CameraProjection.FRAME_SIZE.x, 3), RAIL)


func fit_frame(view_size: Vector2) -> void:
	scale = view_size / CameraProjection.FRAME_SIZE
