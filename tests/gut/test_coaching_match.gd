extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Catalog := preload("res://scripts/coaching_catalog.gd")
const Match := preload("res://scripts/coaching_match.gd")
const Run := preload("res://scripts/coaching_run.gd")
const Phase := Match.Phase
const Kind := GameState.EventKind

var data: Dictionary


func before_all() -> void:
	data = Catalog.read()


func _match(seed: int, cards: Array = [], coach := "ike_joel") -> Match:
	var catalog := data.duplicate(true)
	if not cards.is_empty():
		catalog.base_deck = cards
		catalog.coaches[coach].grants = []
	var run := Run.new(catalog, coach, seed)
	return Match.new(AlphaMatch.start([], seed, false, [], true), catalog, run, seed)


func _play(session: Match, id: String, targets: Array = []) -> bool:
	return session.play(session.hand().hand.find(id), targets, session.revision).ok


func _event_signature(events: Array) -> Array:
	return events.map(func(event): return [event.kind, event.action, event.play_id, event.points,
		String(event.actor.id) if event.actor != null else ""])


func test_exhibition_uses_two_independent_drafts_and_preserves_home_lineup() -> void:
	var draft := CampaignRun.new(null, 22)
	draft.begin_draft()
	for i in draft.draft_candidates.size():
		assert_eq(draft.choose_draft_candidate(0), OK)
	var game := Match.exhibition(draft, 22)
	var repeat := Match.exhibition(draft, 22)
	assert_eq(game.roster, draft.roster)
	assert_eq(game.get_bench_roster(), draft.bench)
	for i in 5:
		var away := game.opponent_roster[i]
		assert_not_null(away.ability)
		assert_not_null(away.stats)
		assert_ne(away.id, game.roster[i].id)
		assert_eq(away.id, repeat.opponent_roster[i].id)
		assert_eq(away.ability.get_script(), game.roster[i].ability.get_script())
		assert_eq(PlayerStats.overall_for(away), PlayerStats.overall_for(repeat.opponent_roster[i]))
	var session := Match.new(game, data, Run.new(data, "ike_joel", 22), 22)
	assert_true(session.continue_play(session.revision))
	assert_true(session.timeout(session.revision))
	assert_false(session.resolve_trip(session.revision).is_empty())
	assert_true(session.substitute(0, 0, session.revision))
	assert_same(game.roster[0], draft.bench[0])


func test_screen_strength_changes_first_guard_recovery_only_after_a_pick() -> void:
	for id in ["pick_and_roll", "pick_and_pop", "isolation"]:
		var distances: Array[float] = []
		for boost in [0, 5]:
			var catalog := data.duplicate(true)
			catalog.coaches.kyro_austin["values"].strength = boost
			catalog.coaches.kyro_austin.grants = []
			catalog.base_deck = [id]
			var game := AlphaMatch.start([], 44, false, [], true)
			var session := Match.new(game, catalog, Run.new(catalog, "kyro_austin", 44), 44)
			assert_true(_play(session, id))
			session.continue_play(session.revision)
			assert_false(session.resolve_trip(session.revision).is_empty())
			var floor_state := session.driver.last_screen.reads[0].floor
			var holder := floor_state.ball_handler
			var guard := floor_state.defender_for(holder)
			distances.append(floor_state.feet_of(holder).distance_to(floor_state.feet_of(guard)))
		assert_almost_eq(distances[1] - distances[0], 0.0 if id == "isolation" else 0.5, 0.001)


func test_both_active_lineups_rest_once_at_intermission() -> void:
	var session := _match(14)
	var game := session.game
	for side in [0, 1]:
		for condition in game._conditions_for(side).values():
			condition.exhaustion = 4
	session._stop(Phase.INTERMISSION)
	for side in [0, 1]:
		for player in game._roster_for_side(side):
			assert_eq(game.get_player_exhaustion(player, side), 3)


