extends GutTest
## A passive whistle replaces the view-only roster action during substitution breaks (#227).

const Match := preload("res://scenes/full_court_match.tscn")


func test_timeout_break_shows_whistle_and_restores_roster_after_continue() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var roster_button: Button = match_scene._roster_button
	var whistle: Control = match_scene._break_whistle

	assert_true(roster_button.visible)
	assert_false(whistle.visible)
	match_scene._on_timeout_pressed()
	assert_true(match_scene.team_roster.substitution_window_open)
	assert_false(roster_button.visible)
	assert_true(whistle.visible)
	assert_eq(whistle.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	match_scene.continue_after_timeout()
	assert_false(match_scene.team_roster.substitution_window_open)
	assert_true(roster_button.visible)
	assert_false(whistle.visible)


func test_quarter_break_shows_whistle_and_restores_roster_after_continue() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var roster_button: Button = match_scene._roster_button
	var whistle: Control = match_scene._break_whistle

	match_scene._enter_quarter_break()
	assert_true(match_scene.team_roster.substitution_window_open)
	assert_false(roster_button.visible)
	assert_true(whistle.visible)
	assert_eq(whistle.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	match_scene.continue_after_quarter_break()
	assert_false(match_scene.team_roster.substitution_window_open)
	assert_true(roster_button.visible)
	assert_false(whistle.visible)
