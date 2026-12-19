class_name CoachPreferences
extends RefCounted

const Appearances := preload("res://scripts/starter_appearances.gd")
const Catalog := preload("res://scripts/player_appearance_catalog.gd")

const SAVE_PATH := "user://coach_preferences.cfg"
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(960, 540)]

var fullscreen := false
var window_size := WINDOW_SIZES[0]
var fast_animations := false
var starter_appearances := Appearances.new()
var _path: String


func _init(path := SAVE_PATH) -> void:
	_path = path


func load_saved() -> Error:
	var config := ConfigFile.new()
	var result := config.load(_path)
	if result != OK:
		return result

	var saved_fullscreen: Variant = config.get_value("display", "fullscreen", fullscreen)
	if saved_fullscreen is bool:
		fullscreen = saved_fullscreen
	var saved_size: Variant = config.get_value("display", "window_size", window_size)
	if saved_size is Vector2i and WINDOW_SIZES.has(saved_size):
		window_size = saved_size
	var speed: Variant = config.get_value("display", "fast_animations",
		config.get_value("campaign", "bus_travel_fast", false))
	fast_animations = speed is bool and speed

	for starter: int in Appearances.STARTER_COUNT:
		starter_appearances.reset(starter)
		for field: String in Catalog.FIELDS:
			var id: Variant = config.get_value(_starter_section(starter), field, "")
			if id is String and starter_appearances.catalog.options[field].has(id):
				starter_appearances.set_id(starter, field, id)
	return OK


func cutscene_speed() -> float:
	return 5.0 if fast_animations else 1.0


func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "window_size", window_size)
	config.set_value("display", "fast_animations", fast_animations)
	for starter: int in Appearances.STARTER_COUNT:
		for field: String in Catalog.FIELDS:
			var id := starter_appearances.get_override_id(starter, field)
			if starter_appearances.catalog.options[field].has(id):
				config.set_value(_starter_section(starter), field, id)

	var staging_path := _path + ".tmp"
	var result := config.save(staging_path)
	if result != OK:
		return result
	return DirAccess.rename_absolute(staging_path, _path)


## Applies the saved display choices to the window. Shared by the title screen and the
## in-match pause settings so both write through the same preferences object.
func apply_display(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if fullscreen:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = window_size


func _starter_section(starter: int) -> String:
	return "starter_%d" % (starter + 1)
