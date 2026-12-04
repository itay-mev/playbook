extends GutTest

const Adapter := preload("res://scripts/possession_replay_adapter.gd")


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _shot(points: int) -> Play:
	var play := Play.new()
	play.id = StringName("test_%d_point_shot" % points)
	play.points = points
	return play


func _make_enforcer(player: Player) -> void:
	var enforcer_trait := PlayerTrait.new()
	enforcer_trait.id = &"enforcer"
	player.traits = [enforcer_trait]


func _make_hot_headed(player: Player) -> void:
	var hot_trait := PlayerTrait.new()
	hot_trait.id = &"hot_headed"
	player.traits = [hot_trait]


func _has_event(events: Array[GameState.PossessionEvent], kind: GameState.EventKind) -> bool:
	for event: GameState.PossessionEvent in events:
		if event.kind == kind:
			return true
	return false


func _landing(_event: GameState.PossessionEvent) -> Vector2:
	return Vector2(390.0, 95.0)


func _is_non_bonus_drive_foul(events: Array[GameState.PossessionEvent]) -> bool:
	return _has_event(events, GameState.EventKind.FOUL) \
		and not _has_event(events, GameState.EventKind.FREE_THROW_MADE) \
		and not _has_event(events, GameState.EventKind.FREE_THROW_MISSED) \
		and not _has_event(events, GameState.EventKind.POSSESSION_ENDED)


func _is_drive_contact(events: Array[GameState.PossessionEvent]) -> bool:
	return _has_event(events, GameState.EventKind.FOUL) \
		and not _has_event(events, GameState.EventKind.SHOT_MADE) \
		and not _has_event(events, GameState.EventKind.SHOT_MISSED) \
		and not _has_event(events, GameState.EventKind.FREE_THROW_MADE) \
		and not _has_event(events, GameState.EventKind.FREE_THROW_MISSED)


func test_two_and_three_shot_trips_use_only_the_final_miss_for_rebound() -> void:
	for points in [2, 3]:
		var shooter := Player.new()
		var stats := PlayerStats.new()
		stats.free_throw = 0
		shooter.stats = stats
		var defender := Player.new()
		_make_enforcer(defender)
		var shot := _shot(points)
		var game := GameState.new([shooter], _deck([shot]), 3, 18, _deck([shot]), [defender], false)
		var before_remaining := game._remaining_possessions
		var outcome := game.resolve_forced_shooting_foul(0, shooter, null, defender)
		var throws: Array[GameState.PossessionEvent] = []
		for event: GameState.PossessionEvent in outcome.events:
			if event.kind in [GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED]:
				throws.append(event)
		assert_eq(throws.size(), points)
		assert_eq(throws[-1].attempt_count, points)
		assert_eq(throws[-1].attempt_number, points)
		# The Hard Foul setup beat (#114) opens the trip: the defender steps
		# in before the foul and the free throws.
		assert_eq(outcome.events[1].kind, GameState.EventKind.SPECIAL_SETUP)
		assert_eq(outcome.events[1].play_id, &"hard_foul")
		assert_eq(outcome.events[1].actor, defender)
		assert_eq(outcome.events[2].kind, GameState.EventKind.FOUL)
		assert_eq(game.get_player_personal_fouls(defender), 1)
		assert_eq(game._remaining_possessions, before_remaining - 1)
		assert_eq(outcome.events[0].call_cost, shot.call_cost)
		assert_eq(game.player_score, 0)
		assert_eq(game.active_side, GameState.Side.OPPONENT)


func test_foul_trouble_replaces_with_eligible_bench_player_and_fifth_disqualifies() -> void:
	var starter := Player.new()
	starter.position = Player.Position.C
	var same_position := Player.new()
	same_position.position = Player.Position.C
	var fallback := Player.new()
	fallback.position = Player.Position.PG
	var shot := _shot(2)
	var game := GameState.new([starter], _deck([shot]), 2, 0, null, [], false, 4, [same_position, fallback])
	for _foul in range(4):
		game._charge_personal_foul(starter)
	assert_eq(game.roster[0], same_position)
	assert_false(game.can_player_enter(starter))
	assert_false(game.exchange_roster_players(0, 0))
	game._charge_personal_foul(starter)
	assert_true(game.is_player_disqualified(starter))
	assert_false(game.can_player_enter(starter))
	assert_eq(game.get_player_personal_fouls(starter), 5)


func test_foul_trouble_without_a_bench_leaves_a_playable_shorthanded_roster() -> void:
	var starter := Player.new()
	var backup := Player.new()
	var shot := _shot(2)
	var game := GameState.new([backup, starter], _deck([shot]), 2, 0, null, [], false, 4)
	for _foul in range(4):
		game._charge_personal_foul(starter)
	assert_eq(game.roster, [backup, starter])
	assert_false(game.can_player_enter(starter))
	assert_false(game.get_legal_call_offers().is_empty())


