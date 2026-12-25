# Coaching a campaign

This is the design authority for #328. It supersedes the earlier possession prompts, finish cards, automatic turnovers on an empty hand and provisional economy. The existing campaign stays playable while the new rules are verified separately.

## What the coach does

Choose a named coach, build a roster and start each match with a plan. A good setup can run for the entire game without another card. Players read the floor and choose the finish. Spot a pattern, exploit a scheme that works against this opponent and change it when needed. Tactical changes should matter. Keep the overall skill of draft alternatives reasonably close so roster fit counts without the luck of one exceptional offer dominating the run. Opponent coaching adjustments come later. There is no assistant coach or unsolicited opportunity timer. Judge a decision by the basketball and the result.

The custom engine currently uses 90-second quarters, a 24-second shot clock with a 14-second offensive rebound reset and 45-second overtime periods. Keep play moving through makes, misses and changes of quarter. The coach has four timeouts per half, with a fresh allocation at halftime. Unused first-half timeouts expire. A request takes effect at the next possession boundary. Manual pause does not grant a stoppage.

## The deck

Three playable families give four labels. **Assignment** directs particular players. **Adjustment** changes behavior. **Scheme** has two types, **Offensive Scheme** and **Defensive Scheme**. A **Tendency** is a permanent run effect, positive or negative, usually awarded blind. It never occupies a hand slot, costs energy or gets played or discarded. The player rating model also uses the word tendency for preferences derived from ratings. Keep those preferences separate from collected Tendencies.

Every run starts with one copy of each of these ten cards plus the chosen coach’s grants.

| Group | Shared cards |
| --- | --- |
| Defense | 3-2 Zone, Pressure Man, Pressure Man Court Press |
| Offense | Pick and Roll, Isolation, Space and Pace |
| Assignments | Reset, Weak Link |
| Adjustments | Switch On, 3&D |

## When cards work

| Moment | What happens |
| --- | --- |
| Match setup | Shuffle, draw five and start with three Play Calls. Set up to one scheme on each side from hand. Adjustments and Assignments are optional. |
| Possession start | Refresh to three Play Calls. Activate instructions due on this possession. Run the plan even with no playable cards. No routine redraw. |
| Live ball | Accept Assignments and Adjustments at any time. Pay once and queue them. Never rewrite the current possession, a shot in flight or a replay. Offensive instructions take effect on your next offense. Defensive instructions take effect on your next defense. |
| Made basket | Play continues immediately. The other side recovers the ball and brings it up. |
| Stoppage or timeout | Refresh to three Play Calls. Draw up to five if below five. Keep larger hands. Change either or both schemes. Allow **one** Assignment or Adjustment total. Allow up to three exchanges, each discarding one card and drawing a replacement. |
| Always | Hand limit ten. Show the discard pile and the remaining deck including copies. Never reveal future draw order. Multiple schemes can be in the deck. Only one per side is active and only setup or a stoppage can change it. |

All schemes cost **1**. Defense has five zones (3-2, 2-3, 1-3-1, 2-1-2, 1-2-2), Pressure Man, Sagging Man and four full-court presses (1-2-1-1, 2-2-1, 1-2-2, Pressure Man). Offense has Pick and Roll, Pick and Pop, Isolation, Space and Pace, Princeton, Motion, Read and React and Dribble-Drive. A scheme describes the system, never a guaranteed finish.

## Assignments

| Card | Cost | Instruction |
| --- | ---: | --- |
| The Box | 1 | Pick a defender to guard the opposing top scorer. The defender gets +5 Defense for three possessions. |
| Weak Link | 1 | Pick your attacker and an opposing defender. Seek that matchup. Gain +5 Driving and +5 Strength only while that defender guards the attacker. |
| Reset | 2 | Clear all Assignments. Draw two cards. Costs one less during a stoppage. |
| Shut Down | 2 | Double the chosen opponent while they hold the ball. Costs one less during a stoppage. |
| Interim Point Guard | 1 | The selected player brings up the ball and gains +3 Passing through the end of the quarter. |

## Adjustments

| Card | Cost | Instruction |
| --- | ---: | --- |
| Chauffeur | 1 | The selected defender always guards the opposing ball bringer. |
| Paint Bullies | 1 | Your center and power forward crowd the paint for every rebound. |
| 3&D | 1 | The selected player rotates to the open-side wing on offense and marks the chosen opponent on defense. |
| Switch On | 2 | Two selected teammates exchange defensive assignments. Costs one less during a stoppage. |

