extends RefCounted
## Each source PNG has five pose columns and six rows: skin, socks, shoes,
## jersey, close crop, foreground hand. The editable .ase files retain the ball reference.

const CELL := Vector2i(32, 36)
const POSE_COUNT := 5
const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const SOURCES := {
	"lean": "res://assets/sprites/players/lean.png",
	"balanced": "res://assets/sprites/players/balanced.png",
	"broad": "res://assets/sprites/players/broad.png",
}
const MATERIALS := [
	{0x985b3b: "s", 0xc88a59: "S", 0xdfa572: "J"},
	{0xe9e1d1: "c", 0xa89d91: "k", 0x6094d9: "b"},
	{0xaf6c36: "w", 0xf6c36b: "W"},
	{0x244575: "D", 0x3c69b6: "M", 0x6094d9: "L", 0xacd8f8: "t"},
	{0x472f2a: "h", 0x704b38: "H"},
]
const HELD_BALL_CENTERS := {
	0: Vector2(29, 17), 2: Vector2(26, 6), 3: Vector2(26, 0), 4: Vector2(23, 1),
}

static var _source_images: Dictionary[String, Image]
static var _cache: Dictionary[Array, Array]


static func textures(
	build: String, inks: Dictionary[String, Color], socks: Array, close_crop: bool,
) -> Array:
	var key: Array = [build, inks.values(), socks, close_crop]
	if _cache.has(key):
		return _cache[key]
	if not _source_images.has(build):
		var texture := Sheet.load_texture(SOURCES[build], Vector2i(CELL.x * POSE_COUNT, CELL.y * 6))
		_source_images[build] = texture.get_image() if texture != null else null
	var source := _source_images[build]
	if source == null:
		return []
	var body := Image.create(CELL.x * POSE_COUNT, CELL.y * 2, false, Image.FORMAT_RGBA8)
	var foreground := body.duplicate() as Image
	for pose: int in POSE_COUNT:
		var offset_x := pose * CELL.x
		var sock_bounds := _sock_bounds(source, offset_x)
		for y: int in CELL.y:
			for x: int in CELL.x:
				var point := Vector2i(offset_x + x, y)
				var color := source.get_pixelv(point)
				var sock := source.get_pixelv(point + Vector2i(0, CELL.y))
				if sock.a > 0.0:
					var foot := int(x >= CELL.x / 2.0)
					var style := _sock_ink(sock, x - sock_bounds[foot] - 1, sock_bounds[foot + 2] - y, socks)
					if not style.is_empty():
						color = inks[style]
					else:
						color = _tint(color, 0, inks)
				else:
					color = _tint(color, 0, inks)
				_write_pixel(body, point, _outer_color(source, point, color, inks, close_crop))
		for y: int in CELL.y:
			for x: int in CELL.x:
				var point := Vector2i(offset_x + x, y)
				var hand := source.get_pixelv(point + Vector2i(0, CELL.y * 5))
				if hand.a > 0.0:
					_write_pixel(foreground, point, _tint(hand, 0, inks))
	var result := [ImageTexture.create_from_image(body), ImageTexture.create_from_image(foreground)]
	if _cache.size() >= 96:
		_cache.clear()
	_cache[key] = result
	return result


static func rect(pose: int, west: bool) -> Rect2:
	return Rect2(Vector2(pose * CELL.x, CELL.y if west else 0), Vector2(CELL))


static func _sock_bounds(source: Image, offset_x: int) -> Vector4i:
	var bounds := Vector4i(CELL.x, CELL.x, 0, 0)
	for y: int in CELL.y:
		for x: int in CELL.x:
			if source.get_pixel(offset_x + x, CELL.y + y).a > 0.0:
				var foot := int(x >= CELL.x / 2.0)
				bounds[foot] = mini(bounds[foot], x)
				bounds[foot + 2] = y
	return bounds


static func _sock_ink(color: Color, column: int, distance: int, socks: Array) -> String:
	if distance >= socks.size():
		return ""
	if color == Color("#191d2a"):
		return "O"
	if socks.size() > 1 and (socks[1] as String).begins_with("b"):
		return MATERIALS[1].get(color.to_rgba32() >> 8, "c")
	var row: String = socks[socks.size() - distance - 1]
	return row[clampi(column, 0, row.length() - 1)]


static func _outer_color(
	source: Image, point: Vector2i, base: Color, inks: Dictionary[String, Color],
	close_crop: bool,
) -> Color:
	var color := base
	for layer: int in range(2, 5 if close_crop else 4):
		var pixel := source.get_pixelv(point + Vector2i(0, CELL.y * layer))
		if pixel.a > 0.0:
			color = _tint(pixel, layer, inks)
	return color


static func _tint(color: Color, layer: int, inks: Dictionary[String, Color]) -> Color:
	# Alpha-border padding inherits nearby RGB, including skin palette colors.
	if color.a == 0.0:
		return color
	var ink: String = MATERIALS[layer].get(color.to_rgba32() >> 8, "")
	return color if ink.is_empty() else inks[ink]


static func _write_pixel(image: Image, point: Vector2i, color: Color) -> void:
	if color.a > 0.0:
		image.set_pixelv(point, color)
		var west_x := point.x + CELL.x - 1 - 2 * (point.x % CELL.x)
		image.set_pixel(west_x, point.y + CELL.y, color)
