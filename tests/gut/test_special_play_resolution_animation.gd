extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Adapter := preload("res://scripts/possession_replay_adapter.gd")
const Action := Timeline.Action
const COURT := preload("res://scenes/court.tscn")

## Audit (#125): a special play's resolution animation must read as the
## points it awards. A two-point shot taken from the perimeter reads as a
## three, so the drive-finish specials below resolve with a presentation-only
## drive to the rim. `shot_motion` is presentation only: `motion` (which feeds
## drive fouls, drive skills, and turnover protection) stays NONE.


func test_drive_finish_specials_carry_a_presentation_shot_motion() -> void:
	for play_id: StringName in [&"workhorse", &"hero_ball", &"highlight_reel", &"instant_offense"]:
		var play := SpecialPlayCatalog.find_play(play_id)
		assert_ne(play, null, "Missing special play %s." % play_id)
		assert_eq(play.shot_motion, Play.Motion.DRIVE,
			"%s must resolve as a drive finish so its 2 points read as a 2." % play_id)
		assert_eq(play.motion, Play.Motion.NONE,
			"%s must not become a drive for the rules; shot_motion is presentation only." % play_id)


func test_other_scoring_specials_need_no_shot_motion() -> void:
	# Their #114 setup beats already place the shooter where the shot reads
	# right: post block (Bully Ball), rim (Poster, Second Chance), free-throw
	# line (Ice), perimeter for a three (Dagger, Logo Three).
	for play_id: StringName in [
		&"bully_ball", &"poster_attempt", &"second_chance",
		&"ice_in_his_veins", &"dagger", &"logo_three",
	]:
		var play := SpecialPlayCatalog.find_play(play_id)
		assert_ne(play, null, "Missing special play %s." % play_id)
		assert_eq(play.shot_motion, Play.Motion.NONE,
			"%s already reads correctly; it needs no shot motion." % play_id)


func test_workhorse_shot_beat_drives_shooter_to_the_rim() -> void:
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var court: CourtView = await _court()
	var markers := _markers(court)
	var shooter: CourtPlayer = court.get_player(&"SG")
	var beat := _shot_beat(workhorse, &"")
	court.play_replay([beat], &"workhorse", markers, workhorse, null)
	var animation := court._sequence_tween
	assert_not_null(animation)
	animation.custom_step(0.85)
	assert_eq(shooter.position, CourtView.DRIVE_FINISH,
		"Workhorse must finish at the rim, not shoot from the perimeter.")


func test_hero_ball_and_highlight_reel_shot_beats_drive_to_the_rim() -> void:
	for play_id: StringName in [&"hero_ball", &"highlight_reel"]:
		var play := SpecialPlayCatalog.find_play(play_id)
		var court: CourtView = await _court()
		var markers := _markers(court)
		var shooter: CourtPlayer = court.get_player(&"SG")
		var variant := &"alley_oop" if play_id == &"highlight_reel" else &""
		var beat := _shot_beat(play, variant)
		court.play_replay([beat], play_id, markers, play, null)
		var animation := court._sequence_tween
		assert_not_null(animation)
		animation.custom_step(0.85)
		assert_eq(shooter.position, CourtView.DRIVE_FINISH,
			"%s must finish at the rim so its 2 points read as a 2." % play_id)


