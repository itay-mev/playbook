extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Effects := preload("res://scripts/coaching_effects.gd")
const Stat := PlayerStats.Stat
const HOME := GameState.Side.PLAYER
const AWAY := GameState.Side.OPPONENT
const Kind := GameState.EventKind


func _catalog() -> Dictionary:
	return {
		"cards": {
			"zone": {"kind": "defense", "tags": ["zone"]},
			"press": {"kind": "defense", "tags": ["press"]},
			"the_box": {"kind": "assignment", "targets": ["ally"], "values": {"defense": 5.0, "possessions": 3.0}},
			"weak_link": {"kind": "assignment", "targets": ["ally", "opponent"], "values": {"driving": 5.0, "strength": 5.0}},
			"interim_point_guard": {"kind": "assignment", "targets": ["ally"], "values": {"passing": 3.0}},
			"shut_down": {"kind": "assignment", "targets": ["opponent"]},
			"reset": {"kind": "assignment", "targets": []},
			"three_and_d": {"kind": "adjustment", "targets": ["ally", "opponent"]},
			"switch_on": {"kind": "adjustment", "targets": ["ally", "ally"]},
			"paint_bullies": {"kind": "adjustment", "targets": []},
			"chauffeur": {"kind": "adjustment", "targets": ["ally"]},
		},
		"coaches": {
			"jozef_seweryn": {"values": {"stamina": 1, "strength": 1, "per_rebound": 1}},
			"ike_joel": {"values": {"three_point": 3, "multiplier": 2}},
			"terance_caelan": {"values": {"steal": 2, "defense": 2, "block": 2}},
			"harley_ramsey": {"values": {"stamina": 5, "defense": 3}},
			"kyro_austin": {"values": {"speed_with_ball": 3, "three_point": 2, "strength": 5}},
		},
		"tendencies": {
			"locker_room_issues": {"values": {"passing": -1}},
			"glue": {"values": {"passing": 2}},
			"winning_culture": {"values": {"stamina": 2}},
			"game_time": {"values": {"three_point": 10}},
			"off_the_dribble": {"values": {"three_point": 1, "mid_range": 1}},
		},
	}


func _team(prefix: String) -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.id = StringName(prefix + str(slot))
		player.position = slot
		player.stats = PlayerStats.new()
		players.append(player)
	return players


func _game(rounds := 5) -> GameState:
	var bench: Array[Player] = [_team("B")[0]]
	return GameState.new(_team("H"), Deck.new(), rounds, 344, null, _team("A"), false, 4, bench)


func _event(kind: GameState.EventKind, side: int, feet := Vector2.INF) -> GameState.PossessionEvent:
	var event := GameState.PossessionEvent.new()
	event.side = side
	event.kind = kind
	event.release_feet = feet
	return event


func test_live_orders_wait_for_next_trip_then_apply_to_both_sides_without_touching_game() -> void:
	var game := _game()
	var home := game.roster
	var away := game.opponent_roster
	var tactics := Effects.new(game, HOME, _catalog())
	var baseline := Floor.from_context(game.possession_context)
	var rng := game._rng.state
	assert_true(tactics.begin_trip())
	assert_true(tactics.queue_order("three_and_d", ["H1", "A4"]))
	assert_true(tactics.queue_order("paint_bullies", []))
	assert_true(tactics.queue_order("shut_down", ["A2"]))
	assert_false(tactics.begin_trip())
	assert_true(tactics.wings().is_empty())
	assert_true(tactics.crashers().is_empty())
	assert_eq(game._rng.state, rng)
	assert_same(game.ball_handler, baseline.ball_handler)
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_same(tactics.matchups()[away[4]], home[1])
	assert_same(tactics.matchups()[away[1]], home[4])
	assert_true(tactics.double_team(away[2]))
	assert_false(tactics.double_team(away[3]))
	assert_true(tactics.wings().is_empty())
	assert_eq(tactics.crashers(), [home[3], home[4]])
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_false(tactics.double_team(away[2]))
	assert_eq(tactics.wings(), [home[1]])
	assert_eq(tactics.crashers(), [home[3], home[4]])


