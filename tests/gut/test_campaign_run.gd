extends GutTest

const Run := preload("res://scripts/campaign_run.gd")
const PlayerStats := preload("res://scripts/player_stats.gd")
const Appearances := preload("res://scripts/starter_appearances.gd")
const DraftScript := preload("res://scenes/campaign_draft.gd")
const TradeOfferView := preload("res://scripts/presentation/campaign_trade_offer.gd")
const TryoutsView := preload("res://scripts/presentation/campaign_tryouts.gd")
const Skill := preload("res://scripts/player_skill.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const DraftScreen := preload("res://scenes/campaign_draft.tscn")
const BracketScreen := preload("res://scenes/campaign_bracket.tscn")
const MatchScene := preload("res://scenes/full_court_match.tscn")
const HomeScene := preload("res://scenes/home.tscn")
const HomeScript := preload("res://scripts/home.gd")

var _save_directory := ""


func before_each() -> void:
	_save_directory = "user://gut_campaign_%d" % Time.get_ticks_usec()


func after_each() -> void:
	for slot: int in Run.SLOT_COUNT:
		var path := ProjectSettings.globalize_path("%s/slot_%d.json" % [_save_directory, slot + 1])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var directory := ProjectSettings.globalize_path(_save_directory)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)


func test_seed_repeats_randomized_position_order_candidates_and_looks() -> void:
	var first := Run.new(null, 92341)
	var second := Run.new(null, 92341)
	var first_draft := first.make_draft()
	var second_draft := second.make_draft()
	assert_eq(first_draft, second_draft)
	assert_eq(first_draft.size(), 7)
	var positions: Array[int] = []
	for pick: int in 5:
		positions.append(first_draft[pick].position)
	positions.sort()
	assert_eq(positions, [0, 1, 2, 3, 4])
	var iq_values: Dictionary = {}
	for pick: Dictionary in first_draft:
		assert_eq(pick.candidates.size(), 2)
		for candidate: Dictionary in pick.candidates:
			assert_eq(candidate.stats.size(), PlayerStats.Stat.size())
			iq_values[candidate.stats[str(PlayerStats.Stat.GAME_IQ)]] = true
			assert_true(candidate.stats.has(str(PlayerStats.Stat.AGGRESSION)))
			assert_eq(candidate.ability_index, candidate.position)
			assert_true(candidate.appearance.has("shoes"))
			assert_eq(candidate.traits.size(), 1)
			assert_true(TraitRules.find_trait(StringName(candidate.traits[0])) != null)
	assert_gt(iq_values.size(), 1)
	assert_eq(DraftScript.STAT_LABELS.size(), 19)
	assert_eq(DraftScript.STAT_SHORT_LABELS.size(), 19)
	assert_eq(DraftScript.STAT_LABELS[PlayerStats.Stat.AGGRESSION], "Aggression")
	assert_eq(DraftScript.STAT_GROUPS, PlayerStats.STAT_GROUPS)


func test_coach_offers_are_three_seeded_distinct_choices_and_developer_expands_bench_draft() -> void:
	var first := Coaches.offers(9321)
	var second := Coaches.offers(9321)
	assert_eq(first, second)
	assert_eq(first.size(), 3)
	var ids: Dictionary = {}
	for coach: Dictionary in first:
		ids[coach.id] = true
		assert_false(coach.description.is_empty())
	assert_eq(ids.size(), 3)
	assert_eq(Coaches.all_coaches().size(), 8)

	var run := Run.new(null, 9321)
	run.coach_id = Coaches.DEVELOPER
	run.begin_draft()
	assert_eq(run.draft_candidates[0].candidates.size(), 3)
	for pick: int in 5:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.draft_candidates[5].candidates.size(), 3)
	assert_eq(run.choose_draft_candidate(2), OK)


func test_seeded_draft_offers_unique_first_and_full_names() -> void:
	assert_gte(Run.FIRST_NAMES.size(), 64, "The first-name catalog has at least 64 entries")
	assert_gte(Run.LAST_NAMES.size(), 64, "The last-name catalog has at least 64 entries")
	assert_eq(Run.FIRST_NAMES.size() * Run.LAST_NAMES.size(), 4096,
		"The documented catalogs provide 4,096 possible full names")
	var draft := Run.new(null, 118).make_draft()
	var first_names: Dictionary = {}
	var full_names: Dictionary = {}
	for pick: Dictionary in draft:
		for candidate: Dictionary in pick.candidates:
			var full_name := str(candidate.display_name)
			var first_name := full_name.get_slice(" ", 0)
			assert_false(first_names.has(first_name), "Draft first names are unique: " + first_name)
			assert_false(full_names.has(full_name), "Draft full names are unique: " + full_name)
			first_names[first_name] = true
			full_names[full_name] = true
	assert_eq(full_names.size(), 14, "The whole seven-pick offer pool is checked")


func test_legacy_stat_data_defaults_new_aggression_to_neutral() -> void:
	var run := Run.new(null, 1)
	var legacy_stats := run._stats_from_data({"17": 84})
	assert_eq(legacy_stats.stamina, 84)
	assert_eq(legacy_stats.aggression, PlayerStats.NEUTRAL)


func test_pre_iq_slot_and_repeated_draft_preserve_the_entire_campaign() -> void:
	# Captured with cd4194e before Game IQ. Recreate its choices to detect shifted draws.
	var loaded := Run.new(null, 1)
	loaded.save_directory = "res://tests/fixtures/pre_iq"
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		loaded.save_directory + "/slot_1.json"))
	assert_eq(loaded.load_from_slot(0), OK)
	for player: Player in loaded.roster + loaded.bench:
		assert_eq(player.stat_value(PlayerStats.Stat.GAME_IQ), PlayerStats.NEUTRAL)

	var replay := Run.new(null, 4371)
	replay.coach_id = Coaches.FILM_ROOM
	replay.begin_new_campaign()
	for pick: int in 7:
		assert_eq(replay.choose_draft_candidate(pick % 2), OK)
	assert_eq(replay.record_result(0, 61, 65), OK)
	for run: CampaignRun in [loaded, replay]:
		assert_eq(run.next_act_stop(), Run.ActStop.HARD)
		var snapshot := run.to_dictionary()
		for data: Dictionary in snapshot.roster + snapshot.bench:
			assert_true(data.stats.erase(str(PlayerStats.Stat.GAME_IQ)))
		assert_eq(JSON.parse_string(JSON.stringify(snapshot)), original)


func test_specialty_nudges_related_attributes_without_material_power_gain() -> void:
	for specialty_index: int in Run.SPECIALTY_GROUPS.size():
		var stats := PlayerStats.new()
		var before_total := _stat_total(stats)
		var boosted: Array = Run.SPECIALTY_GROUPS[specialty_index]
		var run := Run.new(null, specialty_index + 1)
		run._apply_specialty(stats, specialty_index)
		assert_eq(_stat_total(stats) - before_total, 0,
			"An unclamped specialty redistributes rather than adds sheet power")
		assert_eq(stats.game_iq, PlayerStats.NEUTRAL)
		for stat: int in PlayerStats.LIVE_STAT_COUNT:
			var expected := 55 if boosted.has(stat) else (50 if stat == PlayerStats.Stat.AGGRESSION else 49)
			assert_eq(stats.value_of(stat), expected)
		var near_ceiling := PlayerStats.new()
		for stat: int in PlayerStats.Stat.values():
			near_ceiling.set_value(stat, 94)
		var total_before_ceiling_roll := _stat_total(near_ceiling)
		run._apply_specialty(near_ceiling, specialty_index)
		assert_lte(abs(_stat_total(near_ceiling) - total_before_ceiling_roll), 15,
			"Clamping caps specialty power drift at the total three-stat boost")


func test_generation_is_seeded_and_independent_of_previous_selections() -> void:
	var run := Run.new(null, 29514)
	var original := run.make_draft()
	run.begin_draft()
	for _pick: int in 3:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.make_draft(), original,
		"Selection history cannot bias a fresh deterministic pair of rolls")
	var repeated := Run.new(null, 29514).make_draft()
	assert_eq(repeated, original)
	var starter_positions: Array[int] = []
	for pick: int in 5:
		starter_positions.append(original[pick].position)
	starter_positions.sort()
	assert_eq(starter_positions, [0, 1, 2, 3, 4])
	for pick: int in range(5, 7):
		for candidate: Dictionary in original[pick].candidates:
			assert_true(candidate.position in Run.POSITIONS,
				"Each bench position is independently rolled from the full position pool")


func test_draft_saves_full_roster_bench_appearances_and_seed_for_reload() -> void:
	var run := Run.new(null, 4371)
	run.coach_id = Coaches.FILM_ROOM
	run.save_directory = _save_directory
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.roster.size(), 5)
	assert_eq(run.bench.size(), 2)
	assert_eq(run.roster[0].stats.value_of(PlayerStats.Stat.STAMINA) >= 35, true)
	var players := run.roster + run.bench
	for index: int in players.size():
		players[index].stats.game_iq = 12 + index * 10
	assert_eq(run.save_to_slot(0), OK)
	assert_eq(run.save_to_slot(0), ERR_ALREADY_EXISTS)
	var restored := Run.new(null, 1)
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_eq(restored.seed, run.seed)
	assert_eq(restored.coach_id, Coaches.FILM_ROOM)
	assert_eq(restored.roster.size(), 5)
	assert_eq(restored.bench.size(), 2)
	assert_eq(restored.to_dictionary(), run.to_dictionary())
	var restored_players := restored.roster + restored.bench
	for index: int in restored_players.size():
		assert_eq(restored_players[index].stat_value(PlayerStats.Stat.GAME_IQ), 12 + index * 10)
	for player: Player in restored.roster + restored.bench:
		assert_eq(player.traits.size(), 1)
		assert_ne(player.trait_copy(), "")
	var ability_names := ["floor_general", "sharpshooter", "lockdown", "glass_cleaner", "rim_protector"]
	assert_eq(restored.roster[0].ability.get_script().resource_path,
		"res://scripts/abilities/%s.gd" % ability_names[int(restored.roster[0].position)])
	var previous_name: String = restored.roster[0].display_name
	restored.roster[0].display_name = "Replacement Draft"
	assert_eq(restored.save_to_slot(0, true), OK)
	var overwritten := Run.new(null, 1)
	overwritten.save_directory = _save_directory
	assert_eq(overwritten.load_from_slot(0), OK)
	assert_eq(overwritten.roster[0].display_name, "Replacement Draft")
	assert_ne(overwritten.roster[0].display_name, previous_name)


