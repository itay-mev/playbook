class_name AlphaMatch
extends RefCounted


static func start(starting_roster: Array[Player] = [], seed: int = 0) -> GameState:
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
		opponent_playbook, opponents,
	)
