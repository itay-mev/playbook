extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const Portrait := preload("res://scripts/presentation/roster_recovery_portrait.gd")


func test_ball_uses_centered_sprite_through_held_flight_and_rim_states() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var ball := court.ball
	var classic_texture := ball._ball_texture
	var broadcast_texture := arena.ball_art._ball_texture
	assert_not_null(classic_texture)
	assert_not_null(broadcast_texture)
	if classic_texture == null or broadcast_texture == null:
		return
	assert_eq(classic_texture.get_size(), Vector2(24, 24))
	assert_eq(broadcast_texture.get_size(), Vector2(12, 12))

	var shooter := court.get_player(&"PG")
	var rim := court.to_global(court._at_attack_end(CourtView.HOOP))
	ball.attach_to(shooter)
	arena.update_projection()
	assert_eq(ball.handler, shooter)
	assert_ne(arena.ball_art._grip_offset, Vector2.ZERO)
	ball.raise_for_shot(Vector2(1, 42))
	ball.begin_flight(court)
	ball.advance_shot(0.54, rim)
	arena.update_projection()
	assert_null(ball.handler)
	assert_eq(arena.ball_art._grip_offset, Vector2.ZERO)
	assert_gt(ball.presentation_height, CourtBall.RIM_HEIGHT)
	assert_eq(arena.ball_art._ball_texture, broadcast_texture)
	ball.advance_shot(1.0, rim)
	arena.update_projection()
	assert_almost_eq(ball.presentation_height, CourtBall.RIM_HEIGHT, 0.001)
	assert_eq(ball.global_position, rim)
	assert_eq(arena.ball_art._ball_texture, broadcast_texture)


func test_court_heat_and_roster_effects_load_their_exported_textures() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var art = arena.players[court.get_player(&"PG")]
	assert_not_null(art._heat_texture)
	if art._heat_texture != null:
		assert_eq(art._heat_texture.get_size(), Vector2(80, 80))

	var portrait := Portrait.new()
	add_child_autofree(portrait)
	assert_not_null(portrait._exhaustion_texture)
	assert_not_null(portrait._portrait_heat_texture)
	if portrait._exhaustion_texture != null and portrait._portrait_heat_texture != null:
		assert_eq(portrait._exhaustion_texture.get_size(), Vector2(56, 56))
		assert_eq(portrait._portrait_heat_texture.get_size(), Vector2(56, 56))
		assert_ne(portrait._exhaustion_texture, portrait._portrait_heat_texture)
