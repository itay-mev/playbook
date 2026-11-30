class_name Player
extends Resource

enum Position { PG, SG, SF, PF, C }

@export var id: StringName
@export var display_name: String
@export var position: Position = Position.PG
@export var ability: Ability
@export_range(1, 20, 1, "or_greater") var heat_cap: int = 3:
	set(value):
		heat_cap = maxi(value, 1)
@export_range(0, 10, 1, "or_greater") var exhaustion_per_play: int = 1:
	set(value):
		exhaustion_per_play = maxi(value, 0)
@export_range(0.0, 1.0) var exhaustion_make_penalty: float = 0.05:
	set(value):
		exhaustion_make_penalty = clampf(value, 0.0, 1.0)
