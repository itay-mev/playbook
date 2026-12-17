extends Label
## The real score stays in Label.text so assistive technology can read it.

const DIGITS_PATH := "res://assets/sprites/scoreboard/led_digits.png"
# One horizontal strip of ten 24 × 38 cells, ordered 0–9 at the original pitch.
const CELL := Vector2(24, 38)
const FALLBACK_COLOR := Color("#ffdf29")

var _digits: Texture2D
var _pop: Tween


func _init(digits_path: String = DIGITS_PATH) -> void:
	# In the editor, a stale import can outlive a deleted source PNG.
	if OS.has_feature("editor") and not FileAccess.file_exists(digits_path):
		return
	if ResourceLoader.exists(digits_path, "Texture2D"):
		var texture := ResourceLoader.load(digits_path, "Texture2D") as Texture2D
		if texture != null and texture.get_size() == Vector2(CELL.x * 10, CELL.y):
			_digits = texture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_constant_override("outline_size", 0)
	add_theme_color_override("font_color", Color.TRANSPARENT if _digits != null else FALLBACK_COLOR)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func set_score(value: int) -> void:
	var next := str(value)
	if next == text:
		return
	text = next
	if _pop != null:
		_pop.kill()
	# Anchor above the team legend and keep the pop within the 3 px panel margin.
	pivot_offset = Vector2(size.x * 0.5, size.y)
	scale = Vector2.ONE * 1.06
	_pop = create_tween()
	_pop.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if _digits == null or text.is_empty():
		return
	var pitch := minf(CELL.x, size.x / text.length())
	var x := roundf((size.x - text.length() * pitch) * 0.5)
	for digit in text:
		draw_texture_rect_region(_digits, Rect2(x, 0, pitch, CELL.y),
			Rect2(CELL.x * digit.to_int(), 0, CELL.x, CELL.y))
		x += pitch
