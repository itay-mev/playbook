extends Control
## Reuses the approved pixel player renderer for the in-match roster portrait.

const Appearances := preload("res://scripts/starter_appearances.gd")
const Sprite := preload("res://scripts/presentation/player_sprite.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const EXHAUSTION_RING_THRESHOLD: int = 6
const FrameArt := preload("res://scripts/presentation/frame_art.gd")

var _frame := FrameArt.load_texture("roster_portrait", Vector2i(56, 56))

var _sprite := Sprite.new()
var _player: Player
var _heat: int = 0
var _exhaustion: int = 0


func configure(
	player: Player, base_appearances: Appearances, appearance_index: int,
	profile: Dictionary, heat: int, exhaustion: int,
) -> void:
	_player = player
	_heat = heat
	_exhaustion = exhaustion
	var appearances := base_appearances
	if appearances == null:
		appearances = Appearances.new()
	if not profile.is_empty():
		var player_appearances := Appearances.new(appearances.catalog)
		player_appearances.reset(appearance_index)
		for field: Variant in profile:
			player_appearances.set_id(appearance_index, str(field), str(profile[field]))
		appearances = player_appearances
	_sprite.configure(appearances, appearance_index, PlayerArt.HOME_KIT)
	custom_minimum_size = Vector2(54, 60)
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var center := size * 0.5
	if not FrameArt.draw_portrait(self, _frame, center):
		draw_arc(center, 26.0, 0.0, TAU, 48, Color("#c3a77a36"), 1.5, true)
	if _exhaustion >= EXHAUSTION_RING_THRESHOLD:
		draw_arc(center, 26.0, 0.0, TAU, 48, Color("#9bc8e052"), 2.0, true)
	if _heat >= _player.heat_cap:
		# Two low-alpha flame strokes mark the heat check without obscuring the
		# player's approved appearance or making the portrait glow loudly.
		draw_arc(center, 23.5, 0.0, TAU, 48, Color("#e99b5d50"), 1.5, true)
		var flame := center + Vector2(19.0, -19.0)
		draw_colored_polygon(
			PackedVector2Array([
				flame + Vector2(-4.0, 5.0), flame + Vector2(-2.0, -3.0),
				flame + Vector2(0.0, 0.0), flame + Vector2(2.0, -6.0),
				flame + Vector2(5.0, 5.0),
			]),
			Color("#e99b5d72"),
		)
	_draw_player(center)


func _draw_player(center: Vector2) -> void:
	_sprite.draw_headshot(self, center, 3.0)
