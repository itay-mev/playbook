class_name GlassCleaner
extends Ability

@export_range(0.0, 1.0) var rebound_chance: float = 0.35


func on_play_through(_player: Player, context: PlayContext) -> void:
	if context.role != PlayContext.Role.DEFENDER:
		context.rebound_chance = maxf(context.rebound_chance, rebound_chance)
