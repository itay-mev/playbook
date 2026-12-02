class_name SpecialPlayCatalog
extends RefCounted
## The trait owned special play cards. Logo Three stays in the authored starter
## deck, so its unlock id is an alias and never creates another copy.

const SPECIAL_PLAY_PATHS: PackedStringArray = [
	"res://resources/plays/special/bully_ball.tres",
	"res://resources/plays/special/poster_attempt.tres",
	"res://resources/plays/special/ice_in_his_veins.tres",
	"res://resources/plays/special/captains_huddle.tres",
	"res://resources/plays/special/hero_ball.tres",
	"res://resources/plays/special/audible.tres",
	"res://resources/plays/special/quarterback.tres",
	"res://resources/plays/special/second_chance.tres",
	"res://resources/plays/special/workhorse.tres",
	"res://resources/plays/special/highlight_reel.tres",
	"res://resources/plays/special/hard_foul.tres",
	"res://resources/plays/special/intimidator.tres",
	"res://resources/plays/special/dagger.tres",
	"res://resources/plays/special/instant_offense.tres",
]
const LOGO_THREE_UNLOCK := &"logo_three_unlocked"


static func all_special_plays() -> Array[Play]:
	var plays: Array[Play] = []
	for path: String in SPECIAL_PLAY_PATHS:
		var play := load(path) as Play
		if play != null:
			plays.append(play)
	var logo := load("res://resources/plays/logo_three.tres") as Play
	if logo != null:
		plays.append(logo)
	return plays


static func plays_unlocked_by(players: Array[Player], existing: Array[Play]) -> Array[Play]:
	var present: Dictionary[StringName, bool] = {}
	for play: Play in existing:
		if play != null:
			present[play.id] = true
	var result: Array[Play] = []
	for player: Player in players:
		if player == null:
			continue
		for player_trait: PlayerTrait in player.traits:
			if player_trait == null:
				continue
			for play_id: StringName in player_trait.unlocked_play_ids:
				var resolved_id := &"logo_three" if play_id == LOGO_THREE_UNLOCK else play_id
				if present.has(resolved_id):
					continue
				var play := find_play(resolved_id)
				if play == null or play.special_mode != "card":
					continue
				present[resolved_id] = true
				result.append(play)
	return result


static func find_play(play_id: StringName) -> Play:
	for play: Play in all_special_plays():
		if play.id == play_id:
			return play
	return null


static func all_defined_specials() -> Array[Play]:
	return all_special_plays()


