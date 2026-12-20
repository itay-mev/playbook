class_name ArenaPool
extends Resource
## The venue order is reproducible from the run seed and chronological stop.

const DEFAULT_POOL_PATH := "res://resources/arenas/arena_pool.tres"
const DEFAULT_VENUE_ID := &"poda_center"

@export var venues: Array[ArenaVenue] = []


static func load_default() -> ArenaPool:
	if ResourceLoader.exists(DEFAULT_POOL_PATH):
		var pool := ResourceLoader.load(DEFAULT_POOL_PATH) as ArenaPool
		if pool != null:
			return pool
	return ArenaPool.new()


func venue_for_stop(run_seed: int, stop: int) -> ArenaVenue:
	var eligible: Array[ArenaVenue] = []
	var seen: Dictionary[StringName, bool] = {}
	for venue in venues:
		if venue != null and not venue.id.is_empty() and not seen.has(venue.id):
			eligible.append(venue)
			seen[venue.id] = true
	if eligible.is_empty():
		var fallback := ArenaVenue.new()
		fallback.id = DEFAULT_VENUE_ID
		return fallback
	if eligible.size() == 1:
		return eligible[0]

	# Replay earlier stops so resume needs no additional state. This RNG is
	# private to the venue calculation, including when the pool changes.
	var roll := RandomNumberGenerator.new()
	roll.seed = run_seed ^ 0x56454E5545
	var selected := roll.randi_range(0, eligible.size() - 1)
	for _previous_stop in maxi(stop, 0):
		var next := roll.randi_range(0, eligible.size() - 2)
		selected = next + int(next >= selected)
	return eligible[selected]
