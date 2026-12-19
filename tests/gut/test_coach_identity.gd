extends GutTest

const Coaches := preload("res://scripts/coach_catalog.gd")
const MatchScene := preload("res://scenes/full_court_match.tscn")
const Alpha := preload("res://scripts/alpha_match.gd")
const SpecialPlays := preload("res://scripts/special_play_catalog.gd")
const DraftScreen := preload("res://scenes/campaign_draft.tscn")
const DraftScript := preload("res://scenes/campaign_draft.gd")
const Run := preload("res://scripts/campaign_run.gd")

var _save_directory := ""


func after_each() -> void:
	if _save_directory.is_empty():
		return
	for slot: int in Run.SLOT_COUNT:
		var path := ProjectSettings.globalize_path("%s/slot_%d.json" % [_save_directory, slot + 1])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var directory := ProjectSettings.globalize_path(_save_directory)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)
	_save_directory = ""


func _deck(plays: Array[Play]) -> Deck:
	var deck := Deck.new()
	deck.plays = plays
	return deck


func _game_with_coach(coach_id: StringName, cards: Array[Play], bench: Array[Player] = []) -> GameState:
	var roster: Array[Player] = []
	var opponents: Array[Player] = []
	for position: int in 5:
		var player := Player.new()
		player.position = Player.Position.values()[position]
		roster.append(player)
		var opponent := Player.new()
		opponent.position = Player.Position.values()[position]
		opponents.append(opponent)
	return GameState.new(
		roster, _deck(cards), 5, 2, _deck(cards), opponents, false, 4, bench, true, coach_id,
	)


func _play_seeded_match(coach_id: StringName, seed: int = 8192) -> GameState:
	var game := Alpha.start([], seed, true, [], true, coach_id)
	var steps := 0
	while not game.is_final and steps < 300:
		if game.active_side == GameState.Side.PLAYER:
			var offers := game.get_legal_call_offers()
			if offers.is_empty():
				game.resolve_end_possession()
			else:
				game.resolve_offer(offers[0])
		else:
			game.step_opponent()
		steps += 1
	return game


func test_math_guy_reduces_three_point_call_cost_for_the_home_team() -> void:
	var three := Play.new()
	three.id = &"coach_test_three"
	three.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	three.call_cost = 2
	var standard := _game_with_coach(&"", [three])
	var math_guy := _game_with_coach(StringName(Coaches.MATH_GUY), [three])
	assert_eq(standard.preview_call(0, standard.roster[0]).effective_cost, 2)
	assert_eq(math_guy.preview_call(0, math_guy.roster[0]).effective_cost, 1)


func test_math_guy_discounts_the_three_point_instant_offense_variant() -> void:
	var instant := SpecialPlays.find_play(&"instant_offense")
	var game := _game_with_coach(StringName(Coaches.MATH_GUY), [instant])
	var spark_plug := game.roster[0]
	spark_plug.traits = [TraitRules.find_trait(&"spark_plug")]
	game._instant_offense_available[spark_plug] = true
	var three_offer: GameState.CallOffer
	for offer: GameState.CallOffer in game.get_legal_call_offers():
		if offer.special_variant == &"three":
			three_offer = offer
	assert_not_null(three_offer)
	assert_eq(three_offer.preview.points, 3)
	assert_eq(three_offer.preview.shot_stat, PlayerStats.Stat.THREE_POINT_SHOT)
	assert_eq(three_offer.cost, maxi(instant.call_cost - 1, 0))


func test_film_room_draws_one_extra_home_card_but_default_hand_stays_five() -> void:
	var cards: Array[Play] = []
	for index: int in 8:
		var play := Play.new()
		play.id = StringName("film_room_%d" % index)
		cards.append(play)
	var standard := _game_with_coach(&"", cards)
	var film_room := _game_with_coach(StringName(Coaches.FILM_ROOM), cards)
	assert_eq(standard.hand.size(), GameState.HAND_SIZE)
	assert_eq(film_room.hand.size(), GameState.HAND_SIZE + 1)


func test_paired_seeded_matches_with_and_without_film_room_reach_the_buzzer() -> void:
	var standard := _play_seeded_match(&"")
	var film_room := _play_seeded_match(StringName(Coaches.FILM_ROOM))
	assert_true(standard.is_final)
	assert_true(film_room.is_final)
	assert_lte(standard.player_score, 200)
	assert_lte(film_room.player_score, 200)
	assert_lte(standard.opponent_score, 200)
	assert_lte(film_room.opponent_score, 200)


