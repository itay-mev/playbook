extends SceneTree

const Match := preload("res://scenes/full_court_match.tscn")
const FullCourtMatch := preload("res://scripts/full_court_match.gd")

var output := ""
var fails := 0

func _initialize() -> void:
	verify.call_deferred()


func verify() -> void:
	output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1152, 648)
	await render_finish("windmill", load("res://resources/plays/fast_break.tres") as Play)
	await render_finish("tomahawk", SpecialPlayCatalog.find_play(&"poster_attempt"))
	quit(0 if fails == 0 else 1)


func render_finish(style: String, play: Play) -> void:
	var scene := Match.instantiate() as FullCourtMatch
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var game: GameState = scene.game
	var shooter := game.roster[Player.Position.SF]
	var defender := game.opponent_roster[Player.Position.SF]
	var marker := scene._court_player(shooter, GameState.Side.PLAYER)
	scene._bind_replay_rosters()
	scene._court.reset_formation(marker)
	var shot := GameState.PossessionEvent.new()
	shot.kind = GameState.EventKind.SHOT_MADE
	shot.actor = shooter
	shot.shooter = shooter
	shot.ball_handler = shooter
	shot.defender = defender
	shot.play = play
	shot.play_id = play.id
	shot.points = 2
	var events: Array[GameState.PossessionEvent] = []
	if play.special_effect == &"poster_attempt":
		var setup := GameState.PossessionEvent.new()
		setup.kind = GameState.EventKind.SPECIAL_SETUP
		setup.actor = shooter
		setup.ball_handler = shooter
		setup.play = play
		setup.play_id = play.id
		events.append(setup)
	events.append(shot)
	scene._start_playback(events, 0)
	var captured := {}
	var shot_elapsed := 0.0
	var has_hung := false
	for index: int in range(230):
		if captured.has("landing"):
			break
		await process_frame
		if scene._playing_event == shot:
			shot_elapsed += 0.027
			if marker.dunk_pose == StringName(style):
				var progress := marker.dunk_progress
				if progress >= 0.18 and progress < 0.55 and not captured.has("rise"):
					await save_frame(scene, style + "-rise.png")
					captured["rise"] = true
				if progress >= 0.55 and progress < 0.92 and not captured.has("sweep"):
					await save_frame(scene, style + "-sweep.png")
					captured["sweep"] = true
				if is_equal_approx(progress, 1.0) and not has_hung:
					var expected_rim := scene._court.to_global(
						scene._court._at_attack_end(CourtView.HOOP))
					check(scene._court.ball.global_position.distance_to(
						expected_rim) < 0.1 and
						is_equal_approx(scene._court.ball.presentation_height, CourtBall.RIM_HEIGHT),
						style + " reaches the rim at rim height")
					await save_frame(scene, style + "-rim.png")
					captured["rim"] = true
					has_hung = true
			elif shot_elapsed >= 0.16 and not captured.has("approach"):
				await save_frame(scene, style + "-approach.png")
				captured["approach"] = true
		var animation := scene._court._sequence_tween
		if animation != null and animation.is_valid():
			animation.pause()
			animation.custom_step(0.027)
		if has_hung and not captured.has("landing") and marker.dunk_pose.is_empty():
			check(is_zero_approx(marker.presentation_height), style + " resets its lift on landing")
			await save_frame(scene, style + "-landing.png")
			captured["landing"] = true
	check(captured.size() == 5, style + " captured approach, rise, sweep, rim, landing: " + str(captured.keys()))
	scene._court.cancel_playback()
	scene.queue_free()
	await process_frame


func save_frame(scene: FullCourtMatch, label: String) -> void:
	scene._arena.update_projection()
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png(output.path_join(label)) == OK, label)


func check(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ") + label)
	if not result:
		fails += 1
