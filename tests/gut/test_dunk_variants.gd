extends GutTest

const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const Court := preload("res://scenes/court.tscn")
const Match := preload("res://scenes/full_court_match.tscn")


func test_skin_tint_preserves_transparent_border_pixels() -> void:
	# Imported transparent pixels can carry the adjacent face's RGB.
	var inks: Dictionary[String, Color] = {"s": Color.RED, "S": Color.GREEN, "J": Color.BLUE}
	for rgb: String in ["985b3b", "c88a59", "dfa572"]:
		var transparent := Color(rgb + "00")
		assert_eq(Sprite.Sheet._tint(transparent, 0, inks).a, 0.0)
		assert_eq(Sprite.Sheet._tint(Color(rgb), 0, inks).a, 1.0)
	assert_eq(Sprite.Sheet._tint(Color("c88a59"), 0, inks), Color.GREEN)


func test_approved_grips_mirror_and_keep_the_raised_ball_at_the_hand() -> void:
	for pose: Sprite.Pose in [Sprite.Pose.SHOT, Sprite.Pose.ONE_HAND_DUNK, Sprite.Pose.TWO_HAND_DUNK]:
		var right := Sprite.ball_grip_offset(pose, false, Sprite.PIXEL)
		var left := Sprite.ball_grip_offset(pose, true, Sprite.PIXEL)
		assert_eq(left, Vector2(-right.x, right.y))
		assert_lt(right.y, -35.0)


func test_regular_dunk_releases_the_grip_and_finishes_at_the_rim() -> void:
	var court := Court.instantiate() as CourtView
	add_child_autofree(court)
	var shooter := court.get_player(&"SG")
	court.ball.attach_to(shooter)
	court.ball.begin_dunk(court, shooter)
	assert_eq(court.ball.grip_holder, shooter)
	assert_eq(court.ball.grip_weight, 1.0)
	var destination := court.to_global(CourtView.HOOP)
	court.ball.advance_dunk(1.0, destination, CourtBall.RIM_HEIGHT)
	assert_eq(court.ball.global_position, destination)
	assert_eq(court.ball.presentation_height, CourtBall.RIM_HEIGHT)
	assert_eq(court.ball.grip_weight, 0.0)



func test_stationary_ball_uses_the_ready_palm_until_the_ball_bounces() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var arena: FullCourtArena = match_scene._arena
	var court: CourtView = match_scene._court
	var holder := court.ball.handler
	var art = arena.players[holder]
	arena.update_projection()
	var ball_display := arena.ball_art.position + arena.ball_art._grip_offset * arena.ball_art.scale
	assert_lt(ball_display.distance_to(art.position + art.grip_offset() * art.scale), 0.01)
	assert_true(arena._foreground_hand.visible)
	assert_gt(arena._foreground_hand.z_index, arena.ball_art.z_index)
	court.ball.advance_dribble(0.5)
	arena.update_projection()
	assert_eq(arena.ball_art._grip_offset, Vector2.ZERO)
	assert_false(arena._foreground_hand.visible)
