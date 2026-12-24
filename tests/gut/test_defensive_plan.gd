extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Plan := preload("res://scripts/defensive_plan.gd")
const Coverage := Defense.Coverage
const Side := GameState.Side
const SEED := 340

var home: Array[Player]
var away: Array[Player]
var reserve: Player
var game: GameState
var home_plan: Plan
var away_plan: Plan


func _team(prefix: String) -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.position = slot
		player.id = StringName(prefix + Player.Position.keys()[slot])
		players.append(player)
	return players


func before_each() -> void:
	home = _team("H")
	away = _team("A")
	reserve = Player.new()
	reserve.id = &"reserve"
	game = GameState.new(home, Deck.new(), 1, SEED, Deck.new(), away, false, 4, [reserve])
	home_plan = Plan.new(game, Side.PLAYER)
	away_plan = Plan.new(game, Side.OPPONENT)


func _fresh() -> Floor:
	var slots: Dictionary[Player, Player.Position] = {}
	for defender in game.possession_context.active_defenders():
		slots[defender] = game.get_player_lineup_slot(defender)
	return Floor.from_context(game.possession_context, null, slots)


func _plant(plan: Plan) -> Floor:
	var state := _fresh()
	assert_true(plan.prepare(state))
	var roller := state.attackers()[4]
	state.move_player(state.ball_handler, Vector2(0, 27))
	state.move_player(roller, Vector2(2, 24))
	assert_true(state.start_screen(roller))
	return state


func _path(player: Player, seconds: float) -> Vector2:
	var slot := game.get_player_lineup_slot(player)
	var t := clampf(seconds, 0, 1)
	match slot:
		Player.Position.PG:
			return Vector2(0, 27).lerp(Vector2(5, 25), t)
		Player.Position.C:
			return Vector2(2, 24).lerp(Vector2(2, 12), maxf(0, (t - 0.25) / 0.75))
		Player.Position.PF:
			return LineupFormation.OFFENSE[slot].lerp(Vector2(-23, 4), t)
	return LineupFormation.OFFENSE[slot]


func test_coverage_concedes_different_space_before_recovery_without_cards_on_either_end() -> void:
	for plan: Plan in [away_plan, home_plan]:
		assert_true(game.hand.is_empty())
		var random_state := game._rng.state
		var first := _plant(plan)
		var handler := first.ball_handler
		var roller := first.screener
		var guard := first.defender_for(handler)
		var big := first.defender_for(roller)
		var under := plan.screen(first, _path)
		var drop := under.apply_at(first, Defense.TURN)
		assert_true(plan.set_coverage(Coverage.OVER))
		var second := _plant(plan)
		var over := plan.screen(second, _path)
		var show := over.apply_at(second, Defense.TURN)
		print("seed=", SEED, " under concedes pull-up ", drop.trace())
		print("seed=", SEED, " over concedes roll ", show.trace())
		assert_same(drop.assignments[handler], guard)
		assert_same(show.assignments[roller], big)
		assert_same(show.context.helping_defender, big)
		assert_true(drop.context.passing_lane_is_blocked(roller))
		assert_false(show.context.passing_lane_is_blocked(roller))
		assert_gt(drop.separation[handler], Defense.OPEN)
		assert_gt(show.separation[roller], Defense.OPEN)
		assert_gt(drop.separation[handler], show.separation[handler])
		assert_gt(show.separation[roller], drop.separation[roller])
		assert_lt(under.apply_at(first, 2.0).separation[handler], Defense.OPEN)
		assert_lt(over.apply_at(second, 2.0).separation[roller], Defense.OPEN)
		assert_true(plan.set_coverage(Coverage.SWITCH))
		var third := _plant(plan)
		var switched := plan.screen(third, _path).apply_at(third, Defense.TURN)
		assert_same(switched.assignments[handler], big)
		assert_same(switched.assignments[roller], guard)
		assert_eq(game._rng.state, random_state)
		assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)
		game.end_possession()


