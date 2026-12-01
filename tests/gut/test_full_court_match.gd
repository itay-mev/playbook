extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const CameraProjection := preload("res://scripts/full_court_projection.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action


func test_live_art_uses_the_adopted_team_kits_and_marker_numbers_by_default() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var home_pg := court.get_player(&"PG")
	var home_sg := court.get_player(&"SG")
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var away_sg := court.get_player(&"SG", CourtPlayer.Team.AWAY)

	assert_eq(arena.players[home_pg]._inks["M"], Color("#3c69b6"))
	assert_eq(arena.players[away_pg]._inks["M"], Color("#b84953"))
	assert_eq(arena.players[home_pg]._inks["D"], Color("#244575"))
	assert_eq(arena.players[away_pg]._inks["D"], Color("#792c45"))
	assert_eq(match_scene.get_node("%HomeLegend").text, "You · Blue")
	assert_eq(match_scene.get_node("%AwayLegend").text, "Opponent · Red")
	assert_ne(arena.players[home_pg]._hair, arena.players[home_sg]._hair)
	for marker: CourtPlayer in [home_pg, home_sg, away_pg, away_sg]:
		arena.players[marker]._process(0.0)
		assert_eq(arena.players[marker]._number, marker.jersey_number)
	assert_eq(home_sg.jersey_number, 12)
	assert_eq(away_sg.jersey_number, 11)


func test_live_kits_are_independent_of_each_other_and_the_starter_profiles() -> void:
	var match_scene := Match.instantiate()
	var home_kit := match_scene.home_kit.duplicate() as PlayerKit
	home_kit.legend_name = "Green"
	home_kit.trim = Color("#cce786")
	home_kit.jersey = Color("#58722d")
	home_kit.footwear = Color("#e0edb8")
	var away_kit := match_scene.away_kit.duplicate() as PlayerKit
	away_kit.legend_name = ""
	away_kit.trim = Color("#e0a7ec")
	away_kit.jersey = Color("#7c41a6")
	match_scene.home_kit = home_kit
	match_scene.away_kit = away_kit

	var appearances := Appearances.new()
	appearances.set_id(0, "hair", "braids")
	appearances.set_id(0, "shoes", "team")
	appearances.set_id(1, "hair", "shaved")
	appearances.set_id(1, "shoes", "graphite")
	match_scene.starter_appearances = appearances
	add_child_autofree(match_scene)

	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var home_pg := court.get_player(&"PG")
	var home_sg := court.get_player(&"SG")
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var graphite: PackedStringArray = appearances.catalog.value("shoes", "graphite")
	assert_eq(arena.players[home_pg]._inks["M"], home_kit.jersey)
	assert_eq(arena.players[home_sg]._inks["M"], home_kit.jersey)
	assert_eq(arena.players[away_pg]._inks["M"], away_kit.jersey)
	var home_legend: Label = match_scene.get_node("%HomeLegend")
	var away_legend: Label = match_scene.get_node("%AwayLegend")
	assert_eq(home_legend.text, "You · Green")
	assert_eq(away_legend.text, "Opponent")
	assert_eq(home_legend.get_theme_color("font_color"), home_kit.trim)
	assert_eq(away_legend.get_theme_color("font_color"), away_kit.trim)
	assert_eq(arena.players[home_pg]._inks["W"], home_kit.footwear)
	assert_eq(arena.players[home_sg]._inks["W"], Color(graphite[1]))
	assert_eq(arena.players[home_pg]._hair, appearances.catalog.value("hair", "braids"))
	assert_eq(arena.players[home_sg]._hair, appearances.catalog.value("hair", "shaved"))
	assert_eq(home_pg.jersey_number, 4)
	assert_eq(home_sg.jersey_number, 12)
	assert_eq(away_pg.jersey_number, 3)
	assert_same(court.ball.handler, home_pg)


func test_camera_pans_with_the_same_ten_players_and_keeps_controls_locked() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var end_possession: Button = match_scene.get_node("%EndPossession")
	var hand: ItemList = match_scene.get_node("%Hand")
	var markers := match_scene._replay_markers.duplicate() as Dictionary
	var away_pg := court.get_player(&"PG", CourtPlayer.Team.AWAY)
	var starting_away_pg := away_pg.position
	var left_before := arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT)
	var home_circle := arena.camera.project(Vector2.ZERO)
	var viewport_rect := Rect2(Vector2.ZERO, CameraProjection.FRAME_SIZE)
	for side: float in [-1.0, 1.0]:
		arena.camera.attack_direction = side
		for x: float in [-47.0, 47.0]:
			for y: float in [-25.0, 25.0]:
				assert_true(viewport_rect.has_point(arena.camera.project(Vector2(x, y))))
	arena.camera.attack_direction = -1.0
	assert_eq(arena.players.size(), 10)
	assert_null(match_scene.find_child("CompareOriginalArt", true, false))
	assert_false(court.visible)

	end_possession.pressed.emit()
	assert_true(end_possession.disabled)
	assert_eq(hand.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	_step(court) # Turnover to away PG.
	assert_same(court.ball.handler, away_pg)
	assert_eq(court.attack_direction, -1.0)
	assert_eq(away_pg.position, starting_away_pg)
	var destination := court.formation_positions(away_pg)[away_pg]
	_step(court, 0.44) # Same player and ball are now crossing toward the other end.
	arena.update_projection()
	assert_between(court.attack_direction, -0.9, 0.9)
	assert_between(away_pg.position.y, starting_away_pg.y, destination.y)
	assert_same(court.ball.handler, away_pg)
	assert_eq(court.ball.global_position, away_pg.ball_position())
	assert_gt(arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT).x, 4.0)
	assert_lt(arena.camera.project(FullCourtArena.LEFT_RIM, CourtBall.RIM_HEIGHT).x, left_before.x)
	assert_lt(arena.camera.project(Vector2.ZERO).x, home_circle.x)
	assert_eq(match_scene._replay_markers, markers)
	var transverse_positions: Array[float] = []
	for marker: CourtPlayer in markers.values():
		transverse_positions.append(marker.position.x)
	assert_gt(float(transverse_positions.max()) - float(transverse_positions.min()), 400.0)
	assert_true(end_possession.disabled)

	_step(court)
	assert_eq(court.attack_direction, 1.0)
	assert_eq(away_pg.position, destination)
	assert_same(court.ball.handler, away_pg)
	assert_true(end_possession.disabled)


