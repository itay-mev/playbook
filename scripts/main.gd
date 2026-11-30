extends Node2D

var game: GameState


func _ready() -> void:
	game = GameState.start_alpha_game()
