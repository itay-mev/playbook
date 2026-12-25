class_name PlayerTendencies
extends RefCounted
## Preview only. The floor supplies legal options and the player chooses an action.
## These relative weights never determine whether the action succeeds.

enum Action { PULL_UP_THREE, MIDRANGE, DRIVE, PASS, RESET }

const OPEN_FEET := 6.0
const RESET_WEIGHT := 0.15


class Look:
	var separation_feet := 0.0
	var three_available := false
	var midrange_available := false
	var rim_path_open := false
	var reset_available := true
	var stat_bonus: Callable
	var shot_preference := 1.0
	## Active teammates with an open passing lane, in lineup order.
	var eligible_receivers: Array[Player] = []
	## From 0 (no advantage) to 1 (wide open after help).
	var receiver_advantage: Dictionary[Player, float] = {}

	func rating(handler: Player, stat: PlayerStats.Stat) -> int:
		var base := handler.stat_value(stat)
		if stat_bonus.is_valid():
			return clampi(base + int(stat_bonus.call(handler, stat, null)), 0, 99)
		return base


class Option:
	var action: Action
	var weight: float
	var receiver: Player

	func _init(kind: Action, preference: float, target: Player = null) -> void:
		action = kind
		weight = preference
		receiver = target


## Keep a stable sampling order as preferences change across paired looks.
static func preferences(handler: Player, look: Look) -> Array[Option]:
	var options: Array[Option] = []
	var space := clampf(look.separation_feet / OPEN_FEET, 0.0, 1.0)
	var shot_factor := lerpf(0.1, 1.0, space) * maxf(look.shot_preference, 0.01)
	if look.three_available:
		var three := look.rating(handler, PlayerStats.Stat.THREE_POINT_SHOT)
		options.append(Option.new(Action.PULL_UP_THREE, _weight(three) * shot_factor))
	if look.midrange_available:
		var mid := look.rating(handler, PlayerStats.Stat.MID_RANGE_SHOT)
		options.append(Option.new(Action.MIDRANGE, _weight(mid) * shot_factor))
	if look.rim_path_open:
		var layup := look.rating(handler, PlayerStats.Stat.DRIVING_LAYUP)
		var handle := look.rating(handler, PlayerStats.Stat.BALL_HANDLE)
		options.append(Option.new(Action.DRIVE, _weight((layup + handle) * 0.5)))
	var passing := _weight(look.rating(handler, PlayerStats.Stat.PASS_ACCURACY))
	for teammate: Player in look.eligible_receivers:
		if teammate == null or teammate == handler:
			continue
		var advantage := clampf(look.receiver_advantage.get(teammate, 0.0), 0.0, 1.0)
		options.append(Option.new(Action.PASS, passing * lerpf(0.2, 1.0, advantage), teammate))
	if look.reset_available or options.is_empty():
		options.append(Option.new(Action.RESET, RESET_WEIGHT))
	return options


static func choose(handler: Player, look: Look, decision_seed: int) -> Option:
	var options := preferences(handler, look)
	var weights := PackedFloat32Array()
	for option: Option in options:
		weights.append(option.weight)
	var rng := RandomNumberGenerator.new()
	rng.seed = decision_seed
	return options[rng.rand_weighted(weights)]


## Provisional curve. Even a low rating leaves a legal option in contention.
static func _weight(rating: float) -> float:
	return pow(lerpf(0.15, 1.0, rating / 99.0), 2.0)
