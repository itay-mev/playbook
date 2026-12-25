extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Driver := preload("res://scripts/autonomous_match.gd")
const Side := GameState.Side
const Kind := GameState.EventKind
const Reason := GameState.EndReason
const Coverage := ScreenDefense.Coverage


func _play(driver: Driver) -> Array:
	var game := driver.game
	var trace: Array = []
	while not game.is_final and trace.size() < 100:
		var side := game.active_side
		var holder := game.ball_handler
		var points := [0, 0]
		var ended := 0
		var kinds: Array[int] = []
		var home := game.player_score
		var away := game.opponent_score
		var events := driver.play_trip()
		if events.is_empty():
			fail_test("No action on trip %d" % trace.size())
			break
		for event in events:
			kinds.append(event.kind)
			if event.kind == Kind.POSSESSION_ENDED:
				ended += 1
				assert_eq(event.side, side)
				assert_false(event.reason in [Reason.NO_LEGAL_CALL, Reason.AI_CALL_LIMIT])
			points[event.side] += event.points
		assert_eq(ended, 1)
		assert_false(Kind.CALL_ACCEPTED in kinds or Kind.COACHING_OPPORTUNITY in kinds)
		assert_eq(game.player_score, home + points[0])
		assert_eq(game.opponent_score, away + points[1])
		var last: GameState.PossessionEvent = events.back()
		if game.is_final:
			assert_eq(last.kind, Kind.BUZZER)
		else:
			assert_eq(last.kind, Kind.POSSESSION_STARTED)
			assert_ne(side, game.active_side)
			assert_same(game.ball_handler, last.ball_handler)
			assert_true(game.can_player_enter(game.ball_handler))
		trace.append([side, holder.id, kinds, game.player_score, game.opponent_score])
	assert_true(game.is_final)
	assert_ne(game.player_score, game.opponent_score)
	assert_true(driver.play_trip().is_empty())
	return trace


func test_four_quarters_without_card_input_match_a_full_hand_and_repeat() -> void:
	var game := AlphaMatch.start([], 342, false, [], true)
	var full := _play(Driver.new(game, 91))
	var empty := AlphaMatch.start([], 342, false, [], true, &"", [], Deck.new())
	empty._draw_piles[Side.OPPONENT].clear()
	var replay := _play(Driver.new(empty, 91))
	assert_eq(full, replay)
	assert_eq(full.size(), 40 + game.overtime_number * 6)
	assert_eq(game._exhaustion_rng.state, empty._exhaustion_rng.state)
	assert_eq(game._rng.state, empty._rng.state)
	print("Autonomous match seed 342, trips ", full.size(), ", final ", game.player_score, "-", game.opponent_score)


func test_empty_unaffordable_and_zero_calls_keep_the_same_basketball() -> void:
	var expected: Array = []
	for scenario in 4:
		var game := AlphaMatch.start([], 61, false)
		if scenario == 1:
			game._hand.clear()
		elif scenario == 2:
			game._hand.assign([Driver.Screen.TWO])
			game._play_calls = 1
		elif scenario == 3:
			game._play_calls = 0
		var driver := Driver.new(game, 2)
		var before := game._exhaustion_rng.state
		var events := driver.play_trip(null, null, true)
		assert_true(game._events_end_possession(events))
		assert_ne(before, game._exhaustion_rng.state)
		assert_not_null(driver.last_screen)
		var trace: Array = []
		for event in events:
			assert_ne(event.kind, Kind.CALL_ACCEPTED)
			assert_eq(event.call_cost, 0)
			trace.append([event.kind, event.action, event.reason, event.points])
		if expected.is_empty():
			expected = trace
		else:
			assert_eq(trace, expected)


func test_stale_orders_reject_without_rng_then_timeout_sub_and_overtime() -> void:
	var game := AlphaMatch.start([], 13, false, [], true)
	var driver := Driver.new(game)
	var original := game.roster[0]
	var substitute := game.get_bench_roster()[2]
	assert_true(game.call_timeout())
	assert_true(game.exchange_roster_players(0, 2))
	var before := game._rng.state
	assert_true(driver.play_trip(original).is_empty())
	assert_true(driver.play_trip(substitute, substitute).is_empty())
	assert_eq(game._rng.state, before)
	driver.play_trip()
	assert_same(driver.last_screen.spacing.handler, substitute)
	assert_false(original in driver.last_screen.reads[0].floor.attackers())
	while game.quarter < 4:
		if driver.play_trip().is_empty():
			fail_test("Stalled before the buzzer")
			return
	game.debug_skip_period(true)
	assert_true(game.is_overtime)
	var extra := _play(driver)
	assert_eq(extra.size(), game.overtime_number * 6)
	print("Forced tie, extra trips ", extra.size(), ", final ", game.player_score, "-", game.opponent_score)


