extends GutTest

var _viewport: SubViewport
var _main: Node2D


func before_each() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1152, 648)
	add_child_autofree(_viewport)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_viewport.add_child(_main)
	await wait_process_frames(3)


func test_play_through_the_scene_and_restart_at_a_fresh_tipoff() -> void:
	var game: GameState = _main.game
	var hand: ItemList = _main.get_node("%Hand")
	var shooter: OptionButton = _main.get_node("%Shooter")
	var screener: OptionButton = _main.get_node("%Screener")
	var court: CourtView = _main.get_node("%Court")
	var opening_help: Label = _main.get_node("%OpeningHelp")
	var opening_ids := _hand_ids(game)
	var expected_abilities: Array[Script] = [
		FloorGeneral, Sharpshooter, Lockdown, GlassCleaner, RimProtector,
	]

	assert_eq(game.possession_number, 1)
	assert_eq(game.play_calls, 3)
	assert_eq(hand.item_count, 5)
	var viewport_rect := _viewport.get_visible_rect()
	var hand_rect := hand.get_global_rect()
	assert_true(viewport_rect.encloses(hand_rect), "%s should fit in %s" % [
		hand_rect, viewport_rect,
	])
	assert_true(opening_help.is_visible_in_tree())
	assert_string_contains(opening_help.text, "Pick and Roll")
	assert_string_contains(opening_help.text, "Play Calls")
	assert_eq(shooter.get_selected_id(), Player.Position.PG)
	assert_eq(screener.get_selected_id(), Player.Position.C)
	assert_eq(shooter.get_item_text(shooter.selected), "PG  #4")
	assert_eq(screener.get_item_text(screener.selected), "C  #45")

	for position in Player.Position.values():
		assert_eq(game.roster[position].position, position)
		assert_eq(game.roster[position].ability.get_script(), expected_abilities[position])

	shooter.select(shooter.get_item_index(Player.Position.SG))
	shooter.item_selected.emit(shooter.selected)
	assert_eq(screener.get_item_index(Player.Position.SG), -1)
	_press("%CallPlay")
	assert_eq(game.hand.size(), 5)
	assert_string_contains(_main.get_node("%Feedback").text, "current ball handler")

	shooter.select(shooter.get_item_index(Player.Position.PG))
	shooter.item_selected.emit(shooter.selected)
	screener.select(screener.get_item_index(Player.Position.PF))
	_press("%CallPlay")
	assert_eq(game.hand.size(), 4)
	assert_eq(game.play_calls, 3)
	assert_eq(game.get_player_exhaustion(game.roster[Player.Position.PG]), 1)
	assert_eq(game.get_player_exhaustion(game.roster[Player.Position.PF]), 1)
	assert_true(court.is_visible_in_tree())
	assert_true(court.is_playing())
	assert_eq(court.ball.handler, court.get_player(&"PG"))
	assert_true(_main.get_node("%CallPlay").disabled)
	assert_true(_main.get_node("%EndPossession").disabled)
	assert_true(shooter.disabled)
	assert_true(screener.disabled)
	_press("%CallPlay")
	_press("%EndPossession")
	assert_eq(game.hand.size(), 4)
	assert_eq(game.possession_number, 1)
	_finish_animation(court)
	assert_eq(court.ball.handler, court.get_player(&"PF"))
	assert_false(_main.get_node("%ScreenerControls").visible)
	assert_false(_main.get_node("%EndPossession").disabled)

	_press("%EndPossession")
	assert_eq(game.possession_number, 2)
	assert_false(opening_help.visible)
	assert_eq(game.active_side, GameState.Side.PLAYER)
	assert_eq(hand.item_count, 5)
	assert_eq(court.ball.handler, court.get_player(&"PG"))

	for possession in range(2, GameState.DEFAULT_POSSESSIONS_PER_SIDE + 1):
		assert_eq(game.possession_number, possession)
		_press("%CallPlay")
		_finish_animation(court)
		if not game.is_final and game.possession_number == possession:
			_press("%EndPossession")

	assert_true(game.is_final)
	assert_true(_main.get_node("%Result").is_visible_in_tree())
	assert_false(_main.get_node("%Offense").visible)
	assert_string_contains(_main.get_node("%FinalScore").text, str(game.player_score))
	assert_string_contains(_main.get_node("%FinalScore").text, str(game.opponent_score))
	assert_gt(game.opponent_score, 0)
	assert_gt(game.player_score, 0)
	assert_true(game.roster.any(func(player: Player) -> bool: return game.get_player_heat(player) > 0))
	assert_eq(game.hand, [])

	_press("%Restart")
	var fresh: GameState = _main.game
	assert_ne(fresh, game)
	assert_eq(fresh.player_score, 0)
	assert_eq(fresh.opponent_score, 0)
	assert_eq(fresh.possession_number, 1)
	assert_eq(fresh.active_side, GameState.Side.PLAYER)
	assert_eq(fresh.play_calls, GameState.CALLS_PER_POSSESSION)
	assert_eq(_hand_ids(fresh), opening_ids)
	assert_eq(hand.item_count, 5)
	assert_true(opening_help.is_visible_in_tree())
	assert_false(_main.get_node("%Result").visible)
	assert_eq(court.ball.handler, court.get_player(&"PG"))
	for player in fresh.roster:
		assert_eq(fresh.get_player_heat(player), 0)
		assert_eq(fresh.get_player_exhaustion(player), 0)
	for player in fresh.opponent_roster:
		assert_eq(fresh.get_player_heat(player, GameState.Side.OPPONENT), 0)
		assert_eq(fresh.get_player_exhaustion(player, GameState.Side.OPPONENT), 0)


