extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Action := Timeline.Action
const COURT := preload("res://scenes/court.tscn")
const FULL_COURT_MATCH := preload("res://scenes/full_court_match.tscn")
const FullCourtMatchScript := preload("res://scripts/full_court_match.gd")
const CameraProjection := preload("res://scripts/full_court_projection.gd")
const PLAY_DIRECTORY := "res://resources/plays/"
const ALLEY_OOP: Play = preload("res://resources/plays/alley_oop.tres")
const BACKDOOR_CUT: Play = preload("res://resources/plays/backdoor_cut.tres")

## Audit (#155): a regular play's resolution animation must read as the
## points it awards. A two-point shot taken from the perimeter reads as a
## three, so alley_oop and backdoor_cut resolve with a presentation-only
## drive to the rim. `shot_motion` is presentation only: `motion` (which feeds
## drive fouls, drive skills, and turnover protection) stays NONE.


func test_alley_oop_and_backdoor_cut_carry_a_presentation_shot_motion() -> void:
	for play: Play in [ALLEY_OOP, BACKDOOR_CUT]:
		assert_eq(play.points, 2, "%s must still award 2 points." % play.id)
		assert_eq(play.shot_motion, Play.Motion.DRIVE,
			"%s must resolve as a drive finish so its 2 points read as a 2." % play.id)
		assert_eq(play.motion, Play.Motion.NONE,
			"%s must not become a drive for the rules; shot_motion is presentation only." % play.id)


func test_other_regular_shot_plays_read_as_the_points_they_award() -> void:
	# Every regular play that resolves a shot must read as its point value:
	# a 2-pointer needs a drive-ish finish (a motion, the drive tag the
	# court falls back on, or a presentation shot_motion); a 3-pointer
	# stays on the perimeter, so it needs no shot motion. Setup plays
	# (resolution != SHOT) resolve no shot and are out of this audit.
	for filename in ResourceLoader.list_directory(PLAY_DIRECTORY):
		if not filename.ends_with(".tres"):
			continue
		var play := load(PLAY_DIRECTORY + filename) as Play
		assert_not_null(play, filename)
		if play == null or play.resolution != Play.Resolution.SHOT:
			continue
		if play.points == 2:
			assert_true(play.motion != Play.Motion.NONE
				or play.shot_motion != Play.Motion.NONE
				or &"drive" in play.tags,
				"%s is a 2-pointer with no drive finish; it would read as a three." % play.id)
		else:
			assert_eq(play.shot_motion, Play.Motion.NONE,
				"%s is a %d-pointer from the perimeter; it needs no shot motion." % [play.id, play.points])


func test_alley_oop_and_backdoor_cut_shot_beats_drive_shooter_to_the_rim() -> void:
	for play: Play in [ALLEY_OOP, BACKDOOR_CUT]:
		var court: CourtView = await _court()
		var markers := _markers(court)
		var shooter: CourtPlayer = court.get_player(&"SG")
		var beat := _shot_beat(play)
		court.play_replay([beat], play.id, markers, play, null)
		var animation := court._sequence_tween
		assert_not_null(animation)
		animation.custom_step(0.85)
		assert_eq(shooter.position, CourtView.DRIVE_FINISH,
			"%s must finish at the rim, not shoot from the perimeter." % play.id)


func test_alley_oop_uses_two_hand_dunk_and_backdoor_cut_remains_a_drive_finish() -> void:
	var alley_court: CourtView = await _court()
	var alley_shooter := alley_court.get_player(&"SG")
	alley_court.play_replay([_shot_beat(ALLEY_OOP)], ALLEY_OOP.id,
		_markers(alley_court), ALLEY_OOP, null)
	alley_court._sequence_tween.custom_step(0.60)
	assert_eq(alley_shooter.dunk_pose, &"two_hand",
		"The regular Alley-Oop is the natural two-hand finish context.")
	assert_gt(alley_shooter.presentation_height, 0.0)
	assert_eq(alley_court.ball.global_position, alley_court.to_global(CourtView.HOOP),
		"The ball should be at the rim during the Alley-Oop hang.")
	assert_eq(alley_court.ball.presentation_height, CourtBall.RIM_HEIGHT)

	var backdoor_court: CourtView = await _court()
	var backdoor_shooter := backdoor_court.get_player(&"SG")
	backdoor_court.play_replay([_shot_beat(BACKDOOR_CUT)], BACKDOOR_CUT.id,
		_markers(backdoor_court), BACKDOOR_CUT, null)
	backdoor_court._sequence_tween.custom_step(0.60)
	assert_eq(backdoor_shooter.dunk_pose, &"",
		"Backdoor Cut's presentation-only shot motion should not become a dunk.")
	assert_eq(backdoor_shooter.presentation_height, 0.0)