func test_next_man_up_doubles_bench_recovery_and_refreshes_a_full_quarter_rest() -> void:
	var reserve := Player.new()
	reserve.position = Player.Position.PF
	var standard_reserve := Player.new()
	standard_reserve.position = Player.Position.PF
	var standard := _game_with_coach(&"", [], [standard_reserve])
	var standard_condition: GameState.PlayerCondition = standard._bench_conditions[standard_reserve]
	standard_condition.exhaustion = 5
	standard.recover_bench_exhaustion()
	assert_eq(standard_condition.exhaustion, 4)

	var game := _game_with_coach(StringName(Coaches.NEXT_MAN_UP), [], [reserve])
	var condition: GameState.PlayerCondition = game._bench_conditions[reserve]
	condition.exhaustion = 5
	game.recover_bench_exhaustion()
	assert_eq(condition.exhaustion, 3)

	condition.exhaustion = 5
	game._remaining_possessions = 11
	var events: Array[GameState.PossessionEvent] = []
	game._finish_possession(events, GameState.EndReason.COACH_ENDED)
	assert_eq(game.quarter, 4)
	assert_eq(condition.exhaustion, 0)

	var overtime_reserve := Player.new()
	overtime_reserve.position = Player.Position.C
	var tied := _game_with_coach(StringName(Coaches.NEXT_MAN_UP), [], [overtime_reserve])
	tied._bench_conditions[overtime_reserve].exhaustion = 5
	tied._remaining_possessions = 1
	tied.player_score = 70
	tied.opponent_score = 70
	var overtime_events: Array[GameState.PossessionEvent] = []
	tied._finish_possession(overtime_events, GameState.EndReason.COACH_ENDED)
	assert_true(tied.is_overtime)
	assert_eq(tied.quarter, 5)
	assert_eq(tied._bench_conditions[overtime_reserve].exhaustion, 0)


func test_next_man_up_does_not_count_quarter_break_substitutions_as_played() -> void:
	var first_reserve := Player.new()
	var second_reserve := Player.new()
	var game := _game_with_coach(
		StringName(Coaches.NEXT_MAN_UP), [], [first_reserve, second_reserve],
	)
	var roster := TeamRoster.new(game)
	roster.open_between_quarters()
	assert_true(roster.substitute(0, 0))
	assert_false(game._quarter_played_players.has(first_reserve))
	roster.close_window()
	assert_true(game.exchange_roster_players(1, 0))
	assert_true(game._quarter_played_players.has(game.roster[1]))


func test_campaign_match_keeps_the_selected_coach_without_a_scoreboard_effect_label() -> void:
	var match_view := MatchScene.instantiate()
	match_view.campaign_mode = true
	match_view.campaign_coach_id = StringName(Coaches.FILM_ROOM)
	add_child_autofree(match_view)
	await get_tree().process_frame
	assert_eq(match_view.game.coach_id, StringName(Coaches.FILM_ROOM))
	assert_null(match_view.find_child("CoachInfo", true, false))


func test_coach_pool_has_eight_distinct_coaches_and_offers_three() -> void:
	var coaches := Coaches.all_coaches()
	assert_eq(coaches.size(), 8)
	var ids: Array[String] = []
	var names: Array[String] = []
	for coach: Dictionary in coaches:
		ids.append(str(coach.id))
		names.append(str(coach.name))
		assert_false(str(coach.effect).is_empty(), "%s needs an effect name." % coach.id)
		assert_false(str(coach.description).is_empty(), "%s needs a description." % coach.id)
	assert_eq(ids.size(), ids.duplicate().size(), "Coach ids must be unique.")
	assert_eq(names.size(), names.duplicate().size(), "Coach names must be unique.")
	for expected_id: String in [Coaches.NEXT_MAN_UP, Coaches.MATH_GUY, Coaches.DEVELOPER,
			Coaches.FILM_ROOM, Coaches.DEFENSIVE_MASTERMIND, Coaches.MOTIVATOR,
			Coaches.GRINDER, Coaches.TEMPO_PUSHER]:
		assert_true(Coaches.has_id(expected_id), "%s must be in the pool." % expected_id)
	var first := Coaches.offers(9321)
	var second := Coaches.offers(9321)
	assert_eq(first, second, "Offers must be seeded and repeatable.")
	assert_eq(first.size(), 3, "The offer stays pick 1 of 3 with an 8-coach pool.")
	var offered: Array[String] = []
	for coach: Dictionary in first:
		offered.append(str(coach.id))
		assert_true(Coaches.has_id(str(coach.id)))
	assert_eq(offered.size(), offered.duplicate().size(), "Offers must be distinct.")


