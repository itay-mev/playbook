extends GutTest


func test_kick_out_and_opponent_answer_fit_after_wrapping() -> void:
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
	var receiver_name := "Alexandria Montgomery"
	game.roster[Player.Position.SG].display_name = receiver_name
	assert_eq(game.hand[0].id, &"pick_and_roll")
	call_play.pressed.emit()
	var animation := court._sequence_tween
	animation.pause()
	animation.custom_step(5.0)
	assert_eq(feedback.text, "C #45 sets a screen for PG #4.")

	assert_eq(game.hand[0].id, &"kick_out_three")
	receiver.select(receiver.get_item_index(Player.Position.SG))
	receiver.item_selected.emit(receiver.selected)
	call_play.pressed.emit()
	var shot := court._sequence_tween
	shot.pause()
	shot.custom_step(5.0)
	await wait_process_frames(3)

	assert_eq(game.possession_number, 2)
	assert_eq(
		feedback.text,
		"%s #12 made Kick-Out Three for 3 points. Opponent scored 2 points." % receiver_name,
	)
	assert_eq(feedback.get_line_count(), 2)
	assert_eq(feedback.get_visible_line_count(), 2)
	var bounds := feedback.get_global_rect()
	var viewport_rect := viewport.get_visible_rect()
	assert_true(viewport_rect.encloses(bounds), "%s should fit in %s" % [bounds, viewport_rect])
