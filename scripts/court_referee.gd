class_name CourtReferee
extends Node2D
## Persistent, presentation-only official. Frame order matches referee.ase.

enum Pose { READY, MOVING, FOUL }

const SHEET_PATH := "res://assets/sprites/referee/referee.png"
const Sheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const PlayerArt := preload("res://scripts/presentation/player_sprite.gd")

var _sheet: Texture2D
var home_position := Vector2(22.0, 300.0)
var handoff_active := false
var in_handoff := false
var pose := Pose.READY:
	set(value):
		if pose != value:
			pose = value
			queue_redraw()


func _ready() -> void:
	position = home_position
	_sheet = Sheet.load_texture(SHEET_PATH, Vector2i(PlayerArt.CELL.x * Pose.size(), PlayerArt.CELL.y))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func hand_position(full_court: bool, attack_direction: float) -> Vector2:
	# The broadcast camera maps court Y to screen X and adds the ball's height.
	# Release from the hand facing the free-throw line at either basket.
	if full_court:
		return to_global(Vector2(-13.0, -35.0 * attack_direction))
	return to_global(Vector2(19.0, -21.0))


func call_foul(_event: GameState.PossessionEvent = null) -> void:
	pose = Pose.FOUL


## Reserved role hook for future announcements.
func announce(_message: String) -> void:
	pass


func _draw() -> void:
	var cell := Vector2(PlayerArt.CELL)
	var origin := PlayerArt.GROUND_OFFSET - Vector2(PlayerArt.ANCHOR) * PlayerArt.PIXEL
	var source := Rect2(Vector2(cell.x * pose, 0), cell)
	draw_set_transform(PlayerArt.GROUND_OFFSET, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 18.0, PlayerArt.SHADOW)
	draw_set_transform(Vector2.ZERO)
	if _sheet != null:
		draw_texture_rect_region(_sheet, Rect2(origin, cell * PlayerArt.PIXEL), source)
		return
	var center := PlayerArt.GROUND_OFFSET - Vector2(0.0, 32.0)
	draw_circle(center, 17.0, Color("#191d2a"))
	draw_circle(center, 14.0, Color("#fff4db"))
	draw_rect(Rect2(center - Vector2(8.0, 9.0), Vector2(4.0, 18.0)), Color("#191d2a"))
	draw_rect(Rect2(center + Vector2(4.0, -9.0), Vector2(4.0, 18.0)), Color("#191d2a"))
