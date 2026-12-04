extends GutTest

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Adapter := preload("res://scripts/possession_replay_adapter.gd")
const Action := Timeline.Action
const COURT := preload("res://scenes/court.tscn")


func test_card_special_opens_with_setup_beat_naming_its_owner() -> void:
	var hot_headed := _player_with_trait(&"hot_headed")
	var teammate := Player.new()
	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var game := _game([hot_headed, teammate], poster, [Player.new()])
	game._hand = [poster]
	var outcome := game.resolve_call(0, hot_headed)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_eq(outcome.events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SPECIAL_SETUP)
	assert_eq(outcome.events[1].play, poster)
	assert_eq(outcome.events[1].play_id, &"poster_attempt")
	assert_eq(outcome.events[1].actor, hot_headed)
	assert_true(_has_kind(outcome.events, GameState.EventKind.SHOT_MADE) \
		or _has_kind(outcome.events, GameState.EventKind.SHOT_MISSED) \
		or _has_kind(outcome.events, GameState.EventKind.FREE_THROW_MADE) \
		or _has_kind(outcome.events, GameState.EventKind.FREE_THROW_MISSED),
		"The poster setup must be followed by the play resolving.")


func test_each_card_special_gets_its_own_setup_scenario() -> void:
	var scenarios: Dictionary[StringName, bool] = {}
	var cases: Array[Dictionary] = [
		{"trait": &"ball_hog", "play": &"hero_ball"},
		{"trait": &"iron_man", "play": &"workhorse"},
		{"trait": &"leader", "play": &"captains_huddle"},
	]
	for entry: Dictionary in cases:
		var owner := _player_with_trait(entry["trait"])
		var play := SpecialPlayCatalog.find_play(entry["play"])
		var game := _game([owner, Player.new()], play, [Player.new()])
		game._hand = [play]
		var outcome := game.resolve_call(0, owner)
		assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
		var setup := _setup_event(outcome.events)
		assert_ne(setup, null, "No setup event for %s." % entry["play"])
		assert_eq(setup.play_id, entry["play"])
		assert_eq(setup.actor, owner)
		assert_false(scenarios.has(entry["play"]), "Setup scenario reused.")
		scenarios[entry["play"]] = true

	var stoic := _player_with_trait(&"stoic")
	var ice := SpecialPlayCatalog.find_play(&"ice_in_his_veins")
	var ice_game := _game([stoic, Player.new()], ice, [Player.new()])
	ice_game._hand = [ice]
	ice_game._remaining_possessions = 2
	var ice_outcome := ice_game.resolve_call(0, stoic)
	var ice_setup := _setup_event(ice_outcome.events)
	assert_ne(ice_setup, null, "No setup event for Ice in His Veins.")
	assert_eq(ice_setup.play_id, &"ice_in_his_veins")
	assert_eq(ice_setup.actor, stoic)
	assert_false(scenarios.has(&"ice_in_his_veins"))

	var shooter := Player.new()
	var logo := SpecialPlayCatalog.find_play(&"logo_three")
	var logo_game := _game([shooter, Player.new()], logo, [Player.new()])
	logo_game._hand = [logo]
	var condition: GameState.PlayerCondition = logo_game._offense_conditions()[shooter]
	condition.heat = condition.heat_cap
	var logo_outcome := logo_game.resolve_call(0, shooter)
	assert_ne(logo_outcome.result, GameState.PlayResult.ILLEGAL)
	var logo_setup := _setup_event(logo_outcome.events)
	assert_ne(logo_setup, null, "No setup event for Logo Three.")
	assert_eq(logo_setup.play_id, &"logo_three")
	assert_eq(logo_setup.actor, shooter)


func test_non_special_play_emits_no_setup_event() -> void:
	var shooter := Player.new()
	var shot := Play.new()
	shot.make_chance = 1.0
	shot.points = 2
	var game := _game([shooter], shot, [Player.new()])
	game._hand = [shot]
	var outcome := game.resolve_call(0, shooter)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_null(_setup_event(outcome.events))


func test_hard_foul_setup_precedes_free_throw_trip() -> void:
	var shooter := Player.new()
	var defender := Player.new()
	_make_enforcer(defender)
	var shot := Play.new()
	shot.make_chance = 1.0
	shot.points = 2
	var game := GameState.new([shooter], _deck([shot]), 3, 18, _deck([shot]), [defender], false)
	var outcome := game.resolve_forced_shooting_foul(0, shooter, null, defender)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_eq(outcome.events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SPECIAL_SETUP)
	assert_eq(outcome.events[1].play_id, &"hard_foul")
	assert_eq(outcome.events[1].actor, defender)
	var first_throw := -1
	for index in range(outcome.events.size()):
		if outcome.events[index].kind in [
			GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED,
		]:
			first_throw = index
			break
	assert_gt(first_throw, 1, "The setup must play before the free throws.")


