extends GutTest
## QuarterSummary (#162): top scorer and biggest run for the "End of Qn" card,
## plus the GameState scoring log that feeds it.

const PLAYER := GameState.Side.PLAYER
const OPPONENT := GameState.Side.OPPONENT


func _player_at(position: Player.Position, display_name: String) -> Player:
	var player := Player.new()
	player.id = StringName("summary_" + display_name.to_lower())
	player.display_name = display_name
	player.position = position
	player.stats = PlayerStats.for_position(position)
	return player


func _event(side: int, shooter: Player, points: int) -> Dictionary:
	return {"quarter": 1, "side": side, "shooter": shooter, "points": points}


func test_8_0_stretch_counts_as_a_run() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var events := [_event(PLAYER, guard, 3), _event(PLAYER, guard, 3), _event(PLAYER, guard, 2)]

	var run := QuarterSummary.best_run(events)

	assert_eq(run["side"], PLAYER)
	assert_eq(run["for_points"], 8)
	assert_eq(run["against_points"], 0)


func test_12_2_stretch_counts_as_a_run() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var away := _player_at(Player.Position.SG, "Away SG")
	var events := [
		_event(PLAYER, guard, 3), _event(OPPONENT, away, 2), _event(PLAYER, guard, 3),
		_event(PLAYER, guard, 3), _event(PLAYER, guard, 3),
	]

	var run := QuarterSummary.best_run(events)

	assert_eq(run["side"], PLAYER)
	assert_eq(run["for_points"], 12)
	assert_eq(run["against_points"], 2)


func test_4_1_stretch_is_not_a_run() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var away := _player_at(Player.Position.SG, "Away SG")
	var events := [_event(PLAYER, guard, 2), _event(OPPONENT, away, 1), _event(PLAYER, guard, 2)]

	assert_true(QuarterSummary.best_run(events).is_empty())


func test_no_scoring_means_no_run_and_no_top_scorer() -> void:
	assert_true(QuarterSummary.best_run([]).is_empty())
	assert_true(QuarterSummary.top_scorer([]).is_empty())
	var summary := QuarterSummary.summarize([], "Q1", 0, 0)
	assert_eq(summary["run_text"], "")
	assert_eq(summary["top_scorer_points"], 0)


func test_run_can_belong_to_the_away_side() -> void:
	var away := _player_at(Player.Position.SG, "Away SG")
	var events := [_event(OPPONENT, away, 3), _event(OPPONENT, away, 3), _event(OPPONENT, away, 2)]

	var run := QuarterSummary.best_run(events)

	assert_eq(run["side"], OPPONENT)
	assert_eq(run["for_points"], 8)


func test_biggest_run_wins_when_two_stretches_qualify() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var away := _player_at(Player.Position.SG, "Away SG")
	var events := [
		_event(PLAYER, guard, 3), _event(PLAYER, guard, 3), _event(PLAYER, guard, 2),
		_event(OPPONENT, away, 3), _event(OPPONENT, away, 3), _event(OPPONENT, away, 3),
		_event(OPPONENT, away, 3),
	]

	var run := QuarterSummary.best_run(events)

	assert_eq(run["side"], OPPONENT)
	assert_eq(run["for_points"], 12)
	assert_eq(run["against_points"], 0)


func test_run_excludes_trailing_opponent_points_when_they_lower_the_margin() -> void:
	# Five straight makes, then the away side answers: the run is 15-0 —
	# the trailing basket ends the stretch, it does not join it.
	var guard := _player_at(Player.Position.PG, "Dame")
	var away := _player_at(Player.Position.SG, "Away SG")
	var events: Array = []
	for _made: int in range(5):
		events.append(_event(PLAYER, guard, 3))
	events.append(_event(OPPONENT, away, 2))

	var run := QuarterSummary.best_run(events)

	assert_eq(run["side"], PLAYER)
	assert_eq(run["for_points"], 15)
	assert_eq(run["against_points"], 0)


