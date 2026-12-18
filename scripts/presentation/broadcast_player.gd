extends Node2D

const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const HEAT_PATH := "res://assets/sprites/effects/heat_aura.png"
const HEAT_SIZE := Vector2i(80, 80)

const Appearances := preload("res://scripts/starter_appearances.gd")
const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const HOME_KIT := preload("res://resources/player_kits/home.tres")
const AWAY_KIT := preload("res://resources/player_kits/away.tres")

const CELL := Sprite.CELL

var sideline_facing := false
var has_heat_aura := false:
	set(value):
		if has_heat_aura != value:
			has_heat_aura = value
			queue_redraw()
var shooting := false:
	set(value):
		shooting = value
		queue_redraw()

var _marker: CourtPlayer
var _sprite := Sprite.new()
var _previous_position: Vector2
var _moving := false
var _west := false
var _carrying := false
var _number := -1
var _dunk_pose: StringName = &""
var _heat_texture: Texture2D


func _ready() -> void:
	_heat_texture = Sheet.load_texture(HEAT_PATH, HEAT_SIZE)


func configure(marker: CourtPlayer, appearances: Appearances, starter: int, kit: PlayerKit = null) -> void:
	_marker = marker
	_previous_position = marker.position
	if kit == null:
		kit = HOME_KIT if marker.team == CourtPlayer.Team.HOME else AWAY_KIT
	_sprite.configure(appearances, starter, kit)


func _process(_delta: float) -> void:
	var movement := _marker.position - _previous_position
	_previous_position = _marker.position
	var moving := movement.length_squared() > 0.015
	var west := _west
	var lateral := movement.y if sideline_facing else movement.x
	if shooting or _marker.has_ball or not _marker.dunk_pose.is_empty():
		west = sideline_facing and _marker.team == CourtPlayer.Team.HOME
	elif absf(lateral) > 0.15:
		west = lateral < 0.0
	if moving != _moving or west != _west or _carrying != _marker.has_ball \
		or _number != _marker.jersey_number or _dunk_pose != _marker.dunk_pose:
		_moving = moving
		_west = west
		_carrying = _marker.has_ball
		_number = _marker.jersey_number
		_dunk_pose = _marker.dunk_pose
		queue_redraw()


func _draw() -> void:
	if has_heat_aura:
		_draw_heat_aura()
	_sprite.draw(self, Vector2.ZERO, _marker.jersey_number, current_pose(), _west, _marker.has_ball)


func _draw_heat_aura() -> void:
	draw_set_transform(Vector2(0, -18), 0.0, Vector2(1.0, 1.18))
	if _heat_texture != null:
		draw_texture(_heat_texture, -Vector2(HEAT_SIZE) * 0.5)
	else:
		draw_circle(Vector2.ZERO, 38.0, Color("#ff6b171c"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 33.0, Color("#ff781e38"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 28.0, Color("#ffad2770"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 22.0, Color("#ffe46b9e"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func current_pose() -> Sprite.Pose:
	if _marker.dunk_pose == &"two_hand":
		return Sprite.Pose.TWO_HAND_DUNK
	if _marker.dunk_pose == &"standard":
		return Sprite.Pose.ONE_HAND_DUNK
	if shooting:
		return Sprite.Pose.SHOT
	return Sprite.Pose.MOVING if _moving else Sprite.Pose.READY


func grip_offset() -> Vector2:
	var west := _west if not sideline_facing else _marker.team == CourtPlayer.Team.HOME
	return Sprite.ball_grip_offset(current_pose(), west, Sprite.PIXEL)


func place_foreground_hand(hand: Sprite2D) -> void:
	var pose := current_pose()
	var west := _marker.team == CourtPlayer.Team.HOME
	var region := Sprite.foreground_rect(pose, west)
	var in_cell := region.position - Sprite.Sheet.rect(pose, west).position
	hand.texture = _sprite.foreground_texture(pose)
	hand.region_rect = region
	hand.scale = scale * Sprite.PIXEL
	hand.position = position + (Sprite.sprite_origin(Vector2.ZERO, Sprite.PIXEL) +
		in_cell * Sprite.PIXEL) * scale
