extends RefCounted
## Authored example supplied to the replay timeline. No live match code reads these data.

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const ReplayCourt := preload("res://scripts/previews/possession_replay_court.gd")
const Action := Timeline.Action
const Team := Timeline.Team

const JERSEYS: Dictionary[StringName, int] = {
	&"home_4": 4, &"home_9": 9, &"home_12": 12, &"home_21": 21, &"home_34": 34,
	&"away_2": 2, &"away_8": 8, &"away_15": 15, &"away_23": 23, &"away_45": 45,
}
const TEAMS: Dictionary[StringName, Team] = {
	&"home_4": Team.HOME, &"home_9": Team.HOME, &"home_12": Team.HOME,
	&"home_21": Team.HOME, &"home_34": Team.HOME, &"away_2": Team.AWAY,
	&"away_8": Team.AWAY, &"away_15": Team.AWAY, &"away_23": Team.AWAY, &"away_45": Team.AWAY,
}

static func create() -> Timeline:
	var starts: Dictionary[StringName, Vector2] = {
		&"home_4": Vector2(490, 252), &"home_9": Vector2(679, 108),
		&"home_12": Vector2(726, 336), &"home_21": Vector2(564, 329),
		&"home_34": Vector2(681, 205), &"away_2": Vector2(560, 261),
		&"away_8": Vector2(717, 129), &"away_15": Vector2(756, 310),
		&"away_23": Vector2(623, 302), &"away_45": Vector2(751, 218),
	}
	var beats: Array[Timeline.Beat] = [
		Timeline.Beat.new(Action.DRIBBLE, &"home_4", 0.95, {
			&"home_4": Vector2(548, 222), &"away_2": Vector2(597, 240),
			&"home_21": Vector2(596, 340), &"away_23": Vector2(648, 314),
		}),
		Timeline.Beat.new(Action.SCREEN, &"home_34", 0.85, {
			&"home_34": Vector2(592, 218), &"home_4": Vector2(563, 189),
			&"away_2": Vector2(588, 255), &"away_45": Vector2(678, 203),
		}),
		Timeline.Beat.new(Action.ROLL, &"home_34", 0.86, {
			&"home_34": Vector2(704, 246), &"home_4": Vector2(638, 165),
			&"away_45": Vector2(738, 236), &"away_2": Vector2(646, 217),
			&"away_8": Vector2(681, 176),
		}),
		Timeline.Beat.new(Action.PASS, &"home_4", 0.53, {}, &"home_9"),
		Timeline.Beat.new(Action.CATCH, &"home_9", 0.32),
		Timeline.Beat.new(Action.SHOT, &"home_9", 0.86, {
			&"away_8": Vector2(713, 138), &"home_34": Vector2(771, 251),
			&"away_2": Vector2(783, 198), &"away_45": Vector2(742, 202),
		}, &"", ReplayCourt.RIGHT_RIM, 3),
		Timeline.Beat.new(Action.HANDOFF, &"away_2", 0.59),
		Timeline.Beat.new(Action.DRIBBLE, &"away_2", 1.85, {
			&"away_2": Vector2(437, 190), &"away_8": Vector2(252, 308),
			&"away_15": Vector2(228, 101), &"away_23": Vector2(302, 130),
			&"away_45": Vector2(278, 209), &"home_4": Vector2(374, 185),
			&"home_9": Vector2(226, 280), &"home_12": Vector2(186, 127),
			&"home_21": Vector2(262, 150), &"home_34": Vector2(208, 215),
		}),
		Timeline.Beat.new(Action.DRIBBLE, &"away_2", 0.92, {
			&"away_2": Vector2(388, 234), &"home_4": Vector2(334, 217),
		}),
		Timeline.Beat.new(Action.SCREEN, &"away_45", 0.83, {
			&"away_45": Vector2(331, 242), &"away_2": Vector2(379, 270),
			&"home_4": Vector2(345, 202), &"home_34": Vector2(251, 230),
		}),
		Timeline.Beat.new(Action.ROLL, &"away_45", 0.89, {
			&"away_45": Vector2(225, 197), &"away_2": Vector2(305, 273),
			&"home_34": Vector2(186, 198), &"home_9": Vector2(272, 257),
			&"home_4": Vector2(342, 253),
		}),
		Timeline.Beat.new(Action.PASS, &"away_2", 0.54, {}, &"away_45"),
		Timeline.Beat.new(Action.CATCH, &"away_45", 0.32),
		Timeline.Beat.new(Action.SHOT, &"away_45", 0.86, {
			&"home_34": Vector2(156, 218), &"home_9": Vector2(232, 268),
		}, &"", ReplayCourt.LEFT_RIM),
		Timeline.Beat.new(Action.REBOUND, &"home_34", 0.69, {
			&"home_34": Vector2(136, 224), &"away_45": Vector2(177, 191),
			&"home_4": Vector2(366, 248), &"away_2": Vector2(285, 239),
		}),
	]
	return Timeline.new(starts, TEAMS, &"home_4", beats)
