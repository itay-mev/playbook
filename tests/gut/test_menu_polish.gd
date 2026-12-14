extends GutTest
## Menu polish (#158): animated play-diagram loop and Continue for an
## in-progress campaign.

const Home := preload("res://scenes/home.tscn")
const Preferences := preload("res://scripts/coach_preferences.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const MenuDiagram := preload("res://scripts/menu_diagram.gd")

var _settings_path: String
var _campaign_path: String


func before_each() -> void:
	_settings_path = "user://gut_menu_polish_%s.cfg" % Time.get_ticks_usec()
	_campaign_path = _settings_path.get_basename() + "_campaign"


func after_each() -> void:
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(_settings_path)
	var campaign_dir := DirAccess.open(_campaign_path)
	if campaign_dir != null:
		for filename: String in campaign_dir.get_files():
			campaign_dir.remove(filename)
		DirAccess.remove_absolute(_campaign_path)


func test_menu_diagram_loops_three_distinct_plays() -> void:
	assert_eq(MenuDiagram.play_count(), 3)
	var names: Array[String] = []
	for index: int in MenuDiagram.play_count():
		names.append(MenuDiagram.play_name(index))
	assert_eq(names, ["PICK AND ROLL", "PICK AND POP", "KICK-OUT THREE"])
	# Distinct plays: different finishes, so the loop visibly changes.
	var finishes: Array[Vector2] = []
	for index: int in MenuDiagram.play_count():
		var routes: Array = MenuDiagram.play_routes(index)
		finishes.append(routes[-1][-1])
	assert_ne(finishes[0], finishes[1])
	assert_ne(finishes[1], finishes[2])
	assert_ne(finishes[0], finishes[2])


func test_menu_diagram_advances_and_wraps_the_loop() -> void:
	var diagram := MenuDiagram.new()
	diagram.elapsed = 0.0
	assert_eq(diagram.current_play_index(), 0)
	assert_eq(diagram.play_name(diagram.current_play_index()), "PICK AND ROLL")
	diagram.elapsed = MenuDiagram.PLAY_DURATION
	assert_eq(diagram.current_play_index(), 1)
	diagram.elapsed = MenuDiagram.PLAY_DURATION * 2.0
	assert_eq(diagram.current_play_index(), 2)
	diagram.elapsed = MenuDiagram.PLAY_DURATION * 3.0
	assert_eq(diagram.current_play_index(), 0)
	diagram.free()


func test_menu_diagram_reveal_draws_then_holds() -> void:
	var diagram := MenuDiagram.new()
	diagram.elapsed = 0.0
	assert_eq(diagram.reveal_progress(), 0.0)
	diagram.elapsed = MenuDiagram.DRAW_DURATION
	assert_eq(diagram.reveal_progress(), 1.0)
	diagram.elapsed = MenuDiagram.PLAY_DURATION - 0.01
	assert_eq(diagram.reveal_progress(), 1.0)
	diagram.elapsed = MenuDiagram.PLAY_DURATION
	assert_eq(diagram.reveal_progress(), 0.0)
	diagram.free()


func test_menu_diagram_ball_travels_to_the_finish() -> void:
	var diagram := MenuDiagram.new()
	diagram.elapsed = 0.0
	var start := diagram.ball_position()
	diagram.elapsed = MenuDiagram.DRAW_DURATION
	var finish := diagram.ball_position()
	assert_ne(start, finish)
	# Pick-and-roll finishes at the rim with the roller.
	assert_eq(finish, Vector2(49, 16))
	diagram.elapsed = MenuDiagram.PLAY_DURATION * 2.0 + MenuDiagram.DRAW_DURATION
	# Kick-out three finishes at the rim from the corner.
	assert_eq(diagram.ball_position(), Vector2(48, 14))
	diagram.free()


func test_campaign_record_text_counts_wins_and_losses() -> void:
	var run := CampaignRun.new()
	assert_eq(run.record_text(), "0-0")
	assert_false(run.is_finished())
	run.results.append({"round": 0, "player_score": 90, "opponent_score": 80})
	run.results.append({"round": 1, "player_score": 70, "opponent_score": 85})
	assert_eq(run.record_text(), "1-1")
	run.eliminated = true
	assert_true(run.is_finished())
	run.eliminated = false
	run.champion = true
	assert_true(run.is_finished())


func test_first_saved_slot_is_empty_without_saves() -> void:
	assert_eq(CampaignRun.first_saved_slot(_campaign_path), -1)


func test_menu_hides_continue_without_a_save_or_home_record() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	assert_false(app.get_node("%Continue").visible)
	assert_null(app.get_node_or_null("%TeamRecord"))
	assert_eq(app.get_node("%Play").theme_type_variation, &"PrimaryButton")
	assert_true(app.get_node("%Play").has_focus())


func test_menu_continue_resumes_the_saved_campaign() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	var saved := _draft_campaign(app, 0).to_dictionary()
	var itinerary := app.get("_active_content") as ActItineraryView
	assert_not_null(itinerary)
	assert_eq(itinerary._advance_button.text, "Play Easy Lead-In")
	itinerary.open_pause()
	itinerary.get_node("Pause").get_node("%PauseExit").pressed.emit()
	assert_true(app.get_node("%Continue").visible)
	assert_null(app.get_node_or_null("%TeamRecord"))
	assert_eq(app.get_node("%Continue").theme_type_variation, &"PrimaryButton")
	assert_eq(app.get_node("%Play").theme_type_variation, &"")
	assert_true(app.get_node("%Play").has_focus())
	app.get_node("%Continue").pressed.emit()
	assert_eq(app.campaign.to_dictionary(), saved)
	var resumed := app.get("_active_content") as ActItineraryView
	assert_not_null(resumed)
	assert_eq(resumed._advance_button.text, "Play Easy Lead-In")


func test_menu_hides_continue_for_a_finished_run_without_home_record() -> void:
	var app := Home.instantiate()
	app.preferences = Preferences.new(_settings_path)
	app.campaign_save_directory = _campaign_path
	add_child_autofree(app)
	var run := _draft_campaign(app, 1)
	assert_eq(CampaignRun.first_saved_slot(_campaign_path), 1)
	assert_eq(run.record_result(0, 80, 90), OK, "An easy lead-in loss is nonfatal.")
	assert_eq(run.record_result(0, 80, 90), OK, "A hard lead-in loss is nonfatal.")
	assert_eq(run.record_result(0, 80, 90), OK, "A bracket loss ends the run.")
	assert_eq(run.save_to_slot(1, true), OK)
	var bracket_return: Node = app.get("_active_content")
	bracket_return.open_pause()
	bracket_return.get_node("Pause").get_node("%PauseExit").pressed.emit()
	assert_false(app.get_node("%Continue").visible)
	assert_null(app.get_node_or_null("%TeamRecord"))


func _draft_campaign(app: Control, slot: int) -> CampaignRun:
	var play: Button = app.get_node("%Play")
	play.pressed.emit()
	var draft: Node = app.get("_active_content")
	draft._request_new_slot(slot)
	draft._choose_coach(Coaches.MATH_GUY)
	for pick: int in 7:
		draft._choose(pick % 2)
	return app.campaign
