extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Screen := preload("res://scripts/high_screen.gd")
const Steps := preload("res://scripts/possession_steps.gd")
const Coverage := ScreenDefense.Coverage
const Kind := GameState.EventKind
const Side := GameState.Side
const Action := PlayerTendencies.Action
const SIDES := [Side.PLAYER, Side.OPPONENT]
const PICK := preload("res://resources/plays/pick_and_roll.tres")


func _team(prefix: String) -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.id = StringName(prefix + Player.Position.keys()[slot])
		player.position = slot
		player.stats = PlayerStats.new()
		players.append(player)
	return players


func _game(side: int, match_seed := 333, bench: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [PICK]
	var game := GameState.new(_team("H"), deck, 5, match_seed, deck, _team("A"), false, 4, bench, true)
	if side == Side.OPPONENT:
		game.resolve_end_possession()
	return game


func _kinds(events: Array[GameState.PossessionEvent]) -> Array:
	return events.map(func(event: GameState.PossessionEvent): return event.kind)


func test_pending_shows_committed_switch_and_drift_without_reading_ahead() -> void:
	for side: int in SIDES:
		var game := _game(side)
		var state := Floor.from_context(game.possession_context)
		var guard := state.ball_handler
		var roller := state.attackers()[4]
		var original := state.defender_for(guard)
		var big := state.defender_for(roller)
		var sim := Screen.new(game, 3, Coverage.SWITCH, true, state)
		var steps := sim.steps()
		var before := game._exhaustion_rng.state
		assert_eq(_kinds(steps.step()), [
			Kind.CALL_ACCEPTED, Kind.SETUP_RESOLVED, Kind.SCREEN_RESPONSE, Kind.COACHING_OPPORTUNITY,
		])
		assert_eq(game.play_calls, 2)
		assert_true(game.hand.is_empty())
		assert_eq(game._exhaustion_rng.state, before)
		assert_true(sim.reads.is_empty())
		assert_null(sim.rotation)
		var view := steps.pending()
		assert_eq(view.floor.feet_of(guard), Vector2(5, 25))
		assert_eq(view.floor.feet_of(roller), Vector2(2, 12))
		assert_same(view.floor.defender_for(guard), big)
		assert_same(view.floor.defender_for(roller), original)
		assert_same(state.defender_for(guard), original)
		view.floor.switch_defenders(big, original)
		view.floor.move_player(guard, Vector2.ZERO)
		view.floor.shoot()
		assert_true(steps.respond(view.id, view.team, &"shoot").is_empty())
		assert_same(steps.pending().floor.ball_handler, guard)
		assert_same(steps.pending().floor.defender_for(guard), big)
		var reply := steps.respond(view.id, view.team, Steps.RECOVER)
		assert_eq(reply[0].kind, Kind.INSTRUCTION_APPLIED)
		assert_eq(reply[1].kind, Kind.PLAYER_CHOICE)
		var read := sim.reads[0]
		assert_same(read.floor.defender_for(guard), big)
		assert_eq(read.floor.feet_of(guard), Vector2(5, 25))
		assert_lt(read.floor.feet_of(view.outlet).y, view.floor.feet_of(view.outlet).y)
		assert_ne(read.floor.feet_of(view.helper), view.floor.feet_of(view.helper))
		assert_true(steps.respond(view.id, view.team).is_empty())
		steps.run_to_end()
		assert_eq(steps.stage, Steps.Stage.TERMINAL)
		assert_true(steps.respond(view.id, view.team).is_empty())
		for frame in sim.reads:
			assert_same(frame.floor.defender_for(guard), big)


func test_recovery_changes_only_future_space_and_stale_answers_do_nothing() -> void:
	var before: Array[Vector2] = []
	var after: Array[float] = []
	for instruction: StringName in [Steps.CONTINUE, Steps.RECOVER]:
		var game := _game(Side.OPPONENT)
		var sim := Screen.new(game, 42, Coverage.OVER, true)
		var steps := sim.steps()
		steps.step()
		var view := steps.pending()
		before.append(view.floor.feet_of(view.helper))
		steps.respond(view.id, view.team, instruction)
		after.append(sim.reads[0].floor.feet_of(view.helper).distance_to(view.floor.feet_of(view.outlet)))
	assert_eq(before[0], before[1])
	assert_lt(after[1], after[0])
	var other := _game(Side.PLAYER)
	var stale := Screen.new(other, 42, Coverage.OVER)
	stale.steps().step()
	var expired := stale.steps().pending()
	other.resolve_end_possession()
	assert_true(stale.steps().respond(expired.id, expired.team, Steps.RECOVER).is_empty())
	assert_true(stale.reads.is_empty())


func test_first_read_is_seeded_on_both_ends_and_pressure_changes_attempts() -> void:
	for side: int in SIDES:
		var attempts := []
		for route: int in [Coverage.UNDER, Coverage.OVER]:
			var threes := 0
			var makes := 0
			var drives := 0
			var rolls := 0
			for sample in 96:
				var game := _game(side, sample)
				game.ball_handler.stats.three_point_shot = 97
				var sim := Screen.new(game, sample, route)
				var events := sim.steps().run_to_end()
				var read := sim.reads[0]
				if read.judgment.chosen.action == Action.PULL_UP_THREE:
					assert_eq(CourtGeometry.points(read.execution.release_feet), 3)
					assert_eq(read.execution.release_feet, read.floor.feet_of(read.floor.ball_handler))
					if read.execution.attempted_field_goal:
						threes += 1
						for event in events:
							if event.kind in [Kind.SHOT_MADE, Kind.SHOT_MISSED, Kind.FOUL]:
								makes += int(event.kind == Kind.SHOT_MADE and event.shooter == sim.spacing.handler)
								break
				drives += int(read.judgment.chosen.action == Action.DRIVE)
				rolls += int(read.judgment.chosen.receiver == sim.spacing.roller)
			print("screen side=%d route=%d releases=%d makes=%d drives=%d rolls=%d" % [
				side, route, threes, makes, drives, rolls,
			])
			attempts.append(threes)
			assert_gt(threes, makes)
			assert_gt(makes, 0)
			assert_gt(drives, 0)
			if route == Coverage.OVER:
				assert_gt(rolls, 0)
		assert_gt(attempts[0], attempts[1])


func _outcomes(side: int) -> Dictionary:
	var seen := {}
	for sample in 240:
		var game := _game(side, sample)
		var start := game.possession_number
		for player in game.possession_context.active_attackers():
			player.stats.offensive_rebound = 99
			player.stats.game_iq = 0
		for defender in game.possession_context.active_defenders():
			defender.stats.steal = 82
			defender.stats.aggression = 99
		var sim := Screen.new(game, sample, Coverage.OVER, true)
		var events := sim.steps().run_to_end()
		var kinds := _kinds(events)
		assert_eq(kinds.count(Kind.CALL_ACCEPTED), 1)
		assert_eq(kinds.count(Kind.POSSESSION_ENDED), 1)
		assert_eq(kinds[-1], Kind.POSSESSION_STARTED)
		# The schedule increments the displayed number after both teams have played.
		assert_eq(game.possession_number, start + int(side == Side.OPPONENT))
		assert_eq(game._remaining_possessions, 39 - int(side == Side.OPPONENT))
		assert_ne(game.active_side, side)
		assert_lte(kinds.count(Kind.PASS), 2)
		assert_lte(sim.reads.size(), 5)
		assert_eq(kinds.count(Kind.PLAYER_CHOICE), sim.reads.size())
		var points := 0
		var last_passer: Player
		var holder := sim.spacing.handler
		var reset := false
		var index := -1
		var pass_event: GameState.PossessionEvent
		for event in events:
			assert_ne(event.reason, GameState.EndReason.NO_LEGAL_CALL)
			match event.kind:
				Kind.PLAYER_CHOICE:
					index += 1
					var read := sim.reads[index]
					assert_same(event.actor, holder)
					assert_same(read.floor.ball_handler, holder)
					assert_eq(event.action, read.judgment.chosen.action)
					assert_eq(read.execution.call_cost, 0)
					if event.action == Action.RESET:
						assert_false(reset)
						reset = true
						seen.reset = true
					if not read.judgment.missed.is_empty():
						seen.missed_read = true
					if index > 0 and last_passer != null:
						seen[Action.keys()[event.action]] = true
				Kind.PASS:
					assert_same(holder, event.passer)
					assert_gt(sim.reads[index].floor.lane_clearance(event.catch_feet), ScreenDefense.PASS_REACH)
					pass_event = event
					if event.receiver == sim.spacing.corner:
						seen.kick = true
				Kind.CATCH:
					assert_same(event.receiver, pass_event.receiver)
					assert_eq(event.catch_feet, pass_event.catch_feet)
					assert_eq(event.catch_feet, sim.reads[index + 1].floor.feet_of(event.receiver))
					assert_same(event.ball_handler, event.receiver)
					last_passer = event.passer
					holder = event.receiver
					pass_event = null
				Kind.TURNOVER:
					if pass_event != null:
						assert_same(event.actor, pass_event.defender)
						seen.interception = true
					assert_same(game.ball_handler, event.actor)
				Kind.SHOT_MADE, Kind.SHOT_MISSED:
					assert_same(event.shooter, holder)
					assert_eq(event.release_feet, sim.reads[index].release.feet_of(holder))
					if event.kind == Kind.SHOT_MADE:
						seen.make = true
						points += event.points
						assert_same(event.passer, last_passer)
						if last_passer != null:
							seen.assist = true
					else:
						seen.miss = true
				Kind.FOUL:
					assert_same(event.shooter, holder)
					if sim.reads[index].execution.attempted_field_goal:
						seen.shooting_foul = true
					else:
						seen.drive_foul = true
						last_passer = null
				Kind.FREE_THROW_MADE, Kind.FREE_THROW_MISSED:
					points += event.points
					assert_same(event.shooter, holder)
				Kind.REBOUND:
					holder = event.actor
					last_passer = null
					if event.side == side:
						seen.offensive_board = true
					else:
						seen.defensive_board = true
						assert_same(game.ball_handler, holder)
		assert_eq(game._score_for_side(side), points)
		assert_eq(game._score_for_side(game.active_side), 0)
	return seen


func test_outcomes_accounted_once_without_a_finishing_card_on_both_ends() -> void:
	for side: int in SIDES:
		var seen := _outcomes(side)
		print("side=%d exercised " % side, seen.keys())
		for key: String in [
			"make", "miss", "interception", "offensive_board", "defensive_board",
			"shooting_foul", "drive_foul", "assist", "kick", "missed_read", "reset",
			"PASS", "DRIVE", "PULL_UP_THREE",
		]:
			assert_true(seen.has(key), key)


func test_repeatable_choices_and_execution_across_different_pause_lengths() -> void:
	var expected := []
	for frames: int in [1, 120]:
		var game := _game(Side.OPPONENT)
		var sim := Screen.new(game, 77, Coverage.OVER, true)
		var events := sim.steps().step()
		for frame in frames:
			sim.steps().pending()
		events.append_array(sim.steps().run_to_end())
		var trace := [_kinds(events), game.opponent_score, game._rng.state, game._exhaustion_rng.state]
		for read in sim.reads:
			trace.append([read.judgment.trace(), read.defense.trace(), read.execution.release_feet, read.result])
		if expected.is_empty():
			expected = trace
		else:
			assert_eq(trace, expected)


func test_neutral_rotation_preserves_defense_routes_and_exhaustion_runs_once() -> void:
	for tag: bool in [false, true]:
		var noticed := false
		for sample in 16:
			var game := _game(Side.PLAYER)
			var expected := RandomNumberGenerator.new()
			expected.state = game._exhaustion_rng.state
			# Fresh neutral players each take one exhaustion roll, including
			# when the accepted screen contains multiple internal passes.
			for player in game.roster + game.opponent_roster:
				expected.randf()
			var sim := Screen.new(game, sample, Coverage.OVER, tag)
			sim.steps().run_to_end()
			assert_eq(game._exhaustion_rng.state, expected.state)
			if sim.rotation.recognized:
				noticed = true
				var first := sim.reads[0]
				var helper := sim.rotation.defender
				assert_eq(first.floor.feet_of(helper), sim._route.feet_at(helper, first.defense.seconds))
		assert_true(noticed)


func test_missing_card_or_foreign_assignment_cannot_charge_a_screen() -> void:
	var game := _game(Side.PLAYER)
	var other := _game(Side.PLAYER)
	var foreign := Floor.from_context(other.possession_context)
	var sim := Screen.new(game, 0, Coverage.UNDER, false, foreign)
	assert_true(sim.steps().run_to_end().is_empty())
	assert_eq(game.hand, [PICK])
	game._hand.clear()
	var empty := Screen.new(game, 0, Coverage.UNDER)
	assert_true(empty.steps().run_to_end().is_empty())
	assert_eq(game.play_calls, 3)
	assert_eq(game.active_side, Side.PLAYER)


func test_fourth_foul_updates_the_live_contest_with_or_without_a_bench() -> void:
	for bonus: bool in [false, true]:
		for has_bench: bool in [false, true]:
			var replacement := Player.new() if has_bench else null
			var bench: Array[Player] = []
			if has_bench:
				bench.append(replacement)
			var game := _game(Side.OPPONENT, 28, bench)
			var guard := game.ball_handler
			guard.stats.three_point_shot = 99
			guard.stats.free_throw = 0
			if bonus:
				var cleaner := GlassCleaner.new()
				cleaner.rebound_chance = 1.0
				guard.ability = cleaner
			var outgoing := game.roster[0]
			for foul in 3:
				game._charge_personal_foul(outgoing)
				if bonus:
					game._charge_team_foul(Side.PLAYER)
			var sim := Screen.new(game, 28, Coverage.OVER, true)
			var steps := sim.steps()
			steps.step()
			var view := steps.pending()
			var events := steps.respond(view.id, view.team)
			assert_eq(sim.reads[0].judgment.chosen.action, Action.DRIVE)
			assert_true(Kind.FOUL in _kinds(events))
			assert_eq(game.get_player_personal_fouls(outgoing), 4)
			assert_eq(_kinds(events).count(Kind.FREE_THROW_MISSED), 2 if bonus else 0)
			assert_eq(_kinds(events).count(Kind.REBOUND), int(bonus))
			assert_same(game.ball_handler, guard)
			var release := sim.reads[0].release
			assert_same(release.defender_for(guard), outgoing)
			assert_same(sim.floor.defender_for(guard), replacement)
			assert_false(outgoing in sim.floor.defenders())
			assert_false(outgoing in game.possession_context.active_defenders())
			assert_eq(sim.floor.feet_of(guard), release.feet_of(guard))
			if has_bench:
				assert_eq(sim.floor.feet_of(replacement), release.feet_of(outgoing))
			else:
				assert_eq(sim.floor.defenders().size(), 4)
			events.append_array(steps.run_to_end())
			assert_eq(steps.stage, Steps.Stage.TERMINAL)
			assert_eq(_kinds(events).count(Kind.POSSESSION_ENDED), 1)
			assert_eq(sim.reads.size(), 2)
			var contest := sim.reads[1].execution.defender
			assert_ne(contest, outgoing)
			assert_true(contest in sim.reads[1].floor.defenders())
			if has_bench:
				assert_same(contest, replacement)