func test_legacy_campaign_save_without_trait_ids_loads_players_without_traits() -> void:
	var run := Run.new(null, 7612)
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	var legacy_data := run.to_dictionary()
	legacy_data.erase("coach_id")
	legacy_data.version = 2
	for player_data: Dictionary in legacy_data.roster + legacy_data.bench:
		player_data.erase("traits")
	var restored := Run.new(null, 1)
	assert_eq(restored.from_dictionary(legacy_data), OK)
	for player: Player in restored.roster + restored.bench:
		assert_true(player.traits.is_empty())
	assert_eq(restored.coach_id, Coaches.NONE)


func _stat_total(stats: PlayerStats) -> int:
	var total := 0
	for stat: int in PlayerStats.Stat.values():
		total += stats.value_of(stat)
	return total


func test_campaign_slot_screen_has_three_independent_slots_and_draft_choices() -> void:
	var screen = DraftScreen.instantiate()
	screen.save_directory = _save_directory
	add_child_autofree(screen)
	assert_eq(screen._slot_screen.get_child_count(), Run.SLOT_COUNT)
	screen._request_new_slot(0)
	assert_true(screen._coach_screen.visible)
	var coach_cards: HBoxContainer = screen._coach_screen.get_child(2)
	assert_eq(coach_cards.get_child_count(), 3)
	var selected_coach_id := str(Coaches.offers(screen._run.seed)[0].id)
	var selected_card: PanelContainer = coach_cards.get_child(0)
	var choose: Button = selected_card.find_child("ChooseCoach", true, false)
	choose.pressed.emit()
	assert_eq(screen._run.coach_id, selected_coach_id)
	assert_true(screen._draft_screen.visible)
	assert_eq(screen._run.draft_candidates.size(), 7)
	assert_eq(screen._candidate_buttons.size(), 3)
	var option_count := 3 if selected_coach_id == Coaches.DEVELOPER else 2
	assert_eq(screen._run.draft_candidates[0].candidates.size(), option_count)
	assert_eq(screen._candidate_columns[2].visible, option_count == 3)
	for _pick: int in 5:
		screen._choose(0)
	assert_eq(screen._run.draft_candidates[5].candidates.size(), option_count)
	assert_eq(screen._candidate_columns[2].visible, option_count == 3)
	screen._choose(option_count - 1)
	screen._choose(0)
	assert_true(FileAccess.file_exists(ProjectSettings.globalize_path("%s/slot_1.json" % _save_directory)))
	assert_eq(screen._run.roster.size(), 5)
	assert_eq(screen._run.bench.size(), 2)
	assert_eq(screen._run.roster[0].position, Player.Position.PG)
	var saved_before := Run.new(null, 1)
	saved_before.save_directory = _save_directory
	assert_eq(saved_before.load_from_slot(0), OK)
	screen._request_new_slot(0)
	assert_eq(screen._pending_overwrite, 0)
	screen._cancel_overwrite()
	var saved_after := Run.new(null, 1)
	saved_after.save_directory = _save_directory
	assert_eq(saved_after.load_from_slot(0), OK)
	assert_eq(saved_after.to_dictionary(), saved_before.to_dictionary())


func test_draft_cards_fit_and_accept_pointer_and_keyboard_input_at_supported_sizes() -> void:
	for viewport_size: Vector2i in [Vector2i(960, 540), Vector2i(1152, 648)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var screen = DraftScreen.instantiate()
		screen.save_directory = _save_directory
		viewport.add_child(screen)
		screen._start_new_slot(0)
		await wait_process_frames(3)
		var coach_cards: HBoxContainer = screen._coach_screen.get_child(2)
		assert_eq(coach_cards.get_child_count(), 3)
		var first_coach_button: Button = coach_cards.get_child(0).find_child("ChooseCoach", true, false)
		assert_false(first_coach_button.has_focus(), "Coach offers arrive without a preselected button")
		for card: PanelContainer in coach_cards.get_children():
			assert_true(viewport.get_visible_rect().encloses(card.get_global_rect()),
				"Coach offer should fit at %s" % viewport_size)
		screen._choose_coach(Coaches.DEVELOPER)
		screen._run.draft_candidates[0].candidates[0].skills = [
			{"id": Skill.SkillId.SNIPER, "plus": true},
			{"id": Skill.SkillId.RELOCATOR, "plus": false},
		]
		screen._run.draft_candidates[0].candidates[0].traits = ["iron_man"]
		screen._show_pick()
		await wait_process_frames(3)
		for button_index: int in screen._candidate_buttons.size():
			var button: Button = screen._candidate_buttons[button_index]
			var bounds := button.get_global_rect()
			assert_true(viewport.get_visible_rect().encloses(bounds),
				"Draft choice %s should fit in %s at %s" % [bounds, viewport_size, viewport_size])
			var parts: Dictionary = screen._candidate_card_parts[button_index]
			assert_true(parts.overall.visible)
			assert_true(parts.grid.visible, "All attributes stay visible below the candidate")
			assert_true(button.get_global_rect().encloses(parts.specials.get_global_rect()),
				"Available specials fit on the card at %s" % viewport_size)
			var candidate: Dictionary = screen._run.draft_candidates[0].candidates[button_index]
			assert_eq(parts.overall.text, "OVERALL  %d" % PlayerStats.overall_for(screen._run._player_from_data(candidate)))
			assert_true(parts.headshot.sprite._inks.has("s"), "Each card configures a rendered player face")
			var candidate_appearance := StarterAppearances.new()
			candidate_appearance.set_id(0, "skin", str(candidate.appearance.skin))
			assert_eq(parts.headshot.sprite._inks["s"],
				Color(candidate_appearance.catalog.value("skin", candidate.appearance.skin)[0]),
				"The headshot uses this generated candidate's face appearance")
			assert_eq(parts.details.text, "%s  ·  %s" % [DraftScript.POSITIONS[
				int(candidate.position)], DraftScript.ABILITIES[int(candidate.position)]])
			if button_index == 0:
				assert_eq(parts.specials.text, "Specials: Workhorse")
				assert_false(parts.specials.text.contains("not available yet"))
			var skill_box: VBoxContainer = screen._candidate_card_parts[button_index].skills
			assert_true(button.get_global_rect().encloses(skill_box.get_global_rect()),
				"Skills fit in the player card at %s" % viewport_size)
			if button_index == 0:
				assert_eq(skill_box.get_child_count(), 2)
				var sniper_row := skill_box.get_child(0) as HBoxContainer
				var skill_mark := sniper_row.get_child(0) as TextureRect
				var atlas := skill_mark.texture as AtlasTexture
				assert_eq(atlas.region, Rect2(0, 14, 20, 14), "Sniper+ uses the ink plus tile")
				var skill_label := sniper_row.get_child(1) as Label
				assert_eq(skill_label.text, "Sniper+")
				assert_eq(skill_label.text.count("+"), 1,
					"Plus skills show their upgrade exactly once")
				assert_false(skill_label.text.contains(Skill.CATALOG[Skill.SkillId.SNIPER].copy),
					"Draft-card skills stay concise; details belong in the full breakdown")
				for skill_row: HBoxContainer in skill_box.get_children():
					assert_true(button.get_global_rect().encloses(skill_row.get_global_rect()),
						"Every skill label and its text fit inside the card at %s" % viewport_size)
			var stat_labels: Array = screen._candidate_card_parts[button_index].stats
			assert_eq(stat_labels.size(), 19, "Each card exposes all 19 attribute values")
			for stat_label: Label in stat_labels:
				assert_true(stat_label.text.get_slice(" ",
					stat_label.text.get_slice_count(" ") - 1).is_valid_int(),
					"Stat value should be available as an integer: %s" % stat_label.text)
			assert_true(parts.attribute_content.get_parent().get_parent().name == "AttributeBox")
			var attribute_box := parts.attribute_content.get_parent().get_parent() as Control
			assert_true(viewport.get_visible_rect().encloses(attribute_box.get_global_rect()),
				"All 19 attributes fit below each candidate at %s" % viewport_size)
			for stat_label: Label in parts.stats:
				assert_true(stat_label.visible)
		assert_false(screen._candidate_buttons[0].has_focus(),
			"Draft candidates arrive without a preselected player")
		assert_eq(screen._status.text, "", "Draft screen has no choose-player prompt")
		assert_false(screen._checkpoint_title.visible, "Draft picks have no heading.")
		assert_false(screen._draft_screen.get_children().any(func(child: Node) -> bool:
			return child is Button and child.text == "Cancel draft"))
		assert_eq(screen.theme.default_font, PlaybookTheme.DISPLAY_FONT)
		await wait_process_frames(2)
		var chosen: Button = screen._candidate_buttons[1]
		var point := chosen.get_global_rect().get_center()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = point
		viewport.push_input(click)
		click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = false
		click.position = point
		viewport.push_input(click)
		await wait_process_frames(2)
		assert_eq(screen._run.draft_pick_index, 1, "A pointer click advances one pick")
		assert_false(screen._candidate_buttons[1].has_focus(),
			"The clicked player is not carried forward as a selection")
		var next_option_count: int = screen._run.draft_candidates[1].candidates.size()
		for column_index: int in screen._candidate_columns.size():
			assert_eq(screen._candidate_columns[column_index].visible, column_index < next_option_count,
				"Unused candidate columns hide their attribute boxes")
		var keyboard_choice: Button = screen._candidate_buttons[0]
		keyboard_choice.grab_focus()
		var accept := InputEventKey.new()
		accept.keycode = KEY_ENTER
		accept.pressed = true
		viewport.push_input(accept)
		accept = InputEventKey.new()
		accept.keycode = KEY_ENTER
		viewport.push_input(accept)
		await wait_process_frames(2)
		assert_eq(screen._run.draft_pick_index, 2, "Focused choice accepts keyboard input")


func test_campaign_advances_four_wins_and_resolves_off_path_matchups_deterministically() -> void:
	var run := Run.new(null, 9917)
	run.begin_draft()
	for round_index: int in Run.ROUND_COUNT:
		assert_true(run.can_launch(round_index))
		assert_eq(run.encounter_seed(round_index), run.encounter_seed(round_index))
		assert_eq(run.record_result(round_index, 75 + round_index, 60), OK)
		assert_eq(run.results.size(), round_index + 1)
		if round_index < 3:
			assert_false(run.off_path_match(round_index, 1).is_empty())
			assert_true(run.can_launch(round_index + 1))
	assert_true(run.champion)
	assert_false(run.has_free_agent_offer())
	assert_false(run.can_launch(3))
	assert_eq(run.results.size(), 4)
	assert_eq(run.results[3].round, 3)


func test_loss_tie_duplicate_and_locked_encounters_do_not_advance() -> void:
	var run := Run.new(null, 337)
	run.begin_draft()
	assert_eq(run.record_result(1, 80, 70), ERR_INVALID_PARAMETER)
	assert_eq(run.record_result(0, 70, 70), ERR_INVALID_PARAMETER)
	assert_eq(run.current_round, 0)
	assert_true(run.results.is_empty())
	assert_eq(run.record_result(0, 60, 72), OK)
	assert_true(run.eliminated)
	assert_false(run.has_free_agent_offer())
	assert_false(run.can_launch(0))
	assert_eq(run.record_result(0, 80, 70), ERR_INVALID_PARAMETER)
	var bracket = BracketScreen.instantiate()
	bracket.run = run
	add_child_autofree(bracket)
	assert_eq(bracket._title.text, "ACT 1 · ROUND 1")
	var winner := Run.new(null, 338)
	winner.begin_draft()
	assert_eq(winner.record_result(0, 80, 70), OK)
	assert_eq(winner.record_result(0, 80, 70), ERR_INVALID_PARAMETER)
	assert_eq(winner.current_round, 1)


func test_campaign_progress_reload_and_legacy_roster_save_compatibility() -> void:
	var run := Run.new(null, 4481)
	run.save_directory = _save_directory
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.save_to_slot(0), OK)
	assert_eq(run.record_result(0, 77, 69), OK)
	assert_eq(run.save_to_slot(0, true), OK)
	var restored := Run.new(null, 1)
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_eq(restored.slot_index, 0)
	assert_eq(restored.current_round, 1)
	assert_eq(restored.results.size(), run.results.size())
	assert_eq(restored.results[0].opponent, run.results[0].opponent)
	assert_eq(int(restored.results[0].player_score), int(run.results[0].player_score))
	assert_eq(restored.off_path_match(0, 1).winner, run.off_path_match(0, 1).winner)
	assert_eq(int(restored.off_path_match(0, 1).home_score), int(run.off_path_match(0, 1).home_score))
	assert_eq(restored.encounter_opponent_name(), run.encounter_opponent_name())
	var legacy_data: Dictionary = restored.to_dictionary().duplicate(true)
	legacy_data.version = 1
	legacy_data.erase("bracket_teams")
	legacy_data.erase("results")
	legacy_data.erase("current_round")
	legacy_data.erase("eliminated")
	legacy_data.erase("champion")
	legacy_data.erase("off_path_results")
	var legacy := Run.new(null, 1)
	assert_eq(legacy.from_dictionary(legacy_data), OK)
	assert_eq(legacy.current_round, 0)
	assert_true(legacy.can_launch(0))
	assert_eq(legacy.match_start_exhaustion(), {}, "Legacy saves start the next tournament fresh.")


