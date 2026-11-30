class_name Lockdown
extends Ability

@export_range(0.0, 1.0) var turnover_chance: float = 0.35


func on_play_through(_player: Player, context: PlayContext) -> void:
	if context.role == PlayContext.Role.DEFENDER:
		context.turnover_chance = turnover_chance