func test_forced_foul_hook_does_not_change_preview_or_call_accounting() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	_make_enforcer(defender)
	assert_true(FoulRules.is_enforcer(defender))
	var shot := _shot(3)
	var game := GameState.new([shooter], _deck([shot]), 3, 12, _deck([shot]), [defender], false)
	var preview := game.preview_call(0, shooter, null, defender)
	var outcome := game.resolve_forced_shooting_foul(0, shooter, null, defender)
	assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	assert_eq(outcome.events[0].call_cost, shot.call_cost)
	assert_eq(game.play_calls, GameState.CALLS_PER_POSSESSION)
	# The Hard Foul setup beat (#114) opens the trip before the foul.
	assert_eq(outcome.events[1].kind, GameState.EventKind.SPECIAL_SETUP)
	assert_eq(outcome.events[1].play_id, &"hard_foul")
	assert_eq(outcome.events[2].kind, GameState.EventKind.FOUL)


func test_instant_offense_three_point_variant_foul_awards_three_throws() -> void:
	var shooter := Player.new()
	var spark_plug := PlayerTrait.new()
	spark_plug.id = &"spark_plug"
	shooter.traits = [spark_plug]
	var defender := Player.new()
	_make_enforcer(defender)
	var instant_offense := load("res://resources/plays/special/instant_offense.tres") as Play
	var game := GameState.new([shooter], _deck([instant_offense]), 2, 12, null, [defender], false)
	game._instant_offense_available[shooter] = true
	var selected_offer: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.special_variant == &"three":
			selected_offer = offer
	assert_ne(selected_offer, null)
	var outcome := GameState.CallOutcome.new()
	outcome.result = game._resolve_context(selected_offer.preview, selected_offer.hand_index, outcome.events, true)
	var throws: Array[GameState.PossessionEvent] = []
	for event: GameState.PossessionEvent in outcome.events:
		if event.kind in [GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED]:
			throws.append(event)
	assert_eq(throws.size(), 3)
	assert_eq(throws[-1].attempt_count, 3)
	assert_eq(throws[-1].attempt_number, 3)


func test_made_three_shooting_foul_scores_and_awards_one_and_one_in_order() -> void:
	var shooter := Player.new()
	var shooter_stats := PlayerStats.new()
	shooter_stats.free_throw = 100
	shooter.stats = shooter_stats
	var defender := Player.new()
	_make_enforcer(defender)
	var shot := _shot(3)
	shot.make_chance = 1.0
	var outcome: GameState.CallOutcome
	for seed in range(100):
		var game := GameState.new([shooter], _deck([shot]), 3, seed, null, [defender], false)
		game.campaign_rules_enabled = true
		var attempted := game.resolve_call(0, shooter, null, defender)
		var has_foul := false
		for event: GameState.PossessionEvent in attempted.events:
			has_foul = has_foul or event.kind == GameState.EventKind.FOUL
		if has_foul:
			outcome = attempted
			break
	assert_ne(outcome, null)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SHOT_MADE)
	assert_eq(outcome.events[2].kind, GameState.EventKind.FOUL)
	assert_eq(outcome.events[3].kind, GameState.EventKind.FREE_THROW_MADE)
	assert_eq(outcome.events[3].attempt_count, 1)
	assert_eq(outcome.events[4].kind, GameState.EventKind.POSSESSION_ENDED)
	assert_eq(outcome.events[1].points, 3)


