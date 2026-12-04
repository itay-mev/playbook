# Alpha possession resolution

Each quarter starts with the player team and alternates sides for five scheduled possessions per team. The buzzer follows the 40th scheduled possession, the opponent's fifth in Q4. Score, player condition, and deck state carry across quarters. Each new possession draws up to five plays and starts with three Play Calls. A defensive rebound or forced steal opens a transition read for the incoming handler. Only the first accepted call can use that read. Fast Break banks one extra call for that side's next scheduled possession once a shot is attempted, including on a miss. An intercepted break earns no extra call.

## Calls and ball ownership

- Setup calls such as Pick and Roll spend their effective cost, discard the card, record their participants and tags, and leave the offense active. They award no points or heat and use no shot roll. A named defender can still force a turnover before the setup resolves.
- A made shot applies its resolved points and gives the named shooter one heat if points were awarded, subject to their heat cap. The shot closes the possession immediately. Unspent calls and the remaining hand do not carry over.
- Every miss records a rebound. On a successful Glass Cleaner roll, the shooter or eligible partner with the strongest chance gets the board. On shots from a live screen, the roller can crash the glass while still in the paint. The default chance is 35%, applied after the shot roll. If the chances tie, the shooter takes precedence because their hook runs first. The rebounder becomes the ball handler and keeps the remaining calls, hand, and previous-play tag.
- On a defensive board, the declared defender takes the rebound when one was supplied. Otherwise the first player on the defending roster gets it. The rebounder becomes the incoming possession’s starting handler. A possession without a named rebounder because the corresponding roster is empty still records the rebounding side.
- Lockdown can force a turnover before a shot or setup resolves. The default chance is 35% when a caller names the defender. The defender gets the ball and the offense ends once. The live match and opponent policy name the defender matched to the acting player for contested calls. Reset Offense is uncontested. For a shooting pass or pop, that player is the receiver and shooter.
- When no legal call remains, the live match automatically relinquishes the ball without a shot using the standard `NO_LEGAL_CALL` turnover events. The AI invokes the same relinquishment automatically when it runs out of eligible calls or reaches its existing limit of two accepted calls without completing the possession.
- Rejected calls publish nothing and leave the score, conditions, hand, calls, ball handler, possession and seeded random state intact.

A new possession without a specified incoming handler starts with the first player on its roster. The match-wide `possession_number` is the round shared by the two teams, so pair it with the side to identify a possession. Events also record `quarter` and `quarter_possession_number`. The HUD switches to the incoming possession at its playback handoff. There is no active handler at the buzzer. Authored `GameState` fixtures can set a shorter possession limit and use a single quarter. Generic legacy resources still work in authored fixtures through the existing participant convention.

## Player attributes

A player may carry an optional `PlayerStats` resource with 19 attributes on the 0-99 2K scale: Close Shot, Driving Layup, Mid-Range Shot, Three-Point Shot, Free Throw, Pass Accuracy, Ball Handle, Speed With Ball, Interior Defense, Perimeter Defense, Steal, Block, Offensive Rebound, Defensive Rebound, Speed, Strength, Vertical, Stamina, and Aggression. A player without a sheet reads 50 in every attribute, and 50 is neutral: authored make chances, Glass Cleaner's 35%, and Lockdown's 35% stay exactly as authored. `AlphaMatch` gives starters and generated opponents position defaults between 40 and 90. Existing sheets and campaign saves that omit Aggression load it as neutral 50; the stat is appended to the serialized enum so existing numeric stat keys retain their meaning.

