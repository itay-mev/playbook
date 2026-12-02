class_name RimProtector
extends Ability

const CONTEST_POINT_REDUCTION: int = 1
const POST_MAKE_BONUS: float = 0.20
const POST_EXTRA_EXHAUSTION: int = 1
const INTERIOR_CONTEST_BONUS: float = 0.0015
const BLOCK_CONTEST_BONUS: float = 0.0015


func on_play_through(player: Player, context: PlayContext) -> void:
	if context.role == PlayContext.Role.DEFENDER:
		context.points -= CONTEST_POINT_REDUCTION
		if context.play.resolution == Play.Resolution.SHOT and context.play.shot_stat in [
			PlayerStats.Stat.CLOSE_SHOT, PlayerStats.Stat.DRIVING_LAYUP,
		]:
			# The rim protector's own interior defense and block stack on the
			# generic paint contest. Neutral 50 adds nothing.
			var interior := maxi(
				player.stat_value(PlayerStats.Stat.INTERIOR_DEFENSE) - PlayerStats.NEUTRAL, 0,
			)
			var block := maxi(player.stat_value(PlayerStats.Stat.BLOCK) - PlayerStats.NEUTRAL, 0)
			context.block_chance += float(block) * BLOCK_CONTEST_BONUS
			context.make_chance -= float(interior) * INTERIOR_CONTEST_BONUS \
				+ float(block) * BLOCK_CONTEST_BONUS
	elif context.role == PlayContext.Role.SHOOTER and &"post" in context.play.tags:
		context.make_chance += POST_MAKE_BONUS
		context.extra_exhaustion[player] = POST_EXTRA_EXHAUSTION
