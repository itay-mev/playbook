class_name CampaignRun
extends RefCounted

const Appearances := preload("res://scripts/starter_appearances.gd")
const Stats := preload("res://scripts/player_stats.gd")
const Skill := preload("res://scripts/player_skill.gd")
const Coaches := preload("res://scripts/coach_catalog.gd")
const FreeAgentPityState := preload("res://scripts/free_agent_pity.gd")
const AbilityTypes := [
	preload("res://scripts/abilities/floor_general.gd"),
	preload("res://scripts/abilities/sharpshooter.gd"),
	preload("res://scripts/abilities/lockdown.gd"),
	preload("res://scripts/abilities/glass_cleaner.gd"),
	preload("res://scripts/abilities/rim_protector.gd"),
]
const POSITIONS := [Player.Position.PG, Player.Position.SG, Player.Position.SF,
	Player.Position.PF, Player.Position.C]
const DRAFT_RESERVES := 2
const MAX_RESERVES := 5
# Three attributes gain five points (+15 total), offset by one across the other
# fifteen (-15); Aggression stays neutral in specialty nudges. Clamping can
# leave at most 15 points of drift (<0.79 per stat).
const SPECIALTY_BOOST := 5
# Specialty groups, in order: shooter, playmaker, defender, rebounder, athlete.
const SPECIALTY_GROUPS := [
	[Stats.Stat.MID_RANGE_SHOT, Stats.Stat.THREE_POINT_SHOT, Stats.Stat.FREE_THROW],
	[Stats.Stat.PASS_ACCURACY, Stats.Stat.BALL_HANDLE, Stats.Stat.SPEED_WITH_BALL],
	[Stats.Stat.INTERIOR_DEFENSE, Stats.Stat.PERIMETER_DEFENSE, Stats.Stat.STEAL],
	[Stats.Stat.OFFENSIVE_REBOUND, Stats.Stat.DEFENSIVE_REBOUND, Stats.Stat.STRENGTH],
	[Stats.Stat.DRIVING_LAYUP, Stats.Stat.SPEED, Stats.Stat.VERTICAL],
]
# 64 × 64 = 4,096 possible full names; first names are unique per draft.
const FIRST_NAMES := [
	"Jordan", "Casey", "Riley", "Morgan", "Avery", "Devin", "Kai", "Sam",
	"Alex", "Taylor", "Cameron", "Drew", "Jesse", "Quinn", "Reese", "Parker",
	"Logan", "Elliot", "Micah", "Rowan", "Blake", "Charlie", "Emerson", "Finley",
	"Harper", "Jamie", "Kendall", "Lane", "Marley", "Noah", "Oakley", "Payton",
	"Remy", "Sage", "Shiloh", "Skyler", "Tatum", "Val", "Wesley", "Zion",
	"Andre", "Brandon", "Caleb", "Damian", "Elijah", "Frankie", "Gabriel", "Harrison",
	"Isaiah", "Julian", "Keegan", "Landon", "Malik", "Nico", "Orion", "Preston",
	"Rafael", "Sterling", "Tariq", "Tyler", "Victor", "Warren", "Xavier", "Zachary",
]
const LAST_NAMES := [
	"Carter", "Brooks", "Hayes", "Price", "Bennett", "Reed", "Foster", "Cole",
	"Adams", "Bailey", "Baker", "Barnes", "Bell", "Bishop", "Bryant", "Burke",
	"Campbell", "Cannon", "Chapman", "Clark", "Collins", "Cooper", "Cox", "Cruz",
	"Davis", "Dixon", "Edwards", "Ellis", "Evans", "Fisher", "Flores", "Ford",
	"Fox", "Garcia", "Gibson", "Gordon", "Grant", "Gray", "Green", "Griffin",
	"Hall", "Hamilton", "Harris", "Henderson", "Hill", "Howard", "Hughes", "Jackson",
	"James", "Jenkins", "Johnson", "Kelly", "King", "Lewis", "Long", "Martin",
	"Miller", "Mitchell", "Morgan", "Morris", "Nelson", "Parker", "Perry", "Peterson",
]
const SAVE_DIRECTORY := "user://campaign_slots"
const SLOT_COUNT := 3
const ROUND_COUNT := 4
const ACT_COUNT := 3
const LEAD_IN_MATCHES := 2
const BRACKET_TEAMS := 16
## Draft-a-play reward (#165): the run carries its own deck, starting from
## the starter playbook. A win offers three reward plays; picking one adds it
## (a second copy when the play is already in the deck). The deck caps at
## MAX_DECK_SIZE — a full deck forces replace-or-skip (Q17). The cap is an
## implementer call: starter 17 + 3 free rewards, the 4th win needs a swap.
const MAX_DECK_SIZE := 20
const REWARD_CHOICE_COUNT := 3
const STARTER_DECK_PATH := "res://resources/decks/starter_playbook.tres"
## Every regular play (resources/plays/*.tres). Special plays stay out: they
## are unlocked by traits/coach, not drafted as rewards.
const REWARD_PLAY_PATHS: PackedStringArray = [
	"res://resources/plays/alley_oop.tres",
	"res://resources/plays/backdoor_cut.tres",
	"res://resources/plays/baseline_reverse.tres",
	"res://resources/plays/catch_and_shoot.tres",
	"res://resources/plays/corner_three.tres",
	"res://resources/plays/dribble_handoff.tres",
	"res://resources/plays/fast_break.tres",
	"res://resources/plays/finish_drive.tres",
	"res://resources/plays/floater.tres",
	"res://resources/plays/isolation_drive.tres",
	"res://resources/plays/kick_out_pass.tres",
	"res://resources/plays/kick_out_three.tres",
	"res://resources/plays/logo_three.tres",
	"res://resources/plays/mid_range_pullup.tres",
	"res://resources/plays/pick_and_pop.tres",
	"res://resources/plays/pick_and_roll.tres",
	"res://resources/plays/post_fadeaway.tres",
	"res://resources/plays/post_up.tres",
	"res://resources/plays/reset_offense.tres",
	"res://resources/plays/return_pass.tres",
	"res://resources/plays/trail_three.tres",
]
const TEAM_NAMES := ["North Harbor", "Redwood", "Copper State", "Lake City", "Blue Ridge", "Iron Valley", "Desert Tech", "Pine Coast", "Capital U", "Summit College", "Westfield", "Cedar Point", "Metro A&M", "Golden Plains", "Stonebridge", "Southport"]
## Opponent identity for the bracket (issue #164, Q19): coach-press-conference
## vocabulary for how a team plays, plus one memorable quirk per team. Derived
## deterministically from the run seed + team name, so it is stable across
## save/load without changing the save format.
const OPPONENT_STYLES := ["Zone defense", "Three-heavy", "Fast break",
	"Half-court", "Full press", "Inside-out", "Switching",
	"Run-and-gun"]
const OPPONENT_GIMMICKS := ["Their 7-footer never leaves the paint",
	"A freshman runs the point", "They never sub — iron five all game",
	"Their sixth man scores in bunches", "Twins share the backcourt",
	"Their star guard never comes off the floor", "They start four seniors",
	"Their backup big hits threes"]

var seed: int
var arena_pool := ArenaPool.load_default()
var save_directory := SAVE_DIRECTORY
var roster: Array[Player] = []
var bench: Array[Player] = []
var _between_match_event: Dictionary = {}
## Optional save field: records act-opening Tryouts already completed.
var tryouts_completed_acts: Array[int] = []
var _free_agent_pity = FreeAgentPityState.new()
var starter_appearances: StarterAppearances
var appearance_overrides: Array[Dictionary] = []
var player_appearances: Dictionary = {}
var draft_candidates: Array[Dictionary] = []
var draft_pick_index := 0
var deck_plays: Array[String] = []
var _candidate_index := 0
var bracket_teams: Array[String] = []
var results: Array[Dictionary] = []
var current_round := 0
## New runs progress through easy and hard lead-ins before each four-round bracket.
## Legacy saves default to bracket phase so their saved round remains actionable.
var act_index := 0
var match_phase := "bracket"
var orchestrated_campaign := false
var eliminated := false
var champion := false
var slot_index := -1
var off_path_results: Dictionary = {}
var coach_id := Coaches.NONE
## Fatigue carried between games of the current tournament, keyed by stable player id.
## Values retain the fractional pip accumulated by trait-based fatigue.
var tournament_exhaustion: Dictionary = {}

