extends Node2D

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
var _dunk_stage := -1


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
	var dunk_stage := clampi(floori(_marker.dunk_progress * 4.0), 0, 3)
	var lateral := movement.y if sideline_facing else movement.x
	if shooting or _marker.has_ball:
		west = sideline_facing and _marker.team == CourtPlayer.Team.HOME
	elif absf(lateral) > 0.15:
		west = lateral < 0.0
	if moving != _moving or west != _west or _carrying != _marker.has_ball \
		or _number != _marker.jersey_number or _dunk_pose != _marker.dunk_pose \
		or _dunk_stage != dunk_stage:
		_moving = moving
		_west = west
		_carrying = _marker.has_ball
		_number = _marker.jersey_number
		_dunk_pose = _marker.dunk_pose
		_dunk_stage = dunk_stage
		queue_redraw()


func _draw() -> void:
	if has_heat_aura:
		draw_set_transform(Vector2(0, -18), 0.0, Vector2(1.0, 1.18))
		draw_circle(Vector2.ZERO, 38.0, Color("#ff6b171c"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 33.0, Color("#ff781e38"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 28.0, Color("#ffad2770"), true, -1.0, true)
		draw_circle(Vector2.ZERO, 22.0, Color("#ffe46b9e"), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	var pose := Sprite.Pose.SHOT if shooting else (Sprite.Pose.MOVING if _moving else Sprite.Pose.READY)
	pose = _pose_for_dunk(_marker.dunk_pose, pose, _marker.dunk_progress)
	_sprite.draw(self, Vector2.ZERO, _marker.jersey_number, pose, _west, _marker.has_ball,
		Sprite.PIXEL, _marker.dunk_progress)


func _pose_for_dunk(
	dunk_style: StringName, fallback: Sprite.Pose, progress: float = 1.0,
) -> Sprite.Pose:
	match dunk_style:
		&"standard":
			return Sprite.Pose.ONE_HAND_DUNK
		&"two_hand":
			return Sprite.Pose.TWO_HAND_DUNK
		&"tomahawk":
			return Sprite.Pose.TOMAHAWK_DUNK if progress >= 0.55 else Sprite.Pose.TOMAHAWK_WINDUP
		&"windmill":
			return Sprite.Pose.WINDMILL_DUNK if progress >= 0.55 else Sprite.Pose.WINDMILL_WINDUP
	return fallback
