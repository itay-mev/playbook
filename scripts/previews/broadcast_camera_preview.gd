extends "res://scripts/previews/possession_replay_preview.gd"

@onready var _angled_court: ReplayCourt = %AngledCourt
@onready var _sideline: Button = %Sideline
@onready var _overhead: Button = %Overhead


func _ready() -> void:
	_angled_court.replay = _replay
	_angled_court.jersey_numbers = Fixture.JERSEYS
	_sideline.pressed.connect(_show_sideline.bind(true))
	_overhead.pressed.connect(_show_sideline.bind(false))
	super._ready()


func _fit_court() -> void:
	super._fit_court()
	_angled_court.scale = _court.scale
	_angled_court.position = _court.position


func _refresh() -> void:
	super._refresh()
	if _angled_court.visible:
		_angled_court.queue_redraw()


func _show_sideline(enabled: bool) -> void:
	_angled_court.visible = enabled
	_court.visible = not enabled
	_refresh()
