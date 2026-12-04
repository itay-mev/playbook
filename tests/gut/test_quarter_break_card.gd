extends GutTest
## Quarter-break + timeout polish (#162): the End of Qn card, the mini-profile
## timeout huddle with visible recovery, and Esc / click-off dismissal.

const Match := preload("res://scenes/full_court_match.tscn")


func _player_at(position: Player.Position, display_name: String) -> Player:
	var player := Player.new()
	player.id = StringName("card_" + display_name.to_lower())
	player.display_name = display_name
	player.position = position
	player.stats = PlayerStats.for_position(position)
	return player


func test_end_of_quarter_card_shows_scoreless_quarter_then_continue_opens_panel() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var court: CourtView = match_scene.get_node("%Court")
	var card: EndOfQuarterCard = match_scene._quarter_card
	var panel: RosterPanel = match_scene._roster_panel
	game.player_score = 2
	_neuter_opponent_scoring(game)

	_drive_quarter(match_scene, court)
	assert_true(card.is_open, "The End of Qn card opens at the quarter break.")
	assert_eq((card.get_node("Card/Frame/Title") as Label).text, "End of Q1")
	assert_eq((card.get_node("Card/Frame/Score") as Label).text, "%d  –  %d" % [game.player_score, game.opponent_score])
	assert_eq((card.get_node("Card/Frame/TopScorer") as Label).text, "No scoring this quarter")
	assert_false((card.get_node("Card/Frame/Run") as Label).visible)
	assert_false(panel.is_open, "The roster panel waits behind the card.")
	assert_false(match_scene._coach_can_act(), "No coaching while the card is open.")

	card.continue_requested.emit()
	assert_false(card.is_open)
	assert_true(panel.is_open)
	assert_eq(panel._title_label.text, "Quarter break · Roster")
	match_scene.continue_after_quarter_break()
	assert_false(panel.is_open)
	assert_true(match_scene._coach_can_act())


func test_end_of_quarter_card_is_centred_on_the_viewport() -> void:
	# Regression: the card used to render centred on the window origin
	# (a cream fragment with the right half of "Continue" at the top-left
	# corner) because its centre preset was set before it had a parent.
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var court: CourtView = match_scene.get_node("%Court")
	var card: EndOfQuarterCard = match_scene._quarter_card
	_neuter_opponent_scoring(game)

	_drive_quarter(match_scene, court)
	assert_true(card.is_open)
	var viewport_size := card.get_viewport_rect().size
	var card_rect := (card.get_node("Card") as PanelContainer).get_global_rect()
	assert_almost_eq(card_rect.get_center().x, viewport_size.x * 0.5, 2.0, "Card is centred horizontally.")
	assert_almost_eq(card_rect.get_center().y, viewport_size.y * 0.5, 2.0, "Card is centred vertically.")
	assert_true(card_rect.position.x >= 0.0 and card_rect.position.y >= 0.0, "Card is fully on screen.")
	assert_true(card_rect.end.x <= viewport_size.x and card_rect.end.y <= viewport_size.y, "Card does not run off screen.")
	var backdrop_rect := (card.get_node("CardBackdrop") as ColorRect).get_global_rect()
	assert_almost_eq(backdrop_rect.size.x, viewport_size.x, 2.0, "Backdrop covers the screen width.")
	assert_almost_eq(backdrop_rect.size.y, viewport_size.y, 2.0, "Backdrop covers the screen height.")


func test_end_of_quarter_card_shows_top_scorer_and_run() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var court: CourtView = match_scene.get_node("%Court")
	var card: EndOfQuarterCard = match_scene._quarter_card
	var guard := game.roster[Player.Position.PG]
	var away := game.opponent_roster[Player.Position.SG]
	game.player_score = 15
	game.opponent_score = 2
	_neuter_opponent_scoring(game)
	# Q11 shape: the away basket lands mid-run, so the stretch reads 15-2.
	game._scoring_log.append({"quarter": 1, "side": GameState.Side.PLAYER, "shooter": guard, "points": 3})
	game._scoring_log.append({"quarter": 1, "side": GameState.Side.OPPONENT, "shooter": away, "points": 2})
	for _made: int in range(4):
		game._scoring_log.append({"quarter": 1, "side": GameState.Side.PLAYER, "shooter": guard, "points": 3})

	_drive_quarter(match_scene, court)
	assert_true(card.is_open)
	assert_eq((card.get_node("Card/Frame/Title") as Label).text, "End of Q1")
	assert_string_contains((card.get_node("Card/Frame/TopScorer") as Label).text, "PG")
	assert_string_contains((card.get_node("Card/Frame/TopScorer") as Label).text, "15 pts")
	var run_label := card.get_node("Card/Frame/Run") as Label
	assert_true(run_label.visible)
	assert_string_contains(run_label.text, "15-2 run")


func test_escape_on_quarter_card_continues_to_roster_panel() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var court: CourtView = match_scene.get_node("%Court")
	var card: EndOfQuarterCard = match_scene._quarter_card
	var panel: RosterPanel = match_scene._roster_panel
	match_scene.game.player_score = 2
	_neuter_opponent_scoring(match_scene.game)

	_drive_quarter(match_scene, court)
	assert_true(card.is_open)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape)
	await wait_process_frames(1)
	assert_false(card.is_open, "Escape dismisses the card.")
	assert_true(panel.is_open, "Escape on the card continues to the roster panel.")
	assert_false(match_scene.get_node("%Pause").is_open(), "Escape did not open pause instead.")