func test_top_scorer_is_the_quarter_highest_and_ties_go_to_the_first_scorer() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var wing := _player_at(Player.Position.SG, "Wing")
	var away := _player_at(Player.Position.SF, "Away SF")
	var events := [
		_event(PLAYER, guard, 2), _event(PLAYER, wing, 3), _event(OPPONENT, away, 3),
		_event(PLAYER, guard, 3), _event(PLAYER, wing, 2),
	]

	var top := QuarterSummary.top_scorer(events)

	assert_same(top["player"], guard)
	assert_eq(top["points"], 5)
	assert_eq(top["side"], PLAYER)


func test_summarize_builds_the_card_lines() -> void:
	var guard := _player_at(Player.Position.PG, "Dame")
	var away := _player_at(Player.Position.SG, "Away SG")
	var events := [
		_event(PLAYER, guard, 3), _event(OPPONENT, away, 2), _event(PLAYER, guard, 3),
		_event(PLAYER, guard, 3), _event(PLAYER, guard, 3),
	]

	var summary := QuarterSummary.summarize(events, "Q1", 12, 2)

	assert_eq(summary["quarter_label"], "Q1")
	assert_eq(summary["player_score"], 12)
	assert_eq(summary["opponent_score"], 2)
	assert_eq(summary["top_scorer_name"], "Dame")
	assert_eq(summary["top_scorer_points"], 12)
	assert_eq(summary["top_scorer_side"], PLAYER)
	assert_eq(summary["run_text"], "Home 12-2 run")


func test_scoring_log_records_a_made_shot_and_ignores_a_miss() -> void:
	var game := AlphaMatch.start([], 1, false)
	var shot := Play.new()
	shot.id = &"summary_test_shot"
	shot.shot_stat = PlayerStats.Stat.CLOSE_SHOT
	shot.call_cost = 1
	shot.make_chance = 1.0
	game._hand = [shot]

	var outcome := game.resolve_call(0, game.roster[0])

	assert_eq(outcome.result, GameState.PlayResult.MAKE)
	var events := game.get_quarter_scoring(1)
	assert_eq(events.size(), 1)
	assert_eq(int(events[0]["quarter"]), 1)
	assert_eq(int(events[0]["side"]), PLAYER)
	assert_same(events[0]["shooter"], game.roster[0])
	assert_eq(int(events[0]["points"]), 2)

	# A fresh game: the made shot above ended the player possession, so a
	# second call on the same game would be ILLEGAL, not a miss.
	var miss_game := AlphaMatch.start([], 2, false)
	var miss := Play.new()
	miss.id = &"summary_test_miss"
	miss.shot_stat = PlayerStats.Stat.CLOSE_SHOT
	miss.call_cost = 1
	miss.make_chance = 0.0
	miss_game._hand = [miss]
	var miss_outcome := miss_game.resolve_call(0, miss_game.roster[0])
	assert_eq(miss_outcome.result, GameState.PlayResult.MISS)
	assert_eq(miss_game.get_quarter_scoring(1).size(), 0)


func test_scoring_log_is_scoped_to_the_quarter() -> void:
	var game := AlphaMatch.start([], 1, false)
	var shot := Play.new()
	shot.id = &"summary_quarter_shot"
	shot.shot_stat = PlayerStats.Stat.CLOSE_SHOT
	shot.call_cost = 1
	shot.make_chance = 1.0
	game._hand = [shot]
	assert_eq(game.resolve_call(0, game.roster[0]).result, GameState.PlayResult.MAKE)

	for _possession: int in range(game.possessions_per_side_per_quarter * 2):
		game.resolve_end_possession()
	assert_eq(game.quarter, 2)
	assert_eq(game.get_quarter_scoring(1).size(), 1)
	# The filter itself, without gameplay nondeterminism in Q2:
	game._scoring_log.append({
		"quarter": 2, "side": OPPONENT, "shooter": game.opponent_roster[0], "points": 3,
	})
	assert_eq(game.get_quarter_scoring(2).size(), 1)
	assert_eq(game.get_quarter_scoring(1).size(), 1)
	assert_eq(int(game.get_quarter_scoring(2)[0]["points"]), 3)
