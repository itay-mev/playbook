class_name Play
extends Resource

@export var id: StringName
@export var display_name: String
@export_range(1, 3) var call_cost: int = 1:
	set(value):
		call_cost = clampi(value, 1, 3)
@export_range(1, 3) var points: int = 2:
	set(value):
		points = clampi(value, 1, 3)
@export_range(0.0, 1.0) var make_chance: float = 1.0
@export var tags: Array[StringName] = []
@export var previous_play_tag: StringName
@export_range(0.0, 1.0) var chain_make_bonus: float = 0.0
@export var is_heat_check: bool = false
## A successful offensive rebound overrides this when the shot misses.
@export var ends_possession_on_miss: bool = false
## An accepted call queues one extra Play Call on that side's next possession.
@export var grants_next_possession_call: bool = false


func supports_partner() -> bool:
	return &"pick_and_roll" in tags