func test_mid_range_plays_exist_in_the_starter_playbook() -> void:
	var starter := load("res://resources/decks/starter_playbook.tres") as Deck
	var ids: Array[StringName] = []
	for play: Play in starter.plays:
		ids.append(play.id)
	for expected_id: StringName in [&"post_fadeaway", &"mid_range_pullup", &"floater"]:
		assert_true(ids.has(expected_id), "%s must be in the starter playbook." % expected_id)
	for path: String in ["res://resources/plays/mid_range_pullup.tres",
			"res://resources/plays/floater.tres"]:
		var play := load(path) as Play
		assert_eq(play.shot_stat, PlayerStats.Stat.MID_RANGE_SHOT, "%s must shoot mid-range." % path)
		assert_eq(play.points, 2, "%s must award 2 points." % path)
		assert_eq(play.resolution, Play.Resolution.SHOT, "%s must resolve a shot." % path)


func test_math_guy_diet_removes_mid_range_plays_from_the_run_deck() -> void:
	var standard := Alpha.start([], 8192, true, [], true, &"")
	var math_guy := Alpha.start([], 8192, true, [], true, StringName(Coaches.MATH_GUY))
	assert_eq(standard.deck.size(), 17)
	assert_eq(math_guy.deck.size(), 14)
	for play: Play in math_guy.deck:
		assert_false(play.resolution == Play.Resolution.SHOT
			and play.shot_stat == PlayerStats.Stat.MID_RANGE_SHOT,
			"%s is a mid-range play and must not reach a Math Guy run." % play.id)
	var standard_ids: Array[StringName] = []
	for play: Play in standard.deck:
		standard_ids.append(play.id)
	var math_guy_ids: Array[StringName] = []
	for play: Play in math_guy.deck:
		math_guy_ids.append(play.id)
	for removed_id: StringName in [&"post_fadeaway", &"mid_range_pullup", &"floater"]:
		assert_true(standard_ids.has(removed_id), "%s must exist without the diet." % removed_id)
		assert_false(math_guy_ids.has(removed_id), "%s must be removed by the diet." % removed_id)
	var kept_three_point := false
	for play: Play in math_guy.deck:
		if play.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT:
			kept_three_point = true
	assert_true(kept_three_point, "The diet must keep three-point plays.")


func test_defensive_mastermind_banks_a_call_on_a_stop_but_not_on_a_score() -> void:
	var cards: Array[Play] = []
	for index: int in 8:
		var play := Play.new()
		play.id = StringName("mastermind_%d" % index)
		cards.append(play)
	var events: Array[GameState.PossessionEvent] = []
	var mastermind := _game_with_coach(StringName(Coaches.DEFENSIVE_MASTERMIND), cards)
	mastermind._active_side = GameState.Side.OPPONENT
	mastermind._score_at_possession_start = [0, 0]
	mastermind.opponent_score = 0
	mastermind._finish_possession(events, GameState.EndReason.DEFENSIVE_REBOUND)
	assert_eq(mastermind.active_side, GameState.Side.PLAYER)
	assert_eq(mastermind.play_calls, GameState.CALLS_PER_POSSESSION + 1)

	var scored := _game_with_coach(StringName(Coaches.DEFENSIVE_MASTERMIND), cards)
	scored._active_side = GameState.Side.OPPONENT
	scored._score_at_possession_start = [0, 0]
	scored.opponent_score = 2
	scored._finish_possession(events, GameState.EndReason.MADE_SHOT)
	assert_eq(scored.play_calls, GameState.CALLS_PER_POSSESSION)

	var standard := _game_with_coach(&"", cards)
	standard._active_side = GameState.Side.OPPONENT
	standard._score_at_possession_start = [0, 0]
	standard.opponent_score = 0
	standard._finish_possession(events, GameState.EndReason.DEFENSIVE_REBOUND)
	assert_eq(standard.play_calls, GameState.CALLS_PER_POSSESSION)


