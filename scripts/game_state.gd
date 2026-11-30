class_name GameState
extends RefCounted

var roster: Array[Player]
var deck: Array[Play]
var player_score: int = 0
var opponent_score: int = 0


func _init(starting_roster: Array[Player], starting_deck: Deck) -> void:
	roster = starting_roster.duplicate()
	deck = starting_deck.plays.duplicate()
