class_name Sharpshooter
extends Ability

const THREE_POINT_BONUS: float = 0.15


func on_play_through(_player: Player, context: PlayContext) -> void:
	if context.role == PlayContext.Role.SHOOTER and context.play.points == 3:
		context.make_chance += THREE_POINT_BONUS
