extends GutTest

const Floor := preload("res://scripts/possession_floor.gd")
const Steps := preload("res://scripts/possession_steps.gd")
const Kind := GameState.EventKind
const Side := GameState.Side
const SCREEN := preload("res://resources/plays/pick_and_roll.tres")
const KICK := preload("res://resources/plays/kick_out_three.tres")
const DRIVE := preload("res://resources/plays/finish_drive.tres")


func _lineup(prefix: String) -> Array[Player]:
	var players: Array[Player] = []
	for slot in LineupFormation.SPACING_ORDER:
		var player := Player.new()
		player.position = slot
		player.id = StringName(prefix + str(slot))
		players.append(player)
	return players


func _game(quarters := 2, armed := false, auto_run := false) -> GameState:
	var home := _lineup("home")
	var deck := Deck.new()
	deck.plays = [SCREEN, KICK, DRIVE]
	if armed:
		var enforcer := PlayerTrait.new()
		enforcer.id = &"enforcer"
		home[4].traits = [enforcer]
	var game := GameState.new(
		home, deck, 1, 341, deck, _lineup("away"), auto_run, quarters, [Player.new()],
	)
	game.player_score = 10
	if armed:
		assert_true(game.arm_hard_foul(home[4]))
	return game


func _opponent(quarters := 2, armed := false) -> GameState:
	var game := _game(quarters, armed)
	game.resolve_end_possession()
	return game


func _id(player: Player) -> StringName:
	return player.id if player != null else &""


func _trace(events: Array[GameState.PossessionEvent]) -> Array:
	var trace := []
	for event in events:
		trace.append([
			event.kind, event.side, event.quarter, event.possession_number, event.play_id,
			event.decision_id, event.instruction, event.points, event.reason, event.call_cost,
			_id(event.actor), _id(event.defender), _id(event.shooter), _id(event.receiver),
			_id(event.ball_handler), _id(event.screener), event.attempt_number,
		])
	return trace


func _state(game: GameState) -> Array:
	var state := [
		game.read_revision, game._rng.state, game._exhaustion_rng.state, game.hand,
		game.play_calls, game.player_score, game.opponent_score, game.timeouts_remaining(),
		_id(game.ball_handler), game.active_side, game.quarter, game.is_final,
	]
	for side in [Side.PLAYER, Side.OPPONENT]:
		for player: Player in game._roster_for_side(side):
			state.append(game.get_player_exhaustion_value(player, side))
			state.append(game.get_player_heat(player, side))
			state.append(game.get_player_personal_fouls(player))
	return state


func _kinds(events: Array[GameState.PossessionEvent]) -> Array:
	return events.map(func(event: GameState.PossessionEvent): return event.kind)


func test_pause_is_after_screen_before_read_and_inspection_is_free() -> void:
	var game := _opponent()
	var reads := [0]
	var steps := Steps.new(game, func() -> Array[GameState.PossessionEvent]:
		reads[0] += 1
		return game.step_autonomous()
	)
	assert_eq(steps.stage, Steps.Stage.START)
	var first := steps.step()
	assert_eq(_kinds(first), [Kind.CALL_ACCEPTED, Kind.SETUP_RESOLVED, Kind.COACHING_OPPORTUNITY])
	assert_eq(steps.stage, Steps.Stage.OPPORTUNITY)
	assert_null(first[2].shooter)
	var view := steps.pending()
	assert_eq(view.id, first[2].decision_id)
	assert_eq(view.team, Side.PLAYER)
	assert_eq(view.instructions, [Steps.CONTINUE, Steps.RECOVER])
	assert_eq(view.floor.ball_handler, game.ball_handler)
	var before := _state(game)
	view.instructions.clear()
	view.floor.shoot()
	for frame in range(20):
		var inspected := steps.pending()
		assert_eq(inspected.id, view.id)
		assert_false(inspected.floor.in_flight)
		assert_eq(inspected.instructions, [Steps.CONTINUE, Steps.RECOVER])
		assert_true(steps.step().is_empty())
		game.preview_matchup(0, inspected.outlet)
	assert_true(steps.respond(view.id, Side.OPPONENT, Steps.RECOVER).is_empty())
	assert_true(steps.respond(view.id, view.team, &"shoot").is_empty())
	assert_true(steps.respond(view.id + 1, view.team).is_empty())
	assert_eq(reads[0], 1)
	assert_eq(_state(game), before)
	var next := steps.respond(view.id, view.team, Steps.RECOVER)
	assert_eq(next[0].kind, Kind.INSTRUCTION_APPLIED)
	assert_eq(next[0].decision_id, view.id)
	assert_eq(next[0].instruction, Steps.RECOVER)
	assert_eq(next[1].play_id, DRIVE.id)
	assert_eq(reads[0], 2)
	var after := _state(game)
	assert_true(steps.respond(view.id, view.team, Steps.RECOVER).is_empty())
	assert_eq(_state(game), after)
	assert_eq(reads[0], 2)


