class_name CampaignRun
extends RefCounted

var seed: int
var starter_appearances: StarterAppearances


func _init(lineup: StarterAppearances) -> void:
	seed = randi()
	starter_appearances = lineup.copy()