func test_non_guard_lead_and_matchup_follow_the_plan_not_a_forced_shooter() -> void:
	var passed_to_other := false
	for seed_value in 32:
		var game := AlphaMatch.start([], 82, false)
		var driver := Driver.new(game, seed_value)
		var forward := game.roster[2]
		var screener := game.roster[3]
		var defender := game.opponent_roster[1]
		driver.pop = seed_value % 2 == 0
		var coverage := Coverage.UNDER if driver.pop else Coverage.OVER
		assert_true(driver.defense(Side.OPPONENT).assign(forward, defender, coverage))
		var events := driver.play_trip(forward, screener)
		assert_eq(events[0].kind, Kind.PASS)
		assert_eq(events[1].kind, Kind.CATCH)
		assert_same(events[1].ball_handler, forward)
		var screen := driver.last_screen
		assert_same(screen.spacing.handler, forward)
		assert_same(screen.spacing.roller, screener)
		assert_eq(screen.coverage, coverage)
		assert_same(screen.reads[0].floor.defender_for(forward), defender)
		var location := CourtGeometry.points(screen.reads[0].floor.feet_of(screener))
		assert_eq(location, 3 if driver.pop else 2)
		for event in events:
			if event.kind in [Kind.SHOT_MADE, Kind.SHOT_MISSED] and event.shooter != forward:
				passed_to_other = true
	assert_true(passed_to_other)


func test_foul_trouble_on_both_sides_keeps_short_teams_playing() -> void:
	var game := AlphaMatch.start([], 20, false, [], true)
	var driver := Driver.new(game)
	var captain := game.opponent_roster[0]
	for count in FoulRules.FOUL_TROUBLE_LIMIT:
		game._charge_personal_foul(captain)
	for trip in 2:
		var events := driver.play_trip()
		assert_null(driver.last_screen)
		assert_true(game._events_end_possession(events))
		for event in events:
			assert_false(captain in [event.defender, event.shooter, event.actor])
	_play(driver)


func test_real_fouls_boards_and_steals_survive_cardless_play() -> void:
	var seen: Dictionary = {}
	for seed_value in 10:
		var game := AlphaMatch.start([], seed_value, false, [], true)
		var driver := Driver.new(game, seed_value)
		for player in game.roster + game.opponent_roster:
			player.stats.steal = 99
			player.stats.offensive_rebound = 99
			player.stats.defensive_rebound = 30
			player.stats.aggression = 99
		for trip in 40:
			var side := game.active_side
			for event in driver.play_trip():
				if event.kind == Kind.REBOUND and event.side == side:
					seen[Kind.REBOUND] = true
				elif event.kind in [Kind.TURNOVER, Kind.FOUL, Kind.FREE_THROW_MADE]:
					seen[event.kind] = true
				if event.kind == Kind.TURNOVER:
					assert_eq(event.reason, Reason.FORCED_TURNOVER)
		if seen.size() == 4:
			break
	assert_eq(seen.size(), 4)


func test_stat_delta_applies_to_the_read_and_execution_without_mutating_players() -> void:
	var game := AlphaMatch.start([], 137, false)
	var driver := Driver.new(game)
	var guard := game.roster[0]
	var base := guard.stat_value(PlayerStats.Stat.THREE_POINT_SHOT)
	var observed: Dictionary = {}
	driver.stat_bonus = func(player: Player, stat: int, play: PlayContext) -> int:
		if player == guard and stat == PlayerStats.Stat.THREE_POINT_SHOT:
			observed["choice" if play == null else "release"] = true
			return 20
		return 0
	driver.shot_preference = 100.0
	driver.on_read = func(state: Floor) -> void:
		observed["floor"] = state.ball_handler
		assert_true(driver.play_trip().is_empty())
	driver.play_trip()
	assert_same(observed.get("floor"), guard)
	assert_true(observed.has("choice"))
	assert_true(observed.has("release"))
	assert_eq(guard.stat_value(PlayerStats.Stat.THREE_POINT_SHOT), base)
	assert_false(game._trip_stat_bonus.is_valid())
	driver.on_read = Callable()
