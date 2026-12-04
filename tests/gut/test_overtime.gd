extends GutTest

const Match := preload("res://scenes/full_court_match.tscn")
const Run := preload("res://scripts/campaign_run.gd")


## A minimal fixture: 1 quarter, 1 possession per side, empty deck so ending
## possessions never changes the score.
func _tied_fixture() -> GameState:
	var game := GameState.new([], Deck.new(), 1, 0, null, [Player.new()], false, 1, [])
	game.player_score = 2
	game.opponent_score = 2
	return game


func _drive_possessions(game: GameState, count: int) -> void:
	for _i: int in count:
		if game.is_final:
			return
		game.resolve_end_possession()


func test_tied_game_after_regulation_goes_to_overtime() -> void:
	var game := _tied_fixture()
	assert_eq(game.quarter, 1)
	assert_false(game.is_overtime)

	_drive_possessions(game, 2)
	assert_false(game.is_final)
	assert_true(game.is_overtime)
	assert_eq(game.quarter, 2)
	assert_eq(game.overtime_number, 1)
	assert_eq(game.period_label, "OT1")
	assert_eq(game.quarter_possession_number, 1)
	assert_eq(game.possessions_in_current_period, 3)
	assert_eq(game.possessions_per_side, 4)
	assert_eq(game.timeouts_remaining(), 1)


func test_overtime_is_three_possessions_per_side_then_repeats_on_another_tie() -> void:
	var game := _tied_fixture()
	_drive_possessions(game, 2)
	assert_eq(game.period_label, "OT1")

	# OT1 is 3 possessions per side (6 total). Still tied, so OT2 starts.
	_drive_possessions(game, 6)
	assert_false(game.is_final)
	assert_true(game.is_overtime)
	assert_eq(game.quarter, 3)
	assert_eq(game.overtime_number, 2)
	assert_eq(game.period_label, "OT2")
	assert_eq(game.quarter_possession_number, 1)

	# Take the lead in OT2 and finish it out.
	game.player_score = 3
	_drive_possessions(game, 6)
	assert_true(game.is_final)
	assert_eq(game.player_score, 3)
	assert_eq(game.opponent_score, 2)


func test_overtime_winner_is_recorded_and_advances_the_bracket() -> void:
	var game := _tied_fixture()
	_drive_possessions(game, 2)
	game.player_score = 3
	_drive_possessions(game, 6)
	assert_true(game.is_final)

	var run := Run.new(null, 92341)
	run.begin_draft()
	assert_eq(run.record_result(0, game.player_score, game.opponent_score), OK)
	assert_eq(run.current_round, 1)
	assert_false(run.eliminated)


func test_overtime_grants_a_fresh_timeout_each_period() -> void:
	var game := _tied_fixture()
	assert_true(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 0)

	_drive_possessions(game, 2)
	assert_true(game.is_overtime)
	assert_eq(game.overtime_number, 1)
	# The Q4 timeout does not carry over, and OT1 grants a fresh one.
	assert_eq(game.timeouts_remaining(), 1)
	assert_true(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 0)

	_drive_possessions(game, 6)
	assert_eq(game.overtime_number, 2)
	assert_eq(game.timeouts_remaining(), 1)


func test_non_tied_game_ends_in_regulation_without_overtime() -> void:
	var game := _tied_fixture()
	game.player_score = 3
	_drive_possessions(game, 2)
	assert_true(game.is_final)
	assert_false(game.is_overtime)
	assert_eq(game.overtime_number, 0)
	assert_eq(game.quarter, 1)


func test_period_labels_and_possession_counts() -> void:
	var game := AlphaMatch.start([], 1, false)
	assert_eq(game.period_label_for(1), "Q1")
	assert_eq(game.period_label_for(4), "Q4")
	assert_eq(game.period_label_for(5), "OT1")
	assert_eq(game.period_label_for(6), "OT2")
	assert_eq(game.possessions_in_period(4), 5)
	assert_eq(game.possessions_in_period(5), 3)
	assert_eq(game.possessions_in_period(6), 3)
	assert_eq(game.period_label, "Q1")
	assert_eq(game.possessions_in_current_period, 5)