func test_real_catalog_and_seeded_matches_continue_only_at_breaks_and_baskets() -> void:
	for coach: String in data.coaches:
		var session := _match(42, [], coach)
		assert_eq(session.hand().hand.size(), 5)
		var scores := 0
		var pauses := 0
		var shots := 0
		var count := 0
		while session.phase != Phase.FINAL and count < 100:
			if session.phase != Phase.LIVE:
				var token := session.revision
				assert_true(session.continue_play(token))
				assert_false(session.continue_play(token))
			var prior := session.revision
			assert_eq(session.hand().play_calls, 3)
			var events := session.resolve_trip(prior)
			if events.is_empty():
				fail_test("No basketball for %s at %d" % [coach, count])
				break
			assert_true(session.resolve_trip(prior).is_empty())
			count += 1
			var made := false
			for event in events:
				if event.kind == Kind.SHOT_MADE:
					made = true
				if event.kind in [Kind.SHOT_MADE, Kind.SHOT_MISSED]:
					shots += 1
				if event.kind in [Kind.SHOT_MADE, Kind.FREE_THROW_MADE]:
					scores += event.points
				assert_ne(event.kind, Kind.COACHING_OPPORTUNITY)
			if session.phase not in [Phase.INTERMISSION, Phase.FINAL]:
				assert_eq(session.phase == Phase.BASKET, made)
			if session.phase == Phase.BASKET:
				pauses += 1
				assert_true(session.resolve_trip(session.revision).is_empty())
				assert_false(session.hand().stoppage)
		assert_true(session.game.is_final)
		assert_gte(count, 40)
		assert_gt(pauses, 0)
		assert_gt(shots, 0)
		assert_eq(scores, session.game.player_score + session.game.opponent_score)
		assert_false(session.continue_play(session.revision))
		print(coach, " trips=", count, " shots=", shots, " points=", scores, " pauses=", pauses)


func test_live_orders_preserve_the_committed_trip_then_change_handler_and_matchup() -> void:
	var a := _match(17, ["interim_point_guard", "chauffeur", "pressure_man"])
	var b := _match(17, ["interim_point_guard", "chauffeur", "pressure_man"])
	for session in [a, b]:
		session.continue_play(session.revision)
	assert_false(_play(a, "pressure_man"))
	assert_false(_play(a, "chauffeur", ["not_on_floor"]))
	assert_true(_play(a, "interim_point_guard", ["starter_sf"]))
	assert_true(_play(a, "chauffeur", ["starter_sg"]))
	assert_eq(a.hand().play_calls, 1)
	assert_eq(_event_signature(a.resolve_trip(a.revision)), _event_signature(b.resolve_trip(b.revision)))
	if a.phase != Phase.LIVE:
		a.continue_play(a.revision)
	assert_false(a.resolve_trip(a.revision).is_empty())
	var first := a.driver.last_screen.reads[0].floor
	assert_same(first.defender_for(first.ball_handler), a.game.roster[1])
	if a.phase != Phase.LIVE:
		a.continue_play(a.revision)
	assert_false(a.resolve_trip(a.revision).is_empty())
	assert_same(a.driver.last_screen.reads[0].floor.ball_handler, a.game.roster[2])


func test_timeout_refreshes_and_revalidates_selections_without_double_spending() -> void:
	var session := _match(6, ["three_and_d", "switch_on", "pressure_man", "reset", "isolation"])
	assert_true(_play(session, "pressure_man"))
	assert_true(_play(session, "isolation"))
	assert_true(_play(session, "switch_on", ["starter_pg", "starter_sg"]))
	assert_false(_play(session, "reset"))
	assert_eq(session.hand().play_calls, 0)
	session.continue_play(session.revision)
	assert_true(session.timeout(session.revision))
	assert_false(session.timeout(session.revision))
	assert_false(session.resolve_trip(session.revision).is_empty())
	assert_eq(session.phase, Phase.TIMEOUT)
	assert_eq(session.hand().play_calls, 3)
	assert_eq(session.hand().exchanges_left, 3)
	assert_eq(session.hand().offense, "isolation")
	var token := session.revision
	assert_true(session.substitute(0, 0, token))
	assert_false(session.exchange(0, token))
	assert_false(_play(session, "three_and_d", ["starter_pg", "opponent_pg"]))
	assert_true(session.continue_play(session.revision))
	assert_false(session.timeout(session.revision))
	assert_false(session.resolve_trip(session.revision).is_empty())


