extends GutTest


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
		assert_eq(outcome.events[1].kind, GameState.EventKind.FOUL)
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
	assert_eq(outcome.events[1].kind, GameState.EventKind.FOUL)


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