func test_tournament_exhaustion_roundtrips_through_result_wiring_and_substitutions() -> void:
	var run := _saved_drafted_campaign()
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	var game: GameState = match_view.game
	var starter: Player = run.roster[0]
	var reserve: Player = run.bench[0]
	game.set_player_exhaustion_value(starter, 4.375)
	game.set_player_exhaustion_value(reserve, 2.625)
	game.add_team_heat(GameState.Side.PLAYER)
	game.add_team_heat(GameState.Side.OPPONENT, 2)
	assert_eq(game.get_team_heat(), 1)
	assert_eq(game.get_team_heat(GameState.Side.OPPONENT), 2)
	assert_true(game.exchange_roster_players(0, 0))
	match_view.campaign_result.emit(72, 65)
	assert_almost_eq(float(run.tournament_exhaustion[String(starter.id)]), 4.375, 0.0001)
	assert_almost_eq(float(run.tournament_exhaustion[String(reserve.id)]), 2.625, 0.0001)

	var restored := Run.new(null, 1)
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_almost_eq(float(restored.match_start_exhaustion()[String(starter.id)]), 4.375, 0.0001)
	assert_almost_eq(float(restored.match_start_exhaustion()[String(reserve.id)]), 2.625, 0.0001)
	app.campaign = restored
	app._campaign_slot = 0
	app._launch_campaign_match(1)
	match_view = app.get("_active_content")
	game = match_view.game
	var restored_starter := restored.roster[0]
	var restored_reserve := restored.bench[0]
	assert_eq(game.get_team_heat(), 0, "Team heat starts at base in the next match.")
	assert_eq(game.get_team_heat(GameState.Side.OPPONENT), 0)
	assert_almost_eq(game.get_player_exhaustion_value(restored_starter), 4.375, 0.0001)
	assert_almost_eq(game.get_player_exhaustion_value(restored_reserve), 2.625, 0.0001)

	var legacy_data: Dictionary = restored.to_dictionary().duplicate(true)
	legacy_data.version = 8
	legacy_data.erase("tournament_exhaustion")
	var legacy := Run.new(null, 2)
	assert_eq(legacy.from_dictionary(legacy_data), OK)
	assert_eq(legacy.match_start_exhaustion(), {})
	legacy.tournament_exhaustion[String(legacy.roster[0].id)] = 3.5
	var stale_snapshot := {String(legacy.roster[0].id): 99.0}
	assert_eq(legacy.record_result(legacy.current_round, 70, 65, stale_snapshot), OK)
	assert_eq(legacy.record_result(legacy.current_round - 1, 80, 60, {String(legacy.roster[0].id): 0.0}), ERR_INVALID_PARAMETER)
	assert_almost_eq(float(legacy.match_start_exhaustion()[String(legacy.roster[0].id)]), 99.0, 0.0001)


func test_tournament_exhaustion_resets_at_lead_in_elimination_and_tournament_end() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tournament_exhaustion[String(run.roster[0].id)] = 6.5
	assert_eq(run.record_result(0, 55, 65), OK)
	assert_eq(run.tournament_exhaustion, {}, "Lead-in results begin the tournament fresh.")
	assert_eq(run.record_result(0, 70, 65), OK)
	assert_eq(run.tournament_exhaustion, {}, "The hard lead-in also starts fresh.")
	if run.has_between_match_event():
		assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.record_result(0, 70, 65, {String(run.roster[0].id): 3.25}), OK)
	assert_almost_eq(float(run.match_start_exhaustion()[String(run.roster[0].id)]), 3.25, 0.0001)
	assert_eq(run.record_result(1, 55, 65, {String(run.roster[0].id): 7.25}), OK)
	assert_true(run.eliminated)
	assert_eq(run.tournament_exhaustion, {}, "Elimination clears the tournament fatigue record.")

	var champion := Run.new(null, 994)
	champion.begin_draft()
	champion.orchestrated_campaign = true
	champion.act_index = Run.ACT_COUNT - 1
	champion.current_round = Run.ROUND_COUNT - 1
	champion.tournament_exhaustion["test_player"] = 7.5
	assert_eq(champion.record_result(Run.ROUND_COUNT - 1, 80, 60), OK)
	assert_true(champion.champion)
	assert_eq(champion.tournament_exhaustion, {}, "Winning the final clears the tournament fatigue record.")


func test_stale_exhaustion_is_discarded_outside_active_bracket_rounds() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	var player_id := String(run.roster[0].id)
	var stale_exhaustion := {player_id: 6.5}

	for checkpoint: Dictionary in [
		{"match_phase": "easy", "current_round": 0},
		{"match_phase": "hard", "current_round": 0},
		{"match_phase": "bracket", "current_round": 0},
		{"match_phase": "bracket", "current_round": 1, "eliminated": true},
		{"match_phase": "bracket", "current_round": Run.ROUND_COUNT, "champion": true},
	]:
		var saved := run.to_dictionary()
		saved.merge(checkpoint, true)
		saved["tournament_exhaustion"] = stale_exhaustion.duplicate()
		var restored := Run.new(null, 2)
		assert_eq(restored.from_dictionary(saved), OK, "Resume checkpoint %s." % checkpoint)
		assert_eq(restored.match_start_exhaustion(), {}, "Start fresh at %s." % checkpoint)
		assert_eq(restored.tournament_exhaustion, {}, "Discard stale exhaustion at %s." % checkpoint)
		assert_eq(restored.to_dictionary()["tournament_exhaustion"], {},
			"Save a clean checkpoint at %s." % checkpoint)


