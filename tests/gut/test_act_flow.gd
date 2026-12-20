extends GutTest

## Exercise Home's actual scene transitions and slot writes. Only the final
## possession is supplied, so this test doesn't depend on match balance.
const Home := preload("res://scenes/home.tscn")
const Screen := preload("res://scripts/home.gd").Screen
const Stop := CampaignRun.ActStop

var _app
var _directory: String


func before_each() -> void:
	_directory = "user://gut_act_flow_%d" % Time.get_ticks_usec()
	_app = Home.instantiate()
	_app.campaign_save_directory = _directory
	add_child_autofree(_app)
	_app.preferences.fast_animations = true


func after_each() -> void:
	# Let Home free the screens detached during synchronous transitions.
	await get_tree().process_frame
	var directory := ProjectSettings.globalize_path(_directory)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory.path_join("slot_1.json"))
		DirAccess.remove_absolute(directory)


func _draft_team() -> CampaignRun:
	_app._play.pressed.emit()
	var draft = _app._active_content
	draft._request_new_slot(0)
	draft._run.seed = 4242
	draft._show_coach_pick()
	var choose: Button = draft._coach_screen.find_children("*", "Button", true, false)[0]
	choose.pressed.emit()
	for pick: int in draft._run.draft_candidates.size():
		draft._candidate_buttons[0].pressed.emit()
	assert_eq(_app.campaign.slot_index, 0)
	assert_false(_app.campaign.coach_id.is_empty())
	return _app.campaign


func _advance(stop: CampaignRun.ActStop) -> void:
	assert_eq(_app._screen, Screen.ITINERARY)
	assert_eq(_app.campaign.next_act_stop(), stop)
	var itinerary := _app._active_content as ActItineraryView
	assert_false(itinerary._advance_button.disabled)
	var checkpoint := _app.campaign.to_dictionary() as Dictionary
	itinerary._advance_button.pressed.emit()
	var travel := _app._active_content as BusTravelView
	assert_not_null(travel)
	assert_eq(_app._screen, Screen.BUS_TRAVEL)
	assert_eq(travel.coach_id, String(checkpoint.coach_id))
	assert_eq(travel.speed, 5.0)
	assert_not_null(travel.exterior)
	var trip := TravelScenePool.trip_index(_app.campaign, stop)
	assert_same(travel.exterior, TravelScenePool.load_default().scene_for_trip(int(checkpoint.seed), trip))
	itinerary.advance_requested.emit()
	assert_same(_app._active_content, travel, "A second Go keeps the original trip.")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	get_viewport().push_input(escape)
	assert_same(_app._active_content, travel, "Esc cannot bypass the drive.")
	assert_eq(_app.campaign.to_dictionary(), checkpoint)
	travel.set_process(false)
	travel._process(0.47)
	assert_same(_app._active_content, travel, "Fast travel is still running before 0.48 seconds.")
	travel._process(0.02)
	assert_ne(_app._screen, Screen.BUS_TRAVEL)


func _finish(kind: String, win: bool) -> MatchResultsView:
	assert_eq(_app._screen, Screen.MATCH)
	var court = _app._active_content
	assert_eq(court.campaign_match_kind, kind)
	var game := GameState.new(court.game.roster, Deck.new(), 1, 0, null, [Player.new()], true)
	game.player_score = 90 if win else 60
	game.opponent_score = 70
	game.resolve_end_possession()
	court.game = game
	court._refresh()
	assert_true(court._results_view.visible)
	return court._results_view


func _skip_popup(screen: int) -> void:
	assert_eq(_app._screen, screen)
	var popup := _app._active_content as EventPopupShell
	var skip := popup.find_child("Skip", true, false) as Button
	skip.pressed.emit()
	assert_true(popup.is_closing())
	await wait_for_signal(popup.closed, 2.0)
	await get_tree().process_frame


func _enter_tournament() -> void:
	_advance(Stop.TOURNAMENT)
	assert_eq(_app._screen, Screen.CAMPAIGN_BRACKET)
	_app._active_content._continue.pressed.emit()


