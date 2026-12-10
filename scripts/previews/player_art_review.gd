extends SceneTree
## Captures the sprite fixture, Starting Five editor, and live match scene.

const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const Home := preload("res://scenes/home.tscn")
const Match := preload("res://scenes/full_court_match.tscn")
const HomeScreen := preload("res://scripts/home.gd")
const Preferences := preload("res://scripts/coach_preferences.gd")

const OUTPUT := "res://build/art-review"
const REVIEW_SIZE := Vector2(1152, 648)


class ContactSheet extends Node2D:
	const FLOOR := Color("#dfb285")
	const FLOOR_LINE := Color("#fff2cf")
	const INK := Color("#191d2a")
	const HAIR_NAMES := ["shaved", "crop", "fade", "curls", "coils", "braids"]
	const POSE_NAMES := ["Ready", "Moving", "Shot"]
	const MIXED_NUMBERS := [4, 12, 8, 21, 7, 45]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, REVIEW_SIZE), INK)
		_label(Vector2(28, 42), "Playbook player art review", 26)
		_label(Vector2(28, 67), "Each pair shows match scale and a 2× source crop. Sock styles repeat left to right.", 15)
		var appearance := StarterAppearances.new()
		var catalog := appearance.catalog
		var sock_names: Array = catalog.options["socks"].keys()
		var skins: Array = catalog.options["skin"].keys()
		var hair_colors: Array = catalog.options["hair_color"].keys()
		var shoes: Array = catalog.options["shoes"].keys()
		for col: int in HAIR_NAMES.size():
			var x := 164 + col * 160
			var hair_name: String = HAIR_NAMES[col]
			var sock_name: String = sock_names[col % sock_names.size()]
			_label(Vector2(x, 100), catalog.options["hair"][hair_name][0], 18)
			_label(Vector2(x, 120), catalog.options["socks"][sock_name][0], 14)
			appearance.set_id(0, "skin", skins[col])
			appearance.set_id(0, "hair", hair_name)
			appearance.set_id(0, "socks", sock_name)
			for row: int in range(6):
				var away := row >= 3
				var pose := (row % 3) as Sprite.Pose
				var y := 126 + row * 83
				var kit := PlayerArt.AWAY_KIT if away else PlayerArt.HOME_KIT
				appearance.set_id(0, "hair_color", hair_colors[(col * 2 + row) % hair_colors.size()])
				appearance.set_id(0, "shoes", shoes[(col + row) % shoes.size()])
				appearance.set_id(0, "build", ["lean", "balanced", "broad"][col % 3])
				var sprite := Sprite.new()
				sprite.configure(appearance, 0, kit)
				draw_rect(Rect2(x - 5, y, 146, 79), FLOOR)
				draw_line(Vector2(x - 5, y + 53), Vector2(x + 141, y + 53), FLOOR_LINE, 1)
				sprite.draw(self, Vector2(x + 26, y + 58), MIXED_NUMBERS[col], pose, away, col == 1, 1.18)
				sprite.draw(self, Vector2(x + 91, y + 57), MIXED_NUMBERS[col], pose, away, col == 1, 2.0)
				if col == 0:
					_label(Vector2(28, y + 38), ("Away" if away else "Home") + " · " + POSE_NAMES[pose], 16)

	func _label(at: Vector2, value: String, font_size: int) -> void:
		draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Sprite.Pixels.IVORY)


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Player art review requires a graphical Godot run.")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(OUTPUT) != OK:
		push_error("Could not create " + OUTPUT)
		quit(1)
		return

	var sheet := ContactSheet.new()
	root.add_child(sheet)
	if not await _capture("contact"):
		quit(1)
		return
	sheet.free()

	seed(72)
	var home := Home.instantiate() as HomeScreen
	home.preferences = Preferences.new(OUTPUT.path_join("review-only-profile.cfg"))
	root.add_child(home)
	(home.get_node("%Settings") as Button).pressed.emit()
	(home.get_node("%StartingFive") as Button).pressed.emit()
	var lineup := home.get_node("PlayerVariations")
	(lineup.get_node("Starter2") as Button).pressed.emit()
	if not await _capture("starting-five"):
		quit(1)
		return

	var match_view := Match.instantiate()
	match_view.starter_appearances = home.preferences.starter_appearances.copy()
	home.free()
	root.add_child(match_view)
	var saved := await _capture("broadcast")
	quit(0 if saved else 1)


func _capture(name: String) -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUTPUT.path_join("%s-%dx%d.png" % [name, image.get_width(), image.get_height()])
	var result := image.save_png(path)
	if result != OK:
		push_error("Could not capture " + path)
		return false
	print(ProjectSettings.globalize_path(path))
	return true