func test_training_camp_individual_focus_is_saved_as_one_choice() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	assert_eq(run.record_result(0, 80, 60), OK)
	if run.has_between_match_event():
		assert_false(run.has_training_camp(), "The lead-in reward comes first.")
		assert_eq(run.skip_between_match_event(), OK)
	assert_true(run.has_training_camp())
	var player: Player = run.bench[0]
	var player_id := String(player.id)
	var attribute := PlayerStats.Stat.THREE_POINT_SHOT
	var before := player.stat_value(attribute)
	var iq := player.stats.game_iq
	assert_eq(run.resolve_training_camp(Run.CampChoice.STAT, player_id, PlayerStats.Stat.GAME_IQ),
		ERR_INVALID_PARAMETER)
	assert_eq(run.resolve_training_camp(Run.CampChoice.STAT, player_id, attribute), OK)
	assert_eq(player.stat_value(attribute), mini(99, before + 3))
	assert_false(run.has_training_camp())
	assert_eq(run.resolve_training_camp(Run.CampChoice.TEAM_DRILL), ERR_UNAVAILABLE)

	var restored := Run.new(null, 2)
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_false(restored.has_training_camp())
	assert_eq(restored.bench[0].stat_value(attribute), mini(99, before + 3))
	assert_eq(restored.bench[0].stats.game_iq, iq)


func test_training_camp_boosts_one_category_and_never_exceeds_99() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	assert_eq(run.record_result(0, 80, 60), OK)
	if run.has_between_match_event():
		assert_eq(run.skip_between_match_event(), OK)
	var player: Player = run.roster[0]
	var player_id := String(player.id)
	player.stats.set_value(PlayerStats.Stat.CLOSE_SHOT, 99)
	var shot := player.stat_value(PlayerStats.Stat.THREE_POINT_SHOT)
	var passing := player.stat_value(PlayerStats.Stat.PASS_ACCURACY)
	assert_eq(run.resolve_training_camp(Run.CampChoice.CATEGORY, player_id, -1), ERR_INVALID_PARAMETER)
	assert_true(run.has_training_camp())
	assert_eq(run.resolve_training_camp(Run.CampChoice.CATEGORY, player_id, 0), OK)
	assert_eq(player.stat_value(PlayerStats.Stat.CLOSE_SHOT), 99)
	assert_eq(player.stat_value(PlayerStats.Stat.THREE_POINT_SHOT), mini(99, shot + 1))
	assert_eq(player.stat_value(PlayerStats.Stat.PASS_ACCURACY), passing)


func test_drill_survives_reload_and_only_seeds_the_hard_lead_in() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var easy_match = app.get("_active_content")
	var easy_game: GameState = easy_match.game
	easy_game.add_team_heat(GameState.Side.PLAYER, 2)
	easy_game.set_player_exhaustion_value(run.roster[0], 4.25)
	easy_match.campaign_result.emit(80, 60)
	assert_eq(run.resolve_lead_in_reward(), OK)
	if run.has_between_match_event():
		assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.resolve_training_camp(Run.CampChoice.TEAM_DRILL), OK)

	var restored := Run.new(null, 2)
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_eq(restored.training_camp_heat_stage(), 1)
	app._on_campaign_ready(restored)
	app._launch_campaign_match(0)
	var hard_match = app.get("_active_content")
	assert_eq(hard_match.game.get_team_heat(), 1)
	assert_eq(hard_match.game.get_team_heat(GameState.Side.OPPONENT), 0)
	var hard_game: GameState = hard_match.game
	assert_almost_eq(hard_game.get_player_exhaustion_value(restored.roster[0]), 0.0, 0.0001)
	hard_game.add_team_heat(GameState.Side.PLAYER, 2)
	hard_game.set_player_exhaustion_value(restored.roster[0], 6.25)
	hard_game.set_player_exhaustion_value(restored.bench[0], 3.5)
	hard_match.campaign_result.emit(55, 60)
	assert_eq(restored.training_camp_heat_stage(), 0)
	var after_hard_result := Run.new(null, 3)
	after_hard_result.save_directory = _save_directory
	assert_eq(after_hard_result.load_from_slot(0), OK,
		"The saved checkpoint after the drilled hard match remains resumable.")
	assert_eq(after_hard_result.training_camp_heat_stage(), 0)
	assert_false(after_hard_result.has_training_camp())
	app._on_campaign_ready(after_hard_result)
	app._launch_campaign_match(0)
	var bracket_match = app.get("_active_content")
	var bracket_game: GameState = bracket_match.game
	assert_eq(bracket_game.get_team_heat(), 0)
	assert_almost_eq(bracket_game.get_player_exhaustion_value(after_hard_result.roster[0]), 0.0, 0.0001)
	assert_almost_eq(bracket_game.get_player_exhaustion_value(after_hard_result.bench[0]), 0.0, 0.0001)




func test_free_agent_offer_resumes_and_signs_to_the_next_match_bench() -> void:
	var run := _saved_drafted_campaign()
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._show_campaign()
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	match_view.campaign_result.emit(72, 65)
	# This is a pre-change save fixture with an already pending signing offer.
	run._between_match_event = run._make_between_match_event(0)
	match_view.return_to_bracket.emit()
	var offer = app.get("_active_content")
	var expected := run.free_agent_player()
	assert_not_null(expected)
	assert_eq(expected.stats.game_iq, PlayerStats.generated_game_iq(run.seed, String(expected.id)))
	assert_eq((offer.find_child("PlayerName", true, false) as Label).text, expected.display_name)
	assert_string_contains((offer.find_child("Position", true, false) as Label).text,
		Player.Position.keys()[expected.position])
	assert_eq((offer.find_child("Overall", true, false) as Label).text,
		"Overall %d" % PlayerStats.overall_for(expected))
	assert_string_contains((offer.find_child("Ability", true, false) as Label).text, DraftScript.ABILITIES[expected.position])
	assert_false((offer.find_child("Skip", true, false) as Button).disabled)
	assert_false(run.can_launch(1))
	app._go_back()
	app._show_campaign()
	app.get("_active_content")._continue_slot(0)
	var resumed: CampaignRun = app.campaign
	assert_eq(resumed.free_agent_player().id, expected.id)
	assert_eq(resumed.free_agent_player().display_name, expected.display_name)
	offer = app.get("_active_content")
	(offer.find_child("Sign", true, false) as Button).pressed.emit()
	assert_true(offer.is_closing())
	await offer.closed
	await get_tree().process_frame
	assert_eq(resumed.bench.size(), 3)
	assert_eq(resumed.bench.back().id, expected.id)
	assert_true(resumed.can_launch(1))
	var reloaded := Run.new()
	reloaded.save_directory = _save_directory
	assert_eq(reloaded.load_from_slot(0), OK)
	assert_eq(reloaded.bench.back().id, expected.id)
	assert_eq(reloaded.bench.back().stats.game_iq, expected.stats.game_iq)
	assert_true(reloaded.player_appearances.has(String(expected.id)))
	assert_false(reloaded.has_free_agent_offer())
	app._launch_campaign_match(1)
	match_view = app.get("_active_content")
	assert_eq(match_view.game.get_bench_roster().back().id, expected.id)


func test_full_bench_blocks_signing_but_skip_persists() -> void:
	var run := _saved_drafted_campaign()
	for index: int in range(3):
		var data: Dictionary = run.draft_candidates[index].candidates[1]
		var reserve := run._player_from_data(data)
		run.bench.append(reserve)
		run.player_appearances[String(reserve.id)] = data.appearance
	assert_eq(run.record_result(0, 80, 60), OK)
	_queue_legacy_between_match_event(run, 0)
	assert_true(run.has_free_agent_offer())
	assert_false(run.can_sign_free_agent())
	assert_eq(run.resolve_free_agent_offer(true), ERR_UNAVAILABLE)
	assert_eq(run.bench.size(), Run.MAX_RESERVES)
	assert_eq(run.resolve_free_agent_offer(false), OK)
	assert_eq(run.resolve_free_agent_offer(false), ERR_DOES_NOT_EXIST)
	var restored := Run.new()
	restored.save_directory = _save_directory
	assert_eq(restored.load_from_slot(0), OK)
	assert_eq(restored.bench.size(), Run.MAX_RESERVES)
	assert_false(restored.has_free_agent_offer())
	assert_true(restored.can_launch(1))


func test_between_match_events_follow_sign_trade_sign_cadence_and_skip() -> void:
	var run := _saved_drafted_campaign()
	assert_eq(run.record_result(0, 80, 60), OK)
	_queue_legacy_between_match_event(run, 0)
	assert_eq(run.between_match_event_type(), "signing")
	assert_eq(run.resolve_free_agent_offer(false), OK)
	assert_eq(run.record_result(1, 80, 60), OK)
	_queue_legacy_between_match_event(run, 1)
	assert_eq(run.between_match_event_type(), "trade")
	assert_eq(run.trade_players().size(), 2)
	assert_ne(run.trade_offer_team(0), run.trade_offer_team(1))
	assert_ne(run.trade_offer_team(0), run.encounter_opponent_name())
	assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.record_result(2, 80, 60), OK)
	_queue_legacy_between_match_event(run, 2)
	assert_eq(run.between_match_event_type(), "signing")
	assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.record_result(3, 80, 60), OK)
	assert_true(run.champion)
	assert_false(run.has_between_match_event())


func test_end_act_trade_generation_is_seeded_three_distinct_and_roster_aware() -> void:
	for run_seed: int in [11, 6031, 99173]:
		var run := Run.new(null, run_seed)
		run.begin_new_campaign()
		for _pick: int in run.draft_candidates.size():
			assert_eq(run.choose_draft_candidate(0), OK)
		var first: Dictionary = run._make_end_act_trade_event()
		var repeat: Dictionary = run._make_end_act_trade_event()
		assert_eq(first, repeat, "The same run seed generates identical offers, looks, and teams.")
		assert_eq(first.type, "trade")
		assert_eq(first.players.size(), 3)
		assert_eq(first.teams.size(), 3)
		var base_total := 0
		for player: Player in run.roster + run.bench:
			base_total += PlayerStats.overall_for(player)
		var base_overall := roundi(float(base_total) / (run.roster.size() + run.bench.size()))
		var ids: Dictionary = {}
		var names: Dictionary = {}
		for data: Dictionary in first.players:
			var incoming := run._player_from_data(data)
			var player_id := String(incoming.id)
			assert_eq(incoming.stats.game_iq, PlayerStats.generated_game_iq(run.seed, player_id))
			ids[player_id] = true
			names[incoming.display_name] = true
			assert_between(PlayerStats.overall_for(incoming) - base_overall, 3, 5,
				"Each offer is 3–5 OVR above the entire roster average when attainable.")
			assert_eq(data.appearance.size(), Appearances.Catalog.FIELDS.size())
			var values: Array[int] = []
			for stat: int in PlayerStats.Stat.values():
				values.append(incoming.stat_value(stat))
			assert_gt(values.max() - values.min(), 0, "Generated player stat profiles keep their variation.")
		assert_eq(ids.size(), 3)
		assert_eq(names.size(), 3)