func test_scoped_identity_and_substitution_reject_stale_orders() -> void:
	var game := _game()
	var tactics := Effects.new(game, HOME, _catalog())
	assert_false(tactics.queue_order("zone", []))
	assert_false(tactics.queue_order("unknown", []))
	assert_false(tactics.queue_order("switch_on", ["H1", "H1"]))
	assert_false(tactics.queue_order("weak_link", ["A0", "H2"]))
	assert_false(tactics.queue_order("weak_link", ["H1"]))
	assert_false(tactics.queue_order("chauffeur", ["B0"]))
	assert_false(tactics.queue_order("shut_down", ["H0"]))
	assert_false(tactics.queue_order("shut_down", [null]))
	var old := game.roster[0]
	assert_true(tactics.queue_order("interim_point_guard", ["H0"]))
	assert_true(game.exchange_roster_players(0, 0))
	assert_true(tactics.begin_trip())
	assert_null(tactics.handler())
	assert_eq(tactics.stat_bonus(old, Stat.PASS_ACCURACY), 0)
	assert_eq(tactics.stat_bonus(game.roster[0], Stat.PASS_ACCURACY), 0)
	game.resolve_end_possession()
	game.resolve_end_possession()
	assert_true(game.exchange_roster_players(0, 0))
	assert_true(tactics.begin_trip())
	assert_null(tactics.handler())
	game.opponent_roster[1].id = game.roster[1].id
	assert_true(tactics.can_queue("weak_link", ["H1", "H1"]))
	game.roster[2].id = game.roster[1].id
	assert_false(tactics.can_queue("weak_link", ["H1", "A0"]))


func test_weak_link_requires_actual_defender_and_interim_point_guard_expires() -> void:
	var game := _game(1)
	var tactics := Effects.new(game, HOME, _catalog())
	var player := game.roster[1]
	var away := game.opponent_roster
	assert_true(tactics.queue_order("interim_point_guard", ["H1"]))
	assert_true(tactics.queue_order("weak_link", ["H1", "A2"]))
	assert_true(tactics.begin_trip())
	assert_same(tactics.handler(), player)
	assert_same(tactics.weak_links()[player], away[2])
	assert_eq(tactics.stat_bonus(player, Stat.PASS_ACCURACY), 3)
	var play := PlayContext.new()
	play.defender = away[1]
	assert_eq(tactics.stat_bonus(player, Stat.DRIVING_LAYUP, play), 0)
	play.defender = away[2]
	assert_eq(tactics.stat_bonus(player, Stat.DRIVING_LAYUP, play), 5)
	assert_eq(tactics.stat_bonus(player, Stat.STRENGTH, play), 5)
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_null(tactics.handler())
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_eq(game.quarter, 2)
	assert_null(tactics.handler())
	assert_eq(tactics.stat_bonus(player, Stat.PASS_ACCURACY), 0)
	assert_eq(tactics.stat_bonus(player, Stat.STRENGTH, play), 5)


func test_box_bonus_counts_defensive_trips_only_and_retains_top_scorer_matchup() -> void:
	var game := _game()
	var defender := game.opponent_roster[4]
	var tactics := Effects.new(game, AWAY, _catalog())
	game._record_scoring_event(game.roster[1], 3)
	assert_true(tactics.queue_order("the_box", ["A4"]))
	for index in 4:
		assert_true(tactics.begin_trip())
		assert_false(tactics.begin_trip())
		assert_same(tactics.matchups()[game.roster[1]], defender)
		var expected := 55 if index < 3 else 50
		assert_eq(tactics.effective_stat(defender, Stat.INTERIOR_DEFENSE), expected)
		assert_eq(tactics.effective_stat(defender, Stat.PERIMETER_DEFENSE), expected)
		assert_eq(tactics.effective_stat(game.opponent_roster[3], Stat.PERIMETER_DEFENSE), 50)
		game.resolve_end_possession()
		assert_true(tactics.begin_trip())
		assert_eq(tactics.effective_stat(defender, Stat.INTERIOR_DEFENSE), 50)
		game.resolve_end_possession()
	game._record_scoring_event(game.roster[0], 4)
	assert_true(tactics.begin_trip())
	assert_same(tactics.matchups()[game.roster[0]], defender)