func test_full_length_tied_game_goes_to_overtime() -> void:
	var game := AlphaMatch.start([], 1, false)
	assert_eq(game.quarter_count, 4)
	assert_eq(game.possessions_per_side, 20)
	# Ending possessions plays no cards, so the game stays scoreless.
	_drive_possessions(game, game.possessions_per_side * 2)
	assert_false(game.is_final)
	assert_true(game.is_overtime)
	assert_eq(game.quarter, 5)
	assert_eq(game.overtime_number, 1)
	assert_eq(game.period_label, "OT1")


func test_tied_full_match_opens_quarter_break_before_overtime_and_shows_ot_label() -> void:
	var match_scene := Match.instantiate()
	add_child_autofree(match_scene)
	var court: CourtView = match_scene.get_node("%Court")
	var panel: RosterPanel = match_scene._roster_panel
	var possession_label: Label = match_scene.get_node("%Possession")
	var timeout_button: Button = match_scene.get_node("%TimeoutButton")

	# A short fixture the opponent cannot score in: the away deck holds only
	# a 0%-make drive, so the game ends regulation tied 0-0.
	var original: GameState = match_scene.game
	var drive := (load("res://resources/plays/isolation_drive.tres") as Play).duplicate() as Play
	drive.make_chance = 0.0
	var away_deck := Deck.new()
	away_deck.plays = [drive]
	var ot_game := GameState.new(original.roster, Deck.new(), 1, 0,
		away_deck, original.opponent_roster, false)
	match_scene.game = ot_game
	match_scene._bind_replay_rosters()
	var game: GameState = ot_game

	_force_no_legal_player_calls(match_scene)
	_finish_playback(court)

	# 0-0 after Q1: the game goes to overtime instead of ending tied.
	assert_false(game.is_final)
	assert_true(game.is_overtime)
	assert_eq(game.period_label, "OT1")
	var card: EndOfQuarterCard = match_scene._quarter_card
	assert_true(card.is_open, "The End of Qn card opens before the quarter-break panel.")
	assert_eq((card.get_node("Card/Frame/Title") as Label).text, "End of Q1")
	card.continue_requested.emit()
	assert_true(panel.is_open)
	# Broadcast bug (#159, Q6): quarter as a label, possessions as pips.
	assert_eq(possession_label.text, "OT1")
	var pips: PossessionPips = match_scene.get_node("%PossessionPips")
	assert_eq(pips.total, 3)
	assert_eq(pips.remaining, 3)
	assert_eq(match_scene.get_node("%BallLabel").text, "HOME BALL")
	assert_eq(timeout_button.text, "Timeout (1 left)")

	# Take the lead, continue out of the OT break, and finish OT1.
	game.player_score = 2
	panel.continue_requested.emit()
	assert_false(panel.is_open)
	assert_true(match_scene._coach_can_act())
	var guard := 0
	while not game.is_final and guard < 10:
		_force_no_legal_player_calls(match_scene)
		_finish_playback(court)
		guard += 1
	assert_true(game.is_final)
	assert_eq(match_scene.get_node("%ResultTitle").text, "Home wins in OT1")


func _force_no_legal_player_calls(match_scene: Node) -> void:
	var game: GameState = match_scene.game
	game._hand.clear()
	game._possession_participants.assign(game.roster)
	game._play_calls = 0
	match_scene._refresh()
	match_scene._resolve_empty_player_possession()


func _finish_playback(court: CourtView) -> void:
	for _sequence: int in range(12):
		if not court.is_playing():
			return
		_step(court)
	fail_test("Expected the queued match presentation to finish within 12 sequences.")


func _step(court: CourtView, seconds: float = 5.0) -> void:
	var playback := court._sequence_tween
	playback.pause()
	playback.custom_step(seconds)
