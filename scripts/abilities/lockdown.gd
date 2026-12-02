class_name Lockdown
extends Ability

const STEAL_SCALING: float = 0.008

@export_range(0.0, 1.0) var turnover_chance: float = 0.35


func on_play_through(player: Player, context: PlayContext) -> void:
	if context.role != PlayContext.Role.DEFENDER:
		return
	# The base 35% stays exact at neutral 50; elite Steal defenders force more.
	var steal_delta := player.stat_value(PlayerStats.Stat.STEAL) - PlayerStats.NEUTRAL
	var scaled := turnover_chance * clampf(1.0 + float(steal_delta) * STEAL_SCALING, 0.5, 2.0)
	context.turnover_chance = maxf(context.turnover_chance, scaled)
