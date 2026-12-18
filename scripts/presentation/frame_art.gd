extends RefCounted
## Optional art shared by the player portraits and campaign card surfaces.

const OptionalSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const DIRECTORY := "res://assets/sprites/portraits/"


static func load_texture(name: String, expected_size: Vector2i = Vector2i.ZERO) -> Texture2D:
	return OptionalSheet.load_texture(DIRECTORY + name + ".png", expected_size)


static func draw_portrait(canvas: CanvasItem, texture: Texture2D, center: Vector2) -> bool:
	if texture == null:
		return false
	canvas.draw_texture(texture, center - texture.get_size() * 0.5)
	return true


## The source tile carries its shadow outside the control bounds. Keep that
## gutter in the nine-slice corners and preserve the fallback's layout margins.
static func panel(texture: Texture2D, fallback: StyleBoxFlat, gutter: int = 0) -> StyleBox:
	if texture == null:
		return fallback
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 12 + gutter)
		style.set_expand_margin(side, gutter)
		style.set_content_margin(side, fallback.get_margin(side))
	return style
