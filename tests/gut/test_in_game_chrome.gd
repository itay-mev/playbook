extends GutTest
## In-game chrome (#159): broadcast scoreboard bug, last-play-result ticker,
## possession pips, roster button, clipboard slide.

const Match := preload("res://scenes/full_court_match.tscn")
const LedScore := preload("res://scripts/presentation/led_score.gd")
const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action


func test_scoreboard_is_a_black_led_panel_with_the_read_inside_and_ticker_below() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var scoreboard: PanelContainer = match_scene.get_node("%Scoreboard")
	var style := scoreboard.get_theme_stylebox("panel") as StyleBoxTexture
	assert_not_null(style)
	if style == null:
		return
	assert_eq(style.texture.get_size(), Vector2(368, 116))
	var panel_art := style.texture.get_image()
	assert_eq(panel_art.get_pixel(80, 50), Color.BLACK, "The lamps sit on opaque black.")
	assert_eq(panel_art.get_pixel(2, 50).to_html(), PlaybookTheme.INK.to_html())
	assert_eq(style.get_margin(SIDE_LEFT), 10.0)
	assert_eq(style.get_margin(SIDE_BOTTOM), 3.0)
	for path in ["%Score", "%AwayScore"]:
		var score: Label = match_scene.get_node(path)
		assert_eq(score.get_script(), preload("res://scripts/presentation/led_score.gd"))
		assert_eq(score.text, "0")
		assert_eq(score.get_theme_color("font_color"), Color.TRANSPARENT)

	# "Set Offense" lives inside the scoreboard, not under it.
	var court_read: Label = match_scene.get_node("%CourtRead")
	assert_true(scoreboard.is_ancestor_of(court_read),
		"The court read is inside the scoreboard.")
	assert_string_contains(court_read.text, "Set Offense")
	assert_eq(court_read.get_theme_color("font_color"), PlaybookTheme.TEXT_ON_DARK)

	# The ticker sits under the scoreboard with its own space.
	var ticker: Label = match_scene.get_node("%Feedback")
	var live_read: Control = match_scene.get_node("%LiveRead")
	assert_false(scoreboard.is_ancestor_of(ticker))
	assert_true(live_read.get_global_rect().position.y >= scoreboard.get_global_rect().end.y,
		"The ticker starts below the scoreboard.")
	assert_false(scoreboard.get_global_rect().intersects(live_read.get_global_rect()),
		"Nothing overlaps the ticker.")

	# Quarter + possession pips, no "1 of 5" text.
	var quarter: Label = match_scene.get_node("%Possession")
	var pips: PossessionPips = match_scene.get_node("%PossessionPips")
	assert_null(match_scene.get_node_or_null("%BallLabel"))
	assert_eq(quarter.text, "Q1")
	assert_eq(pips.remaining, 5)
	assert_eq(pips.total, 5)
	assert_false("of" in quarter.text)


func test_led_score_atlas_has_ten_evenly_lit_digit_cells() -> void:
	var score := LedScore.new()
	add_child_autofree(score)
	assert_not_null(score._digits)
	if score._digits == null:
		return
	var atlas := score._digits.get_image()
	assert_eq(atlas.get_size(), Vector2i(240, 38))
	var lit_counts: Array[int] = []
	var lamp_colors: Dictionary[String, bool] = {}
	for digit in range(10):
		var lit := 0
		for y in range(38):
			for x in range(digit * 24, (digit + 1) * 24):
				var pixel := atlas.get_pixel(x, y)
				if pixel.a == 0.0 or pixel.r < 0.5:
					continue
				lamp_colors[pixel.to_html()] = true
				lit += 1
		lit_counts.append(lit)
	assert_eq(lamp_colors.keys(), ["ffdf29ff"], "Every lit lamp uses the same yellow.")
	assert_eq(lit_counts, [312, 104, 260, 260, 208, 260, 312, 156, 364, 312])


func test_score_change_pops_and_keeps_the_accessible_text() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var score: LedScore = match_scene.get_node("%Score")
	var away: LedScore = match_scene.get_node("%AwayScore")
	match_scene._update_score(13, 18)
	assert_eq(score.text, "13")
	assert_eq(away.text, "18")
	assert_gt(score.scale.x, 1.0)
	assert_gt(away.scale.x, 1.0)
	var pop := score._pop
	pop.pause()
	match_scene._update_score(13, 18)
	assert_eq(score._pop, pop, "Repeated refreshes leave the score pop alone.")
	pop.custom_step(0.2)
	assert_eq(score.scale, Vector2.ONE)


