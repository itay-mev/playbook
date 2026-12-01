extends GutTest

const Home := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")

var _settings_path: String


func before_each() -> void:
	_settings_path = "user://gut_coach_preferences_%s.cfg" % Time.get_ticks_usec()


func after_each() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)


func test_saved_appearance_overrides_and_display_settings_survive_reload() -> void:
	var original := Preferences.new(_settings_path)
	original.fullscreen = true
	original.window_size = Preferences.WINDOW_SIZES[1]
	original.starter_appearances.set_id(0, "shoes", "rose")
	original.starter_appearances.set_id(2, "hair", "braids")
	assert_eq(original.save(), OK)

	var restored := Preferences.new(_settings_path)
	assert_eq(restored.load_saved(), OK)
	assert_true(restored.fullscreen)
	assert_eq(restored.window_size, Vector2i(960, 540))
	assert_eq(restored.starter_appearances.get_id(0, "shoes"), "rose")
	assert_eq(restored.starter_appearances.get_id(1, "shoes"), "ivory")
	assert_eq(restored.starter_appearances.get_id(2, "hair"), "braids")

	restored.starter_appearances.reset(0)
	assert_eq(restored.save(), OK)
	assert_eq(original.load_saved(), OK)
	assert_eq(original.starter_appearances.get_id(0, "shoes"), "mint")
	assert_eq(original.starter_appearances.get_id(2, "hair"), "braids")


func test_removed_or_invalid_saved_values_fall_back_without_losing_supported_edits() -> void:
	var preferences := Preferences.new(_settings_path)
	assert_eq(preferences.load_saved(), ERR_FILE_NOT_FOUND)
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", "true")
	config.set_value("display", "window_size", Vector2i(1, 1))
	config.set_value("starter_1", "shoes", "removed")
	config.set_value("starter_1", "hair", 3)
	config.set_value("starter_2", "shoes", "rose")
	assert_eq(config.save(_settings_path), OK)

	assert_eq(preferences.load_saved(), OK)
	assert_false(preferences.fullscreen)
	assert_eq(preferences.window_size, Vector2i(1152, 648))
	assert_eq(preferences.starter_appearances.get_id(0, "shoes"), "mint")
	assert_eq(preferences.starter_appearances.get_id(0, "hair"), "fade")
	assert_eq(preferences.starter_appearances.get_id(1, "shoes"), "rose")


func test_home_routes_to_settings_editor_match_and_back() -> void:
	var app = Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var home: Control = app.get_node("%HomeMenu")
	var settings: Control = app.get_node("%SettingsMenu")
	var play: Button = app.get_node("%Play")
	assert_eq(home.get_node("Title").text, "Playbook")
	assert_eq(home.get_node("Buttons").get_child_count(), 3)
	assert_true(home.visible)
	assert_false(settings.visible)

	app.get_node("%Settings").pressed.emit()
	assert_true(settings.visible)
	assert_false(home.visible)
	app.get_node("%StartingFive").pressed.emit()
	var editor: Control = app.get_node("PlayerVariations")
	assert_false(settings.visible)
	assert_true(editor.visible)
	var shoes: OptionButton = editor.get_node("shoes")
	for item: int in shoes.item_count:
		if shoes.get_item_metadata(item) == "rose":
			shoes.select(item)
			shoes.item_selected.emit(item)
			break
	assert_eq(app.preferences.starter_appearances.get_id(0, "shoes"), "rose")
	var restored := Preferences.new(_settings_path)
	assert_eq(restored.load_saved(), OK)
	assert_eq(restored.starter_appearances.get_id(0, "shoes"), "rose")

	editor.get_node("Back").pressed.emit()
	assert_true(settings.visible)
	app.get_node("%Back").pressed.emit()
	assert_true(home.visible)
	play.pressed.emit()
	var match_view: Node = app.get("_active_content")
	assert_not_null(match_view)
	assert_eq(match_view.get("starter_appearances"), app.preferences.starter_appearances)
	assert_false(home.visible)
	var comparison := match_view.find_child("CompareOriginalArt", true, false) as CheckButton
	if comparison != null:
		assert_false(comparison.visible)

	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	app._unhandled_key_input(escape)
	assert_true(home.visible)
	assert_null(app.get("_active_content"))
