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


func test_home_routes_to_settings_editor_and_back() -> void:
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


func test_campaign_preview_cancels_to_home_and_reloads_saved_defaults() -> void:
	var defaults := Preferences.new(_settings_path)
	defaults.starter_appearances.set_id(0, "shoes", "rose")
	assert_eq(defaults.save(), OK)
	var app = Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var play: Button = app.get_node("%Play")

	play.pressed.emit()
	var review = app.get_node("PlayerVariations")
	assert_null(app.campaign)
	assert_ne(review.appearances, app.preferences.starter_appearances)
	assert_eq(review.appearances.get_id(0, "shoes"), "rose")
	for starter: int in 5:
		assert_true(review.get_node("Starter%d" % (starter + 1)).visible)
	review.get_node("ResetStarter").pressed.emit()
	assert_eq(review.appearances.get_id(0, "shoes"), "mint")
	review.get_node("Back").pressed.emit()
	assert_true(play.has_focus())
	assert_null(app.campaign)

	play.pressed.emit()
	review = app.get_node("PlayerVariations")
	assert_eq(review.appearances.get_id(0, "shoes"), "rose")
	review.get_node("ResetStarter").pressed.emit()
	app._unhandled_key_input(_escape())
	assert_true(play.has_focus())
	assert_null(app.campaign)
	assert_eq(app.preferences.starter_appearances.get_id(0, "shoes"), "rose")
	assert_eq(defaults.load_saved(), OK)
	assert_eq(defaults.starter_appearances.get_id(0, "shoes"), "rose")


func test_campaign_confirmation_hands_off_all_five_edits_through_restart() -> void:
	var app = Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	add_child_autofree(app)
	var play: Button = app.get_node("%Play")
	play.pressed.emit()
	var review = app.get_node("PlayerVariations")
	var draft: StarterAppearances = review.appearances
	var shoes: OptionButton = review.get_node("shoes")
	var expected: Array[String] = ["rose", "mint", "ivory", "rose", "mint"]
	for starter: int in expected.size():
		review.get_node("Starter%d" % (starter + 1)).pressed.emit()
		for item: int in shoes.item_count:
			if shoes.get_item_metadata(item) == expected[starter]:
				shoes.select(item)
				shoes.item_selected.emit(item)
				break
	review.get_node("StartGame").pressed.emit()

	var run: CampaignRun = app.campaign
	var match_view: Node = app.get("_active_content")
	assert_eq(match_view.scene_file_path, "res://scenes/full_court_match.tscn")
	assert_eq(match_view.get("starter_appearances"), run.starter_appearances)
	assert_eq(match_view.get("opponent_appearance_seed"), run.seed)
	assert_ne(run.starter_appearances, draft)
	assert_false(play.is_visible_in_tree())
	assert_false(FileAccess.file_exists(_settings_path))
	draft.reset(0)
	var seed_at_tipoff := run.seed
	var opening_game: GameState = match_view.get("game")
	opening_game._is_final = true
	match_view.get_node("%Restart").pressed.emit()
	assert_ne(match_view.get("game"), opening_game)
	assert_eq(app.campaign, run)
	assert_eq(run.seed, seed_at_tipoff)
	for starter: int in expected.size():
		assert_eq(run.starter_appearances.get_id(starter, "shoes"), expected[starter])
	assert_eq(app.preferences.starter_appearances.get_id(0, "shoes"), "mint")

	app._unhandled_key_input(_escape())
	var pause_overlay: Control = match_view.get_node("%Pause")
	assert_false(pause_overlay.visible)
	match_view.get_node("%PauseButton").pressed.emit()
	assert_true(pause_overlay.visible)
	pause_overlay.get_node("%PauseExit").pressed.emit()
	get_tree().paused = false
	assert_true(play.has_focus())
	assert_null(app.campaign)


func _escape() -> InputEventKey:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	return escape
