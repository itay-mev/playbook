extends RefCounted
## Optional atlas shared by the draft, roster and broadcast HUD.

const OptionalSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const PATH := "res://assets/sprites/icons/icons.png"
const PIP_FILLED := Rect2(0, 60, 14, 14)
const PIP_SPENT := Rect2(16, 60, 14, 14)
const WHISTLE := Rect2(36, 60, 20, 12)
const BENCH := Rect2(0, 82, 106, 26)

const SKILL_CELL := Vector2i(20, 14)
const RING_SEGMENTS := 64


static func load_texture() -> Texture2D:
	return OptionalSheet.load_texture(PATH, Vector2i(240, 180))


static func skill_mark(sheet: Texture2D, skill: PlayerSkill, foreground: Color, on_dark: bool) -> Control:
	if sheet == null:
		var label := Label.new()
		label.text = skill.icon() + ("+" if skill.is_plus else "")
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", foreground)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return label
	var region := AtlasTexture.new()
	region.atlas = sheet
	var row := (2 if on_dark else 0) + int(skill.is_plus)
	var width := SKILL_CELL.x if skill.is_plus else 12
	region.region = Rect2(Vector2(skill.skill_id * SKILL_CELL.x, row * SKILL_CELL.y),
		Vector2(width, SKILL_CELL.y))
	region.filter_clip = true
	var mark := TextureRect.new()
	mark.texture = region
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


static func draw_mark(canvas: CanvasItem, sheet: Texture2D, region: Rect2, center: Vector2) -> bool:
	if sheet == null:
		return false
	var top_left := (center - region.size * 0.5).round()
	canvas.draw_texture_rect_region(sheet, Rect2(top_left, region.size), region)
	return true


static func draw_meter(canvas: CanvasItem, sheet: Texture2D, center: Vector2,
	ring_size: int, fraction: float, exhausted: bool) -> bool:
	if sheet == null:
		return false
	var tile_size := Vector2(ring_size, ring_size)
	var row_y := 144 if ring_size == 34 else 112
	var track := Rect2(Vector2(0, row_y), tile_size)
	draw_mark(canvas, sheet, track, center)
	if fraction <= 0.0:
		return true
	var fill := Rect2(Vector2((ring_size + 2) * (2 if exhausted else 1), row_y), tile_size)
	if fraction >= 1.0:
		draw_mark(canvas, sheet, fill, center)
		return true

	# Interpolate the recovery tween by clipping the painted ring to a sector.
	var radius := float(ring_size) * 0.5
	var aligned_center := (center - tile_size * 0.5).round() + tile_size * 0.5
	var points := PackedVector2Array([aligned_center])
	var uvs := PackedVector2Array([fill.get_center() / sheet.get_size()])
	var segment_count := ceili(fraction * RING_SEGMENTS)
	for index in range(segment_count + 1):
		var angle := minf(float(index) / RING_SEGMENTS, fraction) * TAU - PI * 0.5
		var offset := Vector2.from_angle(angle) * radius
		points.append(aligned_center + offset)
		uvs.append((fill.get_center() + offset) / sheet.get_size())
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, sheet)
	return true
