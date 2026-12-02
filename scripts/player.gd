class_name Player
extends Resource

enum Position { PG, SG, SF, PF, C }

@export var id: StringName
@export var display_name: String
@export var position: Position = Position.PG
@export var ability: Ability
## Optional skills are distinct from the player's positional ability.
@export var skills: Array[PlayerSkill] = []
## An empty array keeps legacy and authored players unchanged.
@export var traits: Array[PlayerTrait] = []
## Leave empty for legacy fixtures: a missing sheet reads as 50 in every attribute.
@export var stats: PlayerStats
@export_range(1, 20, 1, "or_greater") var heat_cap: int = 3:
	set(value):
		heat_cap = maxi(value, 1)
@export_range(0, 10, 1, "or_greater") var exhaustion_per_play: int = 1:
	set(value):
		exhaustion_per_play = maxi(value, 0)
@export_range(0.0, 1.0) var exhaustion_make_penalty: float = 0.05:
	set(value):
		exhaustion_make_penalty = clampf(value, 0.0, 1.0)


## Neutral 50 when the player has no attribute sheet, so legacy fixtures keep
## their authored make, turnover, and rebound chances exactly.
func stat_value(stat: PlayerStats.Stat) -> int:
	return stats.value_of(stat) if stats != null else PlayerStats.NEUTRAL


func has_trait(trait_id: StringName) -> bool:
	for player_trait: PlayerTrait in traits:
		if player_trait != null and player_trait.id == trait_id:
			return true
	return false


func trait_copy() -> String:
	for player_trait: PlayerTrait in traits:
		if player_trait != null:
			return player_trait.draft_copy
	return ""
