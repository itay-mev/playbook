# Alpha possession resolution

The match starts with the player team. The default is eight scheduled possessions per side, alternating sides until the buzzer. Each new possession draws up to five plays and starts with three Play Calls. A queued Fast Break bonus adds one call to that side’s next possession. Multiple copies can queue only one bonus per side.

## Calls and ball ownership

- Setup calls such as Pick and Roll spend their effective cost, discard the card, record their participants and tags, and leave the offense active. They award no points or heat and use no shot roll. A named defender can still force a turnover before the setup resolves.
- A made shot applies its resolved points and gives the named shooter one heat if points were awarded, subject to their heat cap. The shot closes the possession immediately. Unspent calls and the remaining hand do not carry over.
- Every miss records a rebound. On a successful Glass Cleaner roll, the involved shooter or partner whose ability supplied the strongest positive chance gets the board. The default chance is 35%, applied after the shot roll. If the chances tie, the shooter takes precedence because their hook runs first. The rebounder becomes the ball handler and keeps the remaining calls, hand, and previous-play tag.
- On a defensive board, the declared defender takes the rebound when one was supplied. Otherwise the first player on the defending roster gets it. The rebounder becomes the incoming possession’s starting handler. A possession without a named rebounder because the corresponding roster is empty still records the rebounding side.
- Lockdown can force a turnover before a shot or setup resolves. The default chance is 35% when a caller names the defender. The defender gets the ball and the offense ends once. The opponent policy names a defender for each call when the home roster is available.
- When there is no affordable legal call, the coach can use **End Possession**, which relinquishes the ball without a shot. Ending early with an affordable call works the same way and has a separate reason. The AI invokes the same relinquishment automatically when it runs out of eligible calls or reaches its existing limit of two accepted calls without completing the possession.
- Rejected calls publish nothing and leave the score, conditions, hand, calls, ball handler, possession and seeded random state intact.

Unmigrated plays keep the current call convention. The caller can name an eligible active-roster participant and, for supported plays, a partner. An omitted participant keeps the previous anonymous resolution for those plays. During the outlet phase, the current ball handler must run even an unmigrated call. An omitted participant defaults to that handler, so the original passer must get the ball back before taking a shot. A new possession without a specified incoming handler starts with the first player on its roster. The possession number is the round shared by the two teams, so pair it with the side to identify a possession. There is no active handler at the buzzer.

## Situational plays

`GameState.possession_context` holds the current side, ball handler, phase, offensive locations, and defensive read. The coarse locations are perimeter, paint, and unavailable. A new possession starts in set offense. PG, SG and SF start on the perimeter, and PF and C start in the paint. A change of possession clears the screen, read, and lane overrides and rebuilds formation for the incoming roster. An offensive rebound sets the offense around the rebounder and keeps the possession's existing hand, calls, and previous-play tag.

| Play | Required phase | Roles and outcome |
| --- | --- | --- |
| Pick and Roll | Set | The current handler drives, a distinct available teammate screens and rolls, and the phase becomes live screen. |
| Finish Drive | Live screen | The current ball handler continues the drive and takes a two-point shot. |
| Isolation Drive | Set | The current ball handler shoots. |
| Kick-Out Three | Live screen | The handler passes through the open help lane and the selected receiver shoots. |
| Kick-Out Pass | Live screen | The handler passes through the same open help lane, and the receiver keeps the ball in the outlet phase. |
| Return Pass | Outlet | The current handler can pass back to the original driver through an open lane, restoring set offense around the new handler. The pass uses a separate card and awards zero points. |
| Reset Offense | Live screen | The current handler spends a card and its effective call cost to restore set offense. |

The starter draws Pick and Roll, Kick-Out Three, Finish Drive, Corner Three, and Reset Offense on the opening possession. Kick-Out Pass and Return Pass remain available for authored flows and GUT fixtures.

Play resources declare required phases, role rules, passing-lane rules, and setup phase. `GameState.preview_call(hand_index, participant, partner, defender)` takes the same arguments as `resolve_call()`. On a contextual handler or screen play, the participant defaults to the current ball handler. An omitted screener defaults to the first available paint teammate, then the first other available teammate. On a pass, the participant selects the receiver and the current ball handler supplies the passer. The preview exposes the resolved roles, an `IllegalReason`, and the effective cost after ability discounts. The cost remains available when the budget is insufficient. A rejected phase or role assignment or a locked Heat Check has no computed cost and reports `-1`. Preview evaluation uses the same checks as resolution and leaves cards, calls, ability participation, and RNG intact.