func test_instant_offense_two_point_shot_drives_but_three_point_variant_stays_on_the_perimeter() -> void:
	var instant := SpecialPlayCatalog.find_play(&"instant_offense")
	var court: CourtView = await _court()
	var markers := _markers(court)
	var shooter: CourtPlayer = court.get_player(&"SG")
	var start := shooter.position
	var two_point_beat := _shot_beat(instant, &"")
	court.play_replay([two_point_beat], &"instant_offense", markers, instant, null)
	var animation := court._sequence_tween
	assert_not_null(animation)
	animation.custom_step(0.85)
	assert_eq(shooter.position, CourtView.DRIVE_FINISH,
		"The default Instant Offense attempt is a 2 and must finish at the rim.")

	var three_court: CourtView = await _court()
	var three_markers := _markers(three_court)
	var three_shooter: CourtPlayer = three_court.get_player(&"SG")
	var three_start := three_shooter.position
	var three_beat := _shot_beat(instant, &"three")
	three_court.play_replay([three_beat], &"instant_offense", three_markers, instant, null)
	var three_animation := three_court._sequence_tween
	assert_not_null(three_animation)
	three_animation.custom_step(0.85)
	assert_eq(three_shooter.position, three_start,
		"The Instant Offense three-point variant must stay on the perimeter.")
	assert_ne(three_start, CourtView.DRIVE_FINISH)


func test_shot_beats_carry_the_special_variant_from_the_event() -> void:
	var shooter := Player.new()
	var instant := SpecialPlayCatalog.find_play(&"instant_offense")
	var adapter := Adapter.new([shooter], [Player.new()])
	var shooter_id := adapter.player_id(GameState.Side.PLAYER, shooter)
	for variant: StringName in [&"", &"three"]:
		var event := _event(GameState.EventKind.SHOT_MADE, GameState.Side.PLAYER)
		event.play = instant
		event.shooter = shooter
		event.points = 2 if variant == &"" else 3
		event.special_variant = variant
		var beats := adapter.build_beats([event], shooter_id, _landing)
		assert_eq(beats.size(), 1)
		assert_eq(beats[0].action, Action.SHOT)
		assert_eq(beats[0].shot_variant, variant,
			"The court needs the variant to pick the shot movement.")
		assert_eq(beats[0].finish_style, instant.special_effect,
			"The replay must carry the resolved play's finish identity.")


func test_standard_and_two_hand_dunks_have_distinct_lift_and_hang() -> void:
	var standard_play := load("res://resources/plays/finish_drive.tres") as Play
	var standard_court: CourtView = await _court()
	var standard_shooter: CourtPlayer = standard_court.get_player(&"SG")
	standard_court.play_replay([_finish_beat(standard_play, &"")], &"finish_drive",
		_markers(standard_court), standard_play, null)
	standard_court._sequence_tween.custom_step(0.49)
	var standard_lift := standard_shooter.presentation_height
	assert_gt(standard_lift, 0.0, "A standard drive finish should visibly rise at the rim.")

	var oop_play := SpecialPlayCatalog.find_play(&"highlight_reel")
	var oop_court: CourtView = await _court()
	var oop_shooter: CourtPlayer = oop_court.get_player(&"SG")
	var oop_ball: CourtBall = oop_court.ball
	var oop_beat := _finish_beat(oop_play, &"alley_oop")
	oop_court.play_replay([oop_beat], &"highlight_reel", _markers(oop_court), oop_play, null)
	oop_court._sequence_tween.custom_step(0.49)
	assert_gt(oop_shooter.presentation_height, standard_lift,
		"An alley-oop should use the higher two-hand finish pose.")
	assert_almost_eq(oop_ball.presentation_height, CourtBall.RIM_HEIGHT, 0.01,
		"The two-hand finish should hold the ball at the rim during its hang.")