func test_kick_out_reports_a_closed_help_read_through_the_existing_feedback() -> void:
	var game: GameState = _main.game
	var shooter: OptionButton = _main.get_node("%Shooter")
	var court: CourtView = _main.get_node("%Court")
	_press("%CallPlay")
	_finish_animation(court)
	shooter.select(shooter.get_item_index(Player.Position.SG))
	shooter.item_selected.emit(shooter.selected)
	assert_true(game.possession_context.set_defensive_read())
	var hand_before := _hand_ids(game)
	_press("%CallPlay")
	assert_eq(_hand_ids(game), hand_before)
	assert_string_contains(_main.get_node("%Feedback").text, "staying with its assignments")


func test_heat_locked_card_remains_in_hand_and_explains_the_rejection() -> void:
	_press("%EndPossession")
	var game: GameState = _main.game
	var hand: ItemList = _main.get_node("%Hand")
	hand.grab_focus()
	for _index in range(1, hand.item_count):
		_viewport.push_input(GutInputFactory.action_down("ui_down"))
		_viewport.push_input(GutInputFactory.action_up("ui_down"))
	assert_eq(game.hand[hand.get_selected_items()[0]].id, &"logo_three")

	var hand_before := _hand_ids(game)
	_press("%CallPlay")
	assert_eq(_hand_ids(game), hand_before)
	assert_eq(game.play_calls, 3)
	assert_string_contains(_main.get_node("%Feedback").text, "needs full heat")


func test_the_buzzer_labels_wins_losses_and_ties() -> void:
	for expected in [[3, "You won"], [1, "You lost"], [2, "Tie game"]]:
		# An empty deck lets the final possession end without changing either score.
		var fixture := GameState.new([], Deck.new(), 1, 0, null, [Player.new()])
		fixture.player_score = expected[0]
		fixture.opponent_score = 2
		_main.game = fixture
		_press("%EndPossession")
		assert_true(fixture.is_final)
		assert_eq(_main.get_node("%ResultTitle").text, expected[1])
		_press("%Restart")


func _press(path: String) -> void:
	var button: Button = _main.get_node(path)
	button.grab_focus()
	_viewport.push_input(GutInputFactory.action_down("ui_accept"))
	_viewport.push_input(GutInputFactory.action_up("ui_accept"))


func _finish_animation(court: CourtView) -> void:
	if court.is_playing():
		var animation := court._sequence_tween
		animation.pause()
		animation.custom_step(5.0)


func _hand_ids(game: GameState) -> Array[StringName]:
	var ids: Array[StringName] = []
	for play in game.hand:
		ids.append(play.id)
	return ids
