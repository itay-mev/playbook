extends GutTest


func test_final_rebounder_stays_in_front_without_the_ball_until_restart() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	viewport.add_child(main)
	await wait_process_frames(3)

	var court: CourtView = main.get_node("%Court")
	var rebounder := court.get_player(&"PG")
	var away_guard := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var home_center := court.get_player(&"C")
	var opening_positions := court.formation_positions(rebounder)
	var opening_game: GameState = main.game
	var drive := (load("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	drive.make_chance = 0.0
	var away_deck := Deck.new()
	away_deck.plays = [drive]
	var game := GameState.new(opening_game.roster, Deck.new(), 1, 0,
		away_deck, opening_game.opponent_roster, false)
	game.player_score = 3
	game.opponent_score = 9
	main.game = game
	main._bind_replay_rosters()

	main.get_node("%EndPossession").pressed.emit()
	_advance_court(court) # Turnover
	_advance_court(court) # Away formation
	var catch_position := CourtView.MISSED_SHOT_BOUNCE - rebounder.ball_offset
	home_center.position = catch_position
	away_guard.position = catch_position # The shooter also drives into the rebound area.
	_advance_court(court) # Miss
	_advance_court(court, 0.4) # Catch before the buzzer
	assert_eq(court.ball.handler, rebounder)
	assert_true(rebounder.has_ball)
	# The rebounder's position comes back through the court's 0.77 scale
	# transform (to_local divides by it), so exact float equality is one
	# ULP too strict: a layout change in another font can flip the
	# rounding. A hundredth of a pixel is far below visible; the point is
	# the rebounder is at the catch spot, not a pixel away.
	assert_lt(rebounder.position.distance_to(catch_position), 0.01,
		"The rebounder must end at the catch position.")
	_advance_court(court) # Buzzer begins
	_advance_court(court) # Result appears

	assert_true(main.get_node("%Result").visible)
	assert_string_contains(main.get_node("%Feedback").text, "PG #4 grabbed the rebound.")
	assert_lt(away_guard.position.distance_to(rebounder.position), CourtPlayer.MARKER_RADIUS)
	assert_lt(home_center.position.distance_to(rebounder.position), CourtPlayer.MARKER_RADIUS)
	assert_gt(rebounder.z_index, away_guard.z_index)
	assert_gt(rebounder.z_index, home_center.z_index)
	assert_false(rebounder.has_ball)
	assert_null(court.ball.handler)
	assert_null(game.ball_handler)

	main.get_node("%Restart").pressed.emit()
	assert_null(court._final_rebounder)
	assert_false(main.get_node("%Result").visible)
	assert_eq(main.game.possession_number, 1)
	assert_eq(court.ball.handler, rebounder)
	assert_true(rebounder.has_ball)
	for player in opening_positions:
		assert_eq(player.position, opening_positions[player])


func _advance_court(court: CourtView, seconds: float = 5.0) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)


func test_coach_passes_from_the_rebounder_and_court_keeps_pg_as_handler() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	viewport.add_child(main)
	await wait_process_frames(3)

	var court: CourtView = main.get_node("%Court")
	var handoff: Button = main.get_node("%PGHandoff")
	var game: GameState = main.game
	assert_true(handoff.disabled)
	assert_eq(handoff.tooltip_text, "The PG already has the ball.")
	var starting_positions := court.formation_positions(court.get_player(&"PG"))

	var wing := game.roster[Player.Position.SG]
	var miss := Play.new()
	miss.make_chance = 0.0
	game.resolve_end_possession()
	game._hand.assign([miss])
	var opponent := game.opponent_roster[Player.Position.PG]
	main._start_playback(game.resolve_call(0, opponent, null, wing).events, 0)
	for beat in range(3):
		var playback := court._sequence_tween
		playback.pause()
		playback.custom_step(5.0)

	assert_eq(court.ball.handler, court.get_player(&"SG"))
	assert_eq(court.ball.handler.position, CourtView.TRANSITION_START)
	assert_eq(court.get_player(&"PG").position, starting_positions[court.get_player(&"SG")])
	assert_false(handoff.disabled)
	assert_string_contains(handoff.tooltip_text, "1 Play Call")
	handoff.pressed.emit()
	assert_string_contains(main.get_node("%Feedback").text, "SG #12 passes to PG #4.")
	assert_true(handoff.disabled)
	assert_eq(court.ball.handler, court.get_player(&"SG"))
	assert_eq(game.ball_handler, game.roster[Player.Position.PG])
	var exchange := court._sequence_tween
	exchange.pause()
	exchange.custom_step(5.0)
	assert_eq(court.ball.handler, court.get_player(&"PG"))
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION - 1)
	var occupied: Array[Vector2] = []
	for player in starting_positions:
		assert_eq(player.position, starting_positions[player])
		assert_false(player.position in occupied, "%s shares a formation spot" % player.name)
		occupied.append(player.position)
	assert_string_contains(main.get_node("%Feedback").text, "PG #4 resets the offense.")
	assert_eq(handoff.tooltip_text, "The PG already has the ball.")


