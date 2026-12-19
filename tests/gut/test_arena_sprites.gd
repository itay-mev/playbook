extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const CameraProjection := preload("res://scripts/full_court_projection.gd")


func test_ground_art_tracks_live_projection_through_the_pan() -> void:
	var scene := Match.instantiate()
	add_child_autofree(scene)
	var arena: FullCourtArena = scene._arena
	for layer in [arena._stands, arena._apron, arena._floor_art, arena._markings, arena._hoops]:
		assert_not_null(layer)
	var neutral := CameraProjection.new()
	neutral.attack_direction = 0.0
	for direction: float in [-1.0, -0.4, 0.0, 0.7, 1.0]:
		arena.camera.attack_direction = direction
		for point: Vector2 in [CameraProjection.FLOOR.position, Vector2.ZERO, CameraProjection.FLOOR.end]:
			var pixel := neutral.project(point) * FullCourtArena.ART_SCALE + FullCourtArena.ART_OFFSET
			var placed := arena._ground_transform() * pixel
			assert_lt(placed.distance_to(arena.camera.project(point)), 0.001)


func test_both_rims_sort_between_far_and_near_actors() -> void:
	var scene := Match.instantiate()
	add_child_autofree(scene)
	var arena: FullCourtArena = scene._arena
	var court: CourtView = scene._court
	var player := court.get_player(&"PG")
	court.ball.begin_flight(court)
	court.ball.presentation_height = CourtBall.RIM_HEIGHT
	assert_eq(arena._baskets.size(), 2)
	for basket in arena._baskets:
		court.attack_direction = signf(basket.rim.x)
		var rim := CourtView.HOOP
		if basket.rim.x > 0:
			rim.y = CourtView.MIDCOURT.y * 2 - rim.y
		for side: float in [-1.0, 1.0]:
			player.position = rim - Vector2(210 * side, 0)
			court.ball.position = player.position
			arena.update_projection()
			assert_gt(arena.players[player].z_index, arena.z_index)
			assert_gt((arena.players[player].z_index - basket.z_index) * side, 0.0)
			assert_gt((arena.ball_art.z_index - basket.z_index) * side, 0.0)
