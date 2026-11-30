class_name RimProtector
extends Ability

const CONTEST_POINT_REDUCTION: int = 1
const POST_MAKE_BONUS: float = 0.20
const POST_EXTRA_EXHAUSTION: int = 1


func on_play_through(player: Player, context: PlayContext) -> void:
	if context.role == PlayContext.Role.DEFENDER:
		context.points -= CONTEST_POINT_REDUCTION
	elif context.role == PlayContext.Role.SHOOTER and &"post" in context.play.tags:
		context.make_chance += POST_MAKE_BONUS
		context.extra_exhaustion[player] = POST_EXTRA_EXHAUSTION
