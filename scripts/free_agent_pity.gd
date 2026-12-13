class_name FreeAgentPity
extends RefCounted

const ACT_COUNT := 3

## Tracks whether a free agent has appeared during each act.
## An offer is recorded as shown when generated, so skipping it still counts.
var _shown_acts: Dictionary = {}


func has_shown_offer(act_index: int) -> bool:
	return bool(_shown_acts.get(act_index, false))


## Roll after a won easy or hard match. Losses and other match kinds never roll.
## The caller supplies the run's seeded RNG to keep offers reproducible.
func should_show_offer(
	match_kind: String, won: bool, act_index: int, rng: RandomNumberGenerator
) -> bool:
	if not won or act_index < 0 or match_kind not in ["easy", "hard"] or rng == null:
		return false
	var shown_this_act := has_shown_offer(act_index)
	var guaranteed := match_kind == "hard" and not shown_this_act
	if not guaranteed and rng.randf() >= 0.5:
		return false
	_shown_acts[act_index] = true
	return true


func to_array() -> Array[int]:
	var acts: Array[int] = []
	for act_value: Variant in _shown_acts.keys():
		acts.append(int(act_value))
	acts.sort()
	return acts


func from_array(data: Variant) -> Error:
	if not data is Array:
		return ERR_INVALID_DATA
	var loaded: Dictionary = {}
	for value: Variant in data:
		if not value is int and not value is float:
			return ERR_INVALID_DATA
		var act_index := int(value)
		if float(value) != float(act_index) or act_index < 0 or act_index >= ACT_COUNT \
				or loaded.has(act_index):
			return ERR_INVALID_DATA
		loaded[act_index] = true
	_shown_acts = loaded
	return OK
