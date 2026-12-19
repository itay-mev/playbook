extends GutTest

const Home := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")

var _settings_path: String
var _campaign_path: String


func before_each() -> void:
	_settings_path = "user://gut_coach_preferences_%s.cfg" % Time.get_ticks_usec()
	_campaign_path = _settings_path.get_basename() + "_campaign"


func after_each() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	var campaign_dir := DirAccess.open(_campaign_path)
	if campaign_dir != null:
		for filename: String in campaign_dir.get_files():
			campaign_dir.remove(filename)
		DirAccess.remove_absolute(_campaign_path)


func test_saved_appearance_overrides_and_display_settings_survive_reload() -> void:
	var original := Preferences.new(_settings_path)
	original.fullscreen = true
	original.bus_travel_fast = true
	original.window_size = Preferences.WINDOW_SIZES[1]
	original.starter_appearances.set_id(0, "shoes", "rose")
	original.starter_appearances.set_id(2, "hair", "braids")
	assert_eq(original.save(), OK)

	var restored := Preferences.new(_settings_path)
	assert_eq(restored.load_saved(), OK)
	assert_true(restored.fullscreen)
	assert_true(restored.bus_travel_fast)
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
	assert_false(preferences.bus_travel_fast)
	assert_eq(preferences.window_size, Vector2i(1152, 648))
	assert_eq(preferences.starter_appearances.get_id(0, "shoes"), "mint")
	assert_eq(preferences.starter_appearances.get_id(0, "hair"), "fade")
	assert_eq(preferences.starter_appearances.get_id(1, "shoes"), "rose")


func test_home_routes_to_settings_editor_and_back() -> void:
	var app = Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var home: Control = app.get_node("%HomeMenu")
	var settings: Control = app.get_node("%SettingsMenu")
	var play: Button = app.get_node("%Play")
	assert_eq(home.get_node("Title").text, "Playbook")
	assert_eq(home.get_node("Buttons").get_child_count(), 4)
	assert_true(home.visible)
	assert_false(settings.visible)

	app.get_node("%Settings").pressed.emit()
	assert_true(settings.visible)
	assert_false(home.visible)
	var bus_travel_fast := app.get_node("%BusTravelFast") as CheckButton
	assert_false(bus_travel_fast.button_pressed)
	bus_travel_fast.button_pressed = true
	assert_true(app.preferences.bus_travel_fast)
	assert_eq(bus_travel_fast.text, "On")
	assert_eq(bus_travel_fast.get_theme_color("font_hover_pressed_color"), PlaybookTheme.INK)
	assert_same(bus_travel_fast.get_theme_stylebox("hover_pressed"),
		bus_travel_fast.get_theme_stylebox("hover"))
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
	assert_true(restored.bus_travel_fast)

	editor.get_node("Back").pressed.emit()
	assert_true(settings.visible)
	app.get_node("%Back").pressed.emit()
	assert_true(home.visible)


func test_campaign_slots_return_home_without_changing_coach_preferences() -> void:
	var defaults := Preferences.new(_settings_path)
	defaults.starter_appearances.set_id(0, "shoes", "rose")
	assert_eq(defaults.save(), OK)
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	var play: Button = app.get_node("%Play")
	play.pressed.emit()
	var draft: Node = app.get("_active_content")
	assert_eq(draft.scene_file_path, "res://scenes/campaign_draft.tscn")
	assert_eq(draft._slot_screen.get_child_count(), CampaignRun.SLOT_COUNT)
	draft._request_new_slot(0)
	draft._choose_coach(Coaches.MATH_GUY)
	draft._choose(0)
	draft._cancel_draft()
	assert_true(draft._slot_screen.visible)
	draft._back.pressed.emit()
	assert_true(play.has_focus())
	assert_null(app.campaign)
	assert_eq(defaults.load_saved(), OK)
	assert_eq(defaults.starter_appearances.get_id(0, "shoes"), "rose")


func test_campaign_checkpoint_reloads_the_drafted_players_and_returns_to_lobby() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	var play: Button = app.get_node("%Play")
	play.pressed.emit()
	var draft: Node = app.get("_active_content")
	draft._request_new_slot(1)
	draft._choose_coach(Coaches.FILM_ROOM)
	for pick: int in 7:
		draft._choose(pick % 2)

	var run: CampaignRun = app.campaign
	var saved := run.to_dictionary()
	var itinerary := app.get("_active_content") as ActItineraryView
	assert_not_null(itinerary)
	assert_eq(itinerary._advance_button.text, "Go")
	itinerary._advance_button.pressed.emit()
	var travel := app._active_content as BusTravelView
	assert_false(travel.fast)
	assert_eq(travel._portrait.resource_path, "res://assets/sprites/portraits/coaches/film_room.png")
	var in_transit := CampaignRun.new()
	in_transit.save_directory = _campaign_path
	assert_eq(in_transit.load_from_slot(1), OK)
	assert_eq(in_transit.to_dictionary(), saved)
	travel.set_process(false)
	travel._process(2.39)
	assert_same(app._active_content, travel, "Normal travel is still running before 2.4 seconds.")
	travel._process(0.02)
	var match_view: Node = app.get("_active_content")
	assert_eq(match_view.scene_file_path, "res://scenes/full_court_match.tscn")
	assert_eq(match_view.game.roster, run.roster)
	assert_eq(match_view.game.get_bench_roster(), run.bench)
	assert_eq(match_view.starter_appearances, run.starter_appearances)
	assert_eq(match_view.opponent_appearance_seed, run.encounter_seed(0))
	assert_eq(match_view.campaign_coach_id, StringName(Coaches.FILM_ROOM))
	assert_eq(match_view.game.coach_id, StringName(Coaches.FILM_ROOM))
	assert_null(match_view.find_child("CoachInfo", true, false))
	assert_false(play.is_visible_in_tree())

	app._unhandled_key_input(_escape())
	var pause_overlay: Control = match_view.get_node("%Pause")
	assert_false(pause_overlay.visible)
	match_view.get_node("%PauseButton").pressed.emit()
	assert_true(pause_overlay.visible)
	pause_overlay.get_node("%PauseExit").pressed.emit()
	var returned := app.get("_active_content") as ActItineraryView
	assert_not_null(returned)
	assert_not_null(app.campaign)
	returned.open_pause()
	returned.get_node("Pause").get_node("%PauseExit").pressed.emit()
	assert_true(play.has_focus())
	assert_null(app.campaign)
	play.pressed.emit()
	draft = app.get("_active_content")
	draft._continue_slot(1)
	assert_eq(app.campaign.to_dictionary(), saved)
	assert_false(FileAccess.file_exists(_settings_path))


func _escape() -> InputEventKey:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	return escape
