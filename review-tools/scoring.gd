extends SceneTree

const HANDOFF: Play = preload("res://resources/plays/dribble_handoff.tres")


func _initialize() -> void:
	verify.call_deferred()


func require(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition


func verify() -> void:
	var destination := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1152, 648)
	var scene: Variant = (load("res://scenes/full_court_match.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.5).timeout
	var game: GameState = scene.game
	var original: Player = game.ball_handler
	game._hand.assign([HANDOFF])
	var handoff: GameState.CallOffer
	for offer in game.get_legal_call_offers():
		if offer.play == HANDOFF and offer.participant != original:
			handoff = offer
			break
	if not require(handoff != null, "Expected a legal handoff to a different handler"):
		return
	scene._on_play_committed(handoff)
	for frame in 260:
		await process_frame
		if not scene._playback_locked:
			break
	if not require(game.ball_handler == handoff.participant and not scene._playback_locked,
			"Handoff did not transfer the ball or finish playback"):
		return
	var clipboard: Variant = scene.get_node("%Clipboard")
	clipboard._set_open(true, false)
	var ids: Array[StringName] = [&"mid_range_pullup", &"isolation_drive"]
	for play_id in ids:
		var group_index := -1
		for index in clipboard._groups.size():
			var offer: GameState.CallOffer = clipboard._groups[index][0]
			if offer.play.id == play_id and offer.participant == game.ball_handler:
				group_index = index
				break
		if not require(group_index >= 0, "Missing shooting option after handoff: " + String(play_id)):
			return
		(clipboard._buttons[group_index] as Button).pressed.emit()
		await create_timer(0.4).timeout
		var title := clipboard._buttons[group_index].get_node("Title") as Label
		var text_width := title.get_theme_font("font").get_string_size(title.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
		if not require(text_width <= title.size.x and
				"once this possession" not in clipboard._detail.text, "Card title or repeatable copy is wrong"):
			return
		await RenderingServer.frame_post_draw
		var rendered := root.get_texture().get_image()
		if not require(not clipboard._submit.disabled and rendered.save_png(
				destination.path_join(String(play_id) + ".png")) == OK, "Could not capture callable option"):
			return
		print("%s: %s, chance %d%%" % [play_id, scene._picker_label(game.ball_handler),
			clipboard._offer.make_percentage])
	quit()
