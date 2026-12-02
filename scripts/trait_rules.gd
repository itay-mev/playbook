class_name TraitRules
extends RefCounted
## Shared, side-effect-free catalog and eligibility rules for playstyle traits.

const TRAIT_PATHS: PackedStringArray = [
	"res://resources/traits/hot_headed.tres",
	"res://resources/traits/stoic.tres",
	"res://resources/traits/leader.tres",
	"res://resources/traits/ball_hog.tres",
	"res://resources/traits/coach_on_the_floor.tres",
	"res://resources/traits/hustler.tres",
	"res://resources/traits/gunner.tres",
	"res://resources/traits/iron_man.tres",
	"res://resources/traits/showman.tres",
	"res://resources/traits/enforcer.tres",
	"res://resources/traits/silent_assassin.tres",
	"res://resources/traits/spark_plug.tres",
]


static func all_traits() -> Array[PlayerTrait]:
	var result: Array[PlayerTrait] = []
	for path: String in TRAIT_PATHS:
		var trait := load(path) as PlayerTrait
		if trait != null:
			result.append(trait)
	return result


static func find_trait(trait_id: StringName) -> PlayerTrait:
	for trait: PlayerTrait in all_traits():
		if trait.id == trait_id:
			return trait
	return null


static func default_trait_id(candidate_id: String) -> StringName:
	var catalog := all_traits()
	if catalog.is_empty():
		return &""
	return catalog[posmod(candidate_id.hash(), catalog.size())].id


static func unlocks_play(trait: PlayerTrait, play: Play) -> bool:
	return trait != null and play != null and play.id in trait.unlocked_play_ids


static func is_play_eligible(traits: Array[PlayerTrait], play: Play) -> bool:
	if play == null or play.trait_unlock_ids.is_empty():
		return true
	for trait: PlayerTrait in traits:
		if trait != null and trait.id in play.trait_unlock_ids:
			return true
	return false


static func is_play_eligible_for_player(player: Player, play: Play) -> bool:
	if play == null or play.trait_unlock_ids.is_empty():
		return true
	return player != null and is_play_eligible(player.traits, play)


static func is_play_eligible_for_context(context: PlayContext) -> bool:
	if context == null or context.play == null or context.play.trait_unlock_ids.is_empty():
		return true
	var qualifying_player: Player
	match context.play.trait_unlock_role:
		&"handler": qualifying_player = context.handler
		&"shooter": qualifying_player = context.shooter
		&"passer": qualifying_player = context.passer
		&"receiver": qualifying_player = context.receiver
		&"defender": qualifying_player = context.defender
		_: qualifying_player = context.actor
	return is_play_eligible_for_player(qualifying_player, context.play)


static func effects_for_trigger(
	traits: Array[PlayerTrait], trigger: StringName,
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for trait: PlayerTrait in traits:
		if trait == null:
			continue
		for effect: Dictionary in trait.upside_effects + trait.drawback_effects:
			if effect.get("trigger", &"") == trigger:
				result.append(effect.duplicate(true))
	return result


static func total_effect_value(
	traits: Array[PlayerTrait], kind: StringName, trigger: StringName,
) -> float:
	var result := 0.0
	for effect: Dictionary in effects_for_trigger(traits, trigger):
		if effect.get("kind", &"") == kind:
			result += float(effect.get("value", 0.0))
	return result


static func effect_multiplier(
	traits: Array[PlayerTrait], kind: StringName, trigger: StringName,
) -> float:
	var result := 1.0
	for effect: Dictionary in effects_for_trigger(traits, trigger):
		if effect.get("kind", &"") == kind:
			result *= float(effect.get("value", 1.0))
	return result


static func has_effect(
	traits: Array[PlayerTrait], kind: StringName, trigger: StringName,
) -> bool:
	for effect: Dictionary in effects_for_trigger(traits, trigger):
		if effect.get("kind", &"") == kind:
			return true
	return false


static func all_special_play_names() -> PackedStringArray:
	var result := PackedStringArray()
	for trait: PlayerTrait in all_traits():
		for play_name: String in trait.unlocked_play_names:
			if play_name not in result:
				result.append(play_name)
	return result