func test_setup_beat_is_first_short_and_hands_the_ball_to_the_owner() -> void:
	var hot_headed := _player_with_trait(&"hot_headed")
	var teammate := Player.new()
	var defender := Player.new()
	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var game := _game([hot_headed, teammate], poster, [defender])
	game._hand = [poster]
	var outcome := game.resolve_call(0, hot_headed)
	var adapter := Adapter.new(game.roster, game.opponent_roster)
	var owner_id := adapter.player_id(GameState.Side.PLAYER, hot_headed)
	var beats := adapter.build_beats(outcome.events, owner_id, _landing)
	assert_gt(beats.size(), 0)
	assert_eq(beats[0].action, Action.SPECIAL_SETUP)
	assert_eq(beats[0].actor, owner_id)
	assert_eq(beats[0].setup_scenario, &"poster_attempt")
	assert_true(beats[0].duration <= 1.0, "The setup beat must stay short.")

	var starts: Dictionary[StringName, Vector2] = {}
	for id in adapter.teams:
		starts[id] = Vector2(250 + 25 * starts.size(), 150)
	var replay := Timeline.new(starts, adapter.teams, owner_id, beats)
	replay.advance_to_next_beat()
	assert_eq(replay.holder, owner_id, "The owner takes the ball in the setup beat.")


func test_poster_setup_scenario_differs_from_free_throw_setup() -> void:
	var hot_headed := _player_with_trait(&"hot_headed")
	var defender := Player.new()
	_make_enforcer(defender)
	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var poster_game := _game([hot_headed, Player.new()], poster, [defender])
	poster_game._hand = [poster]
	var poster_outcome := poster_game.resolve_call(0, hot_headed)
	var poster_adapter := Adapter.new(poster_game.roster, poster_game.opponent_roster)
	var poster_beats := poster_adapter.build_beats(
		poster_outcome.events,
		poster_adapter.player_id(GameState.Side.PLAYER, hot_headed), _landing,
	)
	assert_eq(poster_beats[0].action, Action.SPECIAL_SETUP)
	assert_eq(poster_beats[0].setup_scenario, &"poster_attempt")

	var shooter := Player.new()
	var shot := Play.new()
	shot.make_chance = 1.0
	shot.points = 2
	var foul_game := GameState.new([shooter], _deck([shot]), 3, 18, _deck([shot]), [defender], false)
	var foul_outcome := foul_game.resolve_forced_shooting_foul(0, shooter, null, defender)
	var foul_adapter := Adapter.new(foul_game.roster, foul_game.opponent_roster)
	var foul_beats := foul_adapter.build_beats(
		foul_outcome.events,
		foul_adapter.player_id(GameState.Side.PLAYER, shooter), _landing,
	)
	assert_eq(foul_beats[0].action, Action.SPECIAL_SETUP)
	assert_eq(foul_beats[0].setup_scenario, &"hard_foul")
	assert_ne(poster_beats[0].setup_scenario, foul_beats[0].setup_scenario)


func test_setup_beat_moves_poster_to_the_rim_and_hands_him_the_ball() -> void:
	var court: CourtView = COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	var markers := _markers(court)
	var owner: CourtPlayer = court.get_player(&"SG")
	var handler: CourtPlayer = court.get_player(&"PG")
	assert_eq(court.ball.handler, handler)
	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var beat := Timeline.Beat.new(Action.SPECIAL_SETUP, &"home_1", 0.85)
	beat.setup_scenario = &"poster_attempt"
	court.play_replay([beat], &"poster_attempt", markers, poster, null)
	var animation := court._sequence_tween
	assert_not_null(animation)
	animation.custom_step(0.85)
	assert_eq(owner.position, CourtView.DRIVE_FINISH)
	assert_eq(court.ball.handler, owner)
	assert_true(owner.has_ball)


func test_setup_beat_walks_owner_to_the_ball_handler_by_default() -> void:
	var court: CourtView = COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	var markers := _markers(court)
	var owner: CourtPlayer = court.get_player(&"SG")
	var handler: CourtPlayer = court.get_player(&"PG")
	var handler_spot := handler.position
	assert_eq(court.ball.handler, handler)
	var hero := SpecialPlayCatalog.find_play(&"hero_ball")
	var beat := Timeline.Beat.new(Action.SPECIAL_SETUP, &"home_1", 0.85)
	beat.setup_scenario = &"hero_ball"
	court.play_replay([beat], &"hero_ball", markers, hero, null)
	var animation := court._sequence_tween
	assert_not_null(animation)
	animation.custom_step(0.85)
	assert_eq(owner.position, handler_spot)
	assert_eq(court.ball.handler, owner)
	assert_true(owner.has_ball)