enum ActStop {NONE, DRAFT, TRYOUTS, EASY, CAMP, HARD, TOURNAMENT}

enum CampChoice {SKIP, STAT, CATEGORY, TEAM_DRILL}
var _training_camp_state := ""
var _pending_reward_overtime := -1


func _init(lineup: StarterAppearances = null, run_seed: int = 0) -> void:
	seed = run_seed if run_seed != 0 else randi()
	starter_appearances = lineup.copy() if lineup != null else Appearances.new()
	for index: int in 10:
		var appearance: Dictionary = {}
		if index < Appearances.STARTER_COUNT:
			for field: String in Appearances.Catalog.FIELDS:
				appearance[field] = starter_appearances.get_id(index, field)
		appearance_overrides.append(appearance)


func make_draft() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_candidate_index = 0
	var draft: Array[Dictionary] = []
	var available_first_names: Array[String] = []
	available_first_names.append_array(FIRST_NAMES)
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = seed ^ 0x4E414D45
	var shuffled_positions := POSITIONS.duplicate()
	for index: int in range(shuffled_positions.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var position_to_swap: int = shuffled_positions[index]
		shuffled_positions[index] = shuffled_positions[swap_index]
		shuffled_positions[swap_index] = position_to_swap
	var candidate_count := 3 if coach_id == Coaches.DEVELOPER else 2
	for position: Player.Position in shuffled_positions:
		var candidates: Array[Dictionary] = []
		for _option: int in candidate_count:
			candidates.append(_candidate(position, rng, name_rng, available_first_names))
		draft.append({"role": "starter", "position": position, "candidates": candidates})
	for _pick: int in DRAFT_RESERVES:
		var candidates: Array[Dictionary] = []
		for _option: int in candidate_count:
			var position: Player.Position = POSITIONS[rng.randi_range(0, POSITIONS.size() - 1)]
			candidates.append(_candidate(position, rng, name_rng, available_first_names))
		draft.append({"role": "bench", "candidates": candidates})
	return draft


func begin_draft() -> void:
	roster.clear()
	bench.clear()
	_between_match_event.clear()
	tournament_exhaustion.clear()
	_training_camp_state = ""
	_pending_reward_overtime = -1
	tryouts_completed_acts.clear()
	_free_agent_pity = FreeAgentPityState.new()
	deck_plays = starter_deck_paths()
	draft_candidates = make_draft()
	draft_pick_index = 0
	_initialize_bracket()
	orchestrated_campaign = false
	act_index = 0
	match_phase = "bracket"


## Fresh campaigns enter the first act after the draft; begin_draft remains
## useful for restoring legacy bracket-focused fixtures and replay data.
func begin_new_campaign() -> void:
	begin_draft()
	act_index = 0
	match_phase = "easy"
	orchestrated_campaign = true


func choose_draft_candidate(candidate_index: int) -> Error:
	if draft_pick_index >= draft_candidates.size() or candidate_index < 0:
		return ERR_INVALID_PARAMETER
	var candidates: Array = draft_candidates[draft_pick_index].get("candidates", [])
	if candidate_index >= candidates.size():
		return ERR_INVALID_PARAMETER
	if candidates.size() not in [2, 3] or not candidates[candidate_index] is Dictionary:
		return ERR_INVALID_DATA
	var selected: Dictionary = candidates[candidate_index]
	var player := _player_from_data(selected)
	if draft_pick_index < 5:
		roster.append(player)
		_set_appearance(int(player.position), selected.get("appearance", {}))
		player_appearances[String(player.id)] = selected.get("appearance", {}).duplicate(true)
		if roster.size() == 5:
			roster.sort_custom(func(a: Player, b: Player) -> bool: return a.position < b.position)
	else:
		bench.append(player)
		player_appearances[String(player.id)] = selected.get("appearance", {}).duplicate(true)
	draft_pick_index += 1
	return OK


func set_player_appearance(player_index: int, field: String, id: String) -> void:
	if player_index < 0 or player_index >= roster.size() or not _valid_appearance_value(field, id):
		return
	set_player_appearance_by_id(String(roster[player_index].id), field, id)


func set_player_appearance_by_id(player_id: String, field: String, id: String) -> void:
	if player_appearances.has(player_id) and _valid_appearance_value(field, id):
		player_appearances[player_id][field] = id
		var player := _find_player(player_id)
		if player != null and player.position < Appearances.STARTER_COUNT:
			starter_appearances.set_id(int(player.position), field, id)


func save_to_slot(slot: int, overwrite := false) -> Error:
	if slot < 0 or slot >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	if roster.size() != Appearances.STARTER_COUNT or bench.size() not in range(DRAFT_RESERVES, MAX_RESERVES + 1):
		return ERR_INVALID_DATA
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_directory))
	var path := _slot_path(slot)
	if FileAccess.file_exists(path) and not overwrite:
		return ERR_ALREADY_EXISTS
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dictionary()))
	file.close()
	var backup_path := path + ".bak"
	var had_previous_save := FileAccess.file_exists(path)
	if had_previous_save:
		if not overwrite:
			DirAccess.remove_absolute(path + ".tmp")
			return ERR_ALREADY_EXISTS
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		var backup_error := DirAccess.rename_absolute(path, backup_path)
		if backup_error != OK:
			DirAccess.remove_absolute(path + ".tmp")
			return backup_error
	var save_error := DirAccess.rename_absolute(path + ".tmp", path)
	if save_error != OK and had_previous_save:
		DirAccess.rename_absolute(backup_path, path)
		return save_error
	if had_previous_save:
		DirAccess.remove_absolute(backup_path)
	if save_error == OK:
		slot_index = slot
	return save_error