func test_drive_contact_keeps_early_possession_live_and_fourth_team_foul_awards_bonus() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	var defender_stats := PlayerStats.new()
	defender_stats.aggression = 99
	defender.stats = defender_stats
	_make_hot_headed(defender)
	var drive := _shot(2)
	drive.id = &"drive_test"
	drive.tags = [&"drive"]
	var early_game: GameState
	var early_events: Array[GameState.PossessionEvent] = []
	for seed in range(100):
		var candidate := GameState.new([shooter], _deck([drive, drive]), 3, seed, null, [defender], false)
		candidate.campaign_rules_enabled = true
		var result := candidate.resolve_call(0, shooter, null, defender)
		if _is_non_bonus_drive_foul(result.events):
			early_game = candidate
			early_events = result.events
			break
	assert_ne(early_game, null)
	assert_eq(early_game.active_side, GameState.Side.PLAYER)
	assert_eq(early_game.get_team_fouls(GameState.Side.OPPONENT), 1)
	assert_eq(early_game._remaining_possessions, 6)
	assert_eq(early_game.play_calls, GameState.CALLS_PER_POSSESSION - drive.call_cost)
	assert_false(early_game.get_legal_call_offers().is_empty())
	var bonus_game: GameState
	var bonus_result: GameState.CallOutcome
	for seed in range(100):
		var candidate := GameState.new([shooter], _deck([drive, drive]), 3, seed, null, [defender], false)
		candidate.campaign_rules_enabled = true
		for _foul in range(FoulRules.TEAM_BONUS_FOUL_LIMIT - 1):
			candidate._charge_team_foul(GameState.Side.OPPONENT)
		var attempt := candidate.resolve_call(0, shooter, null, defender)
		if (_has_event(attempt.events, GameState.EventKind.FREE_THROW_MADE) \
			or _has_event(attempt.events, GameState.EventKind.FREE_THROW_MISSED)) \
			and not _has_event(attempt.events, GameState.EventKind.SHOT_MADE) \
			and not _has_event(attempt.events, GameState.EventKind.SHOT_MISSED):
			bonus_game = candidate
			bonus_result = attempt
			break
	assert_ne(bonus_game, null)
	assert_eq(bonus_game.get_team_fouls(GameState.Side.OPPONENT), FoulRules.TEAM_BONUS_FOUL_LIMIT)
	assert_true(_has_event(bonus_result.events, GameState.EventKind.FREE_THROW_MADE) or _has_event(bonus_result.events, GameState.EventKind.FREE_THROW_MISSED))
	assert_ne(bonus_game.active_side, GameState.Side.PLAYER)


func test_non_bonus_drive_foul_replays_and_returns_to_live_offense() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	var defender_stats := PlayerStats.new()
	defender_stats.aggression = 99
	defender.stats = defender_stats
	_make_hot_headed(defender)
	var drive := _shot(2)
	drive.tags = [&"drive"]
	var game: GameState
	var events: Array[GameState.PossessionEvent] = []
	for seed in range(100):
		var candidate := GameState.new([shooter], _deck([drive, drive]), 3, seed, null, [defender], false)
		candidate.campaign_rules_enabled = true
		var outcome := candidate.resolve_call(0, shooter, null, defender)
		if _is_non_bonus_drive_foul(outcome.events):
			game = candidate
			events = outcome.events
			break
	assert_ne(game, null)
	var adapter := Adapter.new([shooter], [defender])
	var beats := adapter.build_beats(events, adapter.player_id(GameState.Side.PLAYER, shooter), _landing)
	assert_eq(beats.size(), 1)
	assert_eq(beats[0].action, Adapter.Timeline.Action.FOUL)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_false(_has_event(events, GameState.EventKind.POSSESSION_ENDED))
	assert_false(game.get_legal_call_offers().is_empty())


func test_last_call_non_bonus_drive_foul_uses_normal_no_legal_call_handoff() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	var defender_stats := PlayerStats.new()
	defender_stats.aggression = 99
	defender.stats = defender_stats
	_make_hot_headed(defender)
	var drive := _shot(2)
	drive.tags = [&"drive"]
	drive.call_cost = 3
	var outcome: GameState.CallOutcome
	var game: GameState
	for seed in range(100):
		var candidate := GameState.new([shooter], _deck([drive]), 3, seed, null, [defender], false)
		candidate.campaign_rules_enabled = true
		shooter.position = Player.Position.SG
		for situational: Play in candidate._situational_plays:
			candidate._called_play_ids[situational.id] = true
		var attempt := candidate.resolve_call(0, shooter, null, defender)
		if _is_drive_contact(attempt.events):
			game = candidate
			outcome = attempt
			break
	assert_ne(game, null)
	assert_eq(outcome.result, GameState.PlayResult.TURNOVER)
	var turnover: GameState.PossessionEvent
	for event: GameState.PossessionEvent in outcome.events:
		if event.kind == GameState.EventKind.TURNOVER:
			turnover = event
	assert_ne(turnover, null)
	assert_eq(turnover.reason, GameState.EndReason.NO_LEGAL_CALL)
	assert_ne(game.active_side, GameState.Side.PLAYER)
	assert_true(_has_event(outcome.events, GameState.EventKind.POSSESSION_ENDED))


