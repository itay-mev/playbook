class_name Play
extends Resource

@export var id: StringName
@export var display_name: String
@export_range(1, 3) var call_cost: int = 1:
	set(value):
		call_cost = clampi(value, 1, 3)