func test_later_orders_swap_assignments_and_reset_preserves_adjustments() -> void:
	var game := _game()
	var tactics := Effects.new(game, AWAY, _catalog())
	var home := game.roster
	var away := game.opponent_roster
	assert_true(tactics.queue_order("shut_down", ["H1"]))
	assert_true(tactics.queue_order("chauffeur", ["A2"]))
	assert_true(tactics.queue_order("switch_on", ["A3", "A4"]))
	assert_true(tactics.begin_trip("", home[1]))
	assert_same(tactics.matchups()[home[1]], away[2])
	assert_same(tactics.matchups()[home[3]], away[4])
	assert_same(tactics.matchups()[home[4]], away[3])
	assert_true(tactics.queue_order("the_box", ["A3"]))
	assert_true(tactics.queue_order("reset", []))
	assert_true(tactics.queue_order("weak_link", ["A1", "H4"]))
	assert_true(tactics.double_team(home[1]))
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_same(tactics.weak_links()[away[1]], home[4])
	game.resolve_end_possession()
	assert_true(tactics.begin_trip("", home[4]))
	assert_false(tactics.double_team(home[1]))
	assert_eq(tactics.stat_bonus(away[3], Stat.INTERIOR_DEFENSE), 0)
	assert_same(tactics.matchups()[home[4]], away[2])
	assert_same(tactics.matchups()[home[3]], away[4])
	var marks := tactics.matchups()
	assert_eq(marks.size(), 5)
	for player in away:
		assert_true(player in marks.values())


func test_rebound_streak_and_last_team_three_use_committed_events() -> void:
	var game := _game()
	var big := game.opponent_roster[4]
	var guard := game.roster[0]
	var jozef := Effects.new(game, AWAY, _catalog(), "jozef_seweryn")
	var ike := Effects.new(game, HOME, _catalog(), "ike_joel")
	assert_true(jozef.begin_trip())
	assert_true(ike.begin_trip())
	assert_eq(jozef.stat_bonus(big, Stat.STAMINA), 1)
	jozef.observe([_event(Kind.REBOUND, AWAY), _event(Kind.REBOUND, AWAY)])
	assert_eq(jozef.stat_bonus(big, Stat.STAMINA), 3)
	assert_eq(jozef.stat_bonus(big, Stat.STRENGTH), 3)
	jozef.observe([_event(Kind.REBOUND, HOME)])
	assert_eq(jozef.stat_bonus(big, Stat.STAMINA), 1)
	var shot := PlayContext.new()
	shot.shooter = guard
	assert_eq(ike.stat_bonus(guard, Stat.THREE_POINT_SHOT, shot), 0)
	shot.contest_multiplier = 0.0
	assert_eq(ike.stat_bonus(guard, Stat.THREE_POINT_SHOT, shot), 3)
	var outside := Vector2(0, 26)
	ike.observe([_event(Kind.SHOT_MISSED, HOME, outside), _event(Kind.SHOT_MADE, AWAY, outside),
		_event(Kind.SHOT_MADE, HOME, Vector2(0, 12))])
	assert_eq(ike.stat_bonus(guard, Stat.THREE_POINT_SHOT, shot), 6)
	ike.observe([_event(Kind.SHOT_MADE, HOME, outside)])
	assert_eq(ike.stat_bonus(guard, Stat.THREE_POINT_SHOT, shot), 3)
	game.resolve_end_possession()
	assert_true(jozef.begin_trip())
	assert_eq(jozef.stat_bonus(big, Stat.STAMINA), 0)


