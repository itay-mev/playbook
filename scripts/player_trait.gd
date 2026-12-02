class_name PlayerTrait
extends Resource
## A persistent, single-tier playstyle assigned to one player.

@export var id: StringName
@export var display_name: String
@export_multiline var draft_copy: String
@export_multiline var upside_description: String
@export_multiline var drawback_description: String
## Effect dictionaries use `kind`, `value`, and `trigger` StringName fields.
@export var upside_effects: Array[Dictionary] = []
@export var drawback_effects: Array[Dictionary] = []
@export var unlocked_play_ids: Array[StringName] = []
@export var unlocked_play_names: Array[String] = []