func test_end_act_trade_generation_caps_stats_and_preserves_legacy_two_offer_shape() -> void:
	var run := Run.new(null, 451)
	run.begin_new_campaign()
	for _pick: int in run.draft_candidates.size():
		assert_eq(run.choose_draft_candidate(0), OK)
	for player: Player in run.roster + run.bench:
		for stat: int in PlayerStats.Stat.values():
			player.stats.set_value(stat, 95)
	var generated: Dictionary = run._make_end_act_trade_event()
	assert_eq(generated.players.size(), 3)
	for data: Dictionary in generated.players:
		var player := run._player_from_data(data)
		assert_between(PlayerStats.overall_for(player), 98, 99,
			"A 95 OVR roster can generate prospects at the capped +3–5 target.")
		for stat: int in PlayerStats.Stat.values():
			assert_between(player.stat_value(stat), 0, 99)
	for player: Player in run.roster + run.bench:
		for stat: int in PlayerStats.Stat.values():
			player.stats.set_value(stat, 99)
	generated = run._make_end_act_trade_event()
	for data: Dictionary in generated.players:
		assert_eq(PlayerStats.overall_for(run._player_from_data(data)), 99,
			"A 99 OVR roster is correctly bounded by the stat ceiling.")
	var legacy: Dictionary = run._make_between_match_event(1)
	assert_eq(legacy.players.size(), 2, "Existing between-match generation keeps its legacy format.")


func test_orchestrated_end_act_trades_persist_block_launch_and_act_three_has_none() -> void:
	var run := Run.new(null, 6031)
	run.save_directory = _save_directory
	run.begin_new_campaign()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	for act: int in Run.ACT_COUNT:
		assert_eq(run.current_match_kind(), "easy")
		assert_eq(run.record_result(0, 80, 60), OK)
		if run.has_between_match_event():
			assert_eq(run.skip_between_match_event(), OK)
		assert_eq(run.current_match_kind(), "hard")
		assert_eq(run.record_result(0, 80, 60), OK)
		if run.has_between_match_event():
			assert_eq(run.skip_between_match_event(), OK)
		assert_eq(run.current_match_kind(), "bracket")
		for round_index: int in Run.ROUND_COUNT:
			assert_eq(run.record_result(round_index, 80, 60), OK)
			if round_index < Run.ROUND_COUNT - 1:
				assert_false(run.has_between_match_event(),
					"Tournament round wins have no inter-round events.")
				assert_true(run.can_launch(round_index + 1))
			elif act < Run.ACT_COUNT - 1:
				assert_eq(run.between_match_event_type(), "trade")
				assert_eq(run.trade_players().size(), 3)
				assert_false(run.can_launch(0), "The next act is blocked while its trade is pending.")
				if act == 0:
					var pending := run._between_match_event.duplicate(true)
					assert_eq(run.save_to_slot(0, true), OK)
					var restored := Run.new(null, 1)
					restored.save_directory = _save_directory
					assert_eq(restored.load_from_slot(0), OK)
					assert_eq(restored._between_match_event, JSON.parse_string(JSON.stringify(pending)),
						"The pending end-of-act offer resumes without regeneration.")
					assert_false(restored.can_launch(0))
					var outgoing_id := String(restored.roster[0].id)
					assert_eq(restored.resolve_trade_offer(outgoing_id, 2), OK)
					assert_ne(String(restored.roster[0].id), outgoing_id)
					assert_eq(restored.roster[0].stats.game_iq, pending.players[2].stats[str(PlayerStats.Stat.GAME_IQ)])
					assert_false(restored.can_launch(0), "Tryouts follows the trade.")
					run = restored
				else:
					assert_eq(run.skip_between_match_event(), OK)
					assert_false(run.can_launch(0), "Tryouts follows the trade.")
			else:
				assert_false(run.has_between_match_event(), "Act 3 goes straight to the championship summary.")
		if act < Run.ACT_COUNT - 1:
			assert_eq(run.current_match_kind(), "easy")
			assert_true(run.has_pending_tryouts())
			assert_eq(run.resolve_tryouts([], []), OK)
			assert_true(run.can_launch(0))
	assert_true(run.champion)


func test_v4_pending_signing_offer_migrates_to_v5_event() -> void:
	var run := _saved_drafted_campaign()
	assert_eq(run.record_result(0, 80, 60), OK)
	_queue_legacy_between_match_event(run, 0)
	var legacy := run.to_dictionary().duplicate(true)
	legacy.version = 4
	legacy.free_agent_offer = legacy.between_match_event.player.duplicate(true)
	legacy.erase("between_match_event")
	var restored := Run.new(null, 1)
	assert_eq(restored.from_dictionary(legacy), OK)
	assert_eq(restored.between_match_event_type(), "signing")
	assert_eq(restored.free_agent_player().id, run.free_agent_player().id)
	assert_eq(restored.to_dictionary().version, 10)

	assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.record_result(1, 80, 60), OK)
	_queue_legacy_between_match_event(run, 1)
	var second_break_legacy := run.to_dictionary().duplicate(true)
	second_break_legacy.version = 4
	second_break_legacy.free_agent_offer = run._make_free_agent_offer()
	second_break_legacy.erase("between_match_event")
	var second_break := Run.new(null, 1)
	assert_eq(second_break.from_dictionary(second_break_legacy), OK)
	assert_eq(second_break.between_match_event_type(), "signing")
	var reloaded := Run.new(null, 1)
	assert_eq(reloaded.from_dictionary(second_break.to_dictionary()), OK)
	assert_eq(reloaded.between_match_event_type(), "signing")


func test_trade_replaces_starter_or_reserve_and_keeps_next_match_valid() -> void:
	for is_starter: bool in [true, false]:
		var run := _saved_drafted_campaign(0 if is_starter else 1)
		assert_eq(run.record_result(0, 80, 60), OK)
		_queue_legacy_between_match_event(run, 0)
		assert_eq(run.skip_between_match_event(), OK)
		assert_eq(run.record_result(1, 80, 60), OK)
		_queue_legacy_between_match_event(run, 1)
		var outgoing: Player = run.roster[0] if is_starter else run.bench[0]
		var outgoing_id := String(outgoing.id)
		var slot := outgoing.position
		var incoming_data: Dictionary = run._between_match_event.players[0]
		incoming_data.position = (int(outgoing.position) + 1) % Player.Position.values().size()
		incoming_data.ability_index = incoming_data.position
		var incoming_id := str(incoming_data.id)
		var incoming_look: Dictionary = incoming_data.appearance.duplicate(true)
		assert_eq(run.resolve_trade_offer(outgoing_id, 0), OK)
		var replacement: Player = run.roster[0] if is_starter else run.bench[0]
		assert_eq(String(replacement.id), incoming_id)
		assert_false(run.player_appearances.has(outgoing_id))
		assert_eq(run.player_appearances[incoming_id], incoming_look)
		assert_eq(run.roster.size(), 5)
		assert_lte(run.bench.size(), Run.MAX_RESERVES)
		var ids: Array[String] = []
		for player: Player in run.roster + run.bench:
			ids.append(String(player.id))
		var unique_ids: Dictionary = {}
		for player_id: String in ids:
			unique_ids[player_id] = true
		assert_eq(ids.size(), unique_ids.size())
		var slots: Array[Player.Position] = [Player.Position.PG, Player.Position.SG, Player.Position.SF,
			Player.Position.PF, Player.Position.C]
		var game := AlphaMatch.start(run.roster, 771, false, run.bench, true, run.coach_id, slots)
		assert_eq(game.roster.size(), 5)
		assert_lte(game.get_bench_roster().size(), Run.MAX_RESERVES)
		if is_starter:
			assert_eq(game.get_player_lineup_slot(replacement), slot)
		assert_true(run.can_launch(2))


func test_trade_offer_presents_two_opposing_players_and_requires_outgoing_choice() -> void:
	var run := _saved_drafted_campaign()
	assert_eq(run.record_result(0, 80, 60), OK)
	_queue_legacy_between_match_event(run, 0)
	assert_eq(run.skip_between_match_event(), OK)
	assert_eq(run.record_result(1, 80, 60), OK)
	_queue_legacy_between_match_event(run, 1)
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	var offer := app.get("_active_content") as TradeOfferView
	assert_not_null(offer, "The second between-match break opens the trade offer.")
	assert_eq((offer.find_child("Title", true, false) as Label).text, "Trade offer",
		"Legacy trade saves keep their existing title.")
	assert_eq(run.trade_players().size(), 2)
	assert_not_null(offer.find_child("Trade0", true, false))
	assert_not_null(offer.find_child("Trade1", true, false))
	assert_eq((offer.find_child("SourceTeam", true, false) as Label).text, run.trade_offer_team(0))
	assert_true((offer.find_child("Trade0", true, false) as Button).disabled)
	var picker := offer.find_child("OutgoingPlayer", true, false) as OptionButton
	assert_not_null(picker)
	assert_eq(picker.get_item_text(0), "Select a player from your roster")
	picker.select(0)
	assert_true((offer.find_child("Trade0", true, false) as Button).disabled,
		"Changing selection programmatically does not simulate user input.")
	picker.select(1)
	assert_true((offer.find_child("Trade0", true, false) as Button).disabled)
	picker.item_selected.emit(1)
	assert_false((offer.find_child("Trade0", true, false) as Button).disabled)
	(offer.find_child("Trade0", true, false) as Button).pressed.emit()
	assert_true(offer.is_closing())
	assert_true(run.can_launch(2), "Completing the trade returns to the next match.")
	await offer.closed
	await get_tree().process_frame
	assert_eq(app._screen, HomeScript.Screen.CAMPAIGN_BRACKET)


