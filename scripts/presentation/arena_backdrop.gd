class_name ArenaBackdrop
extends Control
## Full-viewport artwork for menu, selection, event and result screens.

enum Scene { ARENA, FILM_ROOM, DRAFT_STAGE, SIGNING_OFFICE, TRADE_OFFICE, LOCKER_ROOM, RESULTS_TUNNEL }

const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const BACKDROP_PATH := "res://assets/sprites/backdrops/arena_backdrop.png"
const BACKDROP_SIZE := Vector2i(1152, 648)
const EVENT_PATHS := {
	Scene.FILM_ROOM: "film_room",
	Scene.DRAFT_STAGE: "draft_stage",
	Scene.SIGNING_OFFICE: "signing_office",
	Scene.TRADE_OFFICE: "trade_office",
	Scene.LOCKER_ROOM: "locker_room",
	Scene.RESULTS_TUNNEL: "results_tunnel",
}

var backdrop_scene := Scene.ARENA:
	set(value):
		if backdrop_scene == value:
			return
		backdrop_scene = value
		if is_node_ready():
			_load_backdrop()

var _backdrop_texture: Texture2D


func _ready() -> void:
	_load_backdrop()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _load_backdrop() -> void:
	var path := BACKDROP_PATH
	if backdrop_scene != Scene.ARENA:
		path = "res://assets/sprites/events/%s.png" % EVENT_PATHS[backdrop_scene]
	_backdrop_texture = OptionalSpriteSheet.load_texture(path, BACKDROP_SIZE)
	if _backdrop_texture == null and backdrop_scene != Scene.ARENA:
		_backdrop_texture = OptionalSpriteSheet.load_texture(BACKDROP_PATH, BACKDROP_SIZE)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var area := Rect2(Vector2.ZERO, size)
	if _backdrop_texture != null:
		draw_texture_rect(_backdrop_texture, area, false)
		return
	draw_rect(area, PlaybookTheme.ARENA)
	if backdrop_scene == Scene.ARENA:
		_draw_crowd(w, h)
		_draw_floor(w, h)


func _draw_crowd(w: float, h: float) -> void:
	var band := h * 0.16
	# Two seating tiers, the lower one a shade darker, with a rail line
	# between the stands and the arena floor.
	draw_rect(Rect2(0, 0, w, band * 0.45), PlaybookTheme.ARENA_PANEL)
	draw_rect(Rect2(0, band * 0.55, w, band * 0.45), PlaybookTheme.ARENA_PANEL.darkened(0.18))
	draw_line(Vector2(0, band), Vector2(w, band), PlaybookTheme.ARENA_LINE, 2.0)
	# Fan dots, two staggered rows. Deterministic placement so the crowd
	# never shimmers between frames.
	var tones: Array[Color] = [
		PlaybookTheme.ARENA_MUTED,
		PlaybookTheme.ARENA_LINE,
		PlaybookTheme.ARENA_PANEL.lightened(0.14),
	]
	for row: int in 2:
		var y := band * (0.22 + 0.5 * row)
		var pitch := 26.0
		var x := 13.0 + float(row * 11)
		var index := row
		while x < w:
			draw_circle(Vector2(x, y), 5.0, tones[index % tones.size()])
			x += pitch
			index += 1


func _draw_floor(w: float, h: float) -> void:
	var top := h * 0.82
	draw_rect(Rect2(0, top, w, h - top), PlaybookTheme.WOOD.darkened(0.62))
	# No hard edge line at the top of the floor: the status line and other
	# low content sit near this boundary, and a line through the text reads
	# as struck-through. The tonal step to the dark floor is edge enough.
	var marking := PlaybookTheme.WOOD.lightened(0.12)
	# Center line and center circle, dim warm wood on the dark floor.
	var mid := w * 0.5
	draw_line(Vector2(mid, top), Vector2(mid, h), marking, 2.0)
	draw_arc(Vector2(mid, h), h * 0.075, PI, TAU, 32, marking, 2.0, true)
	# Maroon keys at each end, dimmed so the cream cards stay the focus.
	var key_w := w * 0.07
	var key_h := (h - top) * 0.64
	var key_y := top + (h - top) * 0.18
	var key_color := PlaybookTheme.MAROON.darkened(0.5)
	draw_rect(Rect2(0, key_y, key_w, key_h), key_color)
	draw_rect(Rect2(w - key_w, key_y, key_w, key_h), key_color)
