class_name FullCourtArena
extends Node2D

const CameraProjection := preload("res://scripts/full_court_projection.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const BallArt := preload("res://scripts/presentation/broadcast_ball.gd")
const RefereeArt := preload("res://scripts/court_referee.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")

const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const ART := "res://assets/sprites/court/"
# Neutral projection at the 1152 x 648 match zoom. Each ground export
# registers at the same origin. The floor's last 80 rows overlay the lines.
const ART_SCALE := 1.8700873
const ART_OFFSET := Vector2(9, -210)
const GROUND_SIZE := Vector2i(1152, 544)
const RAIL := Color("#59444b")

const LEFT_RIM := Vector2((CourtView.HOOP.y - CourtView.MIDCOURT.y) * (47.0 / 540.0), 0)
const RIGHT_RIM := -LEFT_RIM
const PLAYER_SCALE := 0.59
# Apply the same reduction to the free ball and the player-relative grip.
const BALL_SIZE_FACTOR := 0.69
const BALL_SCALE := 0.61 * BALL_SIZE_FACTOR
const FOREGROUND := 720
const CROWD_REACTION_INTERVAL := 0.16

class Basket extends Node2D:
	var arena: FullCourtArena
	var rim: Vector2

	func _draw() -> void:
		arena._draw_basket(self, rim)


var venue: ArenaVenue
var _apron: Texture2D
var _floor_art: Texture2D
var _markings: Texture2D
var _stands: Texture2D
var _hoops: Texture2D

var court: CourtView
var home_kit: PlayerKit
var away_kit: PlayerKit
var camera := CameraProjection.new()
var players: Dictionary[CourtPlayer, PlayerArt] = {}
var ball_art: BallArt
var _foreground_hand: Sprite2D
var referee_art: CourtReferee
var referee_hand_art: Polygon2D
var _baskets: Array[Basket] = []
var _crowd_reacting := false
var _crowd_time := 0.0
var _crowd_frame := 0


func _ready() -> void:
	if venue == null:
		set_venue(ArenaVenue.new())
	for rim: Vector2 in [LEFT_RIM, RIGHT_RIM]:
		var basket := Basket.new()
		basket.arena = self
		basket.rim = rim
		add_child(basket)
		_baskets.append(basket)
	ball_art = BallArt.new()
	ball_art.name = "BroadcastBall"
	add_child(ball_art)
	_foreground_hand = Sprite2D.new()
	_foreground_hand.name = "ForegroundDunkHand"
	_foreground_hand.region_enabled = true
	_foreground_hand.region_filter_clip_enabled = true
	_foreground_hand.centered = false
	_foreground_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_foreground_hand.hide()
	add_child(_foreground_hand)
	referee_art = RefereeArt.new()
	referee_art.name = "BroadcastReferee"
	add_child(referee_art)
	referee_hand_art = Polygon2D.new()
	referee_hand_art.name = "RefereeHandoffHand"
	referee_hand_art.polygon = PackedVector2Array([
		Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(1.8, 1.8), Vector2(-1.8, 1.8),
	])
	referee_hand_art.color = Color("#f4c85c")
	referee_hand_art.visible = false
	add_child(referee_hand_art)


func set_venue(selected: ArenaVenue) -> void:
	venue = selected
	_apron = _load_layer(venue.apron, "apron.png", GROUND_SIZE)
	_floor_art = _load_layer(venue.floor, "floor.png", Vector2i(1152, 624))
	_markings = _load_layer(venue.markings, "markings.png", GROUND_SIZE)
	_stands = _load_layer(venue.stands, "stands.png", Vector2i(622, 1245))
	_hoops = _load_layer(venue.hoops, "hoops.png", Vector2i(288, 432))
	queue_redraw()
	for basket in _baskets:
		basket.queue_redraw()


func _load_layer(override_path: String, filename: String, expected_size: Vector2i) -> Texture2D:
	if not override_path.is_empty():
		var texture := Sheet.load_texture(override_path, expected_size)
		if texture != null:
			return texture
	return Sheet.load_texture(ART + filename, expected_size)


func add_player(marker: CourtPlayer, appearances: Appearances, index: int) -> void:
	var art := players.get(marker) as PlayerArt
	if art == null:
		art = PlayerArt.new()
		art.name = "Broadcast" + String(marker.name)
		art.sideline_facing = true
	var kit := home_kit if marker.team == CourtPlayer.Team.HOME else away_kit
	art.configure(marker, appearances, index, kit)
	if art.get_parent() == null:
		add_child(art)
		players[marker] = art
	art.queue_redraw()


func _process(delta: float) -> void:
	update_projection()
	if _crowd_reacting:
		_crowd_time += delta
		if _crowd_time >= CROWD_REACTION_INTERVAL:
			_crowd_time = fmod(_crowd_time, CROWD_REACTION_INTERVAL)
			_crowd_frame = (_crowd_frame + 1) % 6
			queue_redraw()


func set_crowd_reacting(active: bool) -> void:
	_crowd_reacting = active
	_crowd_time = 0.0
	_crowd_frame = 0
	queue_redraw()


func update_projection() -> void:
	if camera.attack_direction != court.attack_direction:
		camera.attack_direction = court.attack_direction
		queue_redraw()
		for basket in _baskets:
			basket.queue_redraw()
	for basket in _baskets:
		basket.z_index = _depth_layer(basket.rim, CourtBall.RIM_HEIGHT)
	for marker in players:
		var art := players[marker]
		var floor_point := CameraProjection.to_floor(marker.position)
		art.position = camera.project(floor_point, marker.presentation_height).round()
		art.scale = Vector2.ONE * PLAYER_SCALE * camera.scale_at(floor_point, marker.presentation_height)
		art.z_index = _depth_layer(floor_point, marker.presentation_height)
		if marker == court.final_rebounder:
			art.z_index = FOREGROUND
	var referee_floor := CameraProjection.to_floor(court.referee.position)
	referee_art.pose = court.referee.pose
	referee_art.position = camera.project(referee_floor).round()
	referee_art.scale = Vector2.ONE * PLAYER_SCALE * camera.scale_at(referee_floor)
	referee_art.z_index = FOREGROUND if court.referee.in_handoff else _depth_layer(referee_floor)
	var hand := court.referee.hand_position(true, court.attack_direction)
	var hand_floor := CameraProjection.to_floor(court.to_local(hand))
	referee_hand_art.position = camera.project(hand_floor, CourtBall.HAND_HEIGHT).round()
	referee_hand_art.z_index = _depth_layer(hand_floor, CourtBall.HAND_HEIGHT) + 2
	referee_hand_art.visible = court.referee.handoff_active
	var ball_floor := CameraProjection.to_floor(court.to_local(court.ball.global_position))
	var lift := court.ball.presentation_height
	ball_art.position = camera.project(ball_floor, lift).round()
	ball_art.scale = Vector2.ONE * BALL_SCALE * camera.scale_at(ball_floor, lift)
	ball_art.z_index = _depth_layer(ball_floor, lift) + 1
	var holder := court.ball.handler
	if holder != null:
		ball_art.z_index = maxi(ball_art.z_index, players[holder].z_index + 1)
	if court.referee.handoff_active:
		ball_art.z_index = maxi(ball_art.z_index, FOREGROUND + 1)
	_update_ball_grip(holder)


func _update_ball_grip(holder: CourtPlayer) -> void:
	_foreground_hand.hide()
	var grip_player := court.ball.grip_holder
	var weight := court.ball.grip_weight
	if holder != null:
		grip_player = holder
		weight = 1.0
	var art: PlayerArt = players.get(grip_player) if grip_player != null else null
	if art == null:
		ball_art.set_grip_presentation(Vector2.ZERO, 1.0)
		return
	var pose := art.current_pose()
	if pose == PlayerArt.Sprite.Pose.READY:
		# Blend away from the palm as a stationary player bounces the ball.
		weight = smoothstep(CourtBall.HAND_HEIGHT - 1.0, CourtBall.HAND_HEIGHT,
			court.ball.presentation_height) if holder == grip_player else 0.0
	if weight <= 0.0 or not PlayerArt.Sprite.Sheet.HELD_BALL_CENTERS.has(pose):
		ball_art.set_grip_presentation(Vector2.ZERO, 1.0)
		return
	var grip := art.position + art.grip_offset() * art.scale
	var offset := (grip - ball_art.position) * weight / ball_art.scale
	var scale_ratio := lerpf(1.0, art.scale.x * BALL_SIZE_FACTOR / ball_art.scale.x, weight)
	ball_art.set_grip_presentation(offset, scale_ratio)
	ball_art.z_index = maxi(ball_art.z_index, art.z_index + 1)
	if pose in [PlayerArt.Sprite.Pose.READY, PlayerArt.Sprite.Pose.TWO_HAND_DUNK] and weight > 0.5:
		art.place_foreground_hand(_foreground_hand)
		_foreground_hand.z_index = ball_art.z_index + 1
		_foreground_hand.show()


func _depth_layer(at: Vector2, height: float = 0.0) -> int:
	return roundi((camera.depth(at, height) + 32.0) * 9.0)


func _draw() -> void:
	_draw_stands()
	draw_set_transform_matrix(_ground_transform())
	if _apron:
		draw_texture(_apron, Vector2.ZERO)
	if _floor_art:
		draw_texture_rect_region(_floor_art, Rect2(Vector2.ZERO, GROUND_SIZE), Rect2(Vector2.ZERO, GROUND_SIZE))
	if _markings:
		draw_texture(_markings, Vector2.ZERO)
	else:
		# Keep the boundaries and midcourt visible on an incomplete install.
		var lines := Color("#fff2cf")
		var outline := PackedVector2Array([
			Vector2(187, 100), Vector2(964, 100), Vector2(1049, 434),
			Vector2(103, 434), Vector2(187, 100),
		])
		draw_polyline(outline, lines, 3)
		draw_line(Vector2(576, 100), Vector2(576, 434), lines, 3)
	if _floor_art:
		draw_texture_rect_region(_floor_art, Rect2(0, 210, 1152, 80), Rect2(0, 544, 1152, 80))


func _ground_transform() -> Transform2D:
	# A sideline pan shifts each horizontal scanline by its projected
	# depth scale. Two points determine the shear, including mid-tween.
	var center := camera.project(Vector2.ZERO)
	var near := camera.project(Vector2(0, 25))
	var shear := (near.x - center.x) / (near.y - center.y)
	var basis := Transform2D(Vector2.RIGHT, Vector2(shear, 1), Vector2.ZERO)
	var pivot := CameraProjection.FRAME_CENTER * ART_SCALE + ART_OFFSET
	basis = basis.scaled(Vector2.ONE / ART_SCALE)
	basis.origin = center - basis * pivot
	return basis


func _draw_stands() -> void:
	if not _stands:
		return
	# A 606 x 458 bowl with 8 px of pan bleed on each side. Six
	# 122 px reaction strips follow, each split at the horizontal aisle.
	var front := roundi(camera.attack_direction * 8)
	var rear := roundi(camera.attack_direction * 4)
	var row := 458 + _crowd_frame * 122 if _crowd_reacting else 19
	draw_texture_rect_region(_stands, Rect2(0, 0, 606, 19), Rect2(8, 0, 606, 19))
	draw_texture_rect_region(_stands, Rect2(0, 19, 606, 61), Rect2(8 + rear, row, 606, 61))
	draw_texture_rect_region(_stands, Rect2(0, 80, 606, 61), Rect2(8 + front, row + 61, 606, 61))
	draw_texture_rect_region(_stands, Rect2(0, 141, 606, 317), Rect2(8 + front, 141, 606, 317))


# BracketArena adds a fixed deck from the last 55 rows of the stands.
func _draw_seating_tier(top: int, _rows: int, _rise: int, _pitch: int, _seats: int, _front: bool) -> void:
	if _stands:
		draw_texture_rect_region(_stands, Rect2(0, top - 2, 606, 55), Rect2(8, 1190, 606, 55))


func _draw_basket(canvas: Basket, rim: Vector2) -> void:
	var center := camera.project(rim, CourtBall.RIM_HEIGHT)
	if not _hoops:
		canvas.draw_circle(center, 13, Color("#ff8750"), false, 2.35)
		return
	# Left/right columns, with left, neutral and right views down
	# the sheet. Always track the live projected rim during the pan.
	var column := 0 if rim.x < 0 else 1
	var row := roundi(camera.attack_direction) + 1
	var anchor := Vector2(104 if column == 0 else 40, 72)
	var target := Rect2(center - anchor / ART_SCALE, Vector2(144, 144) / ART_SCALE)
	canvas.draw_texture_rect_region(_hoops, target, Rect2(column * 144, row * 144, 144, 144))