func test_defensive_specialists_use_current_scheme_and_active_roles() -> void:
	var game := _game()
	var away := game.opponent_roster
	var zone := Effects.new(game, AWAY, _catalog(), "terance_caelan")
	var press := Effects.new(game, AWAY, _catalog(), "harley_ramsey")
	assert_true(zone.begin_trip("zone"))
	assert_true(press.begin_trip("press"))
	for i in 5:
		assert_eq(zone.stat_bonus(away[i], Stat.STEAL), 2 if i < 2 else 0)
		assert_eq(zone.stat_bonus(away[i], Stat.BLOCK), 2 if i == 4 else 0)
		assert_eq(zone.stat_bonus(away[i], Stat.PERIMETER_DEFENSE), 2 if i in [2, 3] else 0)
		assert_eq(press.stat_bonus(away[i], Stat.STAMINA), 5)
		assert_eq(press.stat_bonus(away[i], Stat.INTERIOR_DEFENSE), 3)
	game.resolve_end_possession()
	game.resolve_end_possession()
	assert_true(zone.begin_trip("press"))
	assert_true(press.begin_trip("zone"))
	assert_eq(zone.stat_bonus(away[0], Stat.STEAL), 0)
	assert_eq(press.stat_bonus(away[0], Stat.STAMINA), 0)


func test_screen_roles_and_assist_eligibility_are_known_before_the_result() -> void:
	var game := _game()
	var handler := game.roster[0]
	var big := game.roster[4]
	var tactics := Effects.new(game, HOME, _catalog(), "kyro_austin", ["off_the_dribble"])
	assert_true(tactics.begin_trip())
	assert_true(tactics.prefers_shot(handler))
	assert_false(tactics.prefers_shot(game.opponent_roster[0]))
	assert_eq(tactics.stat_bonus(handler, Stat.THREE_POINT_SHOT), 0)
	game.possession_context._start_screen(handler, big)
	assert_eq(tactics.stat_bonus(handler, Stat.SPEED_WITH_BALL), 3)
	assert_eq(tactics.stat_bonus(big, Stat.STRENGTH), 5)
	var shot := PlayContext.new()
	shot.shooter = handler
	assert_eq(tactics.stat_bonus(handler, Stat.THREE_POINT_SHOT, shot), 3)
	assert_eq(tactics.stat_bonus(handler, Stat.MID_RANGE_SHOT, shot), 1)
	game._possession_last_passer = big
	game._possession_last_pass_receiver = handler
	assert_eq(tactics.stat_bonus(handler, Stat.THREE_POINT_SHOT, shot), 2)
	assert_eq(tactics.stat_bonus(handler, Stat.MID_RANGE_SHOT, shot), 0)
	assert_false(shot.attempted_field_goal)
	assert_eq(handler.stats.three_point_shot, 50)


func test_permanent_tendencies_stack_and_cap_without_changing_saved_ratings() -> void:
	var game := _game(1)
	var player := game.opponent_roster[0]
	var tactics := Effects.new(game, AWAY, _catalog(), "", [
		"locker_room_issues", "glue", "winning_culture", "game_time",
	])
	assert_true(tactics.begin_trip())
	assert_eq(tactics.effective_stat(player, Stat.PASS_ACCURACY), 51)
	assert_eq(tactics.effective_stat(player, Stat.STAMINA), 50)
	game.player_score = 1
	assert_eq(tactics.effective_stat(player, Stat.STAMINA), 52)
	assert_eq(tactics.effective_stat(game.roster[0], Stat.STAMINA), 50)
	player.stats.pass_accuracy = 99
	assert_eq(tactics.effective_stat(player, Stat.PASS_ACCURACY), 99)
	assert_eq(player.stats.stamina, 50)
	for step in 7:
		assert_eq(tactics.stat_bonus(player, Stat.THREE_POINT_SHOT), 0)
		game.resolve_end_possession()
		assert_true(tactics.begin_trip())
	assert_eq(game.quarter, 4)
	assert_eq(tactics.stat_bonus(player, Stat.THREE_POINT_SHOT), 10)
	game.opponent_score = 1
	game.resolve_end_possession()
	assert_true(tactics.begin_trip())
	assert_true(game.is_overtime)
	assert_eq(tactics.stat_bonus(player, Stat.THREE_POINT_SHOT), 0)