func test_hot_headed_defender_draws_more_actual_fouls_on_drives() -> void:
	var shooter := Player.new()
	var ordinary := Player.new()
	var hot_headed := Player.new()
	_make_hot_headed(hot_headed)
	var drive := _shot(2)
	drive.tags = [&"drive"]
	drive.make_chance = 1.0
	var ordinary_fouls := 0
	var hot_fouls := 0
	for seed in range(160):
		var regular_game := GameState.new([shooter], _deck([drive]), 3, seed, null, [ordinary], false)
		regular_game.campaign_rules_enabled = true
		if _has_event(regular_game.resolve_call(0, shooter, null, ordinary).events, GameState.EventKind.FOUL):
			ordinary_fouls += 1
		var hot_game := GameState.new([shooter], _deck([drive]), 3, seed, null, [hot_headed], false)
		hot_game.campaign_rules_enabled = true
		if _has_event(hot_game.resolve_call(0, shooter, null, hot_headed).events, GameState.EventKind.FOUL):
			hot_fouls += 1
	assert_gt(ordinary_fouls, 0)
	assert_gt(hot_fouls, ordinary_fouls * 1.4)
	assert_lt(hot_fouls, 80)


func test_opponent_drive_foul_increments_home_team_foul_counter() -> void:
	var defender := Player.new()
	_make_hot_headed(defender)
	var defender_stats := PlayerStats.new()
	defender_stats.aggression = 99
	defender.stats = defender_stats
	var opponent := Player.new()
	var drive := _shot(2)
	drive.id = &"opponent_drive_test"
	drive.tags = [&"drive"]
	var found_foul := false
	for seed in range(100):
		var game := GameState.new(
			[defender], _deck([drive]), 3, seed, _deck([drive]), [opponent], false,
		)
		game.campaign_rules_enabled = true
		game.resolve_end_possession()
		var events := game.step_opponent()
		if _has_event(events, GameState.EventKind.FOUL):
			found_foul = true
			assert_eq(game.get_team_fouls(GameState.Side.PLAYER), 1)
			assert_eq(game.get_team_fouls(GameState.Side.OPPONENT), 0)
			break
	assert_true(found_foul)


func test_team_fouls_reset_at_quarter_break_but_personal_fouls_persist() -> void:
	var home := Player.new()
	var away := Player.new()
	var shot := _shot(2)
	var game := GameState.new([home], _deck([shot]), 1, 5, _deck([shot]), [away], false, 2)
	game._charge_team_foul(GameState.Side.PLAYER)
	game._charge_team_foul(GameState.Side.OPPONENT)
	game._charge_personal_foul(away)
	game.resolve_call(0, home)
	game.resolve_end_possession()
	assert_eq(game.quarter, 2)
	assert_eq(game.get_team_fouls(GameState.Side.PLAYER), 0)
	assert_eq(game.get_team_fouls(GameState.Side.OPPONENT), 0)
	assert_eq(game.get_player_personal_fouls(away), 1)


func test_full_scheduled_match_reaches_buzzer_with_foul_state() -> void:
	var home: Array[Player] = []
	var away: Array[Player] = []
	for _index in range(5):
		var home_player := Player.new()
		var home_stats := PlayerStats.new()
		home_stats.free_throw = 0
		home_player.stats = home_stats
		home.append(home_player)
		var away_player := Player.new()
		var away_stats := PlayerStats.new()
		away_stats.free_throw = 0
		away_player.stats = away_stats
		away.append(away_player)
	_make_enforcer(away[0])
	var shot := _shot(2)
	var game := GameState.new(home, _deck([shot]), 5, 8, _deck([shot]), away, false, 4, [], true)
	var forced_fouls := 0
	while not game.is_final:
		if game.active_side == GameState.Side.PLAYER:
			var defender := away[0] if game.can_player_enter(away[0]) else null
			if defender != null and forced_fouls < FoulRules.FOUL_TROUBLE_LIMIT:
				var forced := game.resolve_forced_shooting_foul(0, home[0], null, defender)
				if forced.result != GameState.PlayResult.ILLEGAL:
					forced_fouls += 1
					continue
			game.resolve_call(0, home[0])
		else:
			game.resolve_end_possession()
	assert_true(game.is_final)
	assert_eq(game.possession_number, game.possessions_per_side)
	assert_eq(game.get_player_personal_fouls(away[0]), FoulRules.FOUL_TROUBLE_LIMIT)
	assert_eq(forced_fouls, FoulRules.FOUL_TROUBLE_LIMIT)


func test_live_campaign_mode_enables_fouls_and_standalone_preserves_alpha() -> void:
	var match_scene := preload("res://scenes/full_court_match.tscn")
	var campaign_match := match_scene.instantiate()
	campaign_match.campaign_mode = true
	add_child_autofree(campaign_match)
	assert_true(campaign_match.game.campaign_rules_enabled)
	var standalone_match := match_scene.instantiate()
	add_child_autofree(standalone_match)
	assert_false(standalone_match.game.campaign_rules_enabled)