func load_from_slot(slot: int) -> Error:
	if slot < 0 or slot >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(_slot_path(slot), FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return ERR_PARSE_ERROR
	var result := from_dictionary(parsed)
	if result == OK:
		slot_index = slot
	return result


func to_dictionary() -> Dictionary:
	var players: Array[Dictionary] = []
	for player: Player in roster:
		players.append(_player_to_data(player))
	var reserves: Array[Dictionary] = []
	for player: Player in bench:
		reserves.append(_player_to_data(player))
	if bracket_teams.size() != BRACKET_TEAMS:
		_initialize_bracket()
	var saved_exhaustion := match_start_exhaustion()
	return {"version": 10, "seed": seed, "coach_id": coach_id, "roster": players, "bench": reserves,
		"appearances": appearance_overrides.duplicate(true),
		"player_appearances": player_appearances.duplicate(true),
		"deck_plays": deck_play_paths(),
		"bracket_teams": bracket_teams.duplicate(), "results": results.duplicate(true),
		"current_round": current_round, "act_index": act_index, "match_phase": match_phase,
		"orchestrated_campaign": orchestrated_campaign,
		"free_agent_pity_acts": _free_agent_pity.to_array(),
		"eliminated": eliminated, "champion": champion,
		"off_path_results": off_path_results.duplicate(true),
		"between_match_event": _between_match_event.duplicate(true),
		"tournament_exhaustion": saved_exhaustion,
		"training_camp_state": _training_camp_state,
		"pending_reward_overtime": _pending_reward_overtime,
		"tryouts_completed_acts": tryouts_completed_acts.duplicate()}


func from_dictionary(data: Dictionary) -> Error:
	var version := int(data.get("version", 0))
	if version not in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
		return ERR_PARSE_ERROR
	_free_agent_pity = FreeAgentPityState.new()
	var loaded_coach_id := str(data.get("coach_id", Coaches.NONE))
	if not loaded_coach_id.is_empty() and not Coaches.has_id(loaded_coach_id):
		loaded_coach_id = Coaches.NONE
	var loaded_roster: Array[Player] = []
	var loaded_bench: Array[Player] = []
	for item: Variant in data.get("roster", []):
		if not item is Dictionary:
			return ERR_PARSE_ERROR
		loaded_roster.append(_player_from_data(item))
	for item: Variant in data.get("bench", []):
		if not item is Dictionary:
			return ERR_PARSE_ERROR
		loaded_bench.append(_player_from_data(item))
	var max_reserves := DRAFT_RESERVES if version < 4 else MAX_RESERVES
	if loaded_roster.size() != Appearances.STARTER_COUNT or loaded_bench.size() not in range(DRAFT_RESERVES, max_reserves + 1):
		return ERR_PARSE_ERROR
	var raw_appearances: Variant = data.get("appearances", null)
	if not raw_appearances is Array or raw_appearances.size() != 10:
		return ERR_PARSE_ERROR
	var loaded_appearances: Array[Dictionary] = []
	for appearance: Variant in raw_appearances:
		if not appearance is Dictionary:
			return ERR_PARSE_ERROR
		loaded_appearances.append(appearance.duplicate(true))
	var raw_player_appearances: Variant = data.get("player_appearances", {})
	if not raw_player_appearances is Dictionary:
		return ERR_PARSE_ERROR
	var expected_ids: Dictionary = {}
	for player: Player in loaded_roster + loaded_bench:
		expected_ids[String(player.id)] = true
	var loaded_exhaustion: Dictionary = {}
	if version >= 9:
		var raw_exhaustion: Variant = data.get("tournament_exhaustion", {})
		if not raw_exhaustion is Dictionary:
			return ERR_PARSE_ERROR
		for player_id: Variant in raw_exhaustion:
			var raw_value: Variant = raw_exhaustion[player_id]
			if not expected_ids.has(str(player_id)) or (not raw_value is int and not raw_value is float) \
					or not is_finite(float(raw_value)) or float(raw_value) < 0.0:
				return ERR_PARSE_ERROR
			loaded_exhaustion[str(player_id)] = float(raw_value)
	if raw_player_appearances.size() != expected_ids.size():
		return ERR_PARSE_ERROR
	for player_id: String in expected_ids:
		var appearance: Variant = raw_player_appearances.get(player_id, null)
		if not appearance is Dictionary:
			return ERR_PARSE_ERROR
		for field: String in appearance:
			if not _valid_appearance_value(field, str(appearance[field])):
				return ERR_PARSE_ERROR
	seed = int(data.get("seed", 0))
	coach_id = loaded_coach_id
	roster = loaded_roster
	bench = loaded_bench
	appearance_overrides = loaded_appearances
	player_appearances = raw_player_appearances.duplicate(true)
	_initialize_bracket()
	if version >= 2:
		var raw_teams: Variant = data.get("bracket_teams", [])
		var raw_results: Variant = data.get("results", [])
		var loaded_round := int(data.get("current_round", -1))
		if not raw_teams is Array or raw_teams.size() != BRACKET_TEAMS or not raw_results is Array \
			or loaded_round < 0 or loaded_round > ROUND_COUNT \
			or raw_results.size() > (ACT_COUNT * (LEAD_IN_MATCHES + ROUND_COUNT) if version >= 7 else ROUND_COUNT):
			return ERR_PARSE_ERROR
		bracket_teams.clear()
		for team: Variant in raw_teams:
			bracket_teams.append(str(team))
		results.clear()
		for item: Variant in raw_results:
			if not item is Dictionary or int(item.get("round", -1)) < 0 or int(item.get("round", -1)) >= ROUND_COUNT:
				return ERR_PARSE_ERROR
			results.append(item.duplicate(true))
		current_round = loaded_round
		act_index = int(data.get("act_index", 0)) if version >= 7 else 0
		match_phase = str(data.get("match_phase", "bracket")) if version >= 7 else "bracket"
		if act_index < 0 or act_index >= ACT_COUNT or match_phase not in ["easy", "hard", "bracket"]:
			return ERR_PARSE_ERROR
		orchestrated_campaign = bool(data.get("orchestrated_campaign", false)) if version >= 7 else false
		tryouts_completed_acts.clear()
		var raw_tryouts: Variant = data.get("tryouts_completed_acts", null)
		if raw_tryouts == null:
			# Pre-Tryouts saves are already past their current act's opening node.
			for completed_act: int in range(1, act_index + 1):
				tryouts_completed_acts.append(completed_act)
		elif not raw_tryouts is Array:
			return ERR_PARSE_ERROR
		else:
			for completed_act: Variant in raw_tryouts:
				if not completed_act is int and not completed_act is float:
					return ERR_PARSE_ERROR
				var completed_act_index := int(completed_act)
				if float(completed_act) != float(completed_act_index) \
						or completed_act_index not in [1, 2] \
						or tryouts_completed_acts.has(completed_act_index):
					return ERR_PARSE_ERROR
				tryouts_completed_acts.append(completed_act_index)
		if version >= 8 and _free_agent_pity.from_array(data.get("free_agent_pity_acts", [])) != OK:
			return ERR_PARSE_ERROR
		eliminated = bool(data.get("eliminated", false))
		champion = bool(data.get("champion", false))
		var raw_off_path: Variant = data.get("off_path_results", {})
		if not raw_off_path is Dictionary:
			return ERR_PARSE_ERROR
		off_path_results = raw_off_path.duplicate(true)
	var camp_state: Variant = data.get("training_camp_state", "")
	if not camp_state is String or camp_state not in ["", "pending", "drill"]:
		return ERR_PARSE_ERROR
	if not camp_state.is_empty() and not _has_camp_lead_in_win():
		return ERR_PARSE_ERROR
	_training_camp_state = camp_state
	var reward_overtime: Variant = data.get("pending_reward_overtime", -1)
	if not reward_overtime is int and not reward_overtime is float:
		return ERR_PARSE_ERROR
	_pending_reward_overtime = int(reward_overtime)
	if float(reward_overtime) != float(_pending_reward_overtime) or _pending_reward_overtime < -1:
		return ERR_PARSE_ERROR
	if has_pending_lead_in_reward() and not _is_last_result_a_lead_in_win():
		return ERR_PARSE_ERROR
	_between_match_event = {}
	var raw_event: Variant = {}
	if version >= 5:
		raw_event = data.get("between_match_event", {})
	elif version == 4:
		# Version 4 always stored a signing offer, regardless of tournament round.
		var legacy_offer: Variant = data.get("free_agent_offer", {})
		if not legacy_offer is Dictionary:
			return ERR_PARSE_ERROR
		if not legacy_offer.is_empty():
			raw_event = {"type": "signing", "player": legacy_offer}
			if current_round == 2:
				# Preserve a v4 signing decision already in progress on the second break.
				raw_event["legacy_cadence"] = true
	if not raw_event is Dictionary:
		return ERR_PARSE_ERROR
	if not raw_event.is_empty():
		var event_type := str(raw_event.get("type", ""))
		if event_type == "signing":
			var signing_player: Variant = raw_event.get("player", {})
			if not _valid_offer_player(signing_player, expected_ids):
				return ERR_PARSE_ERROR
			var source := str(raw_event.get("source", ""))
			if source == "lead_in":
				if not _valid_lead_in_offer(raw_event):
					return ERR_PARSE_ERROR
			elif not source.is_empty() or current_round <= 0 or current_round >= ROUND_COUNT \
					or eliminated or champion:
				return ERR_PARSE_ERROR
		elif event_type == "trade":
			var end_act_trade := str(raw_event.get("source", "")) == "end_act"
			if end_act_trade:
				if not orchestrated_campaign or act_index not in [1, 2] or current_round != 0 \
						or match_phase != "easy" or eliminated or champion \
						or results.is_empty():
					return ERR_PARSE_ERROR
				var prior_result: Dictionary = results.back()
				if int(prior_result.get("act", -1)) != act_index - 1 \
						or str(prior_result.get("match_kind", "")) != "bracket" \
						or int(prior_result.get("round", -1)) != ROUND_COUNT - 1 \
						or int(prior_result.get("player_score", 0)) <= int(prior_result.get("opponent_score", 0)):
					return ERR_PARSE_ERROR
			elif current_round <= 0 or current_round >= ROUND_COUNT or eliminated or champion:
				return ERR_PARSE_ERROR
			var trade_players: Variant = raw_event.get("players", [])
			var source_teams: Variant = raw_event.get("teams", [])
			var expected_offer_count := 3 if end_act_trade else 2
			if not trade_players is Array or trade_players.size() != expected_offer_count \
					or not source_teams is Array or source_teams.size() != expected_offer_count:
				return ERR_PARSE_ERROR
			var seen_source_teams: Dictionary = {}
			for source_team: Variant in source_teams:
				var source_name := str(source_team)
				if seen_source_teams.has(source_name) \
						or not bracket_teams.has(source_name) \
						or (not end_act_trade and source_name == encounter_opponent_name(current_round)):
					return ERR_PARSE_ERROR
				seen_source_teams[source_name] = true
			var offer_ids := expected_ids.duplicate()
			for trade_player: Variant in trade_players:
				if not _valid_offer_player(trade_player, offer_ids):
					return ERR_PARSE_ERROR
				offer_ids[str(trade_player.get("id", ""))] = true
		else:
			return ERR_PARSE_ERROR
		if version >= 5:
			if str(raw_event.get("source", "")) not in ["lead_in", "end_act"]:
				var expected_event := ""
				if current_round == 2:
					expected_event = "trade"
				elif current_round in [1, 3]:
					expected_event = "signing"
				var legacy_cadence := bool(raw_event.get("legacy_cadence", false))
				var is_legacy_second_break := legacy_cadence and current_round == 2 \
					and event_type == "signing"
				if (event_type != expected_event and not is_legacy_second_break) \
					or (legacy_cadence and not is_legacy_second_break):
					return ERR_PARSE_ERROR
		_between_match_event = raw_event.duplicate(true)
	if version >= 6:
		var raw_deck: Variant = data.get("deck_plays", [])
		if not raw_deck is Array:
			return ERR_PARSE_ERROR
		var loaded_deck: Array[String] = []
		for path: Variant in raw_deck:
			if not path is String or not REWARD_PLAY_PATHS.has(String(path)):
				return ERR_PARSE_ERROR
			loaded_deck.append(String(path))
		if loaded_deck.is_empty() or loaded_deck.size() > MAX_DECK_SIZE:
			return ERR_PARSE_ERROR
		deck_plays = loaded_deck
	else:
		# Pre-deck saves ran the starter playbook.
		deck_plays = starter_deck_paths()
	for starter: int in Appearances.STARTER_COUNT:
		starter_appearances.reset(starter)
		for field: String in appearance_overrides[starter]:
			starter_appearances.set_id(starter, field, appearance_overrides[starter][field])
	tournament_exhaustion = loaded_exhaustion if _is_between_tournament_games() else {}
	return OK


func encounter_opponent_name(round_index: int = current_round) -> String:
	if match_phase != "bracket":
		return _lead_in_opponent(match_phase)
	if round_index < 0 or round_index >= ROUND_COUNT or bracket_teams.size() != BRACKET_TEAMS:
		return ""
	if round_index == 0:
		return bracket_teams[1]
	var previous: Array = off_path_results.get(str(round_index - 1), [])
	if previous.size() <= 1:
		return "TBD"
	return str(previous[1].winner)


func encounter_seed(round_index: int = current_round) -> int:
	var phase_id := 0 if match_phase == "easy" else (1 if match_phase == "hard" else 2)
	return int(abs(seed * 7919 + (round_index + 1) * 104729 + act_index * 15485863 + phase_id * 32452843) % 2147483646) + 1


## Bracket identity for one opponent (issue #164): season record, style in
## coach-press-conference vocabulary, and one gimmick. Seeded per team, so the
## same run always shows the same identity for the same team.
func opponent_identity(team_name: String) -> Dictionary:
	var roll := RandomNumberGenerator.new()
	roll.seed = _opponent_identity_seed(team_name)
	var wins := roll.randi_range(8, 14)
	var losses := roll.randi_range(2, 7)
	return {"team": team_name, "record": "%d–%d" % [wins, losses],
		"wins": wins, "losses": losses,
		"style": OPPONENT_STYLES[roll.randi_range(0, OPPONENT_STYLES.size() - 1)],
		"gimmick": OPPONENT_GIMMICKS[roll.randi_range(0, OPPONENT_GIMMICKS.size() - 1)]}


func _opponent_identity_seed(team_name: String) -> int:
	var hash := 2166136261
	for index: int in team_name.length():
		hash = ((hash ^ team_name.unicode_at(index)) * 16777619) & 0x7fffffff
	return int(abs(seed * 31 + hash) % 2147483646) + 1


func can_launch(round_index: int) -> bool:
	return not eliminated and not champion and not has_between_match_event() and not has_pending_tryouts() \
		and not has_pending_lead_in_reward() and round_index == current_round and round_index < ROUND_COUNT \
		and (match_phase != "bracket" or act_index < ACT_COUNT)


func current_match_kind() -> String:
	return match_phase if orchestrated_campaign else "bracket"


func current_venue() -> ArenaVenue:
	var stop := 0
	if orchestrated_campaign:
		# Easy, hard and tournament are the three venues visited per act.
		# All four bracket rounds share the third stop.
		var phase := 0 if match_phase == "easy" else (1 if match_phase == "hard" else 2)
		stop = act_index * (LEAD_IN_MATCHES + 1) + phase
	return arena_pool.venue_for_stop(seed, stop)


## Carry fatigue only into a later round of the same tournament.
func match_start_exhaustion() -> Dictionary:
	return _current_player_exhaustion() if _is_between_tournament_games() else {}


func _is_between_tournament_games() -> bool:
	return match_phase == "bracket" and current_round > 0 and current_round < ROUND_COUNT \
		and not is_finished()


## Capture all roster and bench fatigue before recording the result.
func match_exhaustion_snapshot(game: GameState, match_kind: String) -> Dictionary:
	if match_kind != "bracket":
		return {}
	var captured: Dictionary = {}
	for player: Player in roster + bench:
		captured[String(player.id)] = game.get_player_exhaustion_value(player)
	return captured


func _current_player_exhaustion() -> Dictionary:
	var current: Dictionary = {}
	for player: Player in roster + bench:
		var player_id := String(player.id)
		if tournament_exhaustion.has(player_id):
			current[player_id] = float(tournament_exhaustion[player_id])
	return current


func next_act_stop() -> ActStop:
	if not orchestrated_campaign or is_finished() or has_between_match_event() or has_pending_lead_in_reward():
		return ActStop.NONE
	if has_pending_tryouts():
		return ActStop.TRYOUTS
	if has_training_camp():
		return ActStop.CAMP
	match match_phase:
		"easy":
			return ActStop.EASY
		"hard":
			return ActStop.HARD
		"bracket":
			if current_round == 0:
				return ActStop.TOURNAMENT
	return ActStop.NONE


func lead_in_result(kind: String) -> Dictionary:
	for result: Dictionary in results:
		if int(result.get("act", -1)) == act_index and result.get("match_kind") == kind:
			return result.duplicate()
	return {}


func current_act() -> int:
	return act_index if orchestrated_campaign else 0


func has_pending_tryouts() -> bool:
	return orchestrated_campaign and not eliminated and not champion \
		and match_phase == "easy" and current_round == 0 and act_index in [1, 2] \
		and not tryouts_completed_acts.has(act_index)


func tryouts_offers() -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if not has_pending_tryouts():
		return offers
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(seed * 104729 + (act_index + 1) * 13007) + 1
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = rng.seed ^ 0x5452594F
	var available_names: Array[String] = []
	available_names.append_array(FIRST_NAMES)
	for player: Player in roster + bench:
		available_names.erase(player.display_name.get_slice(" ", 0))
	var cap := 70 if act_index == 1 else 75
	for option_index: int in 5:
		var position: Player.Position = POSITIONS[option_index]
		var player_id := "tryout_%d_act_%d_%d" % [seed, act_index, option_index]
		var candidate := _candidate(position, rng, name_rng, available_names, player_id)
		var stats := _stats_from_data(candidate.stats)
		_cap_overall(stats, cap)
		candidate.stats = _stats_to_data(stats)
		candidate.ability_index = option_index
		offers.append(candidate)
	return offers


## Selected indices and replacement IDs are validated before any mutation. A
## replacement can only be one of the players present when this screen opened.
func resolve_tryouts(selected_indices: Array[int], replacement_ids: Array[String]) -> Error:
	if has_between_match_event() or not has_pending_tryouts() or selected_indices.size() > 2:
		return ERR_INVALID_PARAMETER
	var offers := tryouts_offers()
	var selected: Array[Dictionary] = []
	var selected_seen: Dictionary = {}
	for index: int in selected_indices:
		if index < 0 or index >= offers.size() or selected_seen.has(index):
			return ERR_INVALID_PARAMETER
		selected_seen[index] = true
		selected.append(offers[index])
	var original_count := roster.size() + bench.size()
	var replacement_count := maxi(0, original_count + selected.size() - Appearances.STARTER_COUNT - MAX_RESERVES)
	if replacement_ids.size() != replacement_count:
		return ERR_INVALID_PARAMETER
	var originals: Dictionary = {}
	for player: Player in roster + bench:
		originals[String(player.id)] = player
	var replacement_seen: Dictionary = {}
	var replacements: Array[Player] = []
	for player_id: String in replacement_ids:
		if replacement_seen.has(player_id) or not originals.has(player_id):
			return ERR_INVALID_PARAMETER
		replacement_seen[player_id] = true
		replacements.append(originals[player_id])
	for offer: Dictionary in selected:
		if originals.has(str(offer.id)):
			return ERR_INVALID_DATA
	var old_roster := roster.duplicate()
	var old_bench := bench.duplicate()
	var old_appearances := player_appearances.duplicate(true)
	var old_completed := tryouts_completed_acts.duplicate()
	var replacement_index := 0
	for offer_index: int in selected.size():
		var offer: Dictionary = selected[offer_index]
		var incoming := _player_from_data(offer)
		if roster.size() + bench.size() < Appearances.STARTER_COUNT + MAX_RESERVES:
			bench.append(incoming)
		else:
			var outgoing: Player = replacements[replacement_index]
			replacement_index += 1
			var starter_index := roster.find(outgoing)
			if starter_index >= 0:
				roster[starter_index] = incoming
			else:
				var bench_index := bench.find(outgoing)
				if bench_index < 0:
					roster = old_roster
					bench = old_bench
					return ERR_INVALID_DATA
				bench[bench_index] = incoming
			player_appearances.erase(String(outgoing.id))
		player_appearances[String(incoming.id)] = offer.appearance.duplicate(true)
	tryouts_completed_acts.append(act_index)
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		roster = old_roster
		bench = old_bench
		player_appearances = old_appearances
		tryouts_completed_acts = old_completed
	return saved


func _cap_overall(stats: PlayerStats, cap: int) -> void:
	var total := 0
	for stat: int in Stats.LIVE_STAT_COUNT:
		total += stats.value_of(stat)
	while roundi(float(total) / Stats.LIVE_STAT_COUNT) > cap:
		var highest: int = Stats.Stat.CLOSE_SHOT
		for stat: int in Stats.LIVE_STAT_COUNT:
			if stats.value_of(stat) > stats.value_of(highest):
				highest = stat
		stats.set_value(highest, stats.value_of(highest) - 1)
		total -= 1


## Target opponent roster overall rises with each act and bracket round.
func encounter_strength(round_index: int = current_round) -> int:
	if not orchestrated_campaign:
		return 65
	var act_floors: Array[int] = [60, 70, 80]
	var act_ceilings: Array[int] = [78, 85, 90]
	var act_floor: int = act_floors[clampi(act_index, 0, ACT_COUNT - 1)]
	var act_ceiling: int = act_ceilings[clampi(act_index, 0, ACT_COUNT - 1)]
	var phase_offset := 0 if match_phase == "easy" else (1 if match_phase == "hard" else 2)
	var progress := float(clampi(round_index + phase_offset, 0, 5)) / 5.0
	return roundi(lerpf(float(act_floor), float(act_ceiling), progress))


## ESPN-style run record from the recorded results ("2-1"). Ties cannot be
## recorded, so every result is a win or a loss.
func record_text() -> String:
	var wins := 0
	var losses := 0
	for recorded: Dictionary in results:
		if int(recorded.get("player_score", 0)) > int(recorded.get("opponent_score", 0)):
			wins += 1
		else:
			losses += 1
	return "%d-%d" % [wins, losses]


## A run is finished once the team is eliminated or has won the tournament;
## only an unfinished run can be continued from the menu (#158).
func is_finished() -> bool:
	return eliminated or champion


## First save slot holding a loadable campaign, or -1 when no slot does.
## The menu Continue button (#158) resumes this slot.
static func first_saved_slot(save_directory: String) -> int:
	for slot: int in SLOT_COUNT:
		var probe := CampaignRun.new(null, 1)
		probe.save_directory = save_directory
		if probe.load_from_slot(slot) == OK:
			return slot
	return -1


func record_result(round_index: int, player_score: int, opponent_score: int,
		match_exhaustion: Dictionary = {}) -> Error:
	if not can_launch(round_index) or player_score == opponent_score:
		return ERR_INVALID_PARAMETER
	var match_number := results.size()
	if not results.is_empty():
		var last_result: Dictionary = results.back()
		if int(last_result.get("act", 0)) == act_index \
				and str(last_result.get("match_kind", "bracket")) == match_phase \
				and int(last_result.get("round", -1)) == round_index:
			return ERR_ALREADY_EXISTS
	var recorded_phase := current_match_kind()
	if recorded_phase == "bracket":
		tournament_exhaustion = match_exhaustion.duplicate(true)
	else:
		tournament_exhaustion.clear()
	var opponent := encounter_opponent_name(round_index) if recorded_phase == "bracket" else _lead_in_opponent(recorded_phase)
	results.append({"round": round_index, "match_number": match_number, "act": act_index,
		"match_kind": recorded_phase, "opponent": opponent,
		"player_score": player_score, "opponent_score": opponent_score,
		"seed": encounter_seed(round_index)})
	if recorded_phase != "bracket":
		_training_camp_state = "pending" if recorded_phase == "easy" and player_score > opponent_score else ""
		if player_score > opponent_score:
			var rng := RandomNumberGenerator.new()
			rng.seed = encounter_seed(round_index) ^ 0x50495459
			if _free_agent_pity.should_show_offer(recorded_phase, true, act_index, rng):
				var offer_id := "free_agent_%d_act_%d_%s" % [seed, act_index, recorded_phase]
				_between_match_event = {"type": "signing", "source": "lead_in",
					"act": act_index, "match_kind": recorded_phase,
					"player": _make_free_agent_offer(offer_id)}
		match_phase = "hard" if recorded_phase == "easy" else "bracket"
		return OK
	if player_score < opponent_score:
		eliminated = true
		tournament_exhaustion.clear()
	else:
		# Tournament wins advance directly. Acts 1 and 2 queue their three trades
		# before the next act begins; Act 3 proceeds straight to the summary.
		var end_act_event: Dictionary = {}
		if orchestrated_campaign and act_index + 1 < ACT_COUNT \
				and round_index == ROUND_COUNT - 1:
			end_act_event = _make_end_act_trade_event()
		_resolve_off_path(round_index)
		current_round += 1
		if current_round == ROUND_COUNT:
			tournament_exhaustion.clear()
			if not orchestrated_campaign or act_index + 1 == ACT_COUNT:
				champion = true
			else:
				_between_match_event = end_act_event
				act_index += 1
				current_round = 0
				match_phase = "easy"
				off_path_results.clear()
	return OK


func _has_camp_lead_in_win() -> bool:
	if not orchestrated_campaign or match_phase != "hard" or eliminated or champion or results.is_empty():
		return false
	var previous: Dictionary = results.back()
	return str(previous.get("match_kind", "")) == "easy" and int(previous.get("act", -1)) == act_index \
		and int(previous.get("player_score", 0)) > int(previous.get("opponent_score", 0))


func has_training_camp() -> bool:
	return _training_camp_state == "pending" and not has_between_match_event() and _has_camp_lead_in_win()


func training_camp_heat_stage() -> int:
	return int(_training_camp_state == "drill" and _has_camp_lead_in_win())


func resolve_training_camp(choice: CampChoice, player_id := "", choice_index := -1) -> Error:
	if not has_training_camp():
		return ERR_UNAVAILABLE
	var player: Player
	var previous_stats: PlayerStats
	match choice:
		CampChoice.STAT, CampChoice.CATEGORY:
			player = _find_player(player_id)
			var options := Stats.LIVE_STAT_COUNT if choice == CampChoice.STAT else Stats.STAT_GROUPS.size()
			if player == null or choice_index < 0 or choice_index >= options:
				return ERR_INVALID_PARAMETER
			previous_stats = player.stats
			player.stats = previous_stats.duplicate() as PlayerStats if previous_stats != null else Stats.new()
			var attributes: Array = [choice_index] if choice == CampChoice.STAT else Stats.STAT_GROUPS[choice_index][1]
			var increase := 3 if choice == CampChoice.STAT else 1
			for attribute: int in attributes:
				player.stats.set_value(attribute, player.stats.value_of(attribute) + increase)
		CampChoice.SKIP, CampChoice.TEAM_DRILL:
			pass
		_:
			return ERR_INVALID_PARAMETER
	_training_camp_state = "drill" if choice == CampChoice.TEAM_DRILL else ""
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		_training_camp_state = "pending"
		if player != null:
			player.stats = previous_stats
	return saved


func has_free_agent_offer() -> bool:
	return has_between_match_event() and between_match_event_type() == "signing"


func _valid_lead_in_offer(event: Dictionary) -> bool:
	var source_phase := str(event.get("match_kind", ""))
	var raw_source_act: Variant = event.get("act", -1)
	if not raw_source_act is int and not raw_source_act is float:
		return false
	var source_act := int(raw_source_act)
	if not orchestrated_campaign or eliminated or champion \
			or source_phase not in ["easy", "hard"] or source_act != act_index \
			or float(raw_source_act) != float(source_act) \
			or not _free_agent_pity.has_shown_offer(act_index):
		return false
	var next_phase := "hard" if source_phase == "easy" else "bracket"
	if match_phase != next_phase or results.is_empty():
		return false
	var last_result: Dictionary = results.back()
	return int(last_result.get("act", -1)) == act_index \
		and str(last_result.get("match_kind", "")) == source_phase \
		and int(last_result.get("round", -1)) == 0 \
		and int(last_result.get("player_score", 0)) > int(last_result.get("opponent_score", 0))


## Run deck (#165): the plays this run draws from. Empty means the starter
## playbook (runs saved before decks existed, and fresh runs pre-draft).
static func starter_deck_paths() -> Array[String]:
	var deck := load(STARTER_DECK_PATH) as Deck
	var paths: Array[String] = []
	if deck == null:
		return paths
	for play: Play in deck.plays:
		if play != null and not play.resource_path.is_empty():
			paths.append(play.resource_path)
	return paths


func run_deck() -> Deck:
	var deck := Deck.new()
	for path: String in deck_play_paths():
		var play := load(path) as Play
		if play != null:
			deck.plays.append(play)
	return deck


func deck_play_paths() -> Array[String]:
	return deck_plays.duplicate() if not deck_plays.is_empty() else starter_deck_paths()


func deck_size() -> int:
	return deck_play_paths().size()


func is_deck_full() -> bool:
	return deck_size() >= MAX_DECK_SIZE


func queue_lead_in_reward(overtime: int) -> void:
	if _is_last_result_a_lead_in_win():
		_pending_reward_overtime = overtime


func has_pending_lead_in_reward() -> bool:
	return _pending_reward_overtime >= 0


func pending_lead_in_reward() -> Dictionary:
	if not has_pending_lead_in_reward():
		return {}
	var result: Dictionary = results.back().duplicate()
	result["overtime"] = _pending_reward_overtime
	return result


func _is_last_result_a_lead_in_win() -> bool:
	if not orchestrated_campaign or is_finished() or current_round != 0 or results.is_empty():
		return false
	var result: Dictionary = results.back()
	var kind := str(result.get("match_kind", ""))
	return int(result.get("act", -1)) == act_index \
		and int(result.get("player_score", 0)) > int(result.get("opponent_score", 0)) \
		and ((kind == "easy" and match_phase == "hard") or (kind == "hard" and match_phase == "bracket"))


func resolve_lead_in_reward(play: Play = null, replaced_path := "") -> Error:
	if not has_pending_lead_in_reward():
		return ERR_DOES_NOT_EXIST
	var previous_deck := deck_plays.duplicate()
	if play != null:
		var changed := add_reward_play(play) if replaced_path.is_empty() else replace_reward_play(play, replaced_path)
		if changed != OK:
			return changed
	var previous_overtime := _pending_reward_overtime
	_pending_reward_overtime = -1
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		deck_plays = previous_deck
		_pending_reward_overtime = previous_overtime
	return saved


func reward_seed(round_index: int) -> int:
	return int(abs(seed * 7919 + (round_index + 1) * 104729 + 0x52455744) % 2147483646) + 1


## Three reward candidates: plays not yet in the deck first (novelty), then
## second copies of deck plays when fewer than three new plays remain. The
## starter deck holds 17 of 21 regular plays, so the new-play pool runs dry
## after a couple of wins — duplicates keep the reward live all run.
func reward_candidates(rng: RandomNumberGenerator) -> Array[Play]:
	var owned: Dictionary = {}
	for path: String in deck_play_paths():
		owned[path] = true
	var fresh: Array[String] = []
	var owned_paths: Array[String] = []
	for path: String in REWARD_PLAY_PATHS:
		if owned.has(path):
			owned_paths.append(path)
		else:
			fresh.append(path)
	_shuffle_paths(fresh, rng)
	_shuffle_paths(owned_paths, rng)
	var chosen: Array[String] = []
	for path: String in fresh:
		if chosen.size() >= REWARD_CHOICE_COUNT:
			break
		chosen.append(path)
	for path: String in owned_paths:
		if chosen.size() >= REWARD_CHOICE_COUNT:
			break
		chosen.append(path)
	var plays: Array[Play] = []
	for path: String in chosen:
		var play := load(path) as Play
		if play != null:
			plays.append(play)
	return plays


func add_reward_play(play: Play) -> Error:
	if play == null or play.resource_path.is_empty():
		return ERR_INVALID_PARAMETER
	if is_deck_full():
		return ERR_UNAVAILABLE
	deck_plays = deck_play_paths()
	deck_plays.append(play.resource_path)
	return OK


func replace_reward_play(play: Play, replaced_path: String) -> Error:
	if play == null or play.resource_path.is_empty():
		return ERR_INVALID_PARAMETER
	var paths := deck_play_paths()
	var replaced_index := paths.find(replaced_path)
	if replaced_index < 0:
		return ERR_INVALID_PARAMETER
	paths[replaced_index] = play.resource_path
	deck_plays = paths
	return OK


## Tournament record so far: wins and losses from recorded results.
func record() -> Dictionary:
	var wins := 0
	var losses := 0
	for result: Dictionary in results:
		if int(result.get("player_score", 0)) > int(result.get("opponent_score", 0)):
			wins += 1
		else:
			losses += 1
	return {"wins": wins, "losses": losses}


func _shuffle_paths(paths: Array[String], rng: RandomNumberGenerator) -> void:
	for index: int in range(paths.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var held: String = paths[index]
		paths[index] = paths[swap_index]
		paths[swap_index] = held


func has_between_match_event() -> bool:
	return not _between_match_event.is_empty()


func between_match_event_type() -> String:
	return str(_between_match_event.get("type", ""))


func free_agent_player() -> Player:
	return _player_from_data(_between_match_event.get("player", {})) if has_free_agent_offer() else null


func can_sign_free_agent() -> bool:
	return has_free_agent_offer() and bench.size() < MAX_RESERVES


func resolve_free_agent_offer(sign_player: bool) -> Error:
	if not has_free_agent_offer():
		return ERR_DOES_NOT_EXIST
	if sign_player and not can_sign_free_agent():
		return ERR_UNAVAILABLE
	var pending_offer := _between_match_event
	var signed_player_id := ""
	if sign_player:
		var signing := free_agent_player()
		signed_player_id = String(signing.id)
		bench.append(signing)
		player_appearances[signed_player_id] = pending_offer.player.appearance.duplicate(true)
	_between_match_event = {}
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		_between_match_event = pending_offer
		if sign_player:
			bench.pop_back()
			player_appearances.erase(signed_player_id)
	return saved


func _make_free_agent_offer(offer_id: String = "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = encounter_seed(current_round) ^ 0x46524545
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = rng.seed ^ 0x4E414D45
	var available_names: Array[String] = []
	available_names.append_array(FIRST_NAMES)
	for player: Player in roster + bench:
		available_names.erase(player.display_name.get_slice(" ", 0))
	var position: Player.Position = POSITIONS[rng.randi_range(0, POSITIONS.size() - 1)]
	var resolved_offer_id := offer_id if not offer_id.is_empty() else "free_agent_%d_%d" % [seed, current_round]
	return _candidate(position, rng, name_rng, available_names, resolved_offer_id)


func _make_between_match_event(round_index: int) -> Dictionary:
	if round_index in [0, 2]:
		return {"type": "signing", "player": _make_free_agent_offer()}
	if round_index != 1:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = encounter_seed(current_round) ^ 0x54524144
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = rng.seed ^ 0x4E414D45
	var available_names: Array[String] = []
	available_names.append_array(FIRST_NAMES)
	for player: Player in roster + bench:
		available_names.erase(player.display_name.get_slice(" ", 0))
	var candidates: Array[Dictionary] = []
	var available_teams := bracket_teams.duplicate()
	available_teams.erase(encounter_opponent_name(current_round))
	var source_teams: Array[String] = []
	for option_index: int in 2:
		var position: Player.Position = POSITIONS[rng.randi_range(0, POSITIONS.size() - 1)]
		var offer_id := "trade_%d_%d_%d" % [seed, current_round, option_index]
		candidates.append(_candidate(position, rng, name_rng, available_names, offer_id))
		source_teams.append(str(available_teams.pop_at(rng.randi_range(0, available_teams.size() - 1))))
	return {"type": "trade", "players": candidates, "teams": source_teams}


## Builds the three distinct end-of-act trades. Kept separate from the legacy
## between-match event so old saves retain their two-player offer data.
func _make_end_act_trade_event() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = encounter_seed(current_round) ^ 0x454E4454
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = rng.seed ^ 0x4E414D45
	var available_names: Array[String] = []
	available_names.append_array(FIRST_NAMES)
	for player: Player in roster + bench:
		available_names.erase(player.display_name.get_slice(" ", 0))
	var roster_overall_total := 0
	for player: Player in roster + bench:
		roster_overall_total += Stats.overall_for(player)
	var roster_size := maxi(roster.size() + bench.size(), 1)
	var target_overall := mini(99, roundi(float(roster_overall_total) / roster_size)
		+ rng.randi_range(3, 5))
	var candidates: Array[Dictionary] = []
	var available_teams := bracket_teams.duplicate()
	available_teams.erase(encounter_opponent_name(current_round))
	var source_teams: Array[String] = []
	for option_index: int in 3:
		var position: Player.Position = POSITIONS[rng.randi_range(0, POSITIONS.size() - 1)]
		var offer_id := "act_trade_%d_%d_%d" % [seed, act_index, option_index]
		var candidate := _candidate(position, rng, name_rng, available_names, offer_id)
		_raise_candidate_to_overall(candidate, target_overall)
		candidates.append(candidate)
		source_teams.append(str(available_teams.pop_at(rng.randi_range(0, available_teams.size() - 1))))
	return {"type": "trade", "source": "end_act", "players": candidates, "teams": source_teams}


func _raise_candidate_to_overall(candidate: Dictionary, target_overall: int) -> void:
	var stats := _stats_from_data(candidate.get("stats", {}))
	var low_offset := -99
	var high_offset := 99
	while low_offset < high_offset:
		var offset := floori(float(low_offset + high_offset) / 2.0)
		if _overall_after_offset(stats, offset) >= target_overall:
			high_offset = offset
		else:
			low_offset = offset + 1
	for stat: int in Stats.LIVE_STAT_COUNT:
		stats.set_value(stat, clampi(stats.value_of(stat) + low_offset, 0, 99))
	candidate["stats"] = _stats_to_data(stats)


func _overall_after_offset(stats: PlayerStats, offset: int) -> int:
	var total := 0
	for stat: int in Stats.LIVE_STAT_COUNT:
		total += clampi(stats.value_of(stat) + offset, 0, 99)
	return roundi(float(total) / Stats.LIVE_STAT_COUNT)


func free_agent_appearance() -> Dictionary:
	if not has_free_agent_offer():
		return {}
	var player_data: Dictionary = _between_match_event.get("player", {})
	return player_data.get("appearance", {}).duplicate(true)


func trade_player_appearance(index: int) -> Dictionary:
	var offers: Array = _between_match_event.get("players", [])
	if between_match_event_type() != "trade" or index < 0 or index >= offers.size():
		return {}
	var offer: Dictionary = offers[index]
	return offer.get("appearance", {}).duplicate(true)


func trade_players() -> Array[Player]:
	var result: Array[Player] = []
	if between_match_event_type() != "trade":
		return result
	for data: Dictionary in _between_match_event.get("players", []):
		result.append(_player_from_data(data))
	return result


func is_end_act_trade_offer() -> bool:
	return between_match_event_type() == "trade" \
		and str(_between_match_event.get("source", "")) == "end_act"


func trade_offer_team(index: int) -> String:
	var teams: Array = _between_match_event.get("teams", [])
	return str(teams[index]) if index >= 0 and index < teams.size() else "Opposing team"


func resolve_trade_offer(outgoing_id: String, incoming_index: int) -> Error:
	if between_match_event_type() != "trade":
		return ERR_DOES_NOT_EXIST
	var offers: Array = _between_match_event.get("players", [])
	if incoming_index < 0 or incoming_index >= offers.size():
		return ERR_INVALID_PARAMETER
	var outgoing := _find_player(outgoing_id)
	if outgoing == null:
		return ERR_INVALID_PARAMETER
	var incoming_data: Dictionary = offers[incoming_index]
	var incoming_id := str(incoming_data.get("id", ""))
	if incoming_id.is_empty() or _find_player(incoming_id) != null:
		return ERR_INVALID_DATA
	var player_index := roster.find(outgoing)
	var is_starter := player_index >= 0
	if not is_starter:
		player_index = bench.find(outgoing)
		if player_index < 0:
			return ERR_INVALID_PARAMETER
	var incoming := _player_from_data(incoming_data)
	var outgoing_appearance := _appearance_for(outgoing_id)
	if is_starter:
		roster[player_index] = incoming
	else:
		bench[player_index] = incoming
	player_appearances.erase(outgoing_id)
	player_appearances[incoming_id] = incoming_data.appearance.duplicate(true)
	var pending_event := _between_match_event
	_between_match_event = {}
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		_between_match_event = pending_event
		if is_starter:
			roster[player_index] = outgoing
		else:
			bench[player_index] = outgoing
		player_appearances.erase(incoming_id)
		player_appearances[outgoing_id] = outgoing_appearance
	return saved


func skip_between_match_event() -> Error:
	if not has_between_match_event():
		return ERR_DOES_NOT_EXIST
	if has_free_agent_offer():
		return resolve_free_agent_offer(false)
	var pending_event := _between_match_event
	_between_match_event = {}
	if slot_index < 0:
		return OK
	var saved := save_to_slot(slot_index, true)
	if saved != OK:
		_between_match_event = pending_event
	return saved


func _valid_offer_player(value: Variant, occupied_ids: Dictionary) -> bool:
	if not value is Dictionary:
		return false
	var offer_id := str(value.get("id", ""))
	var position := int(value.get("position", -1))
	var appearance: Variant = value.get("appearance", null)
	if offer_id.is_empty() or occupied_ids.has(offer_id) or position not in POSITIONS \
			or not appearance is Dictionary:
		return false
	for field: String in appearance:
		if not _valid_appearance_value(field, str(appearance[field])):
			return false
	return true


func _appearance_for(player_id: String) -> Dictionary:
	return player_appearances.get(player_id, {}).duplicate(true)


func off_path_match(round_index: int, match_index: int) -> Dictionary:
	var matches: Array = off_path_results.get(str(round_index), [])
	if match_index < 1 or match_index >= (8 >> round_index) or matches.size() <= match_index:
		return {}
	return matches[match_index].duplicate(true)


func _initialize_bracket() -> void:
	if bracket_teams.size() == BRACKET_TEAMS:
		return
	var names := TEAM_NAMES.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x5A17C3
	for index: int in range(names.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var name: String = names[index]
		names[index] = names[swap_index]
		names[swap_index] = name
	bracket_teams.clear()
	for name: String in names:
		bracket_teams.append(name)
	off_path_results.clear()
	current_round = 0
	results.clear()
	eliminated = false
	champion = false
	act_index = 0
	match_phase = "bracket"
	orchestrated_campaign = false


func _lead_in_opponent(kind: String) -> String:
	return "%s Act %d" % ["Easy Tune-up" if kind == "easy" else "Hard Tune-up", act_index + 1]


func _resolve_off_path(round_index: int) -> void:
	var count := 8 >> round_index
	var matches: Array[Dictionary] = []
	for match_index: int in count:
		if match_index == 0:
			matches.append({"round": round_index, "match": match_index, "winner": "You"})
			continue
		var home_name: String
		var away_name: String
		if round_index == 0:
			home_name = bracket_teams[match_index * 2]
			away_name = bracket_teams[match_index * 2 + 1]
		else:
			var previous: Array = off_path_results.get(str(round_index - 1), [])
			var left: Dictionary = previous[match_index * 2]
			var right: Dictionary = previous[match_index * 2 + 1]
			home_name = str(left.winner)
			away_name = str(right.winner)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(abs(seed * 7919 + (round_index + 1) * 104729 + match_index * 13007) % 2147483646) + 1
		var home_score := rng.randi_range(55, 88)
		var away_score := rng.randi_range(55, 88)
		if home_score == away_score:
			away_score += 1
		var home_won := home_score > away_score
		matches.append({"round": round_index, "match": match_index, "home": home_name,
			"away": away_name, "home_score": home_score, "away_score": away_score,
			"winner": home_name if home_won else away_name})
	off_path_results[str(round_index)] = matches


func _candidate(position: Player.Position, rng: RandomNumberGenerator, name_rng: RandomNumberGenerator,
		available_first_names: Array[String], candidate_id: String = "") -> Dictionary:
	var stats := Stats.for_position(position)
	for stat: int in Stats.LIVE_STAT_COUNT:
		stats.set_value(stat, clampi(stats.value_of(stat) + rng.randi_range(-12, 12), 35, 95))
	_apply_specialty(stats, rng.randi_range(0, SPECIALTY_GROUPS.size() - 1))
	# Retain the legacy draws so appearance and skill rolls stay seed-compatible.
	rng.randi_range(0, 7)
	rng.randi_range(0, 7)
	var first: String = available_first_names.pop_at(
		name_rng.randi_range(0, available_first_names.size() - 1))
	var last_index := name_rng.randi_range(0, LAST_NAMES.size() - 1)
	var last: String = LAST_NAMES[last_index]
	var appearance: Dictionary = {}
	for field: String in Appearances.Catalog.FIELDS:
		var keys: Array = starter_appearances.catalog.options[field].keys()
		appearance[field] = keys[rng.randi_range(0, keys.size() - 1)]
	if candidate_id.is_empty():
		_candidate_index += 1
		candidate_id = "draft_%d_%d" % [seed, _candidate_index]
	stats.game_iq = Stats.generated_game_iq(seed, candidate_id)
	return {"id": candidate_id, "display_name": first + " " + last,
		"position": position, "ability_index": position, "stats": _stats_to_data(stats),
		"traits": [String(TraitRules.default_trait_id(candidate_id))],
		"appearance": appearance, "skills": _candidate_skills(rng)}


## Conservative draft mix: 35% no skill, 50% one, 15% two. Each skill roll has
## a 1-in-8 Plus chance; IDs are unique within a player's skill list.
func _candidate_skills(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var roll := rng.randf()
	var count := 0 if roll < 0.35 else (1 if roll < 0.85 else 2)
	var available: Array[int] = []
	for skill_id: int in Skill.SkillId.values():
		available.append(skill_id)
	var result: Array[Dictionary] = []
	for _index: int in count:
		var selection := rng.randi_range(0, available.size() - 1)
		var skill_id: int = available.pop_at(selection)
		result.append({"id": skill_id, "plus": rng.randi_range(0, 7) == 0})
	return result


func _apply_specialty(stats: PlayerStats, specialty_index: int) -> void:
	var boosted: Array = SPECIALTY_GROUPS[specialty_index]
	for stat: int in Stats.LIVE_STAT_COUNT:
		var adjustment := 0 if stat == Stats.Stat.AGGRESSION else (
			SPECIALTY_BOOST if boosted.has(stat) else -1
		)
		stats.set_value(stat, clampi(stats.value_of(stat) + adjustment, 35, 95))


func _player_from_data(data: Dictionary) -> Player:
	var player := Player.new()
	player.id = StringName(str(data.get("id", "")))
	player.display_name = str(data.get("display_name", "Player"))
	player.position = int(data.get("position", 0))
	var ability_index := clampi(int(data.get("ability_index", player.position)), 0, AbilityTypes.size() - 1)
	player.ability = AbilityTypes[ability_index].new()
	player.stats = _stats_from_data(data.get("stats", {}))
	player.skills = _skills_from_data(data.get("skills", []))
	player.traits.clear()
	for trait_id: Variant in data.get("traits", []):
		var player_trait := TraitRules.find_trait(StringName(str(trait_id)))
		if player_trait != null and player_trait not in player.traits:
			player.traits.append(player_trait)
	return player


func _player_to_data(player: Player) -> Dictionary:
	var ability_index := clampi(int(player.position), 0, AbilityTypes.size() - 1)
	return {"id": String(player.id), "display_name": player.display_name,
		"position": int(player.position), "ability_index": ability_index,
		"stats": _stats_to_data(player.stats), "skills": _skills_to_data(player.skills),
		"traits": player.traits.filter(func(player_trait: PlayerTrait) -> bool: return player_trait != null).map(
			func(player_trait: PlayerTrait) -> String: return String(player_trait.id),
		)}


func _skills_to_data(skills: Array[PlayerSkill]) -> Array[Dictionary]:
	var data: Array[Dictionary] = []
	for skill: PlayerSkill in skills:
		if skill != null:
			data.append({"id": int(skill.skill_id), "plus": skill.is_plus})
	return data


func _skills_from_data(value: Variant) -> Array[PlayerSkill]:
	var skills: Array[PlayerSkill] = []
	if not value is Array:
		return skills
	for item: Variant in value:
		if not item is Dictionary or skills.size() >= 2:
			continue
		var skill_id := int(item.get("id", -1))
		if skill_id < 0 or skill_id >= Skill.CATALOG.size():
			continue
		var duplicate := false
		for existing: PlayerSkill in skills:
			if existing.skill_id == skill_id:
				duplicate = true
		if not duplicate:
			skills.append(Skill.create(skill_id, bool(item.get("plus", false))))
	return skills


func _stats_to_data(stats: PlayerStats) -> Dictionary:
	var values: Dictionary = {}
	for stat: int in Stats.Stat.values():
		values[str(stat)] = stats.value_of(stat)
	return values


func _stats_from_data(data: Dictionary) -> PlayerStats:
	var stats := PlayerStats.new()
	for stat: int in Stats.Stat.values():
		stats.set_value(stat, int(data.get(str(stat), Stats.NEUTRAL)))
	return stats


func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_directory, slot + 1]


func _set_appearance(player_index: int, appearance: Dictionary) -> void:
	if player_index < 0 or player_index >= appearance_overrides.size():
		return
	appearance_overrides[player_index] = appearance.duplicate(true)
	if player_index < Appearances.STARTER_COUNT:
		for field: String in appearance:
			starter_appearances.set_id(player_index, field, str(appearance[field]))


func _find_player(player_id: String) -> Player:
	for player: Player in roster + bench:
		if String(player.id) == player_id:
			return player
	return null


func _valid_appearance_value(field: String, id: String) -> bool:
	return Appearances.Catalog.FIELDS.has(field) \
		and starter_appearances.catalog.options.get(field, {}).has(id)
