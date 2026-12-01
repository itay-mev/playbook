class_name AlphaMatch
extends RefCounted


static func start(
	starting_roster: Array[Player] = [], seed: int = 0, auto_run_opponent: bool = true,
) -> GameState:
	if starting_roster.is_empty():
		starting_roster = _make_starters()
	var starter_playbook := load("res://resources/decks/starter_playbook.tres") as Deck
	var opponent_playbook := load("res://resources/decks/opponent_playbook.tres") as Deck
	var opponents: Array[Player] = []
	for position: Player.Position in Player.Position.values():
		var player := Player.new()
		var position_name: String = Player.Position.keys()[position]
		player.id = StringName("opponent_" + position_name.to_lower())
		player.display_name = "Opponent " + position_name
		player.position = position
		opponents.append(player)
	return GameState.new(
		starting_roster, starter_playbook, GameState.DEFAULT_POSSESSIONS_PER_SIDE, seed,
		opponent_playbook, opponents, auto_run_opponent,
	)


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
		starters.append(player)
	return starters