## Permanent Tendencies

| Name | Effect |
| --- | --- |
| Locker Room Issues | All players lose 1 Passing. |
| Glue | All players gain 2 Passing. |
| Winning Culture | All players gain 2 Stamina while trailing. |
| Game Time | Add 10 Three-Point to attempts on your final offensive possession of the fourth quarter. Both teams get one eligible trip under the fixed schedule. |
| Off the Dribble | Ball handlers prefer shooting. Unassisted attempts get +1 Three-Point or +1 Mid-Range as applicable. Determine eligibility before the result, even on misses. |

## Coach examples

Use fictional names in place of archetype labels. These are initial designs, with more coaches and cards to follow.

| Coach | Starting additions | Ability |
| --- | --- | --- |
| Józef Seweryn | Paint Bullies | On defense, active players get +1 Stamina and Strength. Each consecutive team rebound adds one to both bonuses. An opposing rebound resets the bonus to +1. |
| Ike Joel | None specified | Open threes gain +3 Three-Point. Double the bonus after the team’s last three-point attempt missed. |
| Terance Caelan | None specified | In a Zone, active guards get +2 Steal, forwards +2 Defense and centers +2 Block. |
| Harley Ramsey | None specified | In a full-court Press, all players get +5 Stamina and +3 Defense. |
| Kyro Austin | Pick and Roll and Pick and Pop | After a screen is set, the handler gets +3 Speed with Ball and +2 Three-Point. The screener gets +5 Strength during the screen. |

## Text and data

Edit names, descriptions, amounts, costs, tags, durations, starting cards and grants in JSON. Stable IDs keep wording separate from saved identity. Mark up named mechanics and stats so the interface can highlight them. Keep each description short and explicit about who receives an effect, what triggers it, the amount, and when it ends. Never show a promised make or ask for the finish. Validate references, targets and values before a match. New behavior still needs basketball code.

## Prototype interpretations to test

These details were not all specified. Keep them easy to revisit.

- Setup and called timeouts use the stoppage limits. Neither scores nor period changes grant an extra draw, scheme change or discard. The final buzzer ends the game.
- A team without a drawn scheme plays a basic system on that end. Duplicate grants add copies, so Kyro has two copies of Pick and Roll. Played cards recycle through discard when the draw pile runs out. A scheme stays installed until replaced. Count copies, never display shuffle order and never exceed ten.
- Treat ongoing instructions without an explicit end as lasting until replaced, cleared or the match ends. Count The Box bonus on defensive possessions. Reset clears your Assignments, preserving Adjustments and schemes. Resolve the draw when played. Never count the current trip toward a queued duration. Revalidate targets after substitutions.
- Map Defense to Interior and Perimeter Defense, Driving to Driving Layup, Passing to Pass Accuracy and Kyro’s speed to Speed with Ball. Use the existing 0–99 rating limits. Ike refers to the most recent team three-point attempt. Test these interpretations before balancing.
- The five named coaches illustrate the new pool. Do not silently relabel old save IDs. Review the remaining coaches, rewards, upgrades, pending picks, Game IQ, clocks and backwards compatibility before converting live runs.

## Editing the preview

[resources/coaching.json](../resources/coaching.json) is the editable source. Change a display name without changing its stable key. Entry order does not choose the next draw. The shared list and coach grants are arrays of IDs, including any extra copies. The preview uses a separate catalog from the eight legacy coach IDs.

- Cards have a kind, cost, ordered target roles, tags and effect values. A double ally target requires two different teammates. Scheme tags distinguish a Zone from a Press even when both use a 1-2-2 alignment.
- In a description, write `[Zone]` or `[Passing]` for a highlighted term. Use `{+passing}` to print a signed bonus or `{possessions}` for an unsigned duration. The numbers come from that entry’s `values`. A draw count or stoppage discount uses its own field. For example, changing Glue’s passing value from 2 to 3 also changes its text to “All players get +3 Passing.”
- `coaching_catalog.gd` validates the file, resolves placeholders and returns plain text with character ranges for emphasis. It rejects unknown mechanics, missing references, malformed values, reused IDs across collections and incompatible targets. Use a JSON editor that checks duplicate object keys before saving. New effect or route IDs require corresponding simulation logic. Changing a name does not invent new behavior.
- Scheme copy describes the design target. Opening a slot for a scheme and playing its complete basketball motion are separate milestones. The campaign still uses its original scenes, coach resources and slots until the conversion review.
