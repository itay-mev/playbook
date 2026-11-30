# Alpha possession resolution

The match starts with the player team. The default is eight scheduled possessions per side, alternating sides until the buzzer. Each new possession draws up to five plays and starts with three Play Calls. A queued Fast Break bonus adds one call to that side’s next possession. Multiple copies can queue only one bonus per side.

## Calls and ball ownership

- Pick and Roll is an alpha setup call. It spends its effective cost, discards the card, records its participants and tags, and leaves the offense active. It awards no points or heat and uses no shot roll. A named defender can still force a turnover before the setup resolves. The other current play resources remain shots.
- A made shot applies its resolved points and gives the named shooter one heat if points were awarded, subject to their heat cap. The shot closes the possession immediately. Unspent calls and the remaining hand do not carry over.
- Every miss records a rebound. On a successful Glass Cleaner roll, the involved shooter or partner whose ability supplied the strongest positive chance gets the board. The default chance is 35%, applied after the shot roll. If the chances tie, the shooter takes precedence because their hook runs first. The rebounder becomes the ball handler and keeps the remaining calls, hand, and previous-play tag.
- On a defensive board, the declared defender takes the rebound when one was supplied. Otherwise the first player on the defending roster gets it. The rebounder becomes the incoming possession’s starting handler. A possession without a named rebounder because the corresponding roster is empty still records the rebounding side.
- Lockdown can force a turnover before a shot or setup resolves. The default chance is 35% when a caller names the defender. The defender gets the ball and the offense ends once. The existing AI does not supply a defender.
- When there is no affordable legal call, the coach can use **End Possession**, which relinquishes the ball without a shot. Ending early with an affordable call works the same way and has a separate reason. The AI invokes the same relinquishment automatically when it runs out of eligible calls or reaches its existing limit of two accepted calls without completing the possession.
- Rejected calls publish nothing and leave the score, conditions, hand, calls, ball handler, possession and seeded random state intact.

Shot and setup participants keep the current call convention. The caller can name an eligible active-roster participant and, for supported plays, a partner. A caller that omits the participant still gets the anonymous resolution supported by the previous API. A new possession without a specified incoming handler starts with the first player on its roster. The possession number is the round shared by the two teams, so pair it with the side to identify a possession. There is no active handler at the buzzer.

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

Each event identifies its side and possession number. `CALL_ACCEPTED` carries the play ID, acting participant, optional partner, and optional defender. Setup and shot events carry the play ID and acting participant, and `SHOT_MADE.points` is the actual score delta. `REBOUND` and `TURNOVER` identify the side taking the ball, the receiving player when available, and the play ID when a call caused the outcome. In a possession transition, `POSSESSION_ENDED` identifies the outgoing offense and `POSSESSION_STARTED` identifies the incoming offense and its starting `ball_handler`. `BUZZER` identifies the final scheduled offense and has no ball handler. Turnovers and transition events carry their reason.

When an opponent roster is configured, the AI resolves synchronously on handoff. Its events appear after `POSSESSION_STARTED` for that side, including the final handoff or buzzer. Playback consumers can use the events in order even when the live game state has already advanced. With an empty opponent roster, callers can step the next possession themselves. Situational legality, role assignment, and asynchronous court presentation are covered by the subsequent overhaul tickets.
