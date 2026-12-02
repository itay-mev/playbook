# Draft ability and skill match audit

Audit scope: positional abilities and player skills offered by `CampaignRun` draft candidates. Draft candidates get the ability matching their position and zero to two unique catalog skills; each skill independently has a 1-in-8 Plus roll. The match resolver applies these through `_apply_ability`, `_apply_player_skills`, and `_apply_rebounder_skills`.

## Positional abilities

| Draft ability | In-match effect and reachable trigger | Regression evidence |
| --- | --- | --- |
| PG — Floor General | First accepted non-defensive role for that player in a possession discounts the call by one (minimum cost is clamped by call resolution). Normal set play or shot as handler is reachable. | `test_floor_general_discounts_only_the_first_legal_call_each_possession`; `test_replacing_ability_on_a_player_changes_its_effect` |
| SG — Sharpshooter | Adds 15 percentage points when the player is the shooter on a 3-point play. Catch-and-shoot and ordinary threes are reachable. | `test_sharpshooter_adds_fifteen_percentage_points_only_to_the_shooters_threes` |
| SF — Lockdown | When named as defender, supplies the forced-turnover chance (35% baseline, scaled by Steal). The playable match/opponent policy names matched defenders on contested calls; reset is intentionally uncontested. | `test_lockdown_turnover_uses_the_next_scheduled_possession_and_cannot_extend_the_game` |
| PF — Glass Cleaner | When a shooter, partner, screener, or roller participates, sets an offensive-rebound chance and that player as rebounder on a miss. Players can be named as screeners on Pick and Roll or as shooter/partner on shots. | `test_glass_cleaner_rebounds_a_miss_without_resetting_calls_hand_or_chain` |
| C — Rim Protector | As defender, reduces the opponent's scored points by one and improves paint contest/block chance with above-neutral defense stats. As shooter, a tagged post shot gains 20 percentage points and one extra exhaustion. Both defensive matchups and Post Up → post finish are reachable. | `test_rim_protector_reduces_contested_points_and_boosts_only_post_shots` |

The campaign draft assigns positional ability by the candidate's position and restores that mapping when loading the selected player. `GameState` calls ability hooks for shooter/receiver, handler, passer, partner/screener, live roller, and named defender, so each role used above is part of normal resolution.

## Skills

Normal and Plus refer to the two records draft cards can display. Plus retains the normal effect and adds the listed upgrade.

| Skill | Normal effect / trigger | Plus effect / trigger | Regression evidence |
| --- | --- | --- | --- |
| Sniper | +10% on catch-and-shoot three. | +20%; made shot also gains one Heat. | `test_shooting_skills_stack_and_stop_at_guaranteed_make` |
| Slasher | +10% on a driving-layup finish. | +20% and removes the paint contest multiplier. | `test_shooting_skills_stack_and_stop_at_guaranteed_make` |
| Post Technician | +10% on a post-tagged shot. | +20% and halves exhaustion gained by the shooter. | `test_post_technician_plus_reduces_exhaustion_and_normal_does_not` |
| Brick Wall | +10% to the handler's shot following a live screen, with the skill holder as screener. | +15%; a resulting make banks one call for the next possession. | `test_brick_wall_bonus_is_limited_to_handler_or_roll_man_and_banks_refund` |
| Dimer | +10% to a teammate's shot after a qualifying pass by the holder. | +20%; qualifying pass also prevents interception. | `test_dimer_applies_to_last_passer_and_plus_stops_interceptions` |
| Ankle Breaker | On an isolation call by the holder, adds +10% make chance and halves turnover pressure. | +20% and banks one call after a make. | `test_ankle_breaker_halves_steal_pressure_and_banks_made_iso_refund` |
| Clutch | +10% on the holder's shot in the last two possessions when the score is within five. | +20%; also permits a Heat Check at one below full Heat. | `test_clutch_is_late_close_and_plus_unlocks_heat_check_early` |
| Board Crasher | When the player is the offensive rebounder, adds 10% rebound chance after a miss. | +20%; offensive rebound also banks one call for the next possession. | `test_board_crasher_and_eraser_add_event_contingent_calls` |
| Clamps | When the holder is the named defender on a contested jumper, subtracts 10% make chance. | −20%; a contested miss then has a 20% turnover chance. | `test_clamps_deadeye_and_relocator_modify_contest_math` |
| Eraser | When the holder is the named defender against a paint shot, adds 10% block chance. | +20%; a block banks one call for the defending side's next possession. | `test_board_crasher_and_eraser_add_event_contingent_calls` |
| Deadeye | On the holder's contested jumper, caps the contest multiplier at 0.5. | Removes the contest multiplier. | `test_clamps_deadeye_and_relocator_modify_contest_math` |
| Relocator | On the holder's shot tagged `cut` or `spot_up`, adds 10% make chance. | +20%; on the player's first play-through that possession, makes the shot open (zero contest multiplier). | `test_clamps_deadeye_and_relocator_modify_contest_math` |

Trigger availability checked against the normal match playbook: catch-and-shoot, driving finishes, post actions, screen continuation, kick-out/perimeter pass, isolation, late-game shots, rebounds, contested paint/jump shots, cuts, and spot-ups all have reachable match actions. The skill picker does not restrict by position. Any drafted player can handle a call after Reset Offense, receive a screen assignment, become the receiver/shooter, or serve as a named matched defender; each narrow skill therefore has a role path for a player at every position. Plus-specific effects are consumed by make, rebound, block, or heat-check resolution paths, rather than only appearing in preview data. The coverage named above includes real `resolve_call` assertions for event-dependent effects; other tests assert preview values and the accepted/rejected trigger conditions. A draft-generated PG with normal Dimer is also selected into a five-player lineup, passed through `AlphaMatch.start`, and verified on a live Pick and Roll → Kick-Out Three offer/resolution against a no-skill control.

## Findings only: trait display

Traits are a separate system and are out of scope for changes in this issue. Draft cards explicitly append “Planned specials (not available yet)” for trait-unlocked special plays. Comparing trait resource effects with runtime consumers also found unimplemented trait hooks, including Stoic's `ignore_negative_state` and `ignore_pressure`, Gunner's `non_shooting_play` and `doubled` drawbacks, Enforcer's `foul_limit`, and Showman's `team_heat_gain` / `opponent_transition` effects (the current campaign team-heat path does not read those effect records, and no flashy-miss transition consumer exists). These are trait-catalog/display gaps for the separate trait work; they are not positional abilities or skills from the requested 17-item audit.

## Conclusion

All five positional abilities and all twelve skills have a wired effect with a reachable normal-match trigger. No draft ability or skill was removed. The GUT regressions listed above protect the effect paths and prerequisite cases.