func test_full_court_match_replay_renders_each_finish_at_the_real_rim() -> void:
	var plays: Array[Play] = [
		load("res://resources/plays/finish_drive.tres") as Play,
		load("res://resources/plays/fast_break.tres") as Play,
		ALLEY_OOP,
		SpecialPlayCatalog.find_play(&"poster_attempt"),
		SpecialPlayCatalog.find_play(&"bully_ball"),
		BACKDOOR_CUT,
	]
	var expected_poses: Dictionary[StringName, StringName] = {
		&"finish_drive": &"standard",
		&"fast_break": &"windmill",
		&"alley_oop": &"two_hand",
		&"poster_attempt": &"tomahawk",
		&"bully_ball": &"standard",
		&"backdoor_cut": &"",
	}
	for play: Play in plays:
		var capture_container := SubViewportContainer.new()
		capture_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var capture_viewport := SubViewport.new()
		capture_viewport.size = Vector2i(1152, 648)
		capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		capture_container.add_child(capture_viewport)
		add_child_autofree(capture_container)
		var match_scene := FULL_COURT_MATCH.instantiate() as FullCourtMatchScript
		capture_viewport.add_child(match_scene)
		await get_tree().process_frame
		var scorer: Player = match_scene.game.roster[Player.Position.SG]
		var defender: Player = match_scene.game.opponent_roster[Player.Position.PF]
		var shooter_marker := match_scene._court_player(scorer, GameState.Side.PLAYER)
		match_scene._bind_replay_rosters()
		match_scene._court.reset_formation(shooter_marker)
		var defender_marker := match_scene._court_player(defender, GameState.Side.OPPONENT)
		var events: Array[GameState.PossessionEvent] = []
		if play.special_effect in [&"poster_attempt", &"bully_ball"]:
			var setup := GameState.PossessionEvent.new()
			setup.kind = GameState.EventKind.SPECIAL_SETUP
			setup.side = GameState.Side.PLAYER
			setup.actor = scorer
			setup.ball_handler = scorer
			setup.play = play
			setup.play_id = play.id
			events.append(setup)
		var shot := GameState.PossessionEvent.new()
		shot.kind = GameState.EventKind.SHOT_MADE
		shot.side = GameState.Side.PLAYER
		shot.actor = scorer
		shot.ball_handler = scorer
		shot.shooter = scorer
		shot.defender = defender
		shot.play = play
		shot.play_id = play.id
		shot.points = 2
		events.append(shot)
		var live_defender_positions: Array[Vector2] = []
		match_scene._court.beat_started.connect(func(beat: Timeline.Beat) -> void:
			if beat.action == Action.SHOT:
				live_defender_positions.append(defender_marker.position)
		)
		var rendered: Array[Dictionary] = []
		match_scene._court.shot_landed.connect(func(beat: Timeline.Beat) -> void:
			if beat.shot_result != Timeline.ShotResult.MAKE:
				return
			match_scene._arena.update_projection()
			rendered.append({
				"pose": shooter_marker.dunk_pose,
				"height": shooter_marker.presentation_height,
				"defender_delta": defender_marker.position.distance_to(live_defender_positions.back()),
				"ball_position": match_scene._court.ball.global_position,
				"ball_height": match_scene._court.ball.presentation_height,
				"ball_art": match_scene._arena.ball_art.position,
			})
		)
		match_scene._start_playback(events, 0)
		var shot_elapsed := 0.0
		var hang_elapsed := -1.0
		var contact_captured := false
		var hang_captured := false
		var landing_captured := false
		var landing_duration := 0.36 if play.id == &"backdoor_cut" else (0.24
			if play.id in [&"fast_break", &"poster_attempt"] else 0.20)
		for _frame: int in range(100):
			if landing_captured:
				break
			await get_tree().process_frame
			if match_scene._playing_event != null \
				and match_scene._playing_event.kind in [GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED]:
				if not hang_captured and not rendered.is_empty():
					match_scene._arena.update_projection()
					hang_captured = true
					hang_elapsed = shot_elapsed
					if DisplayServer.get_name() != "headless":
						await _save_replay_capture(match_scene, "issue124_%s_hang.png" % play.id)
				if play.id in [&"poster_attempt", &"bully_ball"] and not contact_captured \
					and shot_elapsed >= 0.45:
					match_scene._arena.update_projection()
					contact_captured = true
					if DisplayServer.get_name() != "headless":
						await _save_replay_capture(match_scene, "issue124_%s_contact.png" % play.id)
				if hang_captured and not landing_captured and shot_elapsed >= hang_elapsed + landing_duration:
					match_scene._arena.update_projection()
					landing_captured = true
					if DisplayServer.get_name() != "headless":
						await _save_replay_capture(match_scene, "issue124_%s_landing.png" % play.id)
				var shot_tween := match_scene._court._sequence_tween
				if shot_tween != null:
					shot_tween.custom_step(0.05)
					shot_elapsed += 0.05
			else:
				var setup_tween := match_scene._court._sequence_tween
				if setup_tween != null:
					setup_tween.custom_step(0.05)
		assert_false(rendered.is_empty(), "%s did not land in the rendered match flow." % play.id)
		if rendered.is_empty():
			match_scene._court.cancel_playback()
			match_scene.queue_free()
			await get_tree().process_frame
			continue
		var sample: Dictionary = rendered[0]
		assert_eq(sample.get("ball_position"), match_scene._court.to_global(CourtView.HOOP),
			"%s must carry the ball from the hand into the rim." % play.id)
		assert_almost_eq(sample.get("ball_height"), CourtBall.RIM_HEIGHT, 0.01)
		assert_eq(sample.get("ball_art"), match_scene._arena.camera.project(
			CameraProjection.to_floor(CourtView.HOOP), CourtBall.RIM_HEIGHT).round(),
			"The production arena must render the ball at the basket during the score.")
		assert_eq(sample.get("pose"), expected_poses[play.id],
			"%s should use its contextual dunk pose." % play.id)
		if play.id in [&"finish_drive", &"fast_break", &"alley_oop", &"poster_attempt", &"bully_ball"]:
			assert_gt(sample.get("height"), 0.0, "%s should visibly rise at the rim." % play.id)
		if play.id in [&"poster_attempt", &"bully_ball"]:
			assert_gt(sample.get("defender_delta"), 10.0,
				"%s should use the actual defender's live position for contact." % play.id)
		match_scene._court.cancel_playback()
		match_scene.queue_free()
		await get_tree().process_frame