- A shot scales its authored `make_chance` by the play's `shot_stat` on a multiplier centered on 50. Paint shots then subtract the defender's Interior Defense, Block, and Vertical above 50; jumpers subtract Perimeter Defense above 50. Strength shifts paint finishes, Speed With Ball shifts layups, and Speed shifts transition shots.
- Pass Accuracy protects a passer's authored and forced turnover chance; Ball Handle and Speed With Ball protect drives. A defender's Steal above 50 adds pressure, and Lockdown scales its base chance by the defender's Steal.
- The best offensive rebounder among the shooter, partner, and screener adds Offensive Rebound above 50 and subtracts the defender's Defensive Rebound and Vertical above 50. When Glass Cleaner already named a rebounder, the same delta stacks on its 35%.
- Each positive exhaustion event rolls independently for Stamina avoidance. Chance is `clamp((Stamina - 50) / 49, 0, 1) * 70%`: below 50 it grants no avoidance, 50 preserves the old baseline, and 99 avoids 70% of events. The remaining 30% still produces fatigue, keeping exhaustion relevant over a full game. Trait exhaustion multipliers apply to the amount gained after an event passes its roll; fractional trait gains continue accumulating as before. Special post-attempt exhaustion uses the same avoidance roll.
- Earned fatigue is recorded at full value through six exhaustion points. Above six, each additional earned point contributes 25% of its value; fatigue has no hard maximum. The Stamina roll remains per positive event and happens before this soft cap, and skill adjustments and trait multipliers still apply before recording the resulting gain. A roster ring turns faint blue at six exhaustion.
- At each accepted resolved call, active players assigned to a role in that call reset their inactivity streak. Other active players on either team recover one exhaustion after two consecutive inactive calls. Named screen and rebound coverage count as participation. Bench reserves keep their existing bench and quarter-break recovery schedule. A rest tick that brings integer exhaustion to zero also clears its residual fractional fatigue.
- Aggression shifts defensive shooting-foul chance by 0.1 percentage points per point from 50. The ordinary 5% and Enforcer 10% baselines are unchanged at neutral Aggression; Hot Headed doubles defensive shooting-foul chance. Drives also draw non-shooting contact at an 8% base rate, modified by Aggression and doubled for Hot Headed. The fourth team foul in a quarter puts drive contact into a fixed two-shot bonus; team counts reset between quarters while personal counts persist. A made shooting foul scores the field goal and awards one and-one; a miss awards the normal two or three throws. Hard Foul remains a forced cancellation with the full trip. Speed also prices transition finishes, and Strength prices contact at the rim.

## Situational plays

`GameState.possession_context` holds the current side, ball handler, phase, offensive locations, and defensive read. The coarse locations are perimeter, paint, and unavailable. A new possession starts in set offense. The lead and wing spots are on the perimeter, and the PF and C spots are in the paint. A non-PG lead occupies the PG spot and shifts the preceding positions over by one spot. A change of possession clears the screen, read, and lane overrides and rebuilds formation for the incoming roster. An offensive rebound sets the offense around the rebounder and keeps the possession's existing hand, calls, and previous-play tag.

| Play | Call and read | Roles and shared court actions |
| --- | --- | --- |
| Pick and Roll | Set opener | The current handler uses the screen, a distinct teammate screens and rolls, and the screen stays live for the next read. |
| Finish Drive | Live screen finish | The handler continues the drive and attempts two. The roller can crash the glass. |
| Isolation Drive | Set finish | The handler drives and attempts two without a screen. |
| Kick-Out Three | Live screen finish | The driver passes through the help lane, and the open perimeter receiver catches and attempts three. |
| Kick-Out Pass | Live screen continuation | The same pass leaves the spaced receiver with the ball in the outlet phase. |
| Return Pass | Outlet continuation | The receiver passes back through an open lane to the original driver, resetting the set. |
| Reset Offense | Live screen or post continuation | The handler spends a call. The selected teammate holds or receives the ball as the lineup re-spaces around them. |
| Corner Three | Set finish | The handler passes to a spaced teammate who moves to the near corner and attempts three. |
| Catch and Shoot | Set finish | The handler passes to a spaced teammate who catches and attempts three from their spot. |
| Dribble Handoff | Set opener | The handler and a perimeter teammate meet for a direct exchange. The receiver keeps the ball and can run the next set call. |
| Pick and Pop | Set finish | A distinct teammate screens, moves to the arc, receives the handler's pass, and attempts three. |
| Post Up | Set opener | The handler feeds a teammate on the block, creating a post phase with the receiver holding the ball. |
| Post Fadeaway | Post finish | The post receiver moves away from the basket and attempts two. |
| Baseline Reverse | Post finish | The post receiver drives under the basket and attempts a reverse from the far side. |
| Fast Break | First call in transition | The player who won the ball drives ahead for two and banks the next-possession call on an attempt. |
| Trail Three | First call in transition | The break handler drives ahead and passes back to a trailing perimeter teammate for three. |
| Logo Three | Set Heat Check | The current handler must have full heat. The handler moves to logo range, spends the heat when attempting the shot, and attempts three. |
| Backdoor Cut | Deferred | Requires an off-ball defender denial read and a cut-behind-the-defender receiving lane. Both normal decks omit it. |
| Alley-Oop | Deferred as a standalone regular card | Highlight Reel's alley-oop variant is implemented as a lob, catch, and two-point finish. Both normal decks still omit a standalone Alley-Oop card. |

