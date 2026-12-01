extends RefCounted

const Catalog := preload("res://scripts/player_appearance_catalog.gd")
const SEED_DOMAIN := "opponent_appearance_v1"


## Returns a read-only field-to-catalog-ID mapping for one opponent.
## A field with no available options uses the catalog's empty ID.
static func generate(
	campaign_seed: int,
	team_id: String,
	player_id: String,
	catalog: Catalog,
) -> Dictionary[String, String]:
	var profile: Dictionary[String, String] = {}
	for field: String in Catalog.FIELDS:
		var entries: Dictionary = catalog.options.get(field, {})
		var option_ids := entries.keys()
		if option_ids.is_empty():
			profile[field] = ""
			continue

		option_ids.sort()
		var seed_input := JSON.stringify([SEED_DOMAIN, str(campaign_seed), team_id, player_id, field])
		var sample := seed_input.sha256_buffer().decode_u32(0)
		profile[field] = option_ids[sample % option_ids.size()]

	profile.make_read_only()
	return profile
