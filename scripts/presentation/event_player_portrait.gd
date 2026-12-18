class_name EventPlayerPortrait
extends Control
## Pixel headshot using the saved appearance attached to this player profile.

const Appearances := preload("res://scripts/starter_appearances.gd")
const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const FrameArt := preload("res://scripts/presentation/frame_art.gd")

var _frame := FrameArt.load_texture("event_portrait", Vector2i(60, 60))

var _sprite := Sprite.new()
var _configured := false


func configure(player: Player, base: StarterAppearances, appearance_index: int,
		profile: Dictionary) -> void:
	var appearances := base if base != null else Appearances.new()
	if not profile.is_empty():
		appearances = Appearances.new(appearances.catalog)
		appearances.reset(appearance_index)
		for field: Variant in profile:
			appearances.set_id(appearance_index, str(field), str(profile[field]))
	_sprite.configure(appearances, appearance_index, PlayerArt.HOME_KIT)
	custom_minimum_size = Vector2(66, 66)
	_configured = true
	queue_redraw()


func _draw() -> void:
	if not _configured:
		return
	var center := size * 0.5
	if not FrameArt.draw_portrait(self, _frame, center):
		draw_circle(center, 28.0, PlaybookTheme.ARENA_LINE)
		draw_arc(center, 28.0, 0.0, TAU, 48, PlaybookTheme.WOOD.lightened(0.22), 2.0, true)
	_sprite.draw_headshot(self, center, 3.0)
