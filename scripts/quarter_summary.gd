class_name QuarterSummary
extends RefCounted
## Pure-logic summary for the "End of Qn" card (#162): the quarter's top
## scorer and its biggest run, computed from GameState's scoring log.
##
## Run rule (questionnaire Q11, implementer formula): a run is a stretch of
## consecutive scoring events in which one side outscores the other by at
## least 8 points while the other side scores at most 2 — so "8-0" and
## "12-2" both count, but a 4-1 stretch does not. The biggest run is the
## qualifying window with the largest margin; ties go to the larger
## for-points, then the earliest window.

## Minimum margin for a stretch to count as a run.
const RUN_MIN_MARGIN := 8
## Most points the trailing side may score inside a run window.
const RUN_MAX_OPPONENT_POINTS := 2


## Build the card's data from one quarter's scoring events.
## `events` are GameState scoring-log entries ({"side": int, "shooter":
## Player, "points": int}); `quarter_label` is e.g. "Q1" or "OT1".
static func summarize(
	events: Array, quarter_label: String, player_score: int, opponent_score: int,
) -> Dictionary:
	var top := top_scorer(events)
	var run := best_run(events)
	var run_text := ""
	if not run.is_empty():
		run_text = "%s %d-%d run" % [
			"Home" if int(run["side"]) == GameState.Side.PLAYER else "Away",
			int(run["for_points"]), int(run["against_points"]),
		]
	var top_name := ""
	var top_points := 0
	var top_side := -1
	if not top.is_empty():
		top_name = (top["player"] as Player).display_name
		top_points = int(top["points"])
		top_side = int(top["side"])
	return {
		"quarter_label": quarter_label,
		"player_score": player_score,
		"opponent_score": opponent_score,
		"top_scorer_name": top_name,
		"top_scorer_points": top_points,
		"top_scorer_side": top_side,
		"run_text": run_text,
	}


## The quarter's top scorer: most points, ties broken by who scored first.
## Returns {} when nobody scored. The `player` value is the scoring Player
## and `side` is the side they scored for.
static func top_scorer(events: Array) -> Dictionary:
	var totals: Dictionary = {}
	var first_seen: Dictionary = {}
	var sides: Dictionary = {}
	for index in events.size():
		var event: Dictionary = events[index]
		var shooter: Player = event.get("shooter")
		var points := int(event.get("points", 0))
		if shooter == null or points <= 0:
			continue
		totals[shooter] = int(totals.get(shooter, 0)) + points
		if not first_seen.has(shooter):
			first_seen[shooter] = index
			sides[shooter] = int(event.get("side", -1))
	var best_player: Player = null
	var best_points := 0
	var best_first := -1
	for player: Player in totals:
		var points := int(totals[player])
		var first := int(first_seen[player])
		if points > best_points or (points == best_points and (best_first < 0 or first < best_first)):
			best_player = player
			best_points = points
			best_first = first
	if best_player == null:
		return {}
	return {"player": best_player, "points": best_points, "side": int(sides[best_player]), "first_event": best_first}


## The quarter's biggest run, or {} when no stretch qualifies.
## Returns {"side": int, "for_points": int, "against_points": int}.
static func best_run(events: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_margin := 0
	var best_for := 0
	for side in [GameState.Side.PLAYER, GameState.Side.OPPONENT]:
		var other := GameState.Side.OPPONENT if side == GameState.Side.PLAYER else GameState.Side.PLAYER
		for start in events.size():
			var for_points := 0
			var against_points := 0
			for end in range(start, events.size()):
				var event: Dictionary = events[end]
				var points := int(event.get("points", 0))
				if int(event.get("side", -1)) == side:
					for_points += points
				elif int(event.get("side", -1)) == other:
					against_points += points
					if against_points > RUN_MAX_OPPONENT_POINTS:
						break
				else:
					continue
				var margin := for_points - against_points
				if margin >= RUN_MIN_MARGIN and (margin > best_margin or (margin == best_margin and for_points > best_for)):
					best = {"side": side, "for_points": for_points, "against_points": against_points}
					best_margin = margin
					best_for = for_points
	return best
