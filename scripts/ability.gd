class_name Ability
extends Resource


## Modify the pending resolution. The hook may run for a call that is later rejected,
## so store effects in the context and leave player and ability resources unchanged.
func on_play_through(_player: Player, _context: PlayContext) -> void:
	pass