func test_drafted_team_reaches_next_act_through_rewards_and_score_only_rounds() -> void:
	var run := _draft_team()
	var coach := run.coach_id
	var starters := run.roster.duplicate()
	var reserves := run.bench.duplicate()
	var strength := run.encounter_strength()
	var offers := 0
	for kind: String in ["easy", "hard"]:
		_advance(Stop.EASY if kind == "easy" else Stop.HARD)
		var reward := _finish(kind, true)
		assert_true(run.has_pending_lead_in_reward())
		assert_eq(reward._candidates.size(), 3)
		reward._skip_button.pressed.emit()
		assert_false(run.has_pending_lead_in_reward())
		reward._continue_button.pressed.emit()
		if run.has_free_agent_offer():
			offers += 1
			await _skip_popup(Screen.FREE_AGENT)
		if kind == "easy":
			_advance(Stop.CAMP)
			await _skip_popup(Screen.TRAINING_CAMP)
	assert_gte(offers, 1)
	_enter_tournament()
	for round_index: int in CampaignRun.ROUND_COUNT:
		assert_eq(run.current_round, round_index)
		var score := _finish("bracket", true)
		assert_null(score._cards_row)
		assert_false(run.has_pending_lead_in_reward())
		assert_eq(run.has_between_match_event(), round_index == CampaignRun.ROUND_COUNT - 1)
		score._continue_button.pressed.emit()
		if round_index < CampaignRun.ROUND_COUNT - 1:
			assert_eq(_app._screen, Screen.MATCH, "Tournament rounds launch directly.")
	assert_true(run.is_end_act_trade_offer())
	assert_eq(run.trade_players().size(), 3)
	await _skip_popup(Screen.TRADE)
	assert_eq(run.current_act(), 1)
	_advance(Stop.TRYOUTS)
	assert_eq(_app._screen, Screen.TRYOUTS)
	var skip := _app._active_content.find_child("Skip", true, false) as Button
	skip.pressed.emit()
	assert_eq(run.roster, starters)
	assert_eq(run.bench, reserves)
	assert_gt(run.encounter_strength(), strength)
	_advance(Stop.EASY)
	assert_eq(_app._active_content.campaign_act_index, 1)
	assert_eq(_app._active_content.campaign_coach_id, StringName(coach))
	assert_eq(run.results.size(), CampaignRun.ROUND_COUNT + 2)


func test_lead_in_losses_bypass_rewards_and_camp_then_bracket_loss_ends_run() -> void:
	var run := _draft_team()
	for kind: String in ["easy", "hard"]:
		_advance(Stop.EASY if kind == "easy" else Stop.HARD)
		var loss := _finish(kind, false)
		assert_null(loss._cards_row)
		assert_false(run.has_training_camp())
		assert_false(run.has_between_match_event())
		assert_false(run.is_finished())
		loss._continue_button.pressed.emit()
	_enter_tournament()
	var summary := _finish("bracket", false)
	assert_true(summary._run_it_back_button.visible)
	assert_true(run.eliminated)
	assert_true(run.is_finished())
	assert_false(run.can_launch(run.current_round))
	var restored := CampaignRun.new()
	restored.save_directory = _directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_true(restored.eliminated)
	assert_eq(restored.results.size(), 3)



func test_travel_scene_pool_rotates_without_touching_global_rng() -> void:
	var pool := TravelScenePool.load_default()
	var seen: Dictionary = {}
	var previous: Texture2D
	seed(81)
	var expected_roll := randi()
	seed(81)
	for trip: int in 32:
		var scene := pool.scene_for_trip(4242, trip)
		assert_not_null(scene)
		assert_ne(scene, previous, "Every consecutive trip has a different exterior.")
		assert_same(scene, pool.scene_for_trip(4242, trip))
		seen[scene.resource_path] = true
		previous = scene
	assert_eq(seen.size(), 4)
	assert_eq(randi(), expected_roll)


func test_travel_pool_ignores_duplicate_missing_or_wrong_size_exports() -> void:
	var pool := TravelScenePool.new()
	var main_street := "res://assets/sprites/travel/main_street.png"
	var missing := "res://assets/sprites/travel/missing.png"
	var bus := "res://assets/sprites/travel/bus.png"
	pool.scene_paths = [missing, bus]
	assert_eq(pool.scene_for_trip(0, 2).resource_path, TravelScenePool.DEFAULT_SCENE_PATH)
	pool.scene_paths = [missing, main_street, main_street, bus]
	for trip: int in 4:
		assert_eq(pool.scene_for_trip(0, trip).resource_path, main_street)


func test_trip_identity_uses_campaign_history_and_survives_old_save_data() -> void:
	var run := _draft_team()
	var easy_index := TravelScenePool.trip_index(run, Stop.EASY)
	assert_eq(easy_index, 0)
	assert_eq(run.record_result(0, 90, 70), OK)
	var checkpoint := run.to_dictionary()
	checkpoint["version"] = 9
	var restored := CampaignRun.new()
	assert_eq(restored.from_dictionary(checkpoint), OK)
	var pool := TravelScenePool.load_default()
	var camp_index := TravelScenePool.trip_index(run, Stop.CAMP)
	var restored_index := TravelScenePool.trip_index(restored, Stop.CAMP)
	assert_eq(camp_index, easy_index + 1)
	assert_eq(restored_index, camp_index)
	assert_eq(restored.seed, run.seed)
	assert_same(pool.scene_for_trip(restored.seed, restored_index), pool.scene_for_trip(run.seed, camp_index))
	assert_eq(TravelScenePool.trip_index(restored, Stop.HARD), camp_index + 1)
	var tournament_index := TravelScenePool.trip_index(restored, Stop.TOURNAMENT)
	assert_eq(tournament_index, camp_index + 2)
	restored.act_index = 1
	assert_eq(TravelScenePool.trip_index(restored, Stop.TRYOUTS), tournament_index + 1)
	restored.tryouts_completed_acts.append(1)
	assert_eq(TravelScenePool.trip_index(restored, Stop.EASY), tournament_index + 2)
