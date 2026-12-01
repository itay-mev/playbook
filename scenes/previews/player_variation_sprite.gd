extends RefCounted

const BallArt := preload("res://scripts/presentation/broadcast_ball.gd")
const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const HOME_KIT := preload("res://resources/player_kits/home.tres")

const Pose := Sprite.Pose
const BALL_OFFSETS := [Vector2(31, -22), Vector2(32, -27), Vector2(28, -48)]


static func draw_player(
	canvas: CanvasItem, anchor: Vector2, appearances: Appearances, starter: int,
	number: int, pose: Sprite.Pose, west: bool, carries: bool, pixel := 1.18
) -> void:
	var sprite := Sprite.new()
	sprite.configure(appearances, starter, HOME_KIT)
	sprite.draw(canvas, anchor, number, pose, west, carries, pixel)
	if carries:
		var offset: Vector2 = BALL_OFFSETS[pose]
		if west:
			offset.x = -offset.x
		var center := anchor + offset * (pixel / 2)
		var top_left := center - Vector2.ONE * (BallArt.DIAMETER / 4.0) * pixel
		Sprite.Pixels.draw_pixels(canvas, top_left, BallArt.CELL, BallArt.INKS, false, pixel)
