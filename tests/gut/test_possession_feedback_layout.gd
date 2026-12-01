extends GutTest


func test_coach_hands_off_from_the_rebounder_and_court_keeps_pg_as_handler() -> void:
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
	assert_string_contains(main.get_node("%Feedback").text, "SG #12 hands off to PG #4.")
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
	# Use a player's full name to exercise wrapping in the court feedback column.
	var receiver_name := "Alexandria Montgomery Alonzo-Hernandez"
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
