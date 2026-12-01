# Opponent appearance profiles

Call `generate(campaign_seed, team_id, player_id, catalog)` with the same appearance catalog used by the renderer. Pass stable roster IDs for the team and player. The result is a read-only dictionary from catalog field names to option IDs. Team kit and jersey numbers come from the roster when a match renders the profiles. [Generator API](../scripts/opponent_appearance_generator.gd)

The generator hashes a versioned tuple of the campaign seed, team ID, player ID, and field, then samples the field's available IDs in sorted order. The same seed, IDs, and catalog option sets reproduce the profile independently of roster and catalog iteration order. Removing an option limits later generation to the remaining options. A field with an empty or missing option set returns the same empty ID as the catalog resolver. The shipped catalog supplies options for every field.

Campaign setup can retain the generated profiles by stable team and player ID and pass them to match presentation. Persist the resolved IDs with the campaign if existing appearances need to survive catalog changes between builds. Campaign roster and match integration are tracked in [issue #56](https://github.com/itay-mev/playbook/issues/56).
