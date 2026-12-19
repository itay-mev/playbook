extends GutTest

## Results screen (#165): run deck + draft-a-play reward, match scoring
## ledger (top scorer / best play), the results view flows, and the
## full-court scene wiring.

const Run := preload("res://scripts/campaign_run.gd")
const MatchScene := preload("res://scenes/full_court_match.tscn")
const ResultsView := preload("res://scripts/presentation/match_results.gd")
const HomeScene := preload("res://scenes/home.tscn")
const FreeAgentOfferView := preload("res://scripts/presentation/campaign_free_agent_offer.gd")

var _save_directory := ""


func before_each() -> void:
	_save_directory = "user://gut_results_%d" % Time.get_ticks_usec()


func after_each() -> void:
	for slot: int in Run.SLOT_COUNT:
		var path := ProjectSettings.globalize_path("%s/slot_%d.json" % [_save_directory, slot + 1])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var directory := ProjectSettings.globalize_path(_save_directory)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)


func _make_run(seed: int = 4242) -> CampaignRun:
	var run := Run.new(null, seed)
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	return run


func _reward_rng(run: CampaignRun, round_index: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = run.reward_seed(round_index)
	return rng


func test_run_deck_defaults_to_the_starter_playbook() -> void:
	var run := _make_run()
	assert_eq(run.deck_size(), 17)
	assert_eq(run.run_deck().plays.size(), 17)
	assert_false(run.is_deck_full())
	var starter_paths := Run.starter_deck_paths()
	assert_eq(starter_paths.size(), 17)
	assert_eq(run.deck_play_paths(), starter_paths)


func test_reward_candidates_are_three_distinct_new_plays_and_repeatable() -> void:
	var run := _make_run()
	var first := run.reward_candidates(_reward_rng(run))
	var second := run.reward_candidates(_reward_rng(run))
	assert_eq(first.size(), 3)
	assert_eq(second.size(), 3)
	var first_ids: Array[StringName] = []
	var second_ids: Array[StringName] = []
	for play: Play in first:
		first_ids.append(play.id)
	for play: Play in second:
		second_ids.append(play.id)
	assert_eq(first_ids, second_ids)
	assert_eq(first_ids.size(), 3, "Candidates are distinct")
	for play: Play in first:
		assert_false(run.deck_play_paths().has(play.resource_path),
			"First rewards are plays not yet in the deck")


func test_reward_candidates_fill_with_second_copies_once_new_plays_run_dry() -> void:
	var run := _make_run()
	# The starter deck holds 17 of 21 regular plays: take three of the four
	# fresh ones and the deck caps at 20 with one new play left.
	var fresh := run.reward_candidates(_reward_rng(run))
	assert_eq(fresh.size(), 3)
	for play: Play in fresh:
		assert_eq(run.add_reward_play(play), OK)
	assert_true(run.is_deck_full())
	var candidates := run.reward_candidates(_reward_rng(run, 1))
	assert_eq(candidates.size(), 3)
	var new_count := 0
	var duplicate_count := 0
	for play: Play in candidates:
		if run.deck_play_paths().has(play.resource_path):
			duplicate_count += 1
		else:
			new_count += 1
	assert_eq(new_count, 1, "One fresh play remains")
	assert_eq(duplicate_count, 2, "The rest are second copies")


func test_add_reward_play_caps_at_max_deck_size() -> void:
	var run := _make_run()
	var rng := _reward_rng(run)
	var added := 0
	while not run.is_deck_full():
		var candidates := run.reward_candidates(rng)
		assert_eq(run.add_reward_play(candidates[0]), OK)
		added += 1
	assert_eq(added, 3)
	assert_eq(run.deck_size(), Run.MAX_DECK_SIZE)
	assert_true(run.is_deck_full())
	var extra := run.reward_candidates(rng)[0]
	assert_eq(run.add_reward_play(extra), ERR_UNAVAILABLE)
	assert_eq(run.deck_size(), Run.MAX_DECK_SIZE)


func test_replace_reward_play_swaps_one_card_and_keeps_deck_size() -> void:
	var run := _make_run()
	var rng := _reward_rng(run)
	while not run.is_deck_full():
		assert_eq(run.add_reward_play(run.reward_candidates(rng)[0]), OK)
	var replaced_path := run.deck_play_paths()[0]
	var replacement := load("res://resources/plays/backdoor_cut.tres") as Play
	assert_eq(run.replace_reward_play(replacement, replaced_path), OK)
	assert_eq(run.deck_size(), Run.MAX_DECK_SIZE)
	assert_true(run.deck_play_paths().has(replacement.resource_path))
	assert_false(run.deck_play_paths().has(replaced_path))
	assert_eq(run.replace_reward_play(replacement, "res://resources/plays/nope.tres"),
		ERR_INVALID_PARAMETER)


func test_record_counts_wins_and_losses() -> void:
	var run := _make_run()
	assert_eq(run.record(), {"wins": 0, "losses": 0})
	assert_eq(run.record_result(0, 80, 70), OK)
	assert_eq(run.record_result(1, 60, 72), OK)
	assert_eq(run.record(), {"wins": 1, "losses": 1})


func test_deck_round_trips_through_save_version_6() -> void:
	var run := _make_run()
	run.save_directory = _save_directory
	var reward := run.reward_candidates(_reward_rng(run))[0]
	assert_eq(run.add_reward_play(reward), OK)
	assert_eq(run.save_to_slot(0), OK)
	var reloaded := Run.new(null, 1)
	reloaded.save_directory = _save_directory
	assert_eq(reloaded.load_from_slot(0), OK)
	assert_eq(reloaded.deck_play_paths(), run.deck_play_paths())
	assert_eq(reloaded.deck_size(), 18)


func test_legacy_v5_save_without_a_deck_loads_the_starter_playbook() -> void:
	var run := _make_run()
	run.save_directory = _save_directory
	var data := run.to_dictionary()
	data["version"] = 5
	data.erase("deck_plays")
	var reloaded := Run.new(null, 1)
	assert_eq(reloaded.from_dictionary(data), OK)
	assert_eq(reloaded.deck_play_paths(), Run.starter_deck_paths())
	assert_eq(reloaded.deck_size(), 17)


func test_reward_pool_covers_every_regular_play() -> void:
	var pool: Array[String] = []
	for path: String in Run.REWARD_PLAY_PATHS:
		pool.append(path)
	assert_eq(pool.size(), 21)
	var seen: Dictionary = {}
	for path: String in pool:
		assert_false(seen.has(path), "Reward pool has no duplicate path")
		seen[path] = true
		var play := load(path) as Play
		assert_not_null(play, "Reward path loads: %s" % path)
		assert_true(play.resource_path.begins_with("res://resources/plays/"))
		assert_false(play.resource_path.contains("/special/"))


func test_points_ledger_top_scorer_and_best_play_through_real_resolution() -> void:
	var game := AlphaMatch.start([], 1234)
	var guard := 0
	while not game.is_final and guard < 500:
		guard += 1
		if game.active_side == GameState.Side.PLAYER:
			var offers := game.get_legal_call_offers()
			if offers.is_empty():
				game.resolve_end_possession()
			else:
				game.resolve_offer(offers[0])
		else:
			game.step_opponent()
	assert_true(game.is_final, "A driven match reaches the buzzer")
	var team := game.roster.duplicate()
	team.append_array(game.get_bench_roster())
	var player_total := 0
	for player: Player in team:
		player_total += int(game.points_by_player.get(String(player.id), 0))
	assert_eq(player_total, game.player_score)
	var opponent_total := 0
	for player: Player in game.opponent_roster:
		opponent_total += int(game.points_by_player.get(String(player.id), 0))
	assert_eq(opponent_total, game.opponent_score)
	var scorer := game.top_scorer(team)
	if game.player_score == 0:
		assert_true(scorer.is_empty())
	else:
		assert_eq(int(scorer.points), _max_points(game, team))
	var best := game.best_play()
	var best_total := 0
	for play_id: StringName in game.points_by_play:
		best_total = maxi(best_total, int((game.points_by_play[play_id] as Dictionary).points))
	if best_total == 0:
		assert_true(best.is_empty())
	else:
		assert_eq(int(best.points), best_total)


func test_best_play_tie_goes_to_the_play_that_scored_first() -> void:
	var game := AlphaMatch.start([], 7)
	var first := load("res://resources/plays/pick_and_roll.tres") as Play
	var second := load("res://resources/plays/corner_three.tres") as Play
	var shooter: Player = game.roster[0]
	game._record_points(shooter, first, 3)
	game._record_points(shooter, second, 3)
	var best := game.best_play()
	assert_eq((best.play as Play).id, first.id)
	assert_eq(int(best.points), 3)
	var scorer := game.top_scorer(game.roster)
	assert_eq(scorer.player, shooter)
	assert_eq(int(scorer.points), 6)


func _max_points(game: GameState, players: Array[Player]) -> int:
	var best := 0
	for player: Player in players:
		best = maxi(best, int(game.points_by_player.get(String(player.id), 0)))
	return best


func _summary_values(view: MatchResultsView) -> Dictionary:
	var values: Dictionary = {}
	for row: Node in view._frame.get_children():
		if not row is HBoxContainer or not row.has_node("SummaryLabel"):
			continue
		var label := row.get_node("SummaryLabel") as Label
		var value := row.get_node("SummaryValue") as Label
		values[label.text] = value.text
	return values


func _make_final_game(won: bool) -> GameState:
	var game := AlphaMatch.start([], 99)
	var shooter: Player = game.roster[1]
	var play := load("res://resources/plays/pick_and_roll.tres") as Play
	game._record_points(shooter, play, 24)
	game._record_points(game.roster[0], play, 6)
	game.player_score = 90 if won else 60
	game.opponent_score = 70 if won else 72
	return game


func test_win_view_offers_three_cards_pick_flies_into_deck_then_continues() -> void:
	var run := _make_run()
	var game := _make_final_game(true)
	assert_eq(run.record_result(0, 90, 70), OK)
	var view := ResultsView.new()
	add_child_autofree(view)
	var fired: Array = []
	view.continue_to_bracket.connect(func() -> void: fired.append(true))
	view.show_win(run, game)
	assert_true(view.visible)
	assert_eq(view._cards_row.get_child_count(), 3)
	assert_true(view._skip_button.visible)
	assert_false(view._continue_button.visible)
	var first_card := view._cards_row.get_child(0) as PanelContainer
	var first_play: Play = view._candidates[0]
	var deck_before := run.deck_size()
	view._on_pick(first_card, first_play)
	assert_eq(view._picked, first_play)
	await wait_seconds(0.4)
	assert_eq(run.deck_size(), deck_before + 1)
	assert_true(run.deck_play_paths().has(first_play.resource_path))
	assert_true(view._continue_button.visible)
	assert_false(view._skip_button.visible)
	assert_true(view._status.text.contains(first_play.display_name))
	view._continue_button.pressed.emit()
	assert_eq(fired.size(), 1)


func test_win_view_skip_leaves_the_deck_unchanged() -> void:
	var run := _make_run()
	var game := _make_final_game(true)
	assert_eq(run.record_result(0, 90, 70), OK)
	var view := ResultsView.new()
	add_child_autofree(view)
	view.show_win(run, game)
	var deck_before := run.deck_play_paths()
	view._on_skip()
	assert_eq(run.deck_play_paths(), deck_before)
	assert_true(view._continue_button.visible)
	assert_true(view._status.text.contains("skipped"))


func test_win_view_full_deck_offers_replace_or_skip() -> void:
	var run := _make_run()
	var rng := _reward_rng(run)
	while not run.is_deck_full():
		assert_eq(run.add_reward_play(run.reward_candidates(rng)[0]), OK)
	var game := _make_final_game(true)
	assert_eq(run.record_result(0, 90, 70), OK)
	var view := ResultsView.new()
	add_child_autofree(view)
	view.show_win(run, game)
	var first_card := view._cards_row.get_child(0) as PanelContainer
	var first_play: Play = view._candidates[0]
	view._on_pick(first_card, first_play)
	assert_true(view._replace_section.visible)
	assert_eq(view._replace_rows.get_child_count(), Run.MAX_DECK_SIZE)
	# Skipping from the replace step leaves the deck untouched.
	view._on_skip()
	assert_eq(run.deck_size(), Run.MAX_DECK_SIZE)
	assert_false(run.deck_play_paths().has(first_play.resource_path))
	assert_true(view._continue_button.visible)


func test_win_view_full_deck_replace_swaps_then_flies_into_deck() -> void:
	var run := _make_run()
	var rng := _reward_rng(run)
	while not run.is_deck_full():
		assert_eq(run.add_reward_play(run.reward_candidates(rng)[0]), OK)
	var game := _make_final_game(true)
	assert_eq(run.record_result(0, 90, 70), OK)
	var view := ResultsView.new()
	add_child_autofree(view)
	view.show_win(run, game)
	var first_card := view._cards_row.get_child(0) as PanelContainer
	var first_play: Play = view._candidates[0]
	view._on_pick(first_card, first_play)
	var replaced_path := ""
	for path: String in run.deck_play_paths():
		if path != first_play.resource_path:
			replaced_path = path
			break
	assert_false(replaced_path.is_empty())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	view._on_replace_row_input(click, replaced_path)
	await wait_seconds(0.4)
	assert_eq(run.deck_size(), Run.MAX_DECK_SIZE)
	assert_true(run.deck_play_paths().has(first_play.resource_path))
	assert_false(run.deck_play_paths().has(replaced_path))
	assert_true(view._continue_button.visible)


func test_loss_view_shows_numbers_only_summary_and_run_it_back() -> void:
	var run := _make_run()
	var game := _make_final_game(false)
	assert_eq(run.record_result(0, 60, 72), OK)
	var view := ResultsView.new()
	add_child_autofree(view)
	var fired: Array = []
	view.run_it_back.connect(func() -> void: fired.append(true))
	view.show_loss(run, game)
	assert_true(view.visible)
	assert_null(view._cards_row)
	var values := _summary_values(view)
	assert_eq(values["Record"], "0–1")
	assert_eq(values["Top scorer"], "%s · 24 PTS" % game.roster[1].display_name)
	assert_eq(values["Best play"], "Pick and Roll · 30 PTS")
	assert_true(view._run_it_back_button.visible)
	assert_eq(view._run_it_back_button.text, "Run it back")
	view._run_it_back_button.pressed.emit()
	assert_eq(fired.size(), 1)


func test_champion_view_shows_summary_without_a_reward() -> void:
	var run := _make_run()
	for round_index: int in Run.ROUND_COUNT:
		assert_eq(run.record_result(round_index, 80 + round_index, 60), OK)
	assert_true(run.champion)
	var game := _make_final_game(true)
	var view := ResultsView.new()
	add_child_autofree(view)
	view.show_champion(run, game)
	assert_true(view.visible)
	assert_null(view._cards_row)
	var values := _summary_values(view)
	assert_eq(values["Record"], "4–0")
	assert_true(view._run_it_back_button.visible)


func _make_campaign_scene(won: bool, match_kind: String = "easy") -> Dictionary:
	var run := _make_run()
	run.orchestrated_campaign = true
	run.match_phase = match_kind
	var scene := MatchScene.instantiate()
	scene.campaign_mode = true
	scene.campaign = run
	scene.campaign_match_kind = match_kind
	scene.run_deck = run.run_deck()
	add_child_autofree(scene)
	var roster: Array[Player] = scene.game.roster
	var fixture := GameState.new(roster, Deck.new(), 1, 0, null, [Player.new()], true)
	var shooter: Player = roster[1]
	var play := load("res://resources/plays/pick_and_roll.tres") as Play
	fixture._record_points(shooter, play, 24)
	fixture.player_score = 90 if won else 60
	fixture.opponent_score = 70 if won else 72
	fixture.resolve_end_possession()
	assert_true(fixture.is_final, "Fixture reaches the buzzer")
	if won:
		assert_eq(run.record_result(0, 90, 70), OK)
	else:
		assert_eq(run.record_result(0, 60, 72), OK)
	scene.game = fixture
	scene._refresh()
	return {"scene": scene, "run": run, "fixture": fixture}


func test_campaign_win_final_shows_reward_view_not_the_legacy_panel() -> void:
	var setup := _make_campaign_scene(true)
	var scene: Node = setup.scene
	var run: CampaignRun = setup.run
	assert_false(scene.get_node("%ResultPanel").visible)
	assert_true(scene._results_view.visible)
	assert_eq(scene._results_view._cards_row.get_child_count(), 3)
	var view: MatchResultsView = scene._results_view
	var first_card := view._cards_row.get_child(0) as PanelContainer
	var deck_before := run.deck_size()
	view._on_pick(first_card, view._candidates[0])
	await wait_seconds(0.4)
	assert_eq(run.deck_size(), deck_before + 1)
	assert_true(view._continue_button.visible)


func test_tournament_win_shows_only_score_and_continue() -> void:
	var setup := _make_campaign_scene(true, "bracket")
	var scene: Node = setup.scene
	var view: MatchResultsView = scene._results_view
	assert_true(view.visible)
	assert_null(view._cards_row)
	assert_null(view._skip_button)
	assert_eq(view.find_child("FinalScore", true, false).text, "90 – 70")
	assert_eq(view._continue_button.text, "Continue to Next Game")
	assert_not_null(view._status)
	view.show_save_error(ERR_CANT_CREATE)
	assert_true(view._status.visible)
	assert_true(view._status.text.contains("Checkpoint save failed"))


func test_campaign_loss_final_shows_summary_view_with_run_it_back() -> void:
	var setup := _make_campaign_scene(false, "bracket")
	var scene: Node = setup.scene
	assert_false(scene.get_node("%ResultPanel").visible)
	assert_true(scene._results_view.visible)
	assert_true(scene._results_view._run_it_back_button.visible)
	var values := _summary_values(scene._results_view)
	assert_eq(values["Record"], "0–1")
	assert_eq(values["Top scorer"], "%s · 24 PTS" % setup.fixture.roster[1].display_name)


func test_standalone_final_keeps_the_restyled_legacy_panel() -> void:
	var scene := MatchScene.instantiate()
	add_child_autofree(scene)
	var fixture := GameState.new(scene.game.roster, Deck.new(), 1, 0, null, [Player.new()], true)
	fixture.player_score = 90
	fixture.opponent_score = 70
	fixture.resolve_end_possession()
	assert_true(fixture.is_final)
	scene.game = fixture
	scene._refresh()
	assert_true(scene.get_node("%ResultPanel").visible)
	assert_false(scene._results_view.visible)
	assert_eq(scene.get_node("%ResultTitle").text, "Home wins")


func test_home_round_trip_win_reward_persists_into_next_match() -> void:
	var run := _make_run()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	var app := HomeScene.instantiate()
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	var roster: Array[Player] = match_view.game.roster
	var fixture := GameState.new(roster, Deck.new(), 1, 0, null, [Player.new()], true)
	fixture.player_score = 90
	fixture.opponent_score = 70
	fixture.resolve_end_possession()
	assert_true(fixture.is_final)
	match_view.game = fixture
	match_view._refresh()
	var view = match_view._results_view
	assert_true(view.visible)
	var first_card := view._cards_row.get_child(0) as PanelContainer
	var first_play: Play = view._candidates[0]
	view._on_pick(first_card, first_play)
	await wait_seconds(0.4)
	assert_true(run.deck_play_paths().has(first_play.resource_path))
	assert_eq(run.deck_size(), 18)
	view._continue_button.pressed.emit()
	# Resolve the lead-in offer before the camp opens.
	if run.has_between_match_event():
		var event_view: EventPopupShell = app.get("_active_content")
		var skip_button := event_view.find_child("Skip", true, false) as Button
		assert_not_null(skip_button)
		skip_button.pressed.emit()
		assert_true(event_view.is_closing())
		await event_view.closed
		await get_tree().process_frame
	assert_true(run.has_training_camp())
	var camp_stop := app.get("_active_content") as ActItineraryView
	assert_not_null(camp_stop)
	assert_eq(camp_stop._advance_button.text, "Go")
	assert_eq(camp_stop.find_child("NextStopDetail", true, false).text,
		"Train one player, run a team drill, or skip.")
	app.preferences.bus_travel_fast = true
	camp_stop._advance_button.pressed.emit()
	var travel := app._active_content as BusTravelView
	travel.set_process(false)
	travel._process(0.5)
	var camp: EventPopupShell = app.get("_active_content")
	assert_eq(camp.get_script().resource_path, "res://scripts/presentation/campaign_training_camp.gd")
	var skip_camp := camp.find_child("Skip", true, false) as Button
	assert_not_null(skip_camp)
	skip_camp.pressed.emit()
	assert_true(camp.is_closing())
	await camp.closed
	await get_tree().process_frame
	assert_false(run.has_training_camp())
	var hard_stop := app.get("_active_content") as ActItineraryView
	assert_not_null(hard_stop)
	assert_eq(hard_stop._advance_button.text, "Go")
	# The reward survives into the next match's deck.
	hard_stop._advance_button.pressed.emit()
	travel = app._active_content as BusTravelView
	travel.set_process(false)
	travel._process(0.5)
	var next_match = app.get("_active_content")
	var deck_ids: Array[StringName] = []
	for play: Play in next_match.game.deck:
		deck_ids.append(play.id)
	assert_true(deck_ids.has(first_play.id))
	assert_eq(run.deck_size(), 18)


func test_saved_easy_win_restores_the_same_cards_and_saves_the_pick_before_continue() -> void:
	var live := _finish_saved_lead_in("easy")
	var offers := live._candidates.duplicate()
	var resumed = _resume_from_home()
	var view := resumed._active_content as ResultsView
	assert_not_null(view, "Continue should open the unresolved reward first.")
	if view == null:
		return
	assert_eq(view._candidates, offers)
	assert_eq(view.find_child("FinalScore", true, false).text, "90 – 70")
	assert_false(resumed.campaign.can_launch(0))
	var card := view._cards_row.get_child(0) as PanelContainer
	view._on_pick(card, offers[0])
	await wait_seconds(0.4)
	var after_pick = _resume_from_home()
	assert_false(after_pick._active_content is ResultsView)
	assert_eq(after_pick.campaign.deck_size(), 18)
	assert_true(after_pick.campaign.deck_play_paths().has(offers[0].resource_path))
	assert_true(after_pick.campaign.has_free_agent_offer() or after_pick.campaign.has_training_camp())


func test_saved_hard_win_keeps_full_deck_choice_open_after_failed_save() -> void:
	var live := _finish_saved_lead_in("hard", true)
	var resumed = _resume_from_home()
	var view := resumed._active_content as ResultsView
	assert_not_null(view, "Continue should reopen a full-deck offer.")
	if view == null:
		return
	assert_eq(view._candidates, live._candidates)
	var run: CampaignRun = resumed.campaign
	var deck_before := run.deck_play_paths()
	var replacement := view._candidates[0]
	var replace_path := deck_before[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	view._on_pick(view._cards_row.get_child(0) as PanelContainer, replacement)
	assert_true(view._replace_section.visible)
	run.save_directory = _save_directory.path_join("slot_1.json")
	view._on_replace_row_input(click, replace_path)
	await wait_seconds(0.4)
	assert_eq(run.deck_play_paths(), deck_before)
	assert_false(view._continue_button.visible)
	assert_true(view._replace_section.visible, "The existing replacement action remains available.")
	run.save_directory = _save_directory
	view._on_replace_row_input(click, replace_path)
	await wait_seconds(0.4)
	var after_retry = _resume_from_home()
	assert_false(after_retry._active_content is ResultsView)
	var expected := deck_before.duplicate()
	expected[0] = replacement.resource_path
	assert_eq(after_retry.campaign.deck_play_paths(), expected)


func test_skipping_restored_card_reward_saves_the_choice_before_continue() -> void:
	_finish_saved_lead_in("easy")
	var resumed = _resume_from_home()
	var view := resumed._active_content as ResultsView
	assert_not_null(view)
	if view == null:
		return
	view._skip_button.pressed.emit()
	var after_skip = _resume_from_home()
	assert_false(after_skip._active_content is ResultsView)
	assert_eq(after_skip.campaign.deck_play_paths(), Run.starter_deck_paths())
	assert_true(after_skip.campaign.has_free_agent_offer() or after_skip.campaign.has_training_camp())


func _finish_saved_lead_in(kind: String, fill_deck := false) -> ResultsView:
	var run := _make_run()
	run.orchestrated_campaign = true
	run.match_phase = kind
	if fill_deck:
		var rng := _reward_rng(run)
		while not run.is_deck_full():
			assert_eq(run.add_reward_play(run.reward_candidates(rng)[0]), OK)
	run.save_directory = _save_directory
	assert_eq(run.save_to_slot(0), OK)
	var app := HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	match_view.game.player_score = 90
	match_view.game.opponent_score = 70
	match_view.game._is_final = true
	match_view._refresh()
	app.hide()
	return match_view._results_view as ResultsView


func _resume_from_home() -> Node:
	var app := HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	assert_true(app._continue_button.visible)
	app._continue_button.pressed.emit()
	return app


func test_debug_win_advances_tournament_once_through_results() -> void:
	var run := _make_run()
	run.orchestrated_campaign = true
	run.match_phase = "bracket"
	run.save_directory = _save_directory
	assert_eq(run.save_to_slot(0), OK)
	var app := HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var scene = app.get("_active_content")
	scene.game.opponent_score = 17
	var key := InputEventKey.new()
	key.pressed = true
	key.ctrl_pressed = true
	key.shift_pressed = true
	key.keycode = KEY_1
	var setting := "debug/playbook/cheats_enabled"
	var original: Variant = ProjectSettings.get_setting(setting)
	ProjectSettings.set_setting(setting, true)
	get_viewport().push_input(key)
	assert_true(scene.game.is_final)
	assert_eq(scene.game.player_score, 18)
	assert_true(scene._results_view.visible)
	assert_false(scene._try_debug_shortcut(key))
	ProjectSettings.set_setting(setting, original)
	scene._results_view._continue_button.pressed.emit()
	assert_eq(run.current_round, 1)
	assert_ne(app.get("_active_content"), scene)


func test_tournament_results_continue_launches_the_next_game_after_saving() -> void:
	var run := _make_run()
	run.orchestrated_campaign = true
	run.match_phase = "bracket"
	run.save_directory = _save_directory
	assert_eq(run.save_to_slot(0), OK)
	var app := HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	var fixture := GameState.new(match_view.game.roster, Deck.new(), 1, 0, null, [Player.new()], true)
	fixture.player_score = 90
	fixture.opponent_score = 70
	fixture.resolve_end_possession()
	match_view.campaign_result.emit(90, 70)
	match_view.game = fixture
	match_view._refresh()
	assert_true(match_view._results_view.visible)
	assert_null(match_view._results_view._cards_row)
	match_view._results_view._continue_button.pressed.emit()
	var next_match = app.get("_active_content")
	assert_eq(next_match.scene_file_path, "res://scenes/full_court_match.tscn")
	assert_eq(run.current_round, 1)
	assert_eq(next_match.campaign_match_kind, "bracket")


func test_home_round_trip_loss_run_it_back_returns_to_draft() -> void:
	var run := _make_run()
	var app := HomeScene.instantiate()
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	var roster: Array[Player] = match_view.game.roster
	var fixture := GameState.new(roster, Deck.new(), 1, 0, null, [Player.new()], true)
	fixture.player_score = 60
	fixture.opponent_score = 72
	fixture.resolve_end_possession()
	assert_true(fixture.is_final)
	match_view.game = fixture
	match_view._refresh()
	var view = match_view._results_view
	assert_true(view.visible)
	assert_true(view._run_it_back_button.visible)
	view._run_it_back_button.pressed.emit()
	var draft = app.get("_active_content")
	assert_eq(draft.scene_file_path, "res://scenes/campaign_draft.tscn")

func test_free_agent_offer_uses_the_shared_dark_event_shell_and_profile_portrait() -> void:
	var view := FreeAgentOfferView.new()
	add_child_autofree(view)
	var player := Player.new()
	player.id = &"event_portrait_test"
	player.display_name = "Casey Reed"
	player.position = Player.Position.PG
	view.show_offer(player, true, StarterAppearances.new(), {})
	assert_true(view is EventPopupShell)
	assert_not_null(view.find_child("EventModal", true, false))
	assert_not_null(view.find_child("EventBackdropDim", true, false))
	assert_not_null(view.find_child("PlayerPortrait", true, false))
	assert_not_null(view.find_child("Sign", true, false))
	assert_not_null(view.find_child("Skip", true, false))

func test_free_agent_backdrop_click_requests_skip() -> void:
	var view := FreeAgentOfferView.new()
	add_child_autofree(view)
	var player := Player.new()
	var click := InputEventMouseButton.new()
	player.id = &"event_backdrop_test"
	player.display_name = "Jordan Vale"
	view.show_offer(player, true, StarterAppearances.new(), {})
	watch_signals(view)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	view._on_backdrop_gui_input(click)
	assert_signal_emitted_with_parameters(view, "decided", [false])