func test_weak_link_uses_the_current_matchup_after_each_switch() -> void:
	var game := _game()
	var player := game.roster[1]
	var away := game.opponent_roster
	var tactics := Effects.new(game, HOME, _catalog())
	assert_true(tactics.queue_order("weak_link", ["H1", "A2"]))
	assert_true(tactics.begin_trip())
	var floor_state := Floor.from_context(game.possession_context)
	tactics.track_floor(floor_state)
	assert_eq(tactics.stat_bonus(player, Stat.DRIVING_LAYUP), 0)
	floor_state.switch_defenders(away[1], away[2])
	tactics.track_floor(floor_state)
	assert_eq(tactics.stat_bonus(player, Stat.DRIVING_LAYUP), 5)
	var shot := PlayContext.new()
	shot.defender = away[4]
	assert_eq(tactics.stat_bonus(player, Stat.STRENGTH, shot), 5)
	floor_state.switch_defenders(away[2], away[4])
	tactics.track_floor(floor_state)
	assert_eq(tactics.stat_bonus(player, Stat.DRIVING_LAYUP), 0)


func test_untouched_policies_do_not_change_seeded_play_on_either_end() -> void:
	var reference := AlphaMatch.start([], 344, false)
	var game := AlphaMatch.start([], 344, false)
	var home := Effects.new(game, HOME, _catalog())
	var away := Effects.new(game, AWAY, _catalog())
	for trip in 8:
		assert_true(home.begin_trip())
		assert_true(away.begin_trip())
		var marking := away.matchups() if game.active_side == HOME else home.matchups()
		for attacker: Player in marking:
			assert_eq(attacker.position, marking[attacker].position)
		for player in game.roster:
			assert_eq(home.stat_bonus(player, Stat.THREE_POINT_SHOT), 0)
		var events := _play_trip(game)
		home.observe(events)
		away.observe(events)
		var control := _play_trip(reference)
		assert_eq(events.size(), control.size())
		assert_eq(game._rng.state, reference._rng.state)
		assert_eq(game._exhaustion_rng.state, reference._exhaustion_rng.state)
		assert_eq(game.read_revision, reference.read_revision)
		assert_eq(game.player_score, reference.player_score)
		assert_eq(game.opponent_score, reference.opponent_score)


func _play_trip(game: GameState) -> Array[GameState.PossessionEvent]:
	var events: Array[GameState.PossessionEvent] = []
	var start := game.active_side
	while start == game.active_side and not game.is_final and events.size() < 100:
		events.append_array(_play(game))
	assert_ne(start, game.active_side)
	return events


func _play(game: GameState) -> Array[GameState.PossessionEvent]:
	if game.active_side == AWAY:
		return game.step_opponent()
	for offer in game.get_legal_call_offers():
		if offer.make_percentage >= 0:
			return game.resolve_offer(offer).events
	return game.resolve_end_possession()

func test_game_time_applies_to_each_teams_final_offense_only_in_regulation() -> void:
	var game := _game(2)
	var home := Effects.new(game, HOME, _catalog(), "", ["game_time"])
	var away := Effects.new(game, AWAY, _catalog(), "", ["game_time"])
	for trip in 18:
		assert_true(home.begin_trip())
		assert_true(away.begin_trip())
		assert_eq(home.stat_bonus(game.roster[0], Stat.THREE_POINT_SHOT), 10 if trip == 14 else 0)
		assert_eq(away.stat_bonus(game.opponent_roster[0], Stat.THREE_POINT_SHOT), 10 if trip == 15 else 0)
		game.resolve_end_possession()
