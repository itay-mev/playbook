extends GutTest

const BroadcastPlayer := preload("res://scripts/presentation/broadcast_player.gd")
const PlayerSprite := preload("res://scripts/presentation/player_sprite.gd")
const COURT := preload("res://scenes/court.tscn")


func test_signature_dunk_styles_map_to_distinct_procedural_silhouettes() -> void:
	var art := BroadcastPlayer.new()
	add_child_autofree(art)
	var fallback := PlayerSprite.Pose.SHOT
	var tomahawk: PlayerSprite.Pose = art._pose_for_dunk(&"tomahawk", fallback, 1.0)
	var windmill: PlayerSprite.Pose = art._pose_for_dunk(&"windmill", fallback, 1.0)
	var tomahawk_windup: PlayerSprite.Pose = art._pose_for_dunk(&"tomahawk", fallback, 0.2)
	var windmill_windup: PlayerSprite.Pose = art._pose_for_dunk(&"windmill", fallback, 0.2)
	var poster: PlayerSprite.Pose = art._pose_for_dunk(&"poster", fallback)
	assert_eq(tomahawk, PlayerSprite.Pose.TOMAHAWK_DUNK)
	assert_eq(windmill, PlayerSprite.Pose.WINDMILL_DUNK)
	assert_ne(tomahawk, windmill,
		"The poster tomahawk and open-lane windmill need distinct full-body poses.")
	assert_ne(tomahawk_windup, tomahawk,
		"The tomahawk needs a loaded wind-up before the release pose.")
	assert_ne(windmill_windup, windmill,
		"The windmill needs a different arm phase before release.")
	assert_eq(poster, fallback, "Existing poster marker should keep its one-hand fallback.")
	assert_almost_eq(PlayerSprite.windmill_arm_rotation(0.25), PI / 2.0, 0.0001)
	assert_almost_eq(PlayerSprite.windmill_arm_rotation(0.50), PI, 0.0001)


func test_signature_dunk_ball_sweeps_during_gesture_and_finishes_at_the_rim() -> void:
	var court := COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	var handler := court.get_player(&"SG")
	court.ball.attach_to(handler)
	court.ball.begin_flight(court)
	var origin := court.ball.global_position
	var destination := court.to_global(CourtView.HOOP)
	for style: StringName in [&"tomahawk", &"windmill"]:
		var axis := Vector2.RIGHT if style == &"tomahawk" else Vector2.DOWN
		court.ball.advance_signature_dunk(0.5, destination, CourtBall.RIM_HEIGHT, style, axis)
		assert_ne(court.ball.global_position, origin.lerp(destination, 0.5),
			"%s should carry the ball along its gesture." % style)
		court.ball.advance_signature_dunk(1.0, destination, CourtBall.RIM_HEIGHT, style, axis)
		assert_eq(court.ball.global_position, destination,
			"%s must place the ball at the authoritative rim position." % style)
		assert_eq(court.ball.presentation_height, CourtBall.RIM_HEIGHT)
