extends Node2D

var game: GameState


func _ready() -> void:
	game = AlphaMatch.start()
