# Special play effect audit (#205)

This audit follows the card resources through `GameState` offer/preview and
resolution, authoritative `PossessionEvent` values, and replay beats. The GUT
references below are the regression evidence for each described effect. The
resource descriptions remain the player-facing contract; the more detailed
proposal and defaults are in [Special plays](special-plays.md).

| Play | Effect traced to resolution | Evidence |
| --- | --- | --- |
| Bully Ball | +15 percentage points, +5 points of shooting-foul chance, and Hot Headed's offensive-foul risk; the resolved make uses a post contact finish. | `test_aggressive_special_bonuses_and_foul_chances_are_in_preview`; `test_poster_attempt_recoils_the_actual_defender_and_bully_ball_has_contact` |
| Poster Attempt | +10 percentage points and +10 points of shooting-foul chance; its setup moves the shooter to the rim and a make plays the poster finish against the resolved defender. | `test_aggressive_special_bonuses_and_foul_chances_are_in_preview`; `test_setup_beat_moves_poster_to_the_rim_and_hands_him_the_ball`; `test_poster_attempt_recoils_the_actual_defender_and_bully_ball_has_contact` |
| Ice in His Veins | Close-and-late gate is checked; the Stoic shot ignores pressure, and the setup/shot/free-throw path preserves the selected play. | `test_second_chance_and_close_late_specials_require_their_trigger`; `test_stoic_ignores_negative_field_goal_state_and_free_throw_pressure` |
| Captain's Huddle | The Leader can use it once per game; accepted setup applies one team heat and emits its setup event. | `test_huddle_once_gate_and_quarterback_transition_are_previewed`; `test_each_card_special_gets_its_own_setup_scenario` |
| Hero Ball | Requires Ball Hog handler; adds 20 points of make chance and 10 exhaustion after an attempted shot; special setup and drive-to-rim shot are presented. | `test_hero_ball_and_workhorse_apply_their_distinct_resolution_rules`; `test_hero_ball_shot_beats_drive_to_the_rim` |
| Audible | Only offered when a replacement draw is possible; acceptance discards one card and draws its replacement for the next decision. | `test_audible_is_offered_only_when_it_can_discard_and_replace_a_card` |
| Quarterback | Requires a transition read; accepted outlet setup transfers handler and preserves exactly one transition finish call. | `test_huddle_once_gate_and_quarterback_transition_are_previewed` |
| Second Chance | Requires the offensive-rebound phase, adds 15 points of make chance, and resolves as a two-point putback. | `test_second_chance_and_close_late_specials_require_their_trigger` |
| Logo Three | Requires full heat; the attempt uses the authored three-point value and spends the heat on attempt. | `test_logo_three_requires_full_heat_on_the_actual_ball_handler` |
| Workhorse | Sets make chance to 100%, awards two points without consuming a shot RNG roll, and shows an owner-to-ball-handler setup pass when needed. | `test_hero_ball_and_workhorse_apply_their_distinct_resolution_rules`; `test_workhorse_guaranteed_make_does_not_consume_shot_rng`; `test_workhorse_setup_is_a_pass_from_the_ball_handler` |
| Highlight Reel | Alley-oop offers name a distinct receiver/shooter and the current handler as passer; either the passer or shooter can satisfy Showman eligibility. Its shot event retains `alley_oop`; replay turns that into a high lob, catch, two-point shot, and two-hand dunk on a make. The no-look variant remains a setup pass and arms the next made shot's bonus. Both variants double turnover chance. | `test_highlight_reel_alley_oop_is_a_lob_catch_and_two_point_shot`; `test_highlight_reel_lob_uses_visible_arc_before_receiver_catches`; `test_shot_beats_carry_the_special_variant_from_the_event`; `test_showman_flashy_make_reads_team_heat_effect_and_miss_hands_off_transition` |
| Hard Foul | Reaction cancels the field-goal result, charges the Enforcer foul, and resolves the normal two/three-shot trip with setup before free throws. | `test_hard_foul_setup_precedes_free_throw_trip` |
| Intimidator | Passive Enforcer effect halves opponents' individual heat gain while active; it has no card-call or setup beat. | `test_intimidator_halves_individual_heat_from_a_made_opponent_shot` |
| Dagger | Close-and-late gate applies; a made three drains one heat from the hottest opposing active player. | `test_dagger_drains_the_hottest_opponent_only_after_a_make` |
| Instant Offense | Requires an eligible bench entry and is once per entry; adds 20 points of make chance. Its two-point variant drives to the rim, while its three-point variant remains at the arc and carries three points in the shot event. | `test_instant_offense_stays_available_after_first_possession_bonus_expires`; `test_resolved_instant_offense_events_carry_their_variant_and_points`; `test_instant_offense_two_point_shot_drives_but_three_point_variant_stays_on_the_perimeter` |

The special card's effect is applied in preview/resolution before outcome events
are emitted. `CALL_ACCEPTED` keeps the selected play and roles; setup, shot,
rebound, turnover, and free-throw events carry the play and variant needed by
the replay adapter. Rejected or unavailable offers still produce no events.

Highlight Reel was the observed miss in this audit: its alley-oop offer had a
shot and finish style, but no lob transfer. The fix models the current handler
as passer, requires a distinct receiver, and permits Showman eligibility on
either the passer or receiver/shooter. It carries the variant through the shot
event and adds a visibly arcing pass before the catch and finish.
No standalone Alley-Oop card or additional dunk variant is introduced.

The display capture used during implementation resolves a real legal offer and
animates its authoritative replay events. The committed regression coverage
checks the explicit receiver offer, two-point shot, event order, variant, and
lob arc without depending on a local ignored fixture or display server. A
representative contact case remains covered by Poster Attempt's resolution and
replay assertions in `test_poster_attempt_recoils_the_actual_defender_and_bully_ball_has_contact`.
