class_name CoachCatalog
extends RefCounted
## Run-level rules coaches. Each entry owns one system-level effect.

const NONE := ""
const NEXT_MAN_UP := "next_man_up"
const MATH_GUY := "math_guy"
const DEVELOPER := "developer"
const FILM_ROOM := "film_room"

const COACHES := [
	{"id": NEXT_MAN_UP, "name": "Pound the Rock", "effect": "Next Man Up",
		"description": "Bench players recover exhaustion twice as fast. Anyone who sits a full quarter returns fully fresh."},
	{"id": MATH_GUY, "name": "The Math Guy", "effect": "Three-Point Discount",
		"description": "Three-point plays cost 1 fewer Play Call. The current playbook has no mid-range cards to remove."},
	{"id": DEVELOPER, "name": "The Developer", "effect": "More Draft Options",
		"description": "Each draft pick offers 3 players instead of 2."},
	{"id": FILM_ROOM, "name": "The Film Room", "effect": "Extra Draw",
		"description": "Draw one additional play at the start of each home possession."},
]


static func all_coaches() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for coach: Dictionary in COACHES:
		result.append(coach.duplicate(true))
	return result


static func find(coach_id: String) -> Dictionary:
	for coach: Dictionary in COACHES:
		if coach.id == coach_id:
			return coach.duplicate(true)
	return {}


static func has_id(coach_id: String) -> bool:
	return not find(coach_id).is_empty()


static func offers(seed: int) -> Array[Dictionary]:
	var coaches := all_coaches()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x434F4143
	for index: int in range(coaches.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var coach: Dictionary = coaches[index]
		coaches[index] = coaches[swap_index]
		coaches[swap_index] = coach
	coaches.resize(3)
	return coaches