func test_seeded_match_lands_both_teams_at_their_rims_and_restarts() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var hand: ItemList = match_scene.get_node("%Hand")
	var call_play: Button = match_scene.get_node("%CallPlay")
	var end_possession: Button = match_scene.get_node("%EndPossession")
	var score: Label = match_scene.get_node("%Score")
	var game: GameState = match_scene.game
	var landed_teams: Array[Timeline.Team] = []
	var actions: Array[Timeline.Action] = []
	court.beat_started.connect(func(beat: Timeline.Beat) -> void: actions.append(beat.action))
	court.shot_landed.connect(func(beat: Timeline.Beat) -> void:
		if beat.shot_result == Timeline.ShotResult.MAKE:
			var is_home := beat.team == Timeline.Team.HOME
			var expected := FullCourtArena.LEFT_RIM if is_home else FullCourtArena.RIGHT_RIM
			var floor_point := CameraProjection.to_floor(court.to_local(court.ball.global_position))
			assert_almost_eq(floor_point, expected, Vector2(0.01, 0.01))
			assert_almost_eq(court.ball.presentation_height, CourtBall.RIM_HEIGHT, 0.01)
			assert_eq(court.attack_direction, -1.0 if is_home else 1.0)
			assert_null(court.ball.handler)
			arena.update_projection()
			var basket := arena.camera.project(expected, CourtBall.RIM_HEIGHT).round()
			assert_eq(arena.ball_art.position, basket)
			assert_eq(score.text, "You %d  –  %d Opponent" % [
				match_scene._displayed_player_score, match_scene._displayed_opponent_score])
			landed_teams.append(beat.team)
	)
	var initial_positions := court.formation_positions(court.ball.handler)
	var initial_ball_art := arena.ball_art.position
	assert_true(score.visible)
	assert_eq(hand.item_count, 5)
	call_play.pressed.emit() # Pick and Roll.
	assert_true(call_play.disabled)
	_finish_playback(court)
	call_play.pressed.emit() # Kick-Out Three.
	_finish_playback(court)

	for _play: int in range(5 * game.possessions_per_side):
		if game.is_final:
			break
		for index: int in hand.item_count:
			hand.select(index)
			hand.item_selected.emit(index)
			if not call_play.disabled:
				break
		if call_play.disabled:
			end_possession.pressed.emit()
		else:
			call_play.pressed.emit()
		_finish_playback(court)
	assert_true(game.is_final)
	assert_eq(game.possession_number, game.possessions_per_side)
	assert_true(Timeline.Team.HOME in landed_teams)
	assert_true(Timeline.Team.AWAY in landed_teams)
	assert_true(Action.REBOUND in actions)
	assert_true(Action.HANDOFF in actions)
	assert_eq(actions.count(Action.BUZZER), 1)
	assert_null(court.ball.handler)
	assert_eq(court.attack_direction, 1.0)
	assert_true(match_scene.get_node("%Result").visible)

	match_scene.get_node("%Restart").pressed.emit()
	arena.update_projection()
	assert_ne(match_scene.game, game)
	assert_eq(match_scene.game.possession_number, 1)
	assert_eq(match_scene.game.possessions_per_side, game.possessions_per_side)
	assert_eq(court.attack_direction, -1.0)
	assert_eq(arena.ball_art.position, initial_ball_art)
	assert_same(court.ball.handler, court.get_player(&"PG"))
	for player: CourtPlayer in initial_positions:
		assert_eq(player.position, initial_positions[player])


