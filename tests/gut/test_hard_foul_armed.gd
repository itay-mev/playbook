extends GutTest

## Armed Hard Foul (#204): arming it must actually produce a hard foul on the
## next opponent possession. Regression coverage for the reported bug where
## the toggle armed fine but no foul ever materialized in the match.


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


func _has_event(events: Array[GameState.PossessionEvent], kind: GameState.EventKind) -> bool:
	for event: GameState.PossessionEvent in events:
		if event.kind == kind:
			return true
	return false


func _has_hard_foul_setup(
	events: Array[GameState.PossessionEvent], defender: Player,
) -> bool:
	for event: GameState.PossessionEvent in events:
		if event.kind == GameState.EventKind.SPECIAL_SETUP \
			and event.play_id == &"hard_foul" and event.actor == defender:
			return true
	return false


## Enforcer at C; opponent shooters at PG/SG, so the armed defender is never
## the positional matchup defender for the opponent shot.
func _armed_game() -> Dictionary:
	var pg := Player.new()
	pg.position = Player.Position.PG
	var enforcer := Player.new()
	enforcer.position = Player.Position.C
	_make_enforcer(enforcer)
	var opponent_pg := Player.new()
	opponent_pg.position = Player.Position.PG
	var opponent_sg := Player.new()
	opponent_sg.position = Player.Position.SG
	var shot := _shot(2)
	var game := GameState.new(
		[pg, enforcer], _deck([shot]), 3, 18, _deck([shot]), [opponent_pg, opponent_sg], false,
	)
	return {"game": game, "enforcer": enforcer}


func test_armed_hard_foul_fires_on_opponent_shot_at_another_position() -> void:
	var setup := _armed_game()
	var game = setup["game"]
	var enforcer = setup["enforcer"]
	assert_true(game.arm_hard_foul(enforcer))
	assert_eq(game.get_armed_hard_foul(), enforcer)
	game.resolve_end_possession()
	var events: Array[GameState.PossessionEvent] = game.step_opponent()
	assert_true(_has_hard_foul_setup(events, enforcer), "Armed Hard Foul never fired.")
	assert_true(_has_event(events, GameState.EventKind.FOUL))
	assert_true(
		_has_event(events, GameState.EventKind.FREE_THROW_MADE) \
			or _has_event(events, GameState.EventKind.FREE_THROW_MISSED),
		"The Hard Foul must end in a free-throw trip.",
	)
	assert_eq(game.get_player_personal_fouls(enforcer), 1)
	assert_null(game.get_armed_hard_foul(), "The armed foul must be consumed.")


func test_armed_hard_foul_fires_when_defender_matches_position() -> void:
	var pg := Player.new()
	pg.position = Player.Position.PG
	var enforcer := Player.new()
	enforcer.position = Player.Position.PG
	_make_enforcer(enforcer)
	var opponent_pg := Player.new()
	opponent_pg.position = Player.Position.PG
	var shot := _shot(2)
	var game := GameState.new(
		[pg, enforcer], _deck([shot]), 3, 18, _deck([shot]), [opponent_pg], false,
	)
	assert_true(game.arm_hard_foul(enforcer))
	game.resolve_end_possession()
	var events := game.step_opponent()
	assert_true(_has_hard_foul_setup(events, enforcer))
	assert_eq(game.get_player_personal_fouls(enforcer), 1)


func test_disarmed_hard_foul_does_not_fire() -> void:
	var setup := _armed_game()
	var game = setup["game"]
	var enforcer = setup["enforcer"]
	assert_true(game.arm_hard_foul(enforcer))
	assert_true(game.arm_hard_foul(null))
	assert_null(game.get_armed_hard_foul())
	game.resolve_end_possession()
	var events: Array[GameState.PossessionEvent] = game.step_opponent()
	assert_false(_has_hard_foul_setup(events, enforcer))
	assert_false(_has_event(events, GameState.EventKind.FOUL))
	assert_eq(game.get_player_personal_fouls(enforcer), 0)


## Reliability sweep (#204): with the real opponent deck, arming the foul must
## produce a foul on the next opponent possession across seeds.
func test_armed_hard_foul_fires_reliably_with_real_opponent_deck() -> void:
	var opponent_deck := load("res://resources/decks/opponent_playbook.tres") as Deck
	var fired := 0
	var total := 50
	for seed in range(total):
		var pg := Player.new()
		pg.position = Player.Position.PG
		var enforcer := Player.new()
		enforcer.position = Player.Position.C
		_make_enforcer(enforcer)
		var opponent_pg := Player.new()
		opponent_pg.position = Player.Position.PG
		var opponent_sg := Player.new()
		opponent_sg.position = Player.Position.SG
		var opponent_sf := Player.new()
		opponent_sf.position = Player.Position.SF
		var game := GameState.new(
			[pg, enforcer], _deck([_shot(2)]), 3, seed, opponent_deck,
			[opponent_pg, opponent_sg, opponent_sf], false,
		)
		if not game.arm_hard_foul(enforcer):
			continue
		game.resolve_end_possession()
		var events := game.step_opponent()
		if _has_hard_foul_setup(events, enforcer):
			fired += 1
			continue
		# The opponent gets a second call in the same possession.
		events = game.step_opponent()
		if _has_hard_foul_setup(events, enforcer):
			fired += 1
	assert_eq(fired, total, "Armed Hard Foul fired %d of %d times." % [fired, total])
