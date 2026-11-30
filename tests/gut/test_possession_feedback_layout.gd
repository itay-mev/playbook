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
	var shooter: OptionButton = main.get_node("%Shooter")
	var feedback: Label = main.get_node("%Feedback")
	var game: GameState = main.game
	assert_eq(game.hand[0].id, &"pick_and_roll")
	call_play.pressed.emit()
	var animation := court._sequence_tween
	animation.pause()
	animation.custom_step(5.0)
	assert_eq(feedback.text, "Pick and Roll set up the offense.")

	assert_eq(game.hand[0].id, &"kick_out_three")
	shooter.select(shooter.get_item_index(Player.Position.SG))
	shooter.item_selected.emit(shooter.selected)
	call_play.pressed.emit()
	await wait_process_frames(3)

	assert_eq(game.possession_number, 2)
	assert_eq(feedback.text, "SG made Kick-Out Three for 3 points. Opponent scored 2 points.")
	assert_eq(feedback.get_line_count(), 2)
	assert_eq(feedback.get_visible_line_count(), 2)
	var bounds := feedback.get_global_rect()
	var viewport_rect := viewport.get_visible_rect()
	assert_true(viewport_rect.encloses(bounds), "%s should fit in %s" % [bounds, viewport_rect])