func test_motivator_builds_team_heat_on_any_make() -> void:
	var shot := Play.new()
	shot.id = &"motivator_test_shot"
	shot.shot_stat = PlayerStats.Stat.CLOSE_SHOT
	shot.call_cost = 1
	shot.make_chance = 1.0
	var standard := _game_with_coach(&"", [shot])
	standard._hand = [shot]
	var standard_outcome := standard.resolve_call(0, standard.roster[0])
	assert_eq(standard_outcome.result, GameState.PlayResult.MAKE)
	assert_eq(standard.get_team_heat(), 0, "A plain make adds no team heat without the Motivator.")

	var motivated := _game_with_coach(StringName(Coaches.MOTIVATOR), [shot])
	motivated._hand = [shot]
	var motivated_outcome := motivated.resolve_call(0, motivated.roster[0])
	assert_eq(motivated_outcome.result, GameState.PlayResult.MAKE)
	assert_eq(motivated.get_team_heat(), 1, "The Motivator builds heat on every made shot.")


func test_grinder_gets_two_timeouts_per_quarter() -> void:
	var standard := _game_with_coach(&"", [])
	assert_eq(standard.timeouts_remaining(), 1)
	assert_true(standard.call_timeout())
	assert_eq(standard.timeouts_remaining(), 0)
	assert_false(standard.call_timeout())

	var game := _game_with_coach(StringName(Coaches.GRINDER), [])
	assert_eq(game.timeouts_remaining(), 2)
	assert_true(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 1)
	assert_true(game.call_timeout())
	assert_eq(game.timeouts_remaining(), 0)
	assert_false(game.call_timeout())

	# A new quarter refreshes the budget.
	game._timeout_used_quarter = game.quarter - 1
	game._timeouts_used_this_quarter = 2
	assert_eq(game.timeouts_remaining(), 2)


func test_tempo_pusher_makes_the_first_transition_call_free() -> void:
	var three := Play.new()
	three.id = &"tempo_test_three"
	three.shot_stat = PlayerStats.Stat.THREE_POINT_SHOT
	three.call_cost = 2
	var standard := _game_with_coach(&"", [three])
	standard._possession._transition_available = true
	assert_eq(standard.preview_call(0, standard.roster[0]).effective_cost, 2)

	var game := _game_with_coach(StringName(Coaches.TEMPO_PUSHER), [three])
	game._possession._transition_available = true
	assert_eq(game.preview_call(0, game.roster[0]).effective_cost, 0)

	game._possession._transition_available = false
	assert_eq(game.preview_call(0, game.roster[0]).effective_cost, 2)


func test_coach_pick_cards_use_the_cream_card_language() -> void:
	_save_directory = "user://gut_coach_%d" % Time.get_ticks_usec()
	var screen = DraftScreen.instantiate()
	screen.save_directory = _save_directory
	add_child_autofree(screen)
	screen._request_new_slot(0)
	assert_true(screen._coach_screen.visible)
	var coach_cards: HBoxContainer = screen._coach_screen.get_child(2)
	assert_eq(coach_cards.get_child_count(), 3)
	for index: int in coach_cards.get_child_count():
		var card: PanelContainer = coach_cards.get_child(index)
		var box := card.get_theme_stylebox("panel")
		assert_eq(box.get_margin(SIDE_LEFT), 14.0, "Coach card text keeps its inset.")
		if box is StyleBoxTexture:
			var image := (box as StyleBoxTexture).texture.get_image()
			assert_eq(image.get_pixel(28, 28), PlaybookTheme.PAPER, "Coach card must be cream paper.")
			for x: int in range(8, 11):
				assert_eq(image.get_pixel(x, 28), PlaybookTheme.INK, "Coach card must have a thick ink outline.")
		else:
			assert_true(box is StyleBoxFlat)
			assert_eq((box as StyleBoxFlat).bg_color, PlaybookTheme.PAPER)
			assert_eq((box as StyleBoxFlat).border_color, PlaybookTheme.INK)
			assert_eq((box as StyleBoxFlat).border_width_left, 3)
		var details: VBoxContainer = card.get_child(0)
		var name_label: Label = details.get_child(0)
		var effect_label: Label = details.get_child(1)
		var description_label: Label = details.get_child(2)
		assert_eq(name_label.get_theme_color("font_color"), PlaybookTheme.INK)
		assert_eq(effect_label.get_theme_color("font_color"), PlaybookTheme.ACCENT)
		assert_eq(description_label.get_theme_color("font_color"), PlaybookTheme.INK)
		var button: Button = details.find_child("ChooseCoach", true, false)
		var button_box := button.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(button_box, "Choose Coach needs an accent stylebox.")
		assert_eq(button_box.bg_color, PlaybookTheme.ACCENT, "Choose Coach must be the accent fill.")


