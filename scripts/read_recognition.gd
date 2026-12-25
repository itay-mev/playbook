class_name ReadRecognition
extends RefCounted
## Preview only. The caller supplies legal options at one instant, then retains
## the returned decision for playback. No match RNG or execution odds are used.

const Tendencies := preload("res://scripts/player_tendencies.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Action := Tendencies.Action
const IQ := PlayerStats.Stat.GAME_IQ
enum Rotation { STAY, HELP, RECOVER }


class Offense:
	var legal: Array[Tendencies.Option] = []
	var recognized: Array[Player] = []
	var missed: Array[Player] = []
	var passed_up_jumper := false
	var preferred: Tendencies.Option
	var chosen: Tendencies.Option

	func trace() -> String:
		var options := PackedStringArray()
		for option in legal:
			var label: String = Action.keys()[option.action]
			if option.receiver != null:
				label += " to %s" % option.receiver.id
				if option.receiver in missed:
					label += " (missed read)"
				elif option.receiver in recognized:
					label += " (recognized)"
			if option.action == preferred.action and option.receiver == preferred.receiver:
				label += " (preferred)"
			if option.action == chosen.action and option.receiver == chosen.receiver:
				label += " (chosen)"
			options.append(label)
		return " | ".join(options)


class DefenseDecision:
	var defender: Player
	var threat: Player
	var recognized := false
	var action := Rotation.STAY
	var timing_delta := 0.0

	func trace() -> String:
		if threat == null:
			return "No exposed receiver"
		return "%s reads %s, recognized=%s, %s" % [
			defender.id, threat.id, recognized, Rotation.keys()[action],
		]


## A natural passing preference puts that receiver in focus. Others are
## peripheral. A neutral reader sees the intended pass and never reconsiders
## the original choice. A missed window cannot win the fallback choice.
static func offense(handler: Player, look: Tendencies.Look, decision_seed: int) -> Offense:
	var result := Offense.new()
	result.legal = Tendencies.preferences(handler, look)
	result.preferred = Tendencies.choose(handler, look, decision_seed)
	result.chosen = result.preferred
	var edge := _edge(handler)
	var attention := RandomNumberGenerator.new()
	attention.seed = decision_seed ^ 0x37C025AF
	for option in result.legal:
		var target := option.receiver
		if target == null or look.receiver_advantage.get(target, 0.0) <= 0.0:
			continue
		var focus := 1.0 if target == result.preferred.receiver else 0.5
		if attention.randf() <= focus + edge:
			result.recognized.append(target)
		else:
			result.missed.append(target)
	var jumper := result.chosen.action in [Action.PULL_UP_THREE, Action.MIDRANGE]
	result.passed_up_jumper = jumper and look.separation_feet < Tendencies.OPEN_FEET \
		and not result.recognized.is_empty() and attention.randf() < edge
	if result.chosen.receiver in result.missed or result.passed_up_jumper:
		var remaining := Tendencies.Look.new()
		remaining.stat_bonus = look.stat_bonus
		remaining.shot_preference = look.shot_preference
		remaining.separation_feet = look.separation_feet
		remaining.three_available = look.three_available and not result.passed_up_jumper
		remaining.midrange_available = look.midrange_available and not result.passed_up_jumper
		remaining.rim_path_open = look.rim_path_open
		remaining.reset_available = look.reset_available
		for target in look.eligible_receivers:
			if target not in result.missed:
				remaining.eligible_receivers.append(target)
		remaining.receiver_advantage = look.receiver_advantage
		result.chosen = Tendencies.choose(handler, remaining, attention.randi())
	return result


## Evaluate the weak-side defender only after the floor exposes a threat.
## A missed cue leaves the planned route in place. Movement belongs to the
## caller. Negative timing deltas mean an earlier reaction in seconds.
static func defense(read: Defense.Read, corner: Player, decision_seed: int) -> DefenseDecision:
	var result := DefenseDecision.new()
	var threat := read.context.open_teammate
	if corner == null or corner in [read.context.ball_handler, read.context.screener] \
			or not read.assignments.has(corner) or threat == null \
			or threat not in [corner, read.context.screener] \
			or read.context.passing_lane_is_blocked(threat) \
			or read.lane_clearance.get(threat, 0.0) <= Defense.PASS_REACH \
			or read.separation.get(threat, 0.0) < Defense.OPEN:
		return result
	result.defender = read.assignments[corner]
	result.threat = threat
	var attention := RandomNumberGenerator.new()
	attention.seed = decision_seed ^ 0x542E7391
	var edge := _edge(result.defender)
	result.recognized = attention.randf() < 0.5 + edge
	if result.recognized:
		result.action = Rotation.RECOVER if threat == corner else Rotation.HELP
		result.timing_delta = -0.5 * edge
	return result


## Provisional sensitivity. Even at the extremes peripheral recognition
## remains uncertain. A missing sheet has the same zero offset as IQ 50.
static func _edge(player: Player) -> float:
	return (player.stat_value(IQ) - PlayerStats.NEUTRAL) * 0.008
