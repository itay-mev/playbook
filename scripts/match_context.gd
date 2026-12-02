class_name MatchContext
extends RefCounted
## Shared match situation rules used by field goals and awarded free throws.

const PRESSURE_PENALTY: float = 0.05
const CLOSE_SCORE_GAP: int = 5
const CLOSE_LATE_REMAINING_POSSESSIONS: int = 2


static func is_trailing(own_score: int, opponent_score: int) -> bool:
	return own_score < opponent_score


static func is_cold(shooter_heat: int) -> bool:
	return shooter_heat <= 0


static func pressure_penalty(
	own_score: int, opponent_score: int, shooter_heat: int, stoic_exempt: bool = false,
) -> float:
	if stoic_exempt or (not is_trailing(own_score, opponent_score) and not is_cold(shooter_heat)):
		return 0.0
	return PRESSURE_PENALTY


static func is_close_and_late(
	own_score: int, opponent_score: int, remaining_possessions: int,
) -> bool:
	return remaining_possessions <= CLOSE_LATE_REMAINING_POSSESSIONS \
		and abs(own_score - opponent_score) <= CLOSE_SCORE_GAP


static func deep_shot_is_eligible(play: Play, has_gunner: bool) -> bool:
	return play == null or not play.requires_gunner_for_deep_range or has_gunner
