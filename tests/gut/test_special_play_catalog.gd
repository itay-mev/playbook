extends GutTest


const EXPECTED_CARD_IDS: Array[StringName] = [
	&"bully_ball", &"poster_attempt", &"ice_in_his_veins", &"captains_huddle",
	&"hero_ball", &"audible", &"quarterback", &"second_chance", &"workhorse",
	&"highlight_reel", &"dagger", &"instant_offense",
]


func test_catalog_defines_all_fifteen_specials_and_keeps_reaction_and_passive_distinct() -> void:
	var plays := SpecialPlayCatalog.all_defined_specials()
	assert_eq(plays.size(), 15)
	var ids: Array[StringName] = []
	for play: Play in plays:
		ids.append(play.id)
	assert_eq(ids.size(), ids.duplicate().size())
	assert_ne(SpecialPlayCatalog.find_play(&"logo_three"), null)
	assert_eq(SpecialPlayCatalog.find_play(&"hard_foul").special_mode, "reaction")
	assert_eq(SpecialPlayCatalog.find_play(&"intimidator").special_mode, "passive")
	for play_id: StringName in EXPECTED_CARD_IDS:
		assert_eq(SpecialPlayCatalog.find_play(play_id).special_mode, "card", str(play_id))


func test_audible_is_offered_only_when_it_can_discard_and_replace_a_card() -> void:
	var coach := _player_with_trait(&"coach_on_the_floor")
	var ordinary := load("res://resources/plays/isolation_drive.tres") as Play
	var audible := SpecialPlayCatalog.find_play(&"audible")
	var game := _game([coach], ordinary)
	game._hand = [audible]
	game._draw_piles[GameState.Side.PLAYER].clear()
	game._draw_piles[GameState.Side.PLAYER].append(ordinary)

	assert_false(game.can_use_audible(0))
	assert_false(_offers_play(game, &"audible"))
	assert_false(game.use_audible(0, 0))

	game._hand = [audible, ordinary]
	assert_true(game.can_use_audible(0, 1))
	assert_true(_offers_play(game, &"audible"))
	assert_true(game.use_audible(0, 1))
	assert_eq(game.hand.size(), 1)
	assert_eq(game.hand[0], ordinary)


func test_roster_unlocks_add_one_card_per_unique_special_and_preserve_logo_three() -> void:
	var hot_headed := Player.new()
	hot_headed.traits = [TraitRules.find_trait(&"hot_headed")]
	var deck := Deck.new()
	var logo := load("res://resources/plays/logo_three.tres") as Play
	deck.plays = [logo]
	var unlocked := SpecialPlayCatalog.plays_unlocked_by([hot_headed, hot_headed], deck.plays)
	assert_eq(unlocked.size(), 2)
	assert_eq(unlocked[0].id, &"bully_ball")
	assert_eq(unlocked[1].id, &"poster_attempt")

	var gunner := Player.new()
	gunner.traits = [TraitRules.find_trait(&"gunner")]
	var gunner_unlock := SpecialPlayCatalog.plays_unlocked_by([gunner], deck.plays)
	assert_true(gunner_unlock.is_empty(), "Gunner access must reuse the authored Logo Three copy.")


func test_unlocked_card_requires_the_named_trait_to_be_present_on_resolved_role() -> void:
	var hot_headed := Player.new()
	hot_headed.traits = [TraitRules.find_trait(&"hot_headed")]
	var ordinary := Player.new()
	var play := SpecialPlayCatalog.find_play(&"poster_attempt")
	var context := PlayContext.new(play)
	context.actor = ordinary
	context.shooter = hot_headed
	assert_true(TraitRules.is_play_eligible_for_context(context))
	context.shooter = ordinary
	assert_false(TraitRules.is_play_eligible_for_context(context))