func test_named_buzzer_rebounder_draws_over_people_at_the_same_spot() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var arena: FullCourtArena = match_scene._arena
	var rebounder := court.get_player(&"PG")
	var other := court.get_player(&"C")
	var original: GameState = match_scene.game
	var drive := (load("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	drive.make_chance = 0.0
	var away_deck := Deck.new()
	away_deck.plays = [drive]
	match_scene.game = GameState.new(original.roster, Deck.new(), 1, 0,
		away_deck, original.opponent_roster, false)
	match_scene._bind_replay_rosters()

	match_scene.get_node("%EndPossession").pressed.emit()
	_step(court) # Turnover.
	_step(court) # Away formation.
	_step(court) # Away miss.
	_step(court, 0.4) # Defensive rebound.
	assert_same(court.ball.handler, rebounder)
	assert_true(rebounder.has_ball)
	other.position = rebounder.position
	_step(court) # Buzzer begins.
	_step(court) # Result.
	arena.update_projection()

	assert_null(court.ball.handler)
	assert_false(rebounder.has_ball)
	assert_eq(court.ball.presentation_height, CourtBall.FLOOR_BALL_HEIGHT)
	assert_same(court.final_rebounder, rebounder)
	assert_eq(arena.players[rebounder].position, arena.players[other].position)
	assert_gt(arena.players[rebounder].z_index, arena.players[other].z_index)
	assert_string_contains(match_scene.get_node("%Feedback").text, "PG #4 grabbed the rebound.")
	assert_true(match_scene.get_node("%Result").visible)
	match_scene.get_node("%Restart").pressed.emit()
	assert_null(court.final_rebounder)


func _step(court: CourtView, seconds: float = 5.0) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		_step(court)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")