func test_timeout_panel_shows_mini_profiles_with_recovery_badges() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var game: GameState = match_scene.game
	var panel: RosterPanel = match_scene._roster_panel
	for starter: Player in game.roster:
		game._player_conditions[starter].exhaustion = 3
	var reserve := game.get_bench_roster()[0]
	game._bench_conditions[reserve].exhaustion = 2

	match_scene._on_timeout_pressed()
	assert_true(panel.is_open)
	assert_eq(panel._title_label.text, "Timeout · Roster")
	var starters: HFlowContainer = panel.get_node("Frame/ContentScroll/Content/StarterBoxes")
	assert_eq(starters.get_child_count(), 5)
	var recovered := game.get_last_timeout_recovery()
	for index in game.roster.size():
		var player := game.roster[index]
		var box := starters.get_child(index) as RosterPanel.PlayerBox
		var profile := box.get_node("Profile")
		assert_not_null(profile.get_node("Top/Portrait"), "Starter %d has a face." % index)
		var name_label := profile.get_node("Top/Identity/Name") as Label
		assert_eq(name_label.text, player.display_name)
		assert_string_contains((profile.get_node("Top/Identity/PositionOverall") as Label).text, "OVR")
		assert_eq((profile.get_node("Top/Identity/Ability") as Label).text, RosterPanel.ability_name(player))
		assert_not_null(profile.get_node("HeatRow/Pips"))
		assert_not_null(profile.get_node("ExhRow/Pips"))
		var badge := profile.get_node("ExhRow/RecoveryBadge") as Label
		if int(recovered.get(player, 0)) > 0:
			assert_true(badge.visible, "%s recovered, badge shows." % player.display_name)
			assert_eq(badge.text, "-1 EXH")
		else:
			assert_false(badge.visible, "%s did not recover, no badge." % player.display_name)
	var bench: HFlowContainer = panel.get_node("Frame/ContentScroll/Content/BenchScroll/BenchBoxes")
	assert_string_contains((bench.get_child(0) as RosterPanel.PlayerBox).text, "-1 EXH")

	# The exhaustion pips tick down to the post-recovery value.
	await get_tree().create_timer(0.5).timeout
	for index in game.roster.size():
		var player := game.roster[index]
		var pips: RosterPanel.PipRow = starters.get_child(index).get_node("Profile/ExhRow/Pips")
		assert_eq(pips.filled, game.get_player_exhaustion(player))
	match_scene.continue_after_timeout()


func test_escape_dismisses_timeout_panel_through_continue() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var panel: RosterPanel = match_scene._roster_panel
	match_scene._on_timeout_pressed()
	assert_true(panel.is_open)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape)
	await wait_process_frames(1)
	assert_false(panel.is_open, "Escape dismisses the timeout panel.")
	assert_false(match_scene.team_roster.substitution_window_open)
	assert_false(match_scene.get_node("%Pause").is_open(), "Escape did not open pause instead.")
	assert_eq((match_scene.get_node("%TimeoutButton") as Button).text, "Timeout (0 left)")


func test_clicking_backdrop_continues_quarter_break() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var match_scene := Match.instantiate()
	viewport.add_child(match_scene)
	await wait_process_frames(3)
	var panel: RosterPanel = match_scene._roster_panel
	match_scene._enter_quarter_break()
	assert_true(panel.is_open)
	_push_mouse_click_at(viewport, Vector2(10, 10))
	await wait_process_frames(1)
	assert_false(panel.is_open, "Clicking outside the panel continues the break.")
	assert_false(match_scene.team_roster.substitution_window_open)


func test_quarter_break_panel_is_opaque_cream_in_the_card_language() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	match_scene._enter_quarter_break()
	var panel: RosterPanel = match_scene._roster_panel
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(style.bg_color, PlaybookTheme.PAPER)
	assert_eq(style.border_color, PlaybookTheme.INK)
	assert_eq(style.border_width_left, PlaybookTheme.OUTLINE_THICK)
	var card_style := (match_scene._quarter_card.get_node("Card") as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(card_style.bg_color, PlaybookTheme.PAPER)
	assert_eq(card_style.border_color, PlaybookTheme.INK)


func _neuter_opponent_scoring(game: GameState) -> void:
	# Every opponent possession draws one 0%-make drive, so the driven
	# quarter stays scoreless for the away side (no fouls in standalone).
	var drive := (load("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	drive.make_chance = 0.0
	game._draw_piles[GameState.Side.OPPONENT] = [drive]
	game._discard_piles[GameState.Side.OPPONENT] = []


func _drive_quarter(match_scene: Node, court: CourtView) -> void:
	for _possession: int in match_scene.game.possessions_per_side_per_quarter:
		_force_no_legal_player_calls(match_scene)
		_finish_playback(court)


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


func _push_mouse_click_at(viewport: Viewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	viewport.push_input(click, true)
	click = click.duplicate() as InputEventMouseButton
	click.pressed = false
	viewport.push_input(click, true)
