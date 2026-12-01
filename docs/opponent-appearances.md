# Opponent appearance profiles

Call `generate(campaign_seed, team_id, player_id, catalog)` with the same appearance catalog used by the renderer. Pass stable roster IDs for the team and player. The result is a read-only dictionary from catalog field names to option IDs. The match supplies the team kit and the court markers supply jersey numbers. [Generator API](../scripts/opponent_appearance_generator.gd)

The generator hashes a versioned tuple of the campaign seed, team ID, player ID, and field, then samples the field's available IDs in sorted order. The same seed, IDs, and catalog option sets reproduce the profile independently of roster and catalog iteration order. Removing an option limits later generation to the remaining options. A field with an empty or missing option set returns the same empty ID as the catalog resolver. The shipped catalog supplies options for every field.

Confirming the Starting Five creates the campaign and supplies its seed to the live match. The match generates each opponent profile using the alpha opponent team ID and the bound player's ID. An authored player without an ID can use its saved resource path. Anonymous players and standalone matches use the existing default slot appearances.

Restart and repeat opponents within the in-memory campaign recompute the same profiles using the existing seed and stable IDs. The alpha does not save campaign appearances across application launches or catalog changes.