func test_scheme_entries_use_actual_shapes_and_only_screen_systems_set_a_pick() -> void:
	var sets := {}
	var defenses := {}
	for id: String in data.cards:
		var card: Dictionary = data.cards[id]
		if card.kind not in ["offense", "defense"]:
			continue
		var session := _match(36, [id], "terance_caelan")
		assert_true(_play(session, id))
		session.continue_play(session.revision)
		if card.kind == "defense":
			session.resolve_trip(session.revision)
			if session.phase != Phase.LIVE:
				session.continue_play(session.revision)
		var events := session.resolve_trip(session.revision)
		assert_false(events.is_empty(), id)
		var has_pick := events.any(func(e): return e.kind == Kind.SCREEN_RESPONSE)
		assert_eq(has_pick, card.kind == "defense" or "screen" in card.tags, id)
		var floor_state := session.driver.last_screen.reads[0].floor
		var positions := PackedVector2Array()
		var players := floor_state.attackers() if card.kind == "offense" else floor_state.defenders()
		for player in players:
			var feet := floor_state.feet_of(player)
			assert_true(CourtGeometry.on_floor(feet))
			positions.append(feet)
		if card.kind == "offense":
			sets[str(positions)] = id
		else:
			defenses[str(positions)] = id
	assert_eq(sets.size(), 8)
	assert_eq(defenses.size(), 11)


func test_each_real_order_runs_through_the_controller_and_counts_one_order() -> void:
	for id: String in data.cards:
		var record: Dictionary = data.cards[id]
		if record.kind not in ["assignment", "adjustment"]:
			continue
		var session := _match(78, [id, id, "pressure_man", "pick_and_roll", "isolation", "motion", "princeton"])
		# Draw the requested card without depending on the shuffle order.
		if not session.hand().hand.has(id):
			assert_true(session.exchange(0, session.revision))
		var targets := []
		for role in record.targets:
			var players := session.eligible(0 if role == "ally" else 1)
			targets.append(players[targets.size()])
		var expected := 3 - int(record.cost) + int(record.get("stoppage_discount", 0))
		assert_true(_play(session, id, targets), id)
		assert_eq(session.hand().play_calls, expected, id)
		assert_false(session.hand().order_available)
		assert_false(_play(session, id, targets), id)
		assert_true(session.continue_play(session.revision))
		assert_false(session.resolve_trip(session.revision).is_empty())
		if session.phase != Phase.LIVE:
			session.continue_play(session.revision)
		assert_false(session.resolve_trip(session.revision).is_empty())


func test_paired_coaches_can_install_schemes_and_queue_on_opposite_ends() -> void:
	var catalog := data.duplicate(true)
	catalog.base_deck = ["pick_and_pop", "sagging_man", "the_box", "switch_on", "shut_down"]
	var home := Run.new(catalog, "ike_joel", 19)
	var away := Run.new(catalog, "terance_caelan", 19)
	var session := Match.new(AlphaMatch.start([], 19, false, [], true), catalog, home, 19, away)
	for side in [0, 1]:
		var index: int = session.hand(side).hand.find("pick_and_pop")
		assert_true(session.play(index, [], session.revision, side).ok)
		var defender := session.eligible(side)[1]
		var assignment: int = session.hand(side).hand.find("the_box")
		assert_true(session.play(assignment, [defender], session.revision, side).ok)
	assert_true(session.continue_play(session.revision))
	for side in [0, 1]:
		if session.phase != Phase.LIVE:
			session.continue_play(session.revision)
		assert_false(session.resolve_trip(session.revision).is_empty())
		var look := session.driver.last_screen.reads[0].floor
		assert_eq(CourtGeometry.points(look.feet_of(look.screener)), 3)
		assert_eq(look.side, side)
		assert_same(look.defender_for(look.ball_handler), (session.game.opponent_roster if side == 0 else session.game.roster)[1])
