class_name FloorGeneral
extends Ability


func on_play_through(_player: Player, context: PlayContext) -> void:
	if context.role != PlayContext.Role.DEFENDER and context.first_play_through:
		context.call_cost -= 1
