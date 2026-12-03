extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Action := Timeline.Action
const COURT := preload("res://scenes/court.tscn")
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