func _save_replay_capture(match_scene: Node, filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image := match_scene.get_viewport().get_texture().get_image()
	assert_not_null(image, "Could not capture %s." % filename)
	var output_dir := ProjectSettings.globalize_path("res://build/ci")
	DirAccess.make_dir_recursive_absolute(output_dir)
	image.save_png(output_dir.path_join(filename))


func test_alley_oop_and_backdoor_cut_still_award_two_points() -> void:
	for play: Play in [ALLEY_OOP, BACKDOOR_CUT]:
		var attempt := play.duplicate() as Play
		attempt.make_chance = 1.0
		var actor := Player.new()
		var game := _game([actor], attempt)
		game._hand = [attempt]
		var outcome := game.resolve_call(0, actor)
		assert_eq(outcome.result, GameState.PlayResult.MAKE,
			"%s must resolve legally with a forced make." % play.id)
		var shot := _shot_event(outcome.events)
		assert_ne(shot, null, "No shot event for %s." % play.id)
		assert_eq(shot.points, 2)
		assert_eq(game.player_score, 2)


func test_shot_motion_does_not_make_a_regular_play_a_drive_for_the_rules() -> void:
	var game := _game([Player.new()], ALLEY_OOP)
	for play: Play in [ALLEY_OOP, BACKDOOR_CUT]:
		assert_false(game._is_drive_play(play),
			"%s must not draw drive fouls, drive skills, or drive turnover protection." % play.id)


func _court() -> CourtView:
	var court: CourtView = COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	return court


func _shot_beat(play: Play) -> Timeline.Beat:
	return Timeline.Beat.new(Action.SHOT, &"home_1", 0.85, {}, &"", Vector2(150, 60), play.points)


func _markers(court: CourtView) -> Dictionary[StringName, CourtPlayer]:
	var markers: Dictionary[StringName, CourtPlayer] = {}
	for slot in Player.Position.keys():
		var index: int = Player.Position[slot]
		markers[&"home_%d" % index] = court.get_player(StringName(slot))
		markers[&"away_%d" % index] = court.get_player(StringName(slot), CourtPlayer.Team.AWAY)
	return markers


func _shot_event(events: Array[GameState.PossessionEvent]) -> GameState.PossessionEvent:
	for event: GameState.PossessionEvent in events:
		if event.kind in [GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED]:
			return event
	return null


func _game(players: Array[Player], play: Play, opponents: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [play]
	return GameState.new(players, deck, 2, 19, null, opponents, false, 1)
