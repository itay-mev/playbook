class_name AlphaMatch
extends RefCounted

const QUARTER_COUNT: int = 4
const POSSESSIONS_PER_SIDE_PER_QUARTER: int = 5
const OPPONENT_TEAM_ID := "alpha_opponent"


static func start(
	starting_roster: Array[Player] = [], seed: int = 0, auto_run_opponent: bool = true,
	starting_bench: Array[Player] = [], campaign_rules_enabled: bool = false,
	coach_id: StringName = &"", starting_lineup_slots: Array[Player.Position] = [],
	run_deck: Deck = null,
	opponent_overall: int = -1,
	starting_exhaustion: Dictionary = {},
) -> GameState:
	var use_default_roster := starting_roster.is_empty()
	if starting_roster.is_empty():
		starting_roster = _make_starters()
	if use_default_roster and starting_bench.is_empty():
		starting_bench = _make_bench()
	var starter_playbook := run_deck if run_deck != null else load("res://resources/decks/starter_playbook.tres") as Deck
	var opponent_playbook := load("res://resources/decks/opponent_playbook.tres") as Deck
	var opponents: Array[Player] = []
	for position: Player.Position in Player.Position.values():
		var player := Player.new()
		var position_name: String = Player.Position.keys()[position]
		player.id = StringName("opponent_" + position_name.to_lower())
		player.display_name = "Opponent " + position_name
		player.position = position
		player.stats = PlayerStats.for_position(position)
		player.stats.game_iq = PlayerStats.generated_game_iq(seed, String(player.id))
		opponents.append(player)
	if opponent_overall >= 0:
		_tune_opponent_overall(opponents, opponent_overall)
	var game := GameState.new(
		starting_roster, starter_playbook, POSSESSIONS_PER_SIDE_PER_QUARTER, seed,
		opponent_playbook, opponents, auto_run_opponent, QUARTER_COUNT, starting_bench,
		campaign_rules_enabled,
		coach_id,
		starting_lineup_slots,
	)
	for player: Player in starting_roster + starting_bench:
		var player_id := String(player.id)
		if starting_exhaustion.has(player_id):
			game.set_player_exhaustion_value(player, float(starting_exhaustion[player_id]))
	return game


static func _tune_opponent_overall(opponents: Array[Player], target: int) -> void:
	var best_offset := 0
	var best_distance := 1000.0
	for offset: int in range(-99, 100):
		var total := 0
		for player: Player in opponents:
			for stat: int in PlayerStats.LIVE_STAT_COUNT:
				total += clampi(player.stats.value_of(stat) + offset, 0, 99)
		var average := float(total) / float(opponents.size() * PlayerStats.LIVE_STAT_COUNT)
		var distance := absf(average - float(target))
		if distance < best_distance:
			best_distance = distance
			best_offset = offset
	for player: Player in opponents:
		for stat: int in PlayerStats.LIVE_STAT_COUNT:
			player.stats.set_value(stat, clampi(player.stats.value_of(stat) + best_offset, 0, 99))


## The opening demo possession uses the default help read. Later screens get stay-home coverage.
static func apply_demo_screen_coverage(game: GameState) -> void:
	if game.possession_number > 1:
		game.possession_context.set_defensive_read()


static func _make_starters() -> Array[Player]:
	var abilities: Array[Ability] = [
		FloorGeneral.new(), Sharpshooter.new(), Lockdown.new(), GlassCleaner.new(),
		RimProtector.new(),
	]
	var starters: Array[Player] = []
	for position: Player.Position in Player.Position.values():
		var player := Player.new()
		var position_name: String = Player.Position.keys()[position]
		player.id = StringName("starter_" + position_name.to_lower())
		player.display_name = position_name
		player.position = position
		player.ability = abilities[position]
		player.stats = PlayerStats.for_position(position)
		starters.append(player)
	return starters


static func _make_bench() -> Array[Player]:
	var reserves: Array[Player] = []
	for position: Player.Position in Player.Position.values():
		var position_name: String = Player.Position.keys()[position]
		var player := Player.new()
		player.id = StringName("bench_" + position_name.to_lower())
		player.display_name = position_name + " Reserve"
		player.position = position
		player.stats = PlayerStats.for_position(position)
		reserves.append(player)
	return reserves