func test_coach_economy_buffs_stay_low_key_across_seeded_matches() -> void:
	var seeds: Array[int] = [8192, 1337, 90210]
	var coach_ids: Array[StringName] = [&"", StringName(Coaches.NEXT_MAN_UP),
		StringName(Coaches.MATH_GUY), StringName(Coaches.DEVELOPER),
		StringName(Coaches.FILM_ROOM), StringName(Coaches.DEFENSIVE_MASTERMIND),
		StringName(Coaches.MOTIVATOR), StringName(Coaches.GRINDER),
		StringName(Coaches.TEMPO_PUSHER)]
	var means: Dictionary = {}
	for coach_id: StringName in coach_ids:
		var total := 0
		for seed: int in seeds:
			var game := _play_seeded_match(coach_id, seed)
			assert_true(game.is_final, "%s must reach the buzzer on seed %d." % [coach_id, seed])
			assert_lte(game.player_score, 200)
			assert_lte(game.opponent_score, 200)
			total += game.player_score
		means[coach_id] = float(total) / float(seeds.size())
		print("coach %s mean player score over %d seeds: %.1f"
			% [coach_id if coach_id != &"" else "none", seeds.size(), means[coach_id]])
	var baseline: float = means[&""]
	# Band set from the measured run (Dec 3): the strongest coach (Motivator)
	# beats the no-coach baseline by +9.0 mean points over 3 seeds; 15 keeps
	# every buff a nudge with room for seed noise, and fails a real carry.
	for coach_id: StringName in coach_ids:
		var diff: float = means[coach_id] - baseline
		assert_lte(diff, 15.0, "%s beats the no-coach baseline by %.1f." % [coach_id, diff])
		assert_gte(diff, -15.0, "%s trails the no-coach baseline by %.1f." % [coach_id, diff])


func test_coach_cards_show_distinct_portraits_bound_to_coach_id_across_seeds() -> void:
	var draft := DraftScreen.instantiate()
	add_child_autofree(draft)
	draft._start_new_slot(0)
	var portraits_by_id: Dictionary[String, PackedByteArray] = {}
	for seed: int in range(10):
		draft._run.seed = seed
		draft._show_coach_pick()
		var offers := Coaches.offers(seed)
		var portraits: Array[Node] = draft._coach_screen.find_children("CoachPortrait", "TextureRect", true, false)
		assert_eq(portraits.size(), offers.size())
		if portraits.size() != offers.size():
			return
		for index: int in offers.size():
			var id: String = offers[index].id
			var portrait := portraits[index] as TextureRect
			assert_true(portrait.is_visible_in_tree(), "%s portrait must be visible." % id)
			assert_not_null(portrait.texture, "%s must have a portrait." % id)
			if portrait.texture == null:
				continue
			assert_eq(portrait.texture.resource_path, "res://assets/sprites/portraits/coaches/%s.png" % id)
			assert_eq(portrait.texture.get_size(), Vector2(32, 32))
			var pixels := portrait.texture.get_image().get_data()
			if portraits_by_id.has(id):
				assert_eq(pixels, portraits_by_id[id], "%s keeps the same portrait across seeds." % id)
			else:
				assert_false(portraits_by_id.values().has(pixels), "%s needs distinct artwork." % id)
				portraits_by_id[id] = pixels
	assert_eq(portraits_by_id.size(), 8)

	var offers := Coaches.offers(draft._run.seed)
	var choose := draft._coach_screen.find_children("ChooseCoach", "Button", true, false)[1] as Button
	choose.pressed.emit()
	assert_eq(draft._run.coach_id, str(offers[1].id))
	assert_true(draft._draft_screen.is_visible_in_tree())
	await get_tree().process_frame
