extends SceneTree

const Match := preload("res://scenes/full_court_match.tscn")
const MatchView := preload("res://scripts/full_court_match.gd")

var output := ""
var failure := false


func _initialize() -> void:
	verify.call_deferred()


func verify() -> void:
	output = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1152, 648)
	var scene := Match.instantiate() as MatchView
	root.add_child(scene)
	current_scene = scene
	scene._start_game(19)
	var game := scene.game
	var passer := game.ball_handler
	passer.traits.append(TraitRules.find_trait(&"showman"))
	var card := SpecialPlayCatalog.find_play(&"highlight_reel").duplicate() as Play
	card.make_chance = 1.0
	game._hand.assign([card])
	scene._refresh()
	var clipboard := scene._clipboard
	clipboard._set_open(true, false)
	await create_timer(0.4).timeout
	var offer := clipboard._offer
	if not check(offer != null and offer.play == card and offer.special_variant == &"alley_oop"
			and offer.preview.passer == passer and offer.preview.receiver != passer
			and clipboard._variant.item_count == 2 and not clipboard._submit.disabled,
			"Alley-oop is the default and No-look is available for the same receiver"):
		quit(1)
		return
	await capture(scene, "highlight_reel_clipboard")
	var passer_marker := scene._court_player(passer, GameState.Side.PLAYER)
	var receiver := scene._court_player(offer.preview.receiver, GameState.Side.PLAYER)
	clipboard._commit()
	var captured := {}
	var orders: Array[int] = []
	for frame in 260:
		await process_frame
		var event := scene._playing_event
		if event == null or event.play != card:
			break
		var tween := scene._court._sequence_tween
		if tween == null or not tween.is_valid():
			continue
		tween.pause()
		tween.custom_step(0.025)
		if scene._playing_event != event:
			continue
		var ball := scene._court.ball
		var label := ""
		match event.kind:
			GameState.EventKind.PASS:
				if ball.handler == null and ball.presentation_height > CourtBall.HAND_HEIGHT + 11.0 \
					and ball.global_position.distance_to(receiver.ball_position()) \
					< ball.global_position.distance_to(passer_marker.ball_position()) * 0.8:
					label = "lob"
			GameState.EventKind.CATCH:
				if ball.handler == receiver:
					label = "catch"
			GameState.EventKind.SHOT_MADE:
				if receiver.dunk_pose == &"two_hand" and is_equal_approx(ball.presentation_height, CourtBall.RIM_HEIGHT):
					label = "dunk"
		if not label.is_empty() and not captured.has(label):
			captured[label] = true
			orders.append(event.kind)
			await capture(scene, "highlight_reel_" + label)
		if captured.size() == 3:
			break
	check(orders == [GameState.EventKind.PASS, GameState.EventKind.CATCH, GameState.EventKind.SHOT_MADE],
		"Observed lob above standard pass height, a catch by the receiver, and the two-hand make in order")
	scene._court.cancel_playback()
	quit(1 if failure else 0)


func capture(scene: MatchView, label: String) -> void:
	scene._arena.update_projection()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(output.path_join(label + ".png")) == OK, "Saved " + label)


func check(result: bool, description: String) -> bool:
	print(("PASS " if result else "FAIL ") + description)
	failure = failure or not result
	return result