func test_end_act_trade_view_uses_shared_shell_and_three_approved_portraits() -> void:
	var run := _saved_drafted_campaign()
	run._between_match_event = run._make_end_act_trade_event()
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	var offer := app.get("_active_content") as TradeOfferView
	assert_not_null(offer)
	assert_eq((offer.find_child("Title", true, false) as Label).text, "End-of-Act Trade")
	assert_eq(run.trade_players().size(), 3)
	for index: int in 3:
		var trade_button := offer.find_child("Trade%d" % index, true, false) as Button
		assert_not_null(trade_button)
		var prospect := offer.find_child("Prospect%d" % index, true, false) as Control
		assert_not_null(prospect)
		assert_not_null(prospect.find_child("PlayerPortrait", true, false))
	var picker := offer.find_child("OutgoingPlayer", true, false) as OptionButton
	assert_eq(picker.get_item_text(0), "Select a player from your roster")


func test_tryouts_offers_are_five_seeded_distinct_players_with_act_ovr_caps() -> void:
	for act_index: int in [1, 2]:
		var run := _saved_drafted_campaign(act_index - 1)
		run.act_index = act_index
		run.orchestrated_campaign = true
		run.match_phase = "easy"
		run.tryouts_completed_acts.clear()
		if act_index == 2:
			run.tryouts_completed_acts.append(1)
		assert_true(run.has_pending_tryouts())
		assert_false(run.can_launch(0), "The act opener blocks the easy match until resolved.")
		var offers := run.tryouts_offers()
		assert_eq(offers, run.tryouts_offers(), "The offer pool is stable after save/resume.")
		assert_eq(offers.size(), 5)
		var ids: Dictionary = {}
		var positions: Dictionary = {}
		for offer: Dictionary in offers:
			ids[offer.id] = true
			positions[offer.position] = true
			var player := run._player_from_data(offer)
			assert_eq(player.stats.game_iq, PlayerStats.generated_game_iq(run.seed, offer.id))
			var cap := 70 if act_index == 1 else 75
			assert_lte(PlayerStats.overall_for(player), cap)
		assert_eq(ids.size(), 5)
		assert_eq(positions.size(), 5)
		var resumed := Run.new(null, 3)
		assert_eq(resumed.from_dictionary(run.to_dictionary()), OK)
		assert_true(resumed.has_pending_tryouts())
		assert_eq(resumed.tryouts_offers(), offers)


func test_tryouts_signings_replace_any_original_roster_slot_and_save_atomically() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tryouts_completed_acts.clear()
	while run.roster.size() + run.bench.size() < 10:
		var source := run.bench[0]
		var duplicate := source.duplicate(true) as Player
		duplicate.id = "extra_%d" % run.bench.size()
		run.bench.append(duplicate)
		run.player_appearances[String(duplicate.id)] = run._appearance_for(String(source.id))
	var offers := run.tryouts_offers()
	var outgoing_starter := run.roster[0]
	var outgoing_bench := run.bench[0]
	assert_eq(run.resolve_tryouts([0, 1], [String(outgoing_starter.id), String(outgoing_starter.id)]),
		ERR_INVALID_PARAMETER, "Two signings cannot evict the same original player.")
	assert_eq(run.resolve_tryouts([0, 1], [String(outgoing_starter.id), String(outgoing_bench.id)]), OK)
	assert_eq(run.roster.size() + run.bench.size(), 10)
	assert_eq(run.roster[0].id, StringName(offers[0].id), "Starter slot ordering is retained.")
	assert_eq(run.bench[0].id, StringName(offers[1].id), "Bench slot ordering is retained.")
	assert_false(run.player_appearances.has(String(outgoing_starter.id)))
	assert_false(run.player_appearances.has(String(outgoing_bench.id)))
	assert_true(run.has_pending_tryouts() == false)
	var resumed := Run.new(null, 4)
	resumed.save_directory = _save_directory
	assert_eq(resumed.load_from_slot(0), OK)
	assert_false(resumed.has_pending_tryouts(), "The completed act marker survives resume.")
	assert_eq(resumed.tryouts_completed_acts, [1], "JSON numeric markers normalize to integer acts.")
	assert_eq(resumed.roster[0].id, StringName(offers[0].id))
	assert_eq(resumed.roster[0].stats.game_iq, offers[0].stats[str(PlayerStats.Stat.GAME_IQ)])
	assert_eq(resumed.bench[0].stats.game_iq, offers[1].stats[str(PlayerStats.Stat.GAME_IQ)])
	assert_eq(resumed._appearance_for(String(offers[0].id)), offers[0].appearance)


func test_tryouts_at_nine_players_fill_first_then_replace_an_original_for_second() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tryouts_completed_acts.clear()
	while run.roster.size() + run.bench.size() < 9:
		var source := run.bench[0]
		var duplicate := source.duplicate(true) as Player
		duplicate.id = "extra_%d" % run.bench.size()
		run.bench.append(duplicate)
		run.player_appearances[String(duplicate.id)] = run._appearance_for(String(source.id))
	var offers := run.tryouts_offers()
	var original_starter := run.roster[1]
	assert_eq(run.resolve_tryouts([2, 3], [str(offers[2].id)]), ERR_INVALID_PARAMETER,
		"A prospect signed by this submission is not an eligible replacement.")
	assert_eq(run.resolve_tryouts([2, 3], [String(original_starter.id)]), OK)
	assert_eq(run.roster.size() + run.bench.size(), 10)
	assert_eq(run.bench.back().id, StringName(offers[2].id), "The first signing uses the open roster spot.")
	assert_eq(run.roster[1].id, StringName(offers[3].id), "The second signing replaces an original player.")
	assert_true(run.player_appearances.has(String(offers[2].id)), "The first signing fills the open reserve slot.")


func test_tryouts_save_failure_rolls_back_roster_appearances_and_completion_marker() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tryouts_completed_acts.clear()
	var offers := run.tryouts_offers()
	var original_roster := run.roster.duplicate()
	var original_bench := run.bench.duplicate()
	var original_appearances := run.player_appearances.duplicate(true)
	# An invalid slot exercises the transaction's failed-save rollback path
	# without depending on platform-specific filesystem permission behavior.
	run.slot_index = Run.SLOT_COUNT
	var result := run.resolve_tryouts([0], [])
	assert_ne(result, OK, "The invalid save location forces the transaction to roll back.")
	assert_eq(run.roster, original_roster)
	assert_eq(run.bench, original_bench)
	assert_eq(run.player_appearances, original_appearances)
	assert_true(run.has_pending_tryouts())


func test_tryouts_reject_duplicate_or_invalid_choices_without_mutation_and_old_saves_do_not_replay() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tryouts_completed_acts.clear()
	var offer := run.tryouts_offers()[0]
	var initial_roster := run.roster.duplicate()
	assert_eq(run.resolve_tryouts([0, 0], []), ERR_INVALID_PARAMETER)
	assert_eq(run.resolve_tryouts([0], [String(run.roster[0].id)]), ERR_INVALID_PARAMETER)
	assert_eq(run.roster, initial_roster)
	var old_save := run.to_dictionary()
	old_save.erase("tryouts_completed_acts")
	var restored := Run.new(null, 5)
	assert_eq(restored.from_dictionary(old_save), OK)
	assert_false(restored.has_pending_tryouts(), "Legacy Act 2 saves are already past the opening node.")
	assert_ne(offer.id, "")
	var fractional_marker := run.to_dictionary()
	fractional_marker["tryouts_completed_acts"] = [1.5]
	assert_eq(Run.new(null, 6).from_dictionary(fractional_marker), ERR_PARSE_ERROR,
		"The optional save field accepts integral JSON numbers only.")


func test_tryouts_only_resolve_at_act_opening_after_pending_event() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	assert_true(run.has_pending_tryouts())
	run.match_phase = "hard"
	assert_false(run.has_pending_tryouts())
	assert_eq(run.resolve_tryouts([], []), ERR_INVALID_PARAMETER)
	run.match_phase = "easy"
	run.current_round = 1
	assert_false(run.has_pending_tryouts())
	run.current_round = 0
	run._between_match_event = run._make_between_match_event(1)
	assert_true(run.has_pending_tryouts(), "The Tryouts node remains queued behind a trade.")
	assert_eq(run.resolve_tryouts([], []), ERR_INVALID_PARAMETER,
		"The pending trade must resolve before Tryouts.")
	run._between_match_event.clear()
	assert_true(run.has_pending_tryouts())
	assert_eq(run.resolve_tryouts([], []), OK)