func test_missing_scoreboard_exports_keep_the_panel_and_a_readable_score() -> void:
	var score := LedScore.new("res://missing_led_digits.png")
	score.text = "18"
	add_child_autofree(score)
	assert_null(score._digits)
	assert_eq(score.get_theme_color("font_color"), LedScore.FALLBACK_COLOR)
	assert_eq(score.text, "18")
	var style := Match.instantiate()
	autofree(style)
	var panel := style._scoreboard_style("res://missing_scoreboard_panel.png") as StyleBoxFlat
	assert_not_null(panel)
	if panel != null:
		assert_eq(panel.bg_color, Color.BLACK)
		assert_eq(panel.get_margin(SIDE_LEFT), 10.0)
		assert_eq(panel.get_margin(SIDE_BOTTOM), 3.0)


func test_timeout_whistles_follow_each_team_through_a_quarter_change() -> void:
	var match_scene := Match.instantiate()
	match_scene.campaign_mode = true
	match_scene.campaign_coach_id = StringName(preload("res://scripts/coach_catalog.gd").GRINDER)
	add_child_autofree(match_scene)
	var home := match_scene.get_node("%HomeTimeouts")
	var away := match_scene.get_node("%AwayTimeouts")
	await wait_process_frames(2)
	var panel: Control = match_scene.get_node("%Scoreboard")
	var read: Label = match_scene.get_node("%CourtRead")
	for counter: Control in [home, away]:
		assert_gte(counter.get_global_rect().position.y, read.get_global_rect().end.y)
		assert_almost_eq(panel.get_global_rect().end.y - counter.get_global_rect().end.y,
			3.0, 1.0, "Timeout whistles sit against the scoreboard's bottom padding.")
	assert_almost_eq(home.get_global_rect().get_center().x,
		match_scene.get_node("%HomeLegend").get_global_rect().get_center().x, 1.0)
	assert_almost_eq(away.get_global_rect().get_center().x,
		match_scene.get_node("%AwayLegend").get_global_rect().get_center().x, 1.0)
	assert_eq(home.remaining, 2)
	assert_eq(away.remaining, 1)
	for left in [1, 0]:
		assert_true(match_scene.game.call_timeout())
		match_scene._refresh()
		assert_eq(home.remaining, left)
		assert_eq(away.remaining, 1)
	match_scene.game._remaining_possessions -= 2 * match_scene.game.possessions_per_side_per_quarter
	assert_eq(match_scene.game.quarter, 2)
	match_scene._refresh()
	assert_eq(home.remaining, 2)
	assert_eq(away.remaining, 1)


func test_possession_pips_count_down_as_possessions_are_used() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var pips: PossessionPips = match_scene.get_node("%PossessionPips")
	assert_eq(pips.remaining, 5)
	assert_eq(match_scene.get_node("%Possession").text, "Q1")

	match_scene._show_possession(1, 3, GameState.Side.PLAYER)
	assert_eq(pips.remaining, 3)
	assert_eq(pips.total, 5)
	match_scene._show_possession(1, 3, GameState.Side.OPPONENT)
	assert_eq(pips.remaining, 3)

	# Overtime quarters run 3 possessions a side (#134).
	match_scene._show_possession(5, 1, GameState.Side.PLAYER)
	assert_eq(match_scene.get_node("%Possession").text, "OT1")
	assert_eq(pips.total, 3)
	assert_eq(pips.remaining, 3)
	match_scene._show_possession(5, 3, GameState.Side.PLAYER)
	assert_eq(pips.remaining, 1)

	# A full played round moves the pips, not just direct calls.
	var court: CourtView = match_scene.get_node("%Court")
	_force_no_legal_player_calls(match_scene)
	_finish_playback(court)
	assert_eq(match_scene.game.possession_number, 2)
	assert_eq(pips.remaining, 4)


