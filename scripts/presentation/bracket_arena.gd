extends "res://scripts/full_court_arena.gd"

const BackdropSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const BRACKET_BACKDROP_PATH := "res://assets/sprites/backdrops/bracket_arena.png"
const BRACKET_BACKDROP_SIZE := Vector2i(1152, 648)

var _backdrop_texture: Texture2D


# Frame the baskets below the final matchup, with room for another seating deck.
class BracketCamera extends "res://scripts/full_court_projection.gd":
	func project(floor_point: Vector2, height: float = 0.0) -> Vector2:
		return super.project(floor_point, height) + Vector2(0, 66)


func _ready() -> void:
	# Keep the match scenery without spawning or tracking live actors.
	set_process(false)
	if venue == null:
		_backdrop_texture = BackdropSpriteSheet.load_texture(BRACKET_BACKDROP_PATH, BRACKET_BACKDROP_SIZE)
		set_venue(ArenaVenue.new())
	elif not venue.bracket_backdrop.is_empty():
		_backdrop_texture = BackdropSpriteSheet.load_texture(venue.bracket_backdrop, BRACKET_BACKDROP_SIZE)
	if _backdrop_texture != null:
		return
	camera = BracketCamera.new()
	camera.attack_direction = 0.0
	for rim: Vector2 in [LEFT_RIM, RIGHT_RIM]:
		var basket := Basket.new()
		basket.arena = self
		basket.rim = rim
		add_child(basket)


func _draw() -> void:
	if _backdrop_texture == null:
		super._draw()
		return
	draw_texture_rect(_backdrop_texture, Rect2(Vector2.ZERO, CameraProjection.FRAME_SIZE), false)


func _draw_stands() -> void:
	super._draw_stands()
	_draw_seating_tier(148, 4, 13, 10, 10, true)
	draw_rect(Rect2(0, 201, CameraProjection.FRAME_SIZE.x, 3), RAIL)


func fit_frame(view_size: Vector2) -> void:
	scale = view_size / CameraProjection.FRAME_SIZE
