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
	match_scene._intermission_tween.custom_step(2.0)
	assert_true(match_scene.team_roster.substitution_window_open)
	assert_false(roster_button.visible)
	assert_true(whistle.visible)
	assert_eq(whistle.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	match_scene.continue_after_timeout()
	match_scene._intermission_tween.custom_step(2.0)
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


func test_timeout_walks_both_teams_and_returns_with_the_substituted_handler() -> void:
	var scene := Match.instantiate()
	add_child_autofree(scene)
	var panel: RosterPanel = scene._roster_panel
	var court: CourtView = scene._court
	var home := court.get_player(&"PG")
	var away := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var start := home.position
	var away_start := away.position
	scene._on_timeout_pressed()
	assert_eq(home.position, start)
	scene._intermission_tween.custom_step(0.45)
	assert_ne(home.position, start)
	assert_ne(away.position, away_start)
	var halfway := home.position
	scene.continue_after_timeout()
	scene._on_roster_button_pressed()
	assert_false(panel.is_open)
	assert_false(scene._coach_can_act())
	assert_true(scene._break_whistle.visible)
	scene._intermission_tween.custom_step(1.0)
	assert_true(panel.is_open)
	var huddle := home.position
	assert_ne(huddle, halfway)
	for rows: HFlowContainer in [panel._active_rows, panel._bench_rows]:
		for box: RosterPanel.PlayerBox in rows.get_children():
			var icon := box.find_child("PlayerPortrait", true, false) as RosterRecoveryOverlay.Portrait
			assert_not_null(icon)
			assert_eq(icon.mouse_filter, Control.MOUSE_FILTER_IGNORE)
			assert_eq(icon._player, panel._player_for(box.roster_kind, box.roster_index))
	var reserve: Player = scene.game.get_bench_roster()[0]
	panel._on_player_box_drop("bench", 0, "starter", 0)
	assert_eq(scene.game.roster[0], reserve)
	var updated := panel._active_rows.get_child(0).find_child("PlayerPortrait", true, false)
	assert_eq(updated.get("_player"), reserve)
	panel._continue_button.pressed.emit()
	assert_false(panel.is_open)
	assert_eq(home.position, huddle)
	scene._intermission_tween.custom_step(0.45)
	assert_false(scene._coach_can_act())
	assert_true(scene._break_whistle.visible)
	assert_ne(home.position, huddle)
	assert_ne(home.position, start)
	scene._intermission_tween.custom_step(1.0)
	assert_true(scene._coach_can_act())
	assert_eq(home.position, start)
	assert_eq(away.position, away_start)
	assert_eq(court.ball.handler, home)