func test_live_switch_beats_matchup_once_and_plans_survive_timeout_and_quarter() -> void:
	assert_true(away_plan.assign(home[0], away[1], Coverage.OVER))
	assert_true(home_plan.set_coverage(Coverage.OVER))
	var state := _plant(away_plan)
	assert_null(home_plan.screen(state, _path))
	assert_same(state.defender_for(home[0]), away[1])
	var route := away_plan.screen(state, _path, null, true)
	var read := route.apply_at(state, Defense.TURN)
	assert_same(read.assignments[home[0]], away[4])
	assert_same(read.assignments[home[4]], away[1])
	assert_false(away_plan.prepare(state))
	assert_same(state.defender_for(home[0]), away[4])
	game.end_possession()
	assert_true(game.call_timeout())
	var opposite := _plant(home_plan)
	assert_eq(home_plan.screen(opposite, _path).coverage, Coverage.OVER)
	game.end_possession()
	assert_eq(game.quarter, 2)
	var later := _plant(away_plan)
	assert_same(later.defender_for(home[0]), away[1])
	assert_same(later.defender_for(home[4]), away[4])
	assert_eq(away_plan.screen(later, _path).coverage, Coverage.OVER)
	var next_game := GameState.new(home, Deck.new(), 1, SEED, Deck.new(), away, false)
	var fresh_plan := Plan.new(next_game, Side.OPPONENT)
	var fresh := Floor.from_context(next_game.possession_context)
	assert_true(fresh_plan.prepare(fresh))
	assert_same(fresh.defender_for(home[0]), away[0])
	assert_true(fresh.start_screen(home[4]))
	assert_eq(fresh_plan.screen(fresh, _path).coverage, Coverage.UNDER)


func test_conflicts_do_not_erase_other_matchups_and_clear_restores_team_plan() -> void:
	assert_true(away_plan.assign(home[0], away[1], Coverage.OVER))
	assert_true(away_plan.assign(home[3], away[2]))
	assert_false(away_plan.assign(home[0], away[2]))
	assert_false(away_plan.assign(home[0], home[2]))
	assert_false(away_plan.assign(reserve, away[1]))
	assert_false(away_plan.assign(home[0], away[0], 99))
	assert_false(away_plan.set_coverage(99))
	var state := _plant(away_plan)
	assert_same(state.defender_for(home[0]), away[1])
	assert_same(state.defender_for(home[3]), away[2])
	var help := away_plan.screen(state, _path, home[3]).apply_at(state, Defense.TURN)
	assert_same(help.context.helping_defender, away[2])
	assert_same(help.context.open_teammate, home[3])
	assert_true(away_plan.assign(home[0], away[0], Coverage.OVER))
	assert_null(away_plan.screen(state, _path))
	assert_true(away_plan.set_coverage(Coverage.SWITCH))
	var edited := _plant(away_plan)
	assert_eq(away_plan.screen(edited, _path).coverage, Coverage.OVER)
	away_plan.clear(home[0])
	var cleared := _plant(away_plan)
	assert_eq(away_plan.screen(cleared, _path).coverage, Coverage.SWITCH)
	assert_same(cleared.defender_for(home[3]), away[2])
	assert_same(cleared.defender_for(home[2]), away[3])


func test_bench_and_foul_out_invalidate_old_floors_without_transferring_instructions() -> void:
	assert_true(away_plan.assign(home[1], away[0]))
	assert_true(home_plan.assign(away[0], home[1], Coverage.OVER))
	assert_true(home_plan.assign(away[3], home[2]))
	assert_false(home_plan.assign(away[0], reserve))
	var stale_attack := _plant(away_plan)
	assert_true(game.exchange_roster_players(1, 0))
	assert_null(away_plan.screen(stale_attack, _path))
	game.refresh_player_possession_after_substitution()
	assert_same(_plant(away_plan).defender_for(reserve), away[1])
	game.end_possession()
	var replaced := _plant(home_plan)
	assert_same(replaced.defender_for(away[1]), reserve)
	assert_same(replaced.defender_for(away[3]), home[2])
	assert_eq(home_plan.screen(replaced, _path).coverage, Coverage.UNDER)
	assert_false(home_plan.assign(away[0], home[1]))
	assert_true(home_plan.assign(away[0], reserve, Coverage.OVER))
	var stale_defense := _plant(home_plan)
	game._personal_fouls[reserve] = FoulRules.DISQUALIFICATION_LIMIT - 1
	game._charge_personal_foul(reserve)
	assert_true(game.is_player_disqualified(reserve))
	assert_null(home_plan.screen(stale_defense, _path))
	assert_false(home_plan.assign(away[0], reserve))
	game.end_possession()
	game.end_possession()
	var next := _plant(home_plan)
	assert_same(next.defender_for(away[1]), home[1])
	assert_same(next.defender_for(away[3]), home[2])
	assert_eq(home_plan.screen(next, _path).coverage, Coverage.UNDER)
