extends RefCounted
## Loads an imported sheet without a hard dependency on the source export.


static func load_texture(path: String, expected_size: Vector2i = Vector2i.ZERO) -> Texture2D:
	# In an editor checkout the imported texture can outlive a deleted PNG.
	if OS.has_feature("editor") and not FileAccess.file_exists(path):
		return null
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null or (expected_size != Vector2i.ZERO and texture.get_size() != Vector2(expected_size)):
		return null
	return texture