func test_uninterrupted_and_explicit_continue_match_legacy_resolution() -> void:
	var game := _opponent()
	var steps := Steps.new(game)
	var events := steps.step()
	var view := steps.pending()
	var next := steps.respond(view.id, view.team)
	assert_eq(next[0].play_id, KICK.id)
	events.append_array(next)
	assert_eq(steps.stage, Steps.Stage.TERMINAL)
	assert_true(steps.respond(view.id, view.team, Steps.RECOVER).is_empty())
	var straight := _opponent()
	assert_eq(_trace(events), _trace(Steps.new(straight).run_to_end()))
	assert_eq(_state(game), _state(straight))
	# Strip only the opt-in pause marker and the preceding change of ends.
	var legacy := _game(2, false, true)
	var legacy_events := legacy.resolve_end_possession()
	events.remove_at(2)
	assert_eq(_trace(events), _trace(legacy_events.slice(3)))
	assert_eq(_state(game), _state(legacy))


func test_recorded_response_replays_with_different_frame_counts_through_foul_and_buzzer() -> void:
	var record: GameState.PossessionEvent
	var expected: Array
	for frames: int in [1, 120]:
		var game := _opponent(1, true)
		var steps := Steps.new(game)
		var events := steps.step()
		var view := steps.pending()
		for frame in range(frames):
			steps.pending()
		if record == null:
			var reply := steps.respond(view.id, view.team, Steps.RECOVER)
			record = reply[0]
			events.append_array(reply)
		else:
			events.append_array(steps.respond(record.decision_id, record.side, record.instruction))
		assert_true(Kind.FOUL in _kinds(events))
		assert_eq(events[-1].kind, Kind.BUZZER)
		assert_eq(steps.stage, Steps.Stage.TERMINAL)
		assert_eq(game.get_player_personal_fouls(game.roster[4]), 1)
		var result := [_trace(events), _state(game)]
		if expected.is_empty():
			expected = result
		else:
			assert_eq(result, expected)
		assert_true(steps.respond(view.id, view.team, Steps.RECOVER).is_empty())
		assert_eq(result[1], _state(game))


func test_turnover_and_quarter_change_invalidate_even_when_same_team_returns() -> void:
	var game := _opponent()
	var stale := Steps.new(game)
	stale.step()
	var first := stale.pending()
	assert_eq(game.resolve_end_possession()[0].kind, Kind.TURNOVER)
	assert_eq(game.quarter, 2)
	game.resolve_end_possession()
	var current := Steps.new(game)
	current.step()
	var second := current.pending()
	assert_ne(first.id, second.id)
	assert_eq(first.team, second.team)
	var before := _state(game)
	assert_eq(stale.stage, Steps.Stage.INVALIDATED)
	assert_true(stale.respond(first.id, first.team, Steps.RECOVER).is_empty())
	assert_true(current.respond(first.id, first.team, Steps.RECOVER).is_empty())
	assert_eq(_state(game), before)
	assert_false(current.respond(second.id, second.team).is_empty())


func test_substitution_timeout_or_changed_lane_expires_pending_reply() -> void:
	for change in ["substitution", "timeout", "lane"]:
		var game := _opponent()
		var steps := Steps.new(game)
		steps.step()
		var view := steps.pending()
		match change:
			"substitution":
				assert_true(game.exchange_roster_players(game.roster.find(view.helper), 0))
			"timeout":
				assert_true(game.call_timeout())
			"lane":
				assert_true(game.possession_context.set_passing_lane_blocked(view.outlet, true))
		var before := _state(game)
		assert_null(steps.pending())
		assert_true(steps.respond(view.id, view.team, Steps.RECOVER).is_empty())
		assert_eq(_state(game), before)


func test_home_read_stops_at_change_of_ends_even_with_campaign_auto_reply() -> void:
	var game := _game(2, false, true)
	var steps := Steps.new(game)
	steps.step()
	assert_eq(steps.pending().team, Side.OPPONENT)
	assert_eq(steps.run_to_end()[-1].kind, Kind.POSSESSION_STARTED)
	assert_eq(game.active_side, Side.OPPONENT)
	assert_true(steps.step().is_empty())


func test_non_advancing_resolver_and_empty_hand_stop_without_a_turnover() -> void:
	var game := _opponent()
	var steps := Steps.new(game, func() -> Array[GameState.PossessionEvent]:
		return [GameState.PossessionEvent.new()]
	)
	assert_true(steps.run_to_end().is_empty())
	assert_eq(steps.stage, Steps.Stage.INVALIDATED)
	game._hand.clear()
	assert_true(Steps.new(game).run_to_end().is_empty())
	assert_eq(game.active_side, Side.OPPONENT)