The starter opening hand stays Pick and Roll, Kick-Out Three, Finish Drive, Corner Three, and Reset Offense. Its later hands group transition cards with set options and Post Up with both post finishes. The opponent has its own deck with the Post Up and Baseline Reverse combo and the Pick and Roll follow-ups. Kick-Out Pass and Return Pass remain available for authored flows and GUT fixtures.

Play resources declare required phases, role rules, passing-lane rules, and setup phase. `GameState.preview_call(hand_index, participant, partner, defender)` takes the same arguments as `resolve_call()`. On a contextual handler or screen play, the participant defaults to the current ball handler. An omitted screener defaults to the first available paint teammate, then the first other available teammate. On a pass, the participant selects the receiver and the current ball handler supplies the passer. On Reset Offense, the participant selects the new handler. The default is the available PG or the current holder. The preview exposes the resolved roles, an `IllegalReason`, and the effective cost after ability discounts. The cost remains available when the budget is insufficient. A rejected phase or role assignment or a locked Heat Check has no computed cost and reports `-1`. Preview evaluation uses the same checks as resolution and leaves cards, calls, ability participation, and RNG intact.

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

Highlight Reel's alley-oop is the exception to the direct-shot sequence: after
`CALL_ACCEPTED` and `SPECIAL_SETUP`, a non-intercepted lob records `PASS` →
`CATCH` → `SHOT_MADE` or `SHOT_MISSED`. The explicit events carry the same play,
variant, passer, receiver, and shooter; a forced turnover happens before those
events. The no-look variant remains a setup pass (`SETUP_RESOLVED`) and arms
the existing next-made-shot heat bonus.

Each event identifies its side and possession number. `CALL_ACCEPTED` carries the play ID, acting participant, optional partner, and optional defender. Setup and shot events carry the play ID and acting participant, and `SHOT_MADE.points` is the actual score delta. Play events also carry the resolved handler, screener, passer, receiver, and shooter when applicable. In a passing play, `CALL_ACCEPTED.ball_handler` is the passer, and the resolved setup or shot event carries the receiver as `ball_handler`. The shot event's `actor` and `shooter` identify the player who attempted the shot. `REBOUND` and `TURNOVER` identify the side taking the ball, the receiving player when available, and the play ID when a call caused the outcome. In a possession transition, `POSSESSION_ENDED` identifies the outgoing offense and `POSSESSION_STARTED` identifies the incoming offense and its starting `ball_handler`. `BUZZER` identifies the final scheduled offense and has no ball handler. Turnovers and transition events carry their reason.

A special play inserts `SPECIAL_SETUP` after `CALL_ACCEPTED`, before its setup, shot, or free-throw events: the player who owns the special comes to the ball and takes it, and each special gets its own setup scenario (the free-throw line for Ice in His Veins, the rim for Poster Attempt, and so on). A forced shooting foul (Hard Foul) inserts the same beat for the fouling defender before the free-throw trip. Audible has no on-court resolution and Intimidator is a passive, so neither gets a setup beat.

Play events also carry the selected `Play` resource for presentation. `CALL_ACCEPTED.previous_handler` records the ball owner before the call. This lets the court show a transfer when a legacy shot names a different shooter from the previous handler.

## Opponent decisions and playback

By default, a configured opponent resolves synchronously on handoff for simulation callers. Its events follow the away `POSSESSION_STARTED` in the same batch. The playable scene starts the match with `auto_run_opponent` set to false and consumes a handoff before calling `GameState.step_opponent()`. Each step returns one accepted call's outcome events or the normal relinquishment events. It returns an empty array on a home turn, at the buzzer, or without an opponent roster. Stepping makes no extra random rolls for playback.

The policy looks for an available transition call or a legal continuation matching the live screen, post or outlet phase. It otherwise considers cards in hand order and rotates its starting participant through the roster. For a screen it tries the shared default screener before checking other teammates. It names the home defender in the acting player's position when available and falls back to the first home starter. The same call preview and resolver used for home calls enforce roles, spacing, lanes, cost, and heat. A make, defensive rebound, or forced turnover hands off immediately in the simulation. After two accepted calls the policy relinquishes any remaining possession. The demo opponent calls from its contextual playbook.

The court uses the same basket for both teams and swaps their offensive and defensive spots at a handoff. It uses the resolved side to bind each player marker. Both teams use the same movement, ball exchange, pass, shot, rebound, turnover, and handoff primitives. The card's motion and the event's resolved roles determine the order and who moves or handles the ball. The visible score advances by the resolved points when the shot lands. Coach input and the result wait for the current sequence to finish.
