class_name BusTravelView
extends Control

signal arrived

const FrameArt := preload("res://scripts/presentation/frame_art.gd")
const BUS := preload("res://assets/sprites/travel/bus.png")
const REFERENCE_SIZE := Vector2(1152, 648)
const DURATION := 2.4
const SPRITE_SCALE := 4.0
const SCENE_FRAME := Rect2(0, 0, 384, 216)
const LANE_TILE := Rect2(0, 216, 60, 2)
const ROOF_Y := 289.0

var coach_id: String
var exterior: Texture2D
var speed := 1.0
var _portrait: Texture2D
var _elapsed := 0.0
var _road: Control


func _ready() -> void:
	name = "BusTravel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if exterior == null:
		exterior = TravelScenePool.load_default().scene_for_trip(0, 0)
	_road = Control.new()
	_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_road.draw.connect(_draw_drive)
	add_child(_road)
	_road.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if CoachCatalog.has_id(coach_id):
		_portrait = FrameArt.load_texture("coaches/%s" % coach_id)


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed = minf(DURATION, _elapsed + delta * speed)
	_road.queue_redraw()
	if _elapsed >= DURATION:
		set_process(false)
		arrived.emit()


func _draw_drive() -> void:
	var progress := _elapsed / DURATION
	_road.draw_set_transform(Vector2.ZERO, 0.0, size / REFERENCE_SIZE)
	if exterior != null:
		_road.draw_texture_rect_region(exterior, Rect2(Vector2.ZERO, REFERENCE_SIZE), SCENE_FRAME)
		var pitch := LANE_TILE.size.x * 3.0
		var offset := roundf(fposmod(720.0 * progress, pitch))
		for dash: int in range(8):
			var destination := Rect2(dash * pitch - offset, 498, pitch, LANE_TILE.size.y * 3)
			_road.draw_texture_rect_region(exterior, destination, LANE_TILE)

	var bus_shift := -lerpf(888.0, 0.0, smoothstep(0.0, 0.24, progress))
	bus_shift += lerpf(0.0, 888.0, smoothstep(0.76, 1.0, progress))
	bus_shift = roundf(bus_shift)
	_road.draw_rect(Rect2(273.0 + bus_shift, 453, 598, 12), PlaybookTheme.INK)
	_draw_coach(bus_shift, progress)
	_road.draw_texture_rect(BUS, Rect2(Vector2(288.0 + bus_shift, 269),
		BUS.get_size() * SPRITE_SCALE), false)


func _draw_coach(bus_shift: float, progress: float) -> void:
	if _portrait == null:
		return
	var peek := smoothstep(0.20, 0.42, progress) * (1.0 - smoothstep(0.70, 0.83, progress))
	var height := floorf(27.0 * peek)
	if height < 1.0:
		return
	var source := Rect2(Vector2.ZERO, Vector2(_portrait.get_width(), height))
	var origin := Vector2(640.0 + bus_shift, ROOF_Y - height * SPRITE_SCALE)
	_road.draw_texture_rect_region(_portrait, Rect2(origin, source.size * SPRITE_SCALE), source)
