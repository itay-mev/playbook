class_name TravelScenePool
extends Resource

const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const DEFAULT_POOL_PATH := "res://resources/travel/road_scenes.tres"
const DEFAULT_SCENE_PATH := "res://assets/sprites/travel/open_highway.png"
const SCENE_SIZE := Vector2i(384, 218)

@export var scene_paths: Array[String] = []


static func load_default() -> TravelScenePool:
	if ResourceLoader.exists(DEFAULT_POOL_PATH):
		var pool := ResourceLoader.load(DEFAULT_POOL_PATH) as TravelScenePool
		if pool != null:
			return pool
	return TravelScenePool.new()


static func trip_index(run: CampaignRun, stop: CampaignRun.ActStop) -> int:
	# Each completed act has three match destinations. Tryouts and camp
	# add trips only when the itinerary includes them.
	var act := run.current_act()
	var index := act * 3
	for completed_act: int in run.tryouts_completed_acts:
		if completed_act <= act:
			index += 1
	for result: Dictionary in run.results:
		if (result.get("match_kind") != "easy"
			or int(result.get("player_score", 0)) <= int(result.get("opponent_score", 0))):
			continue
		var result_act := int(result.get("act", -1))
		if result_act >= 0 and (result_act < act or (result_act == act and stop in [
			CampaignRun.ActStop.HARD, CampaignRun.ActStop.TOURNAMENT,
		])):
			index += 1
	match stop:
		CampaignRun.ActStop.CAMP, CampaignRun.ActStop.HARD:
			index += 1
		CampaignRun.ActStop.TOURNAMENT:
			index += 2
	return index


func scene_for_trip(run_seed: int, trip: int) -> Texture2D:
	var scenes: Array[Texture2D] = []
	var loaded: Dictionary[String, bool] = {}
	for path: String in scene_paths:
		if loaded.has(path):
			continue
		loaded[path] = true
		var texture := OptionalSpriteSheet.load_texture(path, SCENE_SIZE)
		if texture != null:
			scenes.append(texture)
	if scenes.is_empty():
		return OptionalSpriteSheet.load_texture(DEFAULT_SCENE_PATH, SCENE_SIZE)
	if scenes.size() == 1:
		return scenes[0]

	# Reconstruct the same sequence after a reload using a private RNG.
	var roll := RandomNumberGenerator.new()
	roll.seed = run_seed ^ 0x524F4144
	var current := roll.randi_range(0, scenes.size() - 1)
	for _previous_trip: int in maxi(trip, 0):
		var next := roll.randi_range(0, scenes.size() - 2)
		current = next + int(next >= current)
	return scenes[current]