func test_between_match_event_precedes_tryouts_and_tryouts_screen_shows_five_cards() -> void:
	var run := _saved_drafted_campaign()
	run.act_index = 1
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	run.tryouts_completed_acts.clear()
	while run.roster.size() + run.bench.size() < 10:
		var source := run.bench[0]
		var duplicate := source.duplicate(true) as Player
		duplicate.id = "screen_extra_%d" % run.bench.size()
		run.bench.append(duplicate)
		run.player_appearances[String(duplicate.id)] = run._appearance_for(String(source.id))
	run._between_match_event = run._make_between_match_event(1)
	var app := HomeScene.instantiate() as HomeScript
	add_child_autofree(app)
	app.campaign = run
	app._show_campaign_progress()
	assert_eq(app._screen, HomeScript.Screen.TRADE, "A pending trade renders before Tryouts.")
	var offer := app._active_content as EventPopupShell
	app._on_trade_skipped(offer)
	assert_true(offer.is_closing())
	await offer.closed
	await get_tree().process_frame
	assert_eq(app._screen, HomeScript.Screen.ITINERARY)
	var tryouts_stop := app._active_content as ActItineraryView
	assert_eq(tryouts_stop._advance_button.text, "Go")
	assert_eq(tryouts_stop.find_child("ActNumber", true, false).text, "ACT 2 OF 3")
	assert_eq(tryouts_stop.find_child("TryoutsStatus", true, false).text, "Next stop")
	assert_eq(tryouts_stop.find_child("NextStop", true, false).text, "Tryouts")
	assert_eq(tryouts_stop.find_child("NextStopDetail", true, false).text, "Choose up to two prospects.")
	var tryouts_tile := tryouts_stop.find_child("CurrentStop", true, false) as Button
	await wait_process_frames(2)
	app.preferences.fast_animations = true
	_push_click_at(tryouts_stop.get_viewport(), tryouts_tile.get_global_rect().get_center())
	var travel := app._active_content as BusTravelView
	travel.set_process(false)
	travel._process(0.5)
	assert_eq(app._screen, HomeScript.Screen.TRYOUTS)
	var view := app._active_content as TryoutsView
	assert_not_null(view)
	assert_eq(view._cards.size(), 5)
	assert_eq(view._heading.text, "ACT 2 TRYOUTS")
	assert_true(view._continue.disabled, "Continue matches the mock's disabled zero-pick state.")
	assert_not_null(view.find_child("Skip", true, false))
	var viewport := view.get_viewport()
	var original_size: Vector2i = viewport.size
	var screenshot_directory := ProjectSettings.globalize_path("res://build/pb245-rendered")
	DirAccess.make_dir_recursive_absolute(screenshot_directory)
	var gut_layer := get_tree().root.find_child("GutLayer", true, false) as CanvasLayer
	var gut_layer_was_visible := gut_layer.visible if gut_layer != null else false
	if gut_layer != null:
		gut_layer.hide()
	viewport.size = Vector2i(1152, 648)
	await wait_process_frames(3)
	var normal_frame := view._frame.get_global_rect()
	assert_true(normal_frame.encloses(view._cards[0].get_global_rect()),
		"Normal size prospect cards stay inside the board.")
	if DisplayServer.get_name() != "headless":
		var normal_image := viewport.get_texture().get_image()
		assert_eq(normal_image.save_png(screenshot_directory.path_join("tryouts-1152x648.png")), OK)
	var portrait := view._cards[0].find_child("Portrait", true, false) as Control
	_push_click_at(viewport, portrait.get_global_rect().get_center())
	await wait_process_frames(2)
	assert_true(view._selected.has(0), "Clicking the portrait activates its parent prospect card.")
	var player_name := view._cards[1].find_child("PlayerName", true, false) as Control
	_push_click_at(viewport, player_name.get_global_rect().get_center())
	await wait_process_frames(2)
	assert_eq(view._selected, [0, 1], "Clicking card text also activates its parent card.")
	viewport.size = Vector2i(960, 540)
	await wait_process_frames(3)
	assert_eq(view._replacement_pickers.size(), 2,
		"Two full-roster signings show two distinct replacement choices.")
	view._replacement_pickers[0].select(1)
	view._replacement_pickers[0].item_selected.emit(1)
	view._replacement_pickers[1].select(2)
	view._replacement_pickers[1].item_selected.emit(2)
	await wait_process_frames(2)
	var compact_frame := view._frame.get_global_rect()
	for card: Button in view._cards:
		assert_true(compact_frame.encloses(card.get_global_rect()),
			"Compact cards fit inside the Tryouts board.")
	for picker: OptionButton in view._replacement_pickers:
		assert_true(compact_frame.encloses(picker.get_global_rect()),
			"Compact replacement choices stay inside the Tryouts board.")
	assert_true(compact_frame.encloses(view._continue.get_global_rect()))
	assert_true(compact_frame.encloses(view._skip.get_global_rect()))
	assert_false(view._continue.disabled)
	if DisplayServer.get_name() != "headless":
		var compact_image := viewport.get_texture().get_image()
		assert_eq(compact_image.save_png(screenshot_directory.path_join("tryouts-960x540-full-roster.png")), OK)
	viewport.size = original_size
	if gut_layer != null:
		gut_layer.visible = gut_layer_was_visible
	await wait_process_frames(2)
	view._skip.pressed.emit()
	assert_false(run.has_pending_tryouts(), "Skip resolves Tryouts without signing either selected player.")
	assert_eq(run.roster.size() + run.bench.size(), 10)
	assert_eq(app._screen, HomeScript.Screen.ITINERARY)
	var easy_stop := app._active_content as ActItineraryView
	assert_eq(easy_stop._advance_button.text, "Go")


func test_resumed_easy_loss_shows_hard_lead_in_before_the_tournament_bracket() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	assert_eq(run.record_result(0, 32, 35), OK)
	assert_eq(run.save_to_slot(0, true), OK)
	var app := HomeScene.instantiate() as HomeScript
	app.campaign_save_directory = _save_directory
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 648)
	add_child_autofree(viewport)
	viewport.add_child(app)
	app._continue_button.pressed.emit()
	var hard_stop := app._active_content as ActItineraryView
	assert_not_null(hard_stop)
	assert_eq(hard_stop.find_child("EasyLeadInStatus", true, false).text, "Lost 32–35")
	assert_eq(hard_stop.find_child("TrainingCampStatus", true, false).text, "Skipped")
	assert_eq(hard_stop.find_child("HardLeadInStatus", true, false).text, "Next stop")
	assert_false(hard_stop.has_node("Title"))
	assert_null(hard_stop.find_child("NextStopTag", true, false))
	assert_eq(hard_stop.find_child("ActNumber", true, false).text, "ACT 1 OF 3")
	assert_eq(hard_stop.find_child("NextStop", true, false).text, "Conference Match")
	assert_eq(hard_stop.find_child("NextStopDetail", true, false).text,
		"Opponent OVR %d" % run.encounter_strength())
	assert_eq(hard_stop._advance_button.text, "Go")
	var easy_label := hard_stop.find_child("EasyLeadIn", true, false) as Label
	var hard_label := hard_stop.find_child("HardLeadIn", true, false) as Label
	var tournament_label := hard_stop.find_child("Tournament", true, false) as Label
	assert_eq(easy_label.text, "Conference Match")
	assert_eq(hard_label.text, "Conference Match")
	await wait_process_frames(2)
	watch_signals(hard_stop)
	_push_click_at(viewport, easy_label.get_global_rect().get_center())
	_push_click_at(viewport, tournament_label.get_global_rect().get_center())
	assert_eq(app._screen, HomeScript.Screen.ITINERARY)
	assert_signal_not_emitted(hard_stop, "advance_requested")
	app.preferences.fast_animations = true
	_push_click_at(viewport, hard_label.get_global_rect().get_center())
	assert_signal_emit_count(hard_stop, "advance_requested", 1)
	var travel := app._active_content as BusTravelView
	travel.set_process(false)
	travel._process(0.5)
	var hard_match = app._active_content
	assert_eq(hard_match.campaign_match_kind, "hard")
	hard_match.game.player_score = 25
	hard_match.game.opponent_score = 40
	hard_match.game._is_final = true
	hard_match._refresh()
	hard_match._results_view._continue_button.pressed.emit()
	var tournament_stop := app._active_content as ActItineraryView
	assert_not_null(tournament_stop)
	assert_eq(tournament_stop._advance_button.text, "Go")
	assert_eq(tournament_stop.find_child("NextStopDetail", true, false).text,
		"%d single-elimination rounds" % Run.ROUND_COUNT)
	await wait_process_frames(2)
	watch_signals(tournament_stop)
	_push_click_at(viewport, tournament_stop._advance_button.get_global_rect().get_center())
	assert_signal_emit_count(tournament_stop, "advance_requested", 1)
	travel = app._active_content as BusTravelView
	travel.set_process(false)
	travel._process(0.5)
	var bracket: Node = app._active_content
	assert_eq(bracket.scene_file_path, "res://scenes/campaign_bracket.tscn")
	var start := bracket.find_child("ContinueToMatch", true, false) as Button
	assert_false(start.disabled)
	start.pressed.emit()
	var tournament_match = app._active_content
	assert_eq(tournament_match.campaign_match_kind, "bracket")