func test_ticker_shows_only_the_last_play_result() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var feedback: Label = match_scene.get_node("%Feedback")
	assert_true(match_scene.ticker_results_only)
	assert_eq(feedback.text, "")

	# A screen beat narrates nothing into the ticker.
	var event := GameState.PossessionEvent.new()
	event.kind = GameState.EventKind.SETUP_RESOLVED
	event.side = GameState.Side.OPPONENT
	match_scene._playing_event = event
	var screen := Timeline.Beat.new(Action.SCREEN, &"away_pg", 0.65)
	match_scene._on_beat_started(screen)
	assert_eq(feedback.text, "", "A screen is narration, not a play result.")

	# A made shot is a result: it reaches the ticker.
	var shot_event := GameState.PossessionEvent.new()
	shot_event.kind = GameState.EventKind.SHOT_MADE
	shot_event.side = GameState.Side.PLAYER
	shot_event.shooter = game.roster[Player.Position.PG]
	var play := Play.new()
	play.display_name = "Catch and Shoot"
	shot_event.play = play
	match_scene._playing_event = shot_event
	var shot := Timeline.Beat.new(Action.SHOT, &"home_pg", 0.85, {}, &"", Vector2.ZERO, 2)
	shot.shot_result = Timeline.ShotResult.MAKE
	shot.team = Timeline.Team.HOME
	shot.points = 2
	match_scene._on_shot_landed(shot)
	assert_string_contains(feedback.text, "made Catch and Shoot for 2 points.")

	# A real played possession ends on a result line, never narration.
	var court: CourtView = match_scene.get_node("%Court")
	var shooter := game.roster[Player.Position.PG]
	var make := Play.new()
	make.id = &"gut_chrome_shot"
	make.make_chance = 1.0
	game._hand.assign([make])
	var outcome := game.resolve_call(0, shooter)
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	match_scene._capture_score()
	match_scene._start_playback(outcome.events, 0)
	_finish_playback(court)
	var result_words := ["made", "missed", "turned the ball over", "committed a foul",
		"grabbed the rebound", "was blocked"]
	var saw_result := false
	for word in result_words:
		if word in feedback.text:
			saw_result = true
	assert_true(saw_result,
		"The ticker ends on a play result, not narration: %s" % feedback.text)
	assert_false("sets a screen" in feedback.text)
	assert_false("passes to" in feedback.text)
	assert_false("resets the offense" in feedback.text)


func test_roster_button_is_bottom_left_with_a_thick_ink_border() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var overlay: RosterRecoveryOverlay = match_scene._roster_recovery
	var button: Button = overlay.get_node("RosterBenchToggle")
	assert_true(button.visible)
	assert_eq(button.text, "Roster")
	var rect := button.get_global_rect()
	assert_lt(rect.position.x, 32.0, "The Roster button sits bottom-left.")
	assert_gt(rect.end.y, 648.0 - 80.0)
	var style := button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(style.border_color, PlaybookTheme.INK)
	assert_eq(style.border_width_left, PlaybookTheme.OUTLINE_THICK)
	button.pressed.emit()
	assert_true(overlay.is_open(), "The Roster button opens the roster.")
	overlay._close_modal()


func test_clipboard_slide_is_within_the_guide_and_click_off_closes_it() -> void:
	assert_gte(PlaybookTheme.SLIDE_DURATION, 0.15, "Slides run 150–250ms.")
	assert_lte(PlaybookTheme.SLIDE_DURATION, 0.25)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var tab: Button = match_scene.get_node("%ClipboardTab")
	var clipboard: Control = match_scene.get_node("%Clipboard")
	tab.pressed.emit()
	assert_true(match_scene.get_node("%Sheet").visible)
	var slide: Tween = match_scene._clipboard._slide
	slide.pause()
	slide.custom_step(PlaybookTheme.SLIDE_DURATION + 0.01)
	await wait_process_frames(2)
	# Click-off (top-left corner, clear of the clipboard) closes the drawer.
	# The close slide takes 0.23s and hides the sheet when it lands.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(30, 30)
	viewport.push_input(click)
	await wait_seconds(0.4)
	assert_false(match_scene.get_node("%Sheet").visible,
		"A click outside the clipboard closes it.")
	assert_true(clipboard.visible, "The clipboard stays available after closing.")


func _force_no_legal_player_calls(match_scene: Node) -> void:
	var game: GameState = match_scene.game
	game._hand.clear()
	game._possession_participants.assign(game.roster)
	game._play_calls = 0
	match_scene._refresh()
	match_scene._resolve_empty_player_possession()


func _step(court: CourtView, seconds: float = 5.0) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		_step(court)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")