func test_poster_attempt_recoils_the_actual_defender_and_bully_ball_has_contact() -> void:
	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var poster_court: CourtView = await _court()
	var poster_shooter: CourtPlayer = poster_court.get_player(&"SG")
	var poster_defender: CourtPlayer = poster_court.get_player(&"PF", CourtPlayer.Team.AWAY)
	var defender_start := poster_defender.position
	poster_court.play_replay([_finish_beat(poster, &"")], &"poster_attempt",
		_markers(poster_court), poster, poster_defender)
	poster_court._sequence_tween.custom_step(0.60)
	assert_gt(poster_shooter.presentation_height, 0.0)
	assert_gt(poster_defender.position.distance_to(defender_start), 10.0,
		"Poster Attempt must visibly knock back the resolved defender.")

	var bully := SpecialPlayCatalog.find_play(&"bully_ball")
	var bully_court: CourtView = await _court()
	var bully_defender: CourtPlayer = bully_court.get_player(&"PF", CourtPlayer.Team.AWAY)
	var bully_start := bully_defender.position
	bully_court.play_replay([_finish_beat(bully, &"")], &"bully_ball",
		_markers(bully_court), bully, bully_defender)
	bully_court._sequence_tween.custom_step(0.60)
	assert_gt(bully_defender.position.distance_to(bully_start), 10.0,
		"Bully Ball should read as a body-to-body post finish.")


func test_resolved_instant_offense_events_carry_their_variant_and_points() -> void:
	for variant: StringName in [&"", &"three"]:
		var spark_plug := _player_with_trait(&"spark_plug")
		var instant := SpecialPlayCatalog.find_play(&"instant_offense")
		var game := _game([spark_plug, Player.new()], instant)
		game._instant_offense_available[spark_plug] = true
		var selected_offer: GameState.CallOffer
		for offer: GameState.CallOffer in game.get_legal_call_offers():
			if offer.play == instant and offer.special_variant == variant:
				selected_offer = offer
		assert_ne(selected_offer, null, "No %s Instant Offense offer." % variant)
		selected_offer.preview.make_chance = 1.0
		var events: Array[GameState.PossessionEvent] = []
		game._resolve_context(selected_offer.preview, selected_offer.hand_index, events)
		var shot := _shot_event(events)
		assert_ne(shot, null, "No shot event for the %s variant." % variant)
		assert_eq(shot.special_variant, variant)
		assert_eq(shot.points, 3 if variant == &"three" else 2)
		assert_eq(shot.play, instant)


func test_workhorse_still_awards_its_automatic_two_points() -> void:
	var iron_man := _player_with_trait(&"iron_man")
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var game := _game([iron_man, Player.new()], workhorse)
	game._hand = [workhorse]
	var outcome := game.resolve_call(0, iron_man)
	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	var shot := _shot_event(outcome.events)
	assert_ne(shot, null)
	assert_eq(shot.points, 2)
	assert_eq(game.player_score, 2)


func test_shot_motion_does_not_make_a_special_a_drive_for_the_rules() -> void:
	var game := _game([Player.new()], SpecialPlayCatalog.find_play(&"workhorse"))
	for play_id: StringName in [&"workhorse", &"hero_ball", &"highlight_reel", &"instant_offense"]:
		var play := SpecialPlayCatalog.find_play(play_id)
		assert_false(game._is_drive_play(play),
			"%s must not draw drive fouls, drive skills, or drive turnover protection." % play_id)


func _court() -> CourtView:
	var court: CourtView = COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	return court


func _shot_beat(play: Play, variant: StringName) -> Timeline.Beat:
	var beat := Timeline.Beat.new(Action.SHOT, &"home_1", 0.85, {}, &"", Vector2(150, 60), play.points)
	beat.shot_variant = variant
	return beat


func _finish_beat(play: Play, variant: StringName) -> Timeline.Beat:
	var beat := _shot_beat(play, variant)
	beat.finish_style = play.special_effect
	return beat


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


func _event(kind: GameState.EventKind, side: GameState.Side) -> GameState.PossessionEvent:
	var event := GameState.PossessionEvent.new()
	event.kind = kind
	event.side = side
	return event


func _player_with_trait(trait_id: StringName) -> Player:
	var player := Player.new()
	player.traits = [TraitRules.find_trait(trait_id)]
	return player


func _game(players: Array[Player], play: Play, opponents: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [play]
	return GameState.new(players, deck, 2, 19, null, opponents, false, 1)


func _landing(_event: GameState.PossessionEvent) -> Vector2:
	return Vector2(150, 60)