func test_kick_out_feedback_wraps_and_the_opponent_runs_a_post_finish() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	viewport.add_child(main)
	await wait_process_frames(3)

	var call_play: Button = main.get_node("%CallPlay")
	var court: CourtView = main.get_node("%Court")
	var receiver: OptionButton = main.get_node("%Participant")
	var feedback: Label = main.get_node("%Feedback")
	var game: GameState = main.game
	# Keep this presentation flow's known make/miss sequence independent of fatigue tuning.
	for player: Player in game.roster + game.opponent_roster:
		player.stats.stamina = PlayerStats.NEUTRAL
	# Use a player's full name to exercise wrapping in the court feedback column.
	# The name is deliberately very long: VT323 is narrower than the old
	# default font, so the previous 38-character name fit on one line and
	# never wrapped; this one wraps to exactly two lines.
	var receiver_name := "Alexandria Montgomery Alonzo-Hernandez-Washington-Smith-Jones the Third"
	assert_eq(game.hand[0].id, &"pick_and_roll")
	call_play.pressed.emit()
	var animation := court._sequence_tween
	animation.pause()
	animation.custom_step(5.0)
	assert_eq(feedback.text, "C #45 sets a screen for PG #4.")

	assert_eq(game.hand[0].id, &"kick_out_three")
	game.roster[Player.Position.SG].display_name = receiver_name
	receiver.select(receiver.get_item_index(Player.Position.SG))
	receiver.item_selected.emit(receiver.selected)
	call_play.pressed.emit()
	var shot := court._sequence_tween
	shot.pause()
	shot.custom_step(1.65)
	await wait_process_frames(3)

	assert_eq(
		feedback.text,
		"%s #12 made Kick-Out Three for 3 points." % receiver_name,
	)
	assert_eq(feedback.get_line_count(), 2)
	assert_eq(feedback.get_visible_line_count(), 2)
	var bounds := feedback.get_global_rect()
	var viewport_rect := viewport.get_visible_rect()
	assert_true(viewport_rect.encloses(bounds), "%s should fit in %s" % [bounds, viewport_rect])

	shot.custom_step(5.0)
	var handoff := court._sequence_tween
	handoff.pause()
	handoff.custom_step(5.0)
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	assert_eq(court.ball.handler, away_pg)
	assert_string_contains(feedback.text, "Opponent PG #3 passes to Opponent PF #32")
	var entry := court._sequence_tween
	entry.pause()
	entry.custom_step(5.0)
	assert_eq(court.ball.handler, court.get_player(&"PF", CourtPlayer.Team.AWAY))
	assert_string_contains(feedback.text, "Opponent PF #32 runs Baseline Reverse")
	var away_shot := court._sequence_tween
	away_shot.pause()
	away_shot.custom_step(5.0)
	assert_string_contains(feedback.text, "Opponent PF #32 made Baseline Reverse")
	assert_eq(game.possession_number, 2)
	assert_true(main.get_node("%EndPossession").disabled)
	var home_handoff := court._sequence_tween
	home_handoff.pause()
	home_handoff.custom_step(5.0)
	assert_eq(court.ball.handler, court.get_player(&"PG"))
	assert_false(main.get_node("%EndPossession").disabled)