The alpha's default live screen moves the handler and roller into the paint and lets the defense help off the first available perimeter teammate. It uses the defender in that teammate's position when possible and falls back to the first defender on the roster. A roster with no defenders has no help read. Callers can close or reopen the read with `set_defensive_read()`, change a teammate's spacing or availability with `set_location()`, and independently open or block a lane to a recipient with `set_passing_lane_blocked()`. In the playable demo, the opening player possession uses the default help read. On later screens the defense stays home, so the handler can finish or reset when those cards return to the hand. The helping defender represents the tactical read. The optional call defender still represents the player contesting the action or forcing a turnover.

## Event contract

`GameState.resolve_call()` returns a `CallOutcome` with the primary result and an ordered array of `PossessionEvent` values. `resolve_end_possession()` returns the event array directly. The `call_play()` and `end_possession()` wrappers return the primary result or discard the events respectively. An invalid call or end request after the buzzer yields no events.

| Resolution | Order |
| --- | --- |
| Setup | `CALL_ACCEPTED` → `SETUP_RESOLVED` |
| Make | `CALL_ACCEPTED` → `SHOT_MADE` → `POSSESSION_ENDED` → `POSSESSION_STARTED` or `BUZZER` |
| Offensive board | `CALL_ACCEPTED` → `SHOT_MISSED` → `REBOUND` |
| Defensive board | `CALL_ACCEPTED` → `SHOT_MISSED` → `REBOUND` → `POSSESSION_ENDED` → `POSSESSION_STARTED` or `BUZZER` |
| Forced turnover | `CALL_ACCEPTED` → `TURNOVER` → `POSSESSION_ENDED` → `POSSESSION_STARTED` or `BUZZER` |
| Relinquishment | `TURNOVER` → `POSSESSION_ENDED` → `POSSESSION_STARTED` or `BUZZER` |

Each event identifies its side and possession number. `CALL_ACCEPTED` carries the play ID, acting participant, optional partner, and optional defender. Setup and shot events carry the play ID and acting participant, and `SHOT_MADE.points` is the actual score delta. Play events also carry the resolved handler, screener, passer, receiver, and shooter when applicable. In a passing play, `CALL_ACCEPTED.ball_handler` is the passer, and the resolved setup or shot event carries the receiver as `ball_handler`. The shot event's `actor` and `shooter` identify the player who attempted the shot. `REBOUND` and `TURNOVER` identify the side taking the ball, the receiving player when available, and the play ID when a call caused the outcome. In a possession transition, `POSSESSION_ENDED` identifies the outgoing offense and `POSSESSION_STARTED` identifies the incoming offense and its starting `ball_handler`. `BUZZER` identifies the final scheduled offense and has no ball handler. Turnovers and transition events carry their reason.

Play events also carry the selected `Play` resource for presentation. `CALL_ACCEPTED.previous_handler` records the ball owner before the call. This lets the court show a transfer when a legacy shot names a different shooter from the previous handler.

## Opponent decisions and playback

By default, a configured opponent resolves synchronously on handoff for simulation callers. Its events follow the away `POSSESSION_STARTED` in the same batch. The playable scene starts the match with `auto_run_opponent` set to false and consumes a handoff before calling `GameState.step_opponent()`. Each step returns one accepted call's outcome events or the normal relinquishment events. It returns an empty array on a home turn, at the buzzer, or without an opponent roster. Stepping makes no extra random rolls for playback.

The policy looks for a legal continuation matching the current screen or outlet phase. It otherwise considers cards in hand order and rotates its starting participant through the roster. For a screen it tries the shared default screener before checking other teammates. It names the home defender in the acting player's position when available and falls back to the first home starter. The same call preview and resolver used for home calls enforce roles, spacing, lanes, cost, and heat. A make, defensive rebound, or forced turnover hands off immediately in the simulation. After two accepted calls the policy relinquishes any remaining possession. The demo opponent keeps its existing playbook.

The court uses the same basket for both teams and swaps their offensive and defensive spots at a handoff. It uses the resolved side to bind each player marker. Both teams play the same screen, pass, shot, rebound, turnover, and handoff animations. The visible score advances by the resolved points when the shot lands. Coach input and the result wait for the current sequence to finish.
