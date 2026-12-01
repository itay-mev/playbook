class_name GlassCleaner
extends Ability

@export_range(0.0, 1.0) var rebound_chance: float = 0.35


func on_play_through(player: Player, context: PlayContext) -> void:
	if context.role in [PlayContext.Role.SHOOTER, PlayContext.Role.PARTNER,
		PlayContext.Role.SCREENER, PlayContext.Role.REBOUNDER] and rebound_chance > context.rebound_chance:
		context.rebound_chance = rebound_chance
		context.offensive_rebounder = player
