class_name Player
extends Resource

enum Position { PG, SG, SF, PF, C }

@export var id: StringName
@export var display_name: String
@export var position: Position = Position.PG
