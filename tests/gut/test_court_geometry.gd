extends GutTest

const Geometry := preload("res://scripts/court_geometry.gd")
const FloorCamera := preload("res://scripts/full_court_projection.gd")


func test_field_goal_boundaries_include_the_line_in_the_two_point_area() -> void:
	for angle: float in [0.0, 0.5, -0.5, 1.1, -1.1]:
		var direction := Vector2.DOWN.rotated(angle)
		for radius: float in [23.74, 23.75, 23.76]:
			assert_eq(Geometry.points(direction * radius), 3 if radius > 23.75 else 2)
	for side: float in [-1.0, 1.0]:
		for depth: float in [-4.0, 0.0, 8.0, Geometry.JOIN]:
			for width: float in [21.99, 22.0, 22.01]:
				assert_eq(Geometry.points(Vector2(side * width, depth)), 3 if width > 22 else 2)
		assert_eq(Geometry.points(Vector2(side * 22, Geometry.JOIN + 0.01)), 3)


func test_every_authored_field_goal_matches_its_shot_class_on_both_ends() -> void:
	var count := 0
	for directory in ["res://resources/plays/", "res://resources/plays/special/", "res://resources/situational/"]:
		for file in DirAccess.get_files_at(directory):
			if not file.ends_with(".tres"):
				continue
			var play := load(directory + file) as Play
			if play == null or play.resolution != Play.Resolution.SHOT or play.special_mode != "card":
				continue
			count += 1
			assert_true(play.release_feet.is_finite(), file)
			var expected := 3 if play.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT else 2
			assert_eq(play.points, expected, file)
			assert_eq(PlayContext.new(play).points, expected, file)
			var world := Geometry.world(play.release_feet)
			for sign_x: float in [-1.0, 1.0]:
				var position := CourtView.MIDCOURT + (world - CourtView.MIDCOURT) * sign_x
				var rim := FloorCamera.to_floor(CourtView.HOOP) * sign_x
				var floor_point := FloorCamera.to_floor(position)
				assert_true(FloorCamera.FLOOR.has_point(floor_point), file)
				var delta := (floor_point - rim) * sign_x
				assert_eq(Geometry.points(Vector2(-delta.y, delta.x)), expected, file)
	assert_gte(count, 25)


func test_release_controls_preview_value_skill_and_quality() -> void:
	var play := load("res://resources/plays/corner_three.tres").duplicate() as Play
	var corner := PlayContext.new(play)
	assert_gt(corner.make_chance, play.make_chance)
	play.release_feet = Vector2(0, 23.74)
	var long_two := PlayContext.new(play)
	assert_eq(long_two.points, 2)
	assert_eq(long_two.shot_stat, PlayerStats.Stat.MID_RANGE_SHOT)
	assert_lt(long_two.make_chance, play.make_chance)
	play.release_feet = Vector2(0, 23.76)
	assert_eq(PlayContext.new(play).points, 3)