func _push_click_at(viewport: Viewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = true
	viewport.push_input(click, true)
	click = click.duplicate() as InputEventMouseButton
	click.pressed = false
	viewport.push_input(click, true)

func _saved_drafted_campaign(slot: int = 0) -> CampaignRun:
	var run := Run.new(null, 6031)
	run.save_directory = _save_directory
	run.begin_draft()
	for _pick: int in 7:
		assert_eq(run.choose_draft_candidate(0), OK)
	assert_eq(run.save_to_slot(slot), OK)
	return run


func _queue_legacy_between_match_event(run: CampaignRun, round_index: int) -> void:
	# Older save fixtures retain their pending offers without generating them in
	# the current tournament flow.
	run._between_match_event = run._make_between_match_event(round_index)


func test_new_campaign_runs_easy_hard_and_three_tournaments_with_legacy_safe_resume() -> void:
	var freshly_drafted := Run.new(null, 6032)
	freshly_drafted.begin_new_campaign()
	assert_eq(freshly_drafted.current_match_kind(), "easy")
	assert_eq(freshly_drafted.current_act(), 0)
	var run := _saved_drafted_campaign()
	run.match_phase = "easy"
	run.orchestrated_campaign = true
	assert_eq(run.current_match_kind(), "easy")
	assert_eq(run.current_act(), 0)
	var roster_ids: Array[String] = []
	for player: Player in run.roster + run.bench:
		roster_ids.append(String(player.id))
	var deck_before := run.deck_play_paths()
	assert_eq(run.encounter_strength(), 60)
	assert_eq(run.record_result(0, 55, 60), OK, "An easy lead-in loss is nonfatal.")
	assert_eq(run.current_match_kind(), "hard")
	assert_false(run.eliminated)
	assert_false(run.has_between_match_event())
	assert_eq(run.encounter_strength(), 64)
	var saved := run.to_dictionary()
	var resumed := Run.new(null, 1)
	assert_eq(resumed.from_dictionary(saved), OK)
	assert_eq(resumed.current_match_kind(), "hard")
	assert_eq(resumed.results.size(), 1)
	assert_eq(resumed.record_result(0, 70, 60), OK)
	if resumed.has_free_agent_offer():
		assert_eq(resumed._between_match_event.source, "lead_in")
		assert_eq(resumed.skip_between_match_event(), OK)
	assert_eq(resumed.current_match_kind(), "bracket")
	for act: int in Run.ACT_COUNT:
		if act > 0:
			assert_eq(resumed.current_act(), act)
			assert_eq(resumed.current_match_kind(), "easy")
			assert_true(resumed.has_pending_tryouts())
			if resumed.has_between_match_event():
				assert_eq(resumed.skip_between_match_event(), OK)
			assert_eq(resumed.resolve_tryouts([], []), OK)
			assert_eq(resumed.record_result(0, 70, 60), OK)
			if resumed.has_free_agent_offer():
				assert_eq(resumed.skip_between_match_event(), OK)
			assert_eq(resumed.record_result(0, 70, 60), OK)
			if resumed.has_free_agent_offer():
				assert_eq(resumed.skip_between_match_event(), OK)
		assert_eq(resumed.current_match_kind(), "bracket")
		for round_index: int in Run.ROUND_COUNT:
			assert_true(resumed.can_launch(round_index))
			var fatigue := {String(resumed.roster[0].id): 3.25 + round_index}
			assert_eq(resumed.record_result(round_index, 80, 60, fatigue), OK)
			if round_index < Run.ROUND_COUNT - 1:
				assert_eq(resumed.match_start_exhaustion(), fatigue)
		assert_eq(resumed.tournament_exhaustion, {}, "Finishing an act clears its bracket fatigue.")
		if act < Run.ACT_COUNT - 1:
			assert_eq(resumed.between_match_event_type(), "trade")
			assert_eq(resumed.trade_players().size(), 3)
			assert_eq(resumed.skip_between_match_event(), OK)
			assert_eq(resumed.current_act(), act + 1)
			assert_eq(resumed.current_round, 0)
			assert_eq(resumed.current_match_kind(), "easy")
	assert_true(resumed.champion)
	assert_eq(resumed.results.size(), Run.ACT_COUNT * (Run.LEAD_IN_MATCHES + Run.ROUND_COUNT))
	var restored := Run.new(null, 2)
	assert_eq(restored.from_dictionary(resumed.to_dictionary()), OK)
	assert_true(restored.champion)
	assert_eq(roster_ids.size(), resumed.roster.size() + resumed.bench.size())
	assert_eq(deck_before, resumed.deck_play_paths())
	assert_eq(roster_ids[0], String(resumed.roster[0].id))


func test_lead_in_free_agent_pity_guarantees_first_hard_win_and_persists_skips() -> void:
	var run := _saved_drafted_campaign()
	run.match_phase = "easy"
	run.orchestrated_campaign = true
	assert_eq(run.save_to_slot(0, true), OK)
	assert_eq(run.record_result(0, 55, 60), OK)
	assert_false(run.has_free_agent_offer(), "An easy loss does not roll or mark the act seen.")
	assert_eq(run.record_result(0, 70, 60), OK)
	assert_true(run.has_free_agent_offer(), "The first hard win guarantees an offer after the easy loss.")
	assert_eq(run.between_match_event_type(), "signing")
	assert_eq(run._between_match_event.source, "lead_in")
	assert_eq(run._between_match_event.act, 0)
	assert_eq(run._between_match_event.match_kind, "hard")
	var offer_id := String(run.free_agent_player().id)
	assert_string_contains(offer_id, "act_0_hard")
	assert_eq(run.save_to_slot(0, true), OK)

	var resumed := Run.new(null, 1)
	resumed.save_directory = _save_directory
	assert_eq(resumed.load_from_slot(0), OK)
	assert_true(resumed.has_free_agent_offer())
	assert_eq(String(resumed.free_agent_player().id), offer_id)
	assert_eq(resumed.resolve_free_agent_offer(false), OK, "Skipping the popup keeps its pity state.")
	var skipped := Run.new(null, 1)
	skipped.save_directory = _save_directory
	assert_eq(skipped.load_from_slot(0), OK)
	assert_eq(skipped.to_dictionary().free_agent_pity_acts, [0])
	assert_false(skipped.has_free_agent_offer())
	assert_true(skipped.can_launch(0))


func test_bracket_screen_labels_each_lead_in_phase_and_opponent_strength() -> void:
	var run := Run.new(null, 884)
	run.begin_new_campaign()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	assert_true(screen._title.text.contains("EASY LEAD-IN"))
	var matchup := screen.find_child("Round0Match0", true, false) as Button
	assert_true(matchup.text.contains("Easy Tune-up Act 1"))
	assert_true(matchup.text.contains("OVR 60"))
	assert_eq(run.record_result(0, 55, 60), OK)
	screen._refresh()
	assert_true(screen._title.text.contains("HARD LEAD-IN"))
	assert_true(matchup.text.contains("Hard Tune-up Act 1"))
	assert_true(matchup.text.contains("OVR 64"))


func test_lead_in_loss_results_offer_continue_instead_of_run_over() -> void:
	var run := _saved_drafted_campaign()
	run.orchestrated_campaign = true
	run.match_phase = "easy"
	var app = HomeScene.instantiate()
	app.campaign_save_directory = _save_directory
	add_child_autofree(app)
	app._on_campaign_ready(run)
	app._launch_campaign_match(0)
	var match_view = app.get("_active_content")
	match_view.game.player_score = 55
	match_view.game.opponent_score = 60
	match_view.campaign_result.emit(55, 60)
	match_view._show_results_view()
	assert_eq(run.current_match_kind(), "hard")
	assert_false(run.eliminated)
	assert_true(match_view._results_view.visible)
	assert_true(match_view._results_view.find_child("ResultsTitle", true, false).text.contains("EASY LEAD-IN"))
	assert_not_null(match_view._results_view.find_child("ContinueToNextGame", true, false))
	assert_null(match_view._results_view.find_child("RunItBack", true, false))


func test_bracket_screen_exposes_one_clickable_encounter_and_return_button() -> void:
	var run := Run.new(null, 510)
	run.begin_draft()
	var screen = BracketScreen.instantiate()
	screen.run = run
	add_child_autofree(screen)
	await wait_process_frames(2)
	var enabled := 0
	for round_buttons: Array in screen._round_buttons:
		for child: Button in round_buttons:
			if not child.disabled:
				enabled += 1
	assert_eq(enabled, 1)
	var first_match := screen.find_child("Round0Match0", true, false) as Button
	assert_not_null(first_match)
	assert_false(first_match.disabled)
	assert_true(first_match.position.y > 0.0)
	var first_round_second := screen.find_child("Round0Match1", true, false) as Button
	var quarterfinal_first := screen.find_child("Round1Match0", true, false) as Button
	var quarterfinal_last := screen.find_child("Round1Match3", true, false) as Button
	assert_almost_eq(quarterfinal_first.get_global_rect().get_center().y,
		(first_round_second.get_global_rect().get_center().y + first_match.get_global_rect().get_center().y) * 0.5, 2.0)
	assert_true(quarterfinal_last.get_global_rect().get_center().y > quarterfinal_first.get_global_rect().get_center().y)
	assert_eq(screen._continue.text, "Continue")
	assert_eq(screen._title.text, "ACT 1 · ROUND 1")
	var match_view = MatchScene.instantiate()
	assert_not_null(match_view.get_node("OverlayLayer/Overlay/ResultPanel/Result/ReturnToBracket"))
	match_view.free()


func test_bracket_feeder_geometry_fits_both_supported_resolutions() -> void:
	for viewport_size: Vector2i in [Vector2i(960, 540), Vector2i(1152, 648)]:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		add_child_autofree(viewport)
		var home = HomeScene.instantiate()
		var home_theme: Theme = home._make_theme()
		home.free()
		var run := Run.new(null, 777)
		run.begin_draft()
		for round_index: int in Run.ROUND_COUNT:
			assert_eq(run.record_result(round_index, 81 + round_index, 62), OK)
			if run.has_between_match_event():
				assert_eq(run.skip_between_match_event(), OK)
		var screen = BracketScreen.instantiate()
		screen.run = run
		screen.theme = home_theme
		viewport.add_child(screen)
		await wait_process_frames(3)
		for round_buttons: Array in screen._round_buttons:
			var prior: Button
			for button: Button in round_buttons:
				assert_true(viewport.get_visible_rect().encloses(button.get_global_rect()),
					"Match %s should fit in %s" % [button.name, viewport_size])
				assert_true(button.size.y >= button.get_combined_minimum_size().y,
					"Match %s has room for its two text lines at %s" % [button.name, viewport_size])
				if prior != null:
					assert_false(prior.get_global_rect().intersects(button.get_global_rect()),
						"Cards %s and %s overlap at %s" % [prior.name, button.name, viewport_size])
				prior = button
		for round_index: int in range(1, Run.ROUND_COUNT):
			for match_index: int in screen._round_buttons[round_index].size():
				var feeders: Array = screen._round_buttons[round_index - 1]
				var first := (feeders[match_index * 2] as Button).get_global_rect().get_center().y
				var second := (feeders[match_index * 2 + 1] as Button).get_global_rect().get_center().y
				var target := (screen._round_buttons[round_index][match_index] as Button).get_global_rect().get_center().y
				assert_almost_eq(target, (first + second) * 0.5, 2.0,
					"Round %d match %d is centered on its feeders at %s" % [round_index, match_index, viewport_size])
