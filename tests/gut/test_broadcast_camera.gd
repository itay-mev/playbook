extends GutTest

const Preview := preload("res://scenes/previews/broadcast_camera.tscn")
const Fixture := preload("res://scripts/previews/possession_replay_fixture.gd")
const Renderer := preload("res://scripts/previews/broadcast_camera_court.gd")
const ReplayCourt := preload("res://scripts/previews/possession_replay_court.gd")
const CameraProjection := preload("res://scripts/previews/broadcast_projection.gd")


func test_ground_geometry_is_wider_near_camera_and_preserves_court_orientation() -> void:
	var far_left := CameraProjection.project(ReplayCourt.FLOOR.position)
	var far_right := CameraProjection.project(Vector2(ReplayCourt.FLOOR.end.x, ReplayCourt.FLOOR.position.y))
	var near_left := CameraProjection.project(Vector2(ReplayCourt.FLOOR.position.x, ReplayCourt.FLOOR.end.y))
	var near_right := CameraProjection.project(ReplayCourt.FLOOR.end)
	assert_eq(far_left.y, far_right.y)
	assert_eq(near_left.y, near_right.y)
	assert_gt(near_left.y, far_left.y)
	assert_gt(near_right.x - near_left.x, far_right.x - far_left.x)
	assert_gt(far_left.x, 0.0)
	assert_lt(near_right.x, ReplayCourt.SIZE.x)
	assert_lt(near_right.y, ReplayCourt.SIZE.y)
	for rim: Vector2 in [ReplayCourt.LEFT_RIM, ReplayCourt.RIGHT_RIM]:
		assert_lt(CameraProjection.project(rim, CameraProjection.RIM_HEIGHT).y, CameraProjection.project(rim).y)


func test_player_depth_order_reverses_during_the_fixture_crossing() -> void:
	var angled := Renderer.new()
	autofree(angled)
	angled.replay = Fixture.create()
	assert_gt(_draw_index(angled, &"home_34"), _draw_index(angled, &"away_8"))
	for i in 2:
		angled.replay.advance_to_next_beat()
	angled.replay.advance(0.10)
	assert_lt(_draw_index(angled, &"home_34"), _draw_index(angled, &"away_2"))
	angled.replay.advance(0.60)
	assert_gt(_draw_index(angled, &"home_34"), _draw_index(angled, &"away_2"))


func test_camera_switch_uses_the_same_sample_and_both_shots_land_at_their_hoops() -> void:
	var scene := Preview.instantiate()
	add_child_autofree(scene)
	var angled: Renderer = scene.get_node("%AngledCourt")
	var overhead: ReplayCourt = scene.get_node("%Court")
	var replay := angled.replay
	assert_same(replay, overhead.replay)
	assert_true(angled.visible)
	_press(scene, "%Play")
	assert_eq(scene.get_node("%Play").text, "Pause")
	scene._process(0.25)
	_press(scene, "%Overhead")
	assert_true(overhead.visible)
	assert_false(angled.visible)
	assert_almost_eq(replay.elapsed, 0.25, 0.0001)
	_press(scene, "%Play")
	for i in 3:
		_press(scene, "%Step")
	assert_eq(replay.index, 3)
	_press(scene, "%Sideline")
	assert_true(angled.visible)
	assert_false(overhead.visible)
	for pass_index in [3, 11]:
		while replay.index < pass_index:
			_press(scene, "%Step")
		replay.advance(replay.current_beat().duration * 0.5)
		assert_eq(replay.holder, &"")
		assert_gt(angled._ball_display_height(), CameraProjection.HAND_HEIGHT)
		_press(scene, "%Step")
		_press(scene, "%Step")
		replay.advance(replay.current_beat().duration * 0.5)
		assert_gt(angled._ball_display_height(), CameraProjection.RIM_HEIGHT)
		_press(scene, "%Step")
		var target := ReplayCourt.RIGHT_RIM if pass_index == 3 else ReplayCourt.LEFT_RIM
		assert_eq(replay.ball_floor, target)
		assert_eq(angled._ball_display_height(), CameraProjection.RIM_HEIGHT)
		assert_eq(replay.score, Vector2i(3, 0))
	assert_eq(replay.holder, &"")
	replay.advance(replay.current_beat().duration * 0.5)
	assert_gt(angled._ball_display_height(), CameraProjection.HAND_HEIGHT)
	_press(scene, "%Step")
	assert_eq(replay.holder, &"home_34")
	assert_eq(angled._ball_display_height(), CameraProjection.HAND_HEIGHT)
	_press(scene, "%Restart")
	var fresh := Fixture.create()
	assert_eq(replay.positions, fresh.positions)
	assert_eq(replay.holder, fresh.holder)
	assert_eq(replay.score, fresh.score)
	assert_true(angled.visible)


func test_camera_and_controls_fit_both_review_resolutions() -> void:
	for resolution: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		var viewport := SubViewport.new()
		viewport.size = resolution
		add_child_autofree(viewport)
		var scene := Preview.instantiate()
		viewport.add_child(scene)
		await wait_process_frames(3)
		var frame: Control = scene.get_node("%CourtFrame")
		var angled: Renderer = scene.get_node("%AngledCourt")
		var court := Rect2(angled.global_position, ReplayCourt.SIZE * angled.scale)
		assert_true(frame.get_global_rect().grow(0.01).encloses(court), "court fits at %s" % resolution)
		for path in ["%HomeScore", "%AwayScore", "%Ownership", "%Play", "%Step", "%Restart",
			"%Sideline", "%Overhead"]:
			var control: Control = scene.get_node(path)
			var bounds := control.get_global_rect()
			assert_true(viewport.get_visible_rect().encloses(bounds), "%s fits at %s" % [path, resolution])
			assert_false(court.intersects(bounds), "%s clears court at %s" % [path, resolution])


func _draw_index(angled: Renderer, player: StringName) -> int:
	var items := angled._draw_items()
	for i in items.size():
		if items[i].id == player:
			return i
	return -1


func _press(scene: Node, path: NodePath) -> void:
	var button: Button = scene.get_node(path)
	button.pressed.emit()