func test_workhorse_setup_is_a_pass_from_the_ball_handler() -> void:
	var handler := Player.new()
	handler.position = Player.Position.PG
	var iron_man := _player_with_trait(&"iron_man")
	iron_man.position = Player.Position.PF
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var game := _game([handler, iron_man], workhorse, [Player.new()])
	game._hand = [workhorse]
	var outcome := game.resolve_call(0, iron_man)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	var setup := _setup_event(outcome.events)
	assert_ne(setup, null, "No setup event for Workhorse.")
	assert_eq(setup.actor, iron_man)
	var adapter := Adapter.new(game.roster, game.opponent_roster)
	var handler_id := adapter.player_id(GameState.Side.PLAYER, handler)
	var owner_id := adapter.player_id(GameState.Side.PLAYER, iron_man)
	var beats := adapter.build_beats(outcome.events, handler_id, _landing)
	assert_gt(beats.size(), 2)
	assert_eq(beats[0].action, Action.PASS,
		"The Workhorse must receive a pass, not take the ball (#198).")
	assert_eq(beats[0].actor, handler_id,
		"The pass must come from the ball handler.")
	assert_eq(beats[0].receiver, owner_id)
	assert_eq(beats[1].action, Action.CATCH)
	assert_eq(beats[1].actor, owner_id)
	assert_eq(beats[2].action, Action.SHOT,
		"The pass must be followed by the Workhorse shot.")
	assert_eq(beats[2].points, 2,
		"Workhorse still awards its automatic two points (#125).")

	var starts: Dictionary[StringName, Vector2] = {}
	for id in adapter.teams:
		starts[id] = Vector2(250 + 25 * starts.size(), 150)
	var replay := Timeline.new(starts, adapter.teams, handler_id, beats)
	replay.advance_to_next_beat()
	assert_eq(replay.holder, &"", "The ball must be in flight during the setup pass.")
	replay.advance_to_next_beat()
	assert_eq(replay.holder, owner_id, "The Workhorse must have the ball after the catch.")


func test_workhorse_setup_falls_back_to_walk_up_when_he_already_has_the_ball() -> void:
	var iron_man := _player_with_trait(&"iron_man")
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var game := _game([iron_man, Player.new()], workhorse, [Player.new()])
	game._hand = [workhorse]
	var outcome := game.resolve_call(0, iron_man)
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	var adapter := Adapter.new(game.roster, game.opponent_roster)
	var owner_id := adapter.player_id(GameState.Side.PLAYER, iron_man)
	var beats := adapter.build_beats(outcome.events, owner_id, _landing)
	assert_gt(beats.size(), 0)
	assert_eq(beats[0].action, Action.SPECIAL_SETUP,
		"No pass to make when the Workhorse already has the ball.")
	assert_eq(beats[0].actor, owner_id)
	assert_eq(beats[0].setup_scenario, &"workhorse")


func test_workhorse_setup_pass_runs_owner_up_and_hands_him_the_ball() -> void:
	var court: CourtView = COURT.instantiate() as CourtView
	add_child_autofree(court)
	await get_tree().process_frame
	var markers := _markers(court)
	var owner: CourtPlayer = court.get_player(&"SG")
	var handler: CourtPlayer = court.get_player(&"PG")
	var owner_start := owner.position
	var handler_spot := handler.position
	assert_eq(court.ball.handler, handler)
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var pass_beat := Timeline.Beat.new(Action.PASS, &"home_0", 0.50, {}, &"home_1")
	var catch_beat := Timeline.Beat.new(Action.CATCH, &"home_1", 0.25)
	court.play_replay([pass_beat, catch_beat], &"workhorse", markers, workhorse, null)
	var animation := court._sequence_tween
	assert_not_null(animation)
	animation.custom_step(1.10)
	assert_gt(owner.position.distance_to(owner_start), 10.0,
		"The Workhorse must run up to meet the pass.")
	assert_gt(owner.position.distance_to(handler_spot), 10.0,
		"The Workhorse must meet the pass, not walk all the way to the handler.")
	assert_lt(owner.position.distance_to(handler_spot), owner_start.distance_to(handler_spot),
		"The Workhorse must close the gap to the ball handler.")
	assert_eq(court.ball.handler, owner)
	assert_true(owner.has_ball)


func _markers(court: CourtView) -> Dictionary[StringName, CourtPlayer]:
	var markers: Dictionary[StringName, CourtPlayer] = {}
	for slot in Player.Position.keys():
		var index: int = Player.Position[slot]
		markers[&"home_%d" % index] = court.get_player(StringName(slot))
		markers[&"away_%d" % index] = court.get_player(StringName(slot), CourtPlayer.Team.AWAY)
	return markers


func _setup_event(events: Array[GameState.PossessionEvent]) -> GameState.PossessionEvent:
	for event: GameState.PossessionEvent in events:
		if event.kind == GameState.EventKind.SPECIAL_SETUP:
			return event
	return null


func _has_kind(events: Array[GameState.PossessionEvent], kind: GameState.EventKind) -> bool:
	for event: GameState.PossessionEvent in events:
		if event.kind == kind:
			return true
	return false


func _player_with_trait(trait_id: StringName) -> Player:
	var player := Player.new()
	player.traits = [TraitRules.find_trait(trait_id)]
	return player


func _make_enforcer(player: Player) -> void:
	player.traits = [TraitRules.find_trait(&"enforcer")]


func _game(players: Array[Player], play: Play, opponents: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [play]
	return GameState.new(players, deck, 2, 19, null, opponents, false, 1)


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _landing(_event: GameState.PossessionEvent) -> Vector2:
	return Vector2(150, 60)
