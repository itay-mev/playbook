extends GutTest

const BracketScene := preload("res://scenes/campaign_bracket.tscn")
const MatchScene := preload("res://scenes/full_court_match.tscn")


func _pool(ids: Array[StringName]) -> ArenaPool:
	var pool := ArenaPool.new()
	for id in ids:
		var venue := ArenaVenue.new()
		venue.id = id
		pool.venues.append(venue)
	return pool


func test_rotation_is_stable_and_skips_immediate_repeats() -> void:
	var first := _pool([&"first", &"second", &"third"])
	var reloaded := _pool([&"first", &"second", &"third"])
	var observed: Array[StringName] = []
	for seed in [-8, 0, 31, 4242]:
		var previous := &""
		for stop in 9:
			var current := first.venue_for_stop(seed, stop).id
			assert_eq(current, reloaded.venue_for_stop(seed, stop).id)
			assert_ne(current, previous)
			previous = current
			if current not in observed:
				observed.append(current)
	assert_eq(observed.size(), 3)


func test_one_venue_and_unusable_entries_fall_back_safely() -> void:
	var pool := _pool([&""])
	pool.venues.append(null)
	assert_eq(pool.venue_for_stop(42, 4).id, ArenaPool.DEFAULT_VENUE_ID)
	pool.venues.append_array(_pool([&"only", &"only"]).venues)
	for stop in 9:
		assert_eq(pool.venue_for_stop(42, stop).id, &"only")
	assert_eq(ArenaPool.load_default().venue_for_stop(42, 4).id, ArenaPool.DEFAULT_VENUE_ID)


func test_lead_ins_and_each_tournament_occupy_chronological_stops() -> void:
	var run := CampaignRun.new(null, 420)
	run.begin_new_campaign()
	run.arena_pool = _pool([&"first", &"second", &"third"])
	var previous := &""
	for act in CampaignRun.ACT_COUNT:
		run.act_index = act
		for phase in ["easy", "hard", "bracket"]:
			run.match_phase = phase
			var venue := run.current_venue().id
			assert_ne(venue, previous)
			previous = venue
			for round_index in CampaignRun.ROUND_COUNT:
				run.current_round = round_index
				assert_eq(run.current_venue().id, venue)


func test_tournament_venue_survives_save_round_trip_and_matches_bracket() -> void:
	var run := CampaignRun.new(null, 420)
	run.begin_new_campaign()
	while run.draft_pick_index < run.draft_candidates.size():
		assert_eq(run.choose_draft_candidate(0), OK)
	run.match_phase = "bracket"
	run.arena_pool = _pool([&"first", &"second", &"third"])
	var before := run.current_venue().id
	assert_eq(run.record_result(0, 60, 50), OK)

	var restored := CampaignRun.new(null, 10)
	restored.arena_pool = _pool([&"first", &"second", &"third"])
	assert_eq(restored.from_dictionary(JSON.parse_string(JSON.stringify(run.to_dictionary()))), OK)
	assert_eq(restored.current_round, 1)
	assert_eq(restored.current_venue().id, before)

	var bracket := BracketScene.instantiate()
	bracket.run = restored
	add_child_autofree(bracket)
	assert_eq(bracket._arena.venue.id, before)

	var match_view := MatchScene.instantiate()
	match_view.campaign = restored
	match_view.campaign_mode = true
	match_view.campaign_match_seed = restored.encounter_seed()
	add_child_autofree(match_view)
	assert_eq(match_view._arena.venue.id, before)


func test_legacy_bracket_loads_and_uses_builtin_venue() -> void:
	var run := CampaignRun.new(null, 420)
	run.begin_draft()
	while run.draft_pick_index < run.draft_candidates.size():
		assert_eq(run.choose_draft_candidate(0), OK)
	var legacy_data := run.to_dictionary()
	legacy_data.version = 1
	for removed in ["bracket_teams", "results", "current_round", "eliminated", "champion",
			"off_path_results"]:
		legacy_data.erase(removed)
	var legacy := CampaignRun.new(null, 1)
	assert_eq(legacy.from_dictionary(legacy_data), OK)
	assert_eq(legacy.current_venue().id, ArenaPool.DEFAULT_VENUE_ID)


func test_missing_and_wrong_size_overrides_use_shared_art() -> void:
	var arena := FullCourtArena.new()
	autofree(arena)
	var venue := ArenaVenue.new()
	venue.id = &"partial"
	venue.stands = "res://assets/sprites/court/missing.png"
	venue.floor = "res://assets/sprites/court/hoops.png"
	venue.markings = "res://assets/sprites/court/apron.png"
	arena.set_venue(venue)
	assert_eq(arena._stands.resource_path, "res://assets/sprites/court/stands.png")
	assert_eq(arena._floor_art.resource_path, "res://assets/sprites/court/floor.png")
	assert_eq(arena._hoops.resource_path, "res://assets/sprites/court/hoops.png")
	assert_eq(arena._markings.resource_path, venue.markings)


func test_different_art_pools_leave_match_rng_unchanged() -> void:
	var run := CampaignRun.new(null, 823)
	run.begin_new_campaign()
	var first := MatchScene.instantiate()
	first.campaign = run
	first.campaign_mode = true
	first.campaign_match_seed = run.encounter_seed()
	add_child_autofree(first)
	var first_state: int = first.game._rng.state
	var first_exhaustion_state: int = first.game._exhaustion_rng.state

	run.arena_pool = _pool([&"first", &"second"])
	var second := MatchScene.instantiate()
	second.campaign = run
	second.campaign_mode = true
	second.campaign_match_seed = run.encounter_seed()
	add_child_autofree(second)
	assert_ne(first._arena.venue.id, second._arena.venue.id)
	assert_eq(second.game._rng.state, first_state)
	assert_eq(second.game._exhaustion_rng.state, first_exhaustion_state)