func test_aggressive_special_bonuses_and_foul_chances_are_in_preview() -> void:
	var hot_headed := _player_with_trait(&"hot_headed")
	var defender := Player.new()
	var teammate := Player.new()
	var bully := SpecialPlayCatalog.find_play(&"bully_ball")
	var bully_game := _game([hot_headed, teammate], bully, [defender])
	var bully_preview := bully_game.preview_call(0, hot_headed, null, defender)
	assert_eq(bully_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(bully_preview.make_chance, 0.92, 0.0001)
	assert_almost_eq(bully_preview.shooting_foul_chance_bonus, 0.05, 0.0001)

	var poster := SpecialPlayCatalog.find_play(&"poster_attempt")
	var poster_game := _game([hot_headed, teammate], poster, [defender])
	var poster_preview := poster_game.preview_call(0, hot_headed, null, defender)
	assert_eq(poster_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(poster_preview.make_chance, 0.83, 0.0001)
	assert_almost_eq(poster_preview.shooting_foul_chance_bonus, 0.10, 0.0001)
	assert_eq(poster_preview.defender, defender, "Poster Attempt keeps the named defender matchup.")

	var unrelated_hot_head := _player_with_trait(&"hot_headed")
	var ordinary_handler := Player.new()
	var unrelated_bully_game := _game([ordinary_handler, unrelated_hot_head], bully, [defender])
	unrelated_bully_game.possession_context.set_location(
		unrelated_hot_head, PossessionContext.Location.PAINT,
	)
	var unrelated_preview := unrelated_bully_game.preview_call(0, ordinary_handler, null, defender)
	assert_eq(unrelated_preview.reason, PlayContext.IllegalReason.TRAIT_REQUIRED)
	var distinct_screener := Player.new()
	var screener_game := _game([hot_headed, distinct_screener], bully, [defender])
	var screened_bully := screener_game.preview_call(0, hot_headed, distinct_screener, defender)
	assert_eq(screened_bully.reason, PlayContext.IllegalReason.NONE)
	assert_eq(screened_bully.screener, distinct_screener)


func test_hero_ball_and_workhorse_apply_their_distinct_resolution_rules() -> void:
	var ball_hog := _player_with_trait(&"ball_hog")
	var teammate := Player.new()
	var hero := SpecialPlayCatalog.find_play(&"hero_ball")
	var hero_preview := _game([ball_hog, teammate], hero).preview_call(0, ball_hog)
	assert_eq(hero_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(hero_preview.make_chance, 0.97, 0.0001)
	assert_eq(hero_preview.special_exhaustion_after_attempt, 10)

	var iron_man := _player_with_trait(&"iron_man")
	var horse := SpecialPlayCatalog.find_play(&"workhorse")
	var horse_preview := _game([iron_man, teammate], horse).preview_call(0, iron_man)
	assert_eq(horse_preview.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(horse_preview.make_chance, 1.0, 0.0001)


func test_second_chance_and_close_late_specials_require_their_trigger() -> void:
	var hustler := _player_with_trait(&"hustler")
	var teammate := Player.new()
	var rebounder := SpecialPlayCatalog.find_play(&"second_chance")
	var game := _game([hustler, teammate], rebounder)
	assert_eq(game.preview_call(0, hustler).reason, PlayContext.IllegalReason.WRONG_PHASE)
	game.possession_context._take_offensive_rebound(hustler)
	var putback := game.preview_call(0, hustler)
	assert_eq(putback.reason, PlayContext.IllegalReason.NONE)
	assert_almost_eq(putback.make_chance, 0.80, 0.0001)

	var stoic := _player_with_trait(&"stoic")
	var ice := SpecialPlayCatalog.find_play(&"ice_in_his_veins")
	var ice_game := _game([stoic, teammate], ice)
	assert_eq(ice_game.preview_call(0, stoic).reason, PlayContext.IllegalReason.WRONG_PHASE)
	ice_game._remaining_possessions = 2
	assert_eq(ice_game.preview_call(0, stoic).reason, PlayContext.IllegalReason.NONE)


func test_huddle_once_gate_and_quarterback_transition_are_previewed() -> void:
	var leader := _player_with_trait(&"leader")
	var teammate := Player.new()
	var huddle := SpecialPlayCatalog.find_play(&"captains_huddle")
	var game := GameState.new([leader, teammate], _deck([huddle]), 2, 19,
		_deck([]), [], false, 1, [], true)
	assert_eq(game.preview_call(0, leader).reason, PlayContext.IllegalReason.NONE)
	assert_eq(game.resolve_call(0, leader).result, GameState.PlayResult.SETUP)
	assert_eq(game.get_team_heat(GameState.Side.PLAYER), 1,
		"Captain's Huddle applies its described team heat on setup.")
	game._hand.append(huddle)
	assert_eq(game.preview_call(0, leader).reason, PlayContext.IllegalReason.TRAIT_REQUIRED)

	var coach := _player_with_trait(&"coach_on_the_floor")
	var outlet := SpecialPlayCatalog.find_play(&"quarterback")
	var outlet_game := _game([coach, teammate], outlet)
	outlet_game.possession_context._transition_available = true
	var outlet_preview := outlet_game.preview_call(0, teammate)
	assert_eq(outlet_preview.reason, PlayContext.IllegalReason.NONE)


func test_dagger_drains_the_hottest_opponent_only_after_a_make() -> void:
	var assassin := _player_with_trait(&"silent_assassin")
	var teammate := Player.new()
	var hottest := Player.new()
	var next_hottest := Player.new()
	var dagger := SpecialPlayCatalog.find_play(&"dagger")
	var game := GameState.new([assassin, teammate], _deck([dagger]), 2, 19,
		_deck([]), [hottest, next_hottest], false, 1, [], true)
	game._remaining_possessions = 2
	game.player_score = 20
	game.opponent_score = 20
	game.add_player_heat(hottest, 3, GameState.Side.OPPONENT)
	game.add_player_heat(next_hottest, 2, GameState.Side.OPPONENT)
	var preview := game.preview_call(0, assassin)
	assert_eq(preview.reason, PlayContext.IllegalReason.NONE)
	preview.make_chance = 1.0
	var events: Array[GameState.PossessionEvent] = []
	game._resolve_context(preview, 0, events)
	assert_eq(game.get_player_heat(hottest, GameState.Side.OPPONENT), 2)
	assert_eq(game.get_player_heat(next_hottest, GameState.Side.OPPONENT), 2)


func test_intimidator_halves_individual_heat_from_a_made_opponent_shot() -> void:
	var shooter := Player.new()
	shooter.exhaustion_make_penalty = 0.0
	var enforcer := _player_with_trait(&"enforcer")
	var play := Play.new()
	play.make_chance = 1.0
	var game := GameState.new([shooter], _deck([play]), 1, 3,
		_deck([]), [enforcer], false, 1, [], true)
	assert_true(game._has_opposing_intimidator(GameState.Side.PLAYER))
	assert_eq(game.call_play(0, shooter), GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(shooter), 0)
	assert_almost_eq(game._player_conditions[shooter].heat_fraction, 0.5, 0.0001)


func test_highlight_reel_offers_lob_first_and_keeps_receiver_selection_across_variants() -> void:
	var showman := _player_with_trait(&"showman")
	var first_receiver := Player.new()
	var selected_receiver := Player.new()
	var highlight := SpecialPlayCatalog.find_play(&"highlight_reel")
	var game := _game([showman, first_receiver, selected_receiver], highlight)
	var offers := game.get_legal_call_offers()
	assert_gte(offers.size(), 4)
	assert_eq(offers[0].special_variant, &"alley_oop",
		"The lob is the default when both variants are legal.")
	assert_eq(offers[0].preview.receiver, first_receiver)
	assert_eq(offers[1].special_variant, &"alley_oop")
	assert_eq(offers[1].preview.receiver, selected_receiver)
	assert_eq(offers[2].special_variant, &"no_look")
	assert_eq(offers[2].preview.receiver, first_receiver)
	var clipboard_script := load("res://scripts/presentation/coaching_clipboard.gd")
	var clipboard: Variant = clipboard_script.new()
	var lob_roles: Array = clipboard._role_slots(offers[1])
	var pass_roles: Array = clipboard._role_slots(offers[3])
	assert_eq(lob_roles, pass_roles,
		"Both variants expose the same Passer/Receiver rows; Shooter duplicates Receiver.")
	var outcome := game.resolve_offer(offers[1])
	assert_ne(outcome.result, GameState.PlayResult.ILLEGAL)
	assert_eq(outcome.events[0].kind, GameState.EventKind.CALL_ACCEPTED)
	assert_eq(outcome.events[1].kind, GameState.EventKind.SPECIAL_SETUP)
	assert_eq(outcome.events[1].actor, selected_receiver)
	assert_eq(outcome.events[2].kind, GameState.EventKind.PASS)
	assert_eq(outcome.events[3].kind, GameState.EventKind.CATCH)
	assert_true(outcome.events[4].kind in [
		GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED,
	])
	var shot := _shot_event(outcome.events)
	assert_not_null(shot)
	assert_eq(shot.receiver, selected_receiver,
		"The receiver selected in the playbook must be the resolved catch target.")
	clipboard.free()


func test_highlight_reel_no_look_sets_up_the_next_made_shot_bonus() -> void:
	var showman := _player_with_trait(&"showman")
	var receiver := Player.new()
	var highlight := SpecialPlayCatalog.find_play(&"highlight_reel")
	var followup := Play.new()
	followup.make_chance = 1.0
	var game := GameState.new([showman, receiver], _deck([highlight, followup]),
		2, 19, _deck([]), [], false, 1, [], true)
	var selected: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.play == highlight and offer.special_variant == &"no_look":
			selected = offer
	assert_not_null(selected)
	assert_eq(selected.preview.passer, showman)
	assert_eq(selected.preview.receiver, receiver)
	var setup_outcome := game.resolve_offer(selected)
	assert_eq(setup_outcome.result, GameState.PlayResult.SETUP)
	assert_true(_has_event(setup_outcome.events, GameState.EventKind.SETUP_RESOLVED))
	assert_true(game._highlight_reel_pending)
	var followup_index := game.hand.find(followup)
	var followup_preview := game.preview_call(followup_index, receiver)
	assert_eq(followup_preview.special_heat_on_make, 1)
	assert_eq(followup_preview.special_team_heat_on_make, 1)
	followup_preview.make_chance = 1.0
	var followup_events: Array[GameState.PossessionEvent] = []
	assert_eq(game._resolve_context(followup_preview, followup_index, followup_events),
		GameState.PlayResult.MAKE)
	assert_eq(game.get_player_heat(receiver), 2,
		"The made follow-up gets normal heat plus Highlight Reel's one bonus heat.")
	assert_eq(game.get_team_heat(GameState.Side.PLAYER), 1)


func test_instant_offense_stays_available_after_first_possession_bonus_expires() -> void:
	var spark_plug := _player_with_trait(&"spark_plug")
	var teammate := Player.new()
	var instant := SpecialPlayCatalog.find_play(&"instant_offense")
	var game := _game([spark_plug, teammate], instant)
	game._instant_offense_available[spark_plug] = true
	var condition: GameState.PlayerCondition = game._offense_conditions()[spark_plug]
	condition.spark_plug_bonus_pending = false
	assert_eq(game.preview_call(0, spark_plug).reason, PlayContext.IllegalReason.NONE)
	var three_point_offer: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.special_variant == &"three":
			three_point_offer = offer
	assert_ne(three_point_offer, null)
	assert_eq(three_point_offer.preview.points, 3)
	assert_eq(three_point_offer.preview.shot_stat, PlayerStats.Stat.THREE_POINT_SHOT)
	var forced_turnover := game.preview_call(0, spark_plug)
	forced_turnover.turnover_chance = 1.0
	var events: Array[GameState.PossessionEvent] = []
	game._resolve_context(forced_turnover, 0, events)
	assert_false(game._instant_offense_available[spark_plug])


func test_workhorse_guaranteed_make_does_not_consume_shot_rng() -> void:
	var iron_man := _player_with_trait(&"iron_man")
	var workhorse := SpecialPlayCatalog.find_play(&"workhorse")
	var game := _game([iron_man, Player.new()], workhorse)
	game._remaining_possessions = 1
	var before_state: int = game._rng.state
	assert_eq(game.call_play(0, iron_man), GameState.PlayResult.MAKE)
	assert_eq(game._rng.state, before_state)


func test_clipboard_pointer_shows_the_full_wrapped_play_hint() -> void:
	var match_scene := preload("res://scenes/full_court_match.tscn").instantiate()
	add_child_autofree(match_scene)
	var clipboard: Control = match_scene._clipboard
	var ordinary := preload("res://resources/plays/pick_and_roll.tres") as Play
	var huddle := SpecialPlayCatalog.find_play(&"captains_huddle")
	var hand: Array[Play] = [ordinary, huddle]
	var offers: Array[GameState.CallOffer] = []
	for index in hand.size():
		var offer := GameState.CallOffer.new()
		offer.play = hand[index]
		offer.hand_index = index
		offer.participant = _player_with_trait(&"leader")
		offers.append(offer)
	clipboard.set_active(true)
	clipboard.present(offers, 0, match_scene._picker_label, hand)
	clipboard._set_open(true, false)
	await wait_process_frames(2)

	var bubble: PanelContainer = clipboard._hint_bubble
	var label: Label = clipboard._hint_label
	var descriptions := [ordinary.description, "Setup: add one team heat."]
	for index in hand.size():
		var tile: Button = clipboard._buttons[index]
		var tile_rect := tile.get_global_rect()
		_move_clipboard_pointer(tile_rect.get_center())
		await wait_process_frames(2)
		assert_true(bubble.is_visible_in_tree(), hand[index].display_name)
		assert_eq(label.text, descriptions[index])
		assert_gte(label.get_theme_font_size("font_size"), PlaybookTheme.FONT_LABEL)
		assert_gt(label.get_visible_line_count(), 0)
		assert_eq(label.get_visible_line_count(), label.get_line_count(), "Every wrapped line fits.")
		assert_true(get_viewport().get_visible_rect().encloses(bubble.get_global_rect()))
		assert_lt(bubble.get_global_rect().end.y, tile_rect.position.y)
		assert_almost_eq(bubble.get_global_rect().get_center().x, tile_rect.get_center().x, 1.0)
		if index == 0:
			assert_gt(label.get_line_count(), 1, "The ordinary play wraps.")

	_move_clipboard_pointer(Vector2(10, 100))
	assert_false(bubble.visible, "Leaving the play tiles hides the hint.")
	_move_clipboard_pointer(clipboard._buttons[0].get_global_rect().get_center())
	assert_true(bubble.visible)
	clipboard.close_drawer()
	assert_false(bubble.visible, "Closing the clipboard hides the hint.")


func _move_clipboard_pointer(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	get_viewport().push_input(motion, true)


func _player_with_trait(trait_id: StringName) -> Player:
	var player := Player.new()
	player.traits = [TraitRules.find_trait(trait_id)]
	return player


func _game(players: Array[Player], play: Play, opponents: Array[Player] = []) -> GameState:
	var deck := Deck.new()
	deck.plays = [play]
	return GameState.new(players, deck, 2, 19, null, opponents, false, 1)


func _offers_play(game: GameState, play_id: StringName) -> bool:
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.play.id == play_id:
			return true
	return false


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _shot_event(events: Array[GameState.PossessionEvent]) -> GameState.PossessionEvent:
	for event: GameState.PossessionEvent in events:
		if event.kind in [GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED]:
			return event
	return null


func _has_event(events: Array[GameState.PossessionEvent], kind: GameState.EventKind) -> bool:
	for event: GameState.PossessionEvent in events:
		if event.kind == kind:
			return true
	return false
