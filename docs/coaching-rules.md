# Coaching a campaign

These rules describe the custom engine in `engine/`.

## What the coach does

Choose a named coach, build a roster and start each match with a plan. A good setup can run for the entire game without another card. Players read the floor and choose the finish. Spot a pattern, exploit a scheme that works against this opponent and change it when needed. Tactical changes should matter. Keep the overall skill of draft alternatives reasonably close so roster fit counts without the luck of one exceptional offer dominating the run. There is no assistant coach or unsolicited opportunity timer. Judge a decision by the basketball and the result.

The custom engine currently uses 90-second quarters, a 24-second shot clock with a 14-second offensive rebound reset and 45-second overtime periods. Keep play moving through makes, misses and changes of quarter. The coach has four timeouts per half, with a fresh allocation at halftime. Unused first-half timeouts expire. A request takes effect at the next possession boundary. Manual pause does not grant a stoppage.

At huddles, the opponent checks the last 12 possessions. Two straight open three-point makes can trigger Pressure Man. Three baskets inside can trigger a 2-3 Zone. A player responsible for a majority of baskets with at least three makes can draw a double-team. Winning at least four rebounds and two thirds of all boards can make the opponent crash the glass. Two opponent steals in a press can lead to a backcourt trap. A change clears the observations and the huddle shows the reason.

## The deck

| Type | Purpose |
| --- | --- |
| Offensive Scheme | Set the attacking system until replaced. |
| Defensive Scheme | Set the coverage until replaced. |
| Assignment | Give players specific jobs. Reset clears these. |
| Adjustment | Change execution, positioning or risk. |
| Play | Call one action for the next offense. Green Light waits for an open three. |
| Coaching Action | Draw immediately. Reset also clears Assignments at the next possession. |

A Tendency lasts for the run, takes no hand slot and costs no Play Calls.

Every new deck contains 3-2 Zone, Pressure Man Court Press, Pick and Roll, Isolation, Reset and Weak Link. Each coach adds one offense, one defense, one Adjustment and one Play. Win a national title with that coach to unlock the alternate four.

| Coach | Standard | Alternate |
| --- | --- | --- |
| Ike Joel | Space and Pace, Pressure Man, Switch On, Green Light | **Run and Gun** with Motion, 2-2-1 Court Press, Crash the Glass, Green Light |
| Józef Seweryn | Motion, Sagging Man, Paint Bullies, Post Up | **Second Chances** with Princeton, 2-3 Zone, Crash the Glass, Alley-Oop |
| Terance Caelan | Princeton, 2-3 Zone, Get Back, Backdoor | **Protect the Paint** with Motion, 1-3-1 Zone, Switch On, Give and Go |
| Harley Ramsey | Dribble-Drive, 2-2-1 Court Press, Get Back, Backdoor | **Fast Break** with Space and Pace, 1-2-1-1 Court Press, Crash the Glass, Alley-Oop |
| Kyro Austin | Pick and Pop, Pressure Man, Safe Hands, Give and Go | **Lob City** with Pick and Pop, 2-3 Zone, Get Back, Alley-Oop |

## When cards work

| Moment | What happens |
| --- | --- |
| Match setup | Shuffle, draw five and start with three Play Calls. Set up to one scheme on each side from hand. Allow one other card. |
| Possession start | Refresh to three Play Calls. Activate instructions due on this possession. Run the plan even with no playable cards. No routine redraw. |
| Live ball | Schemes wait for a stoppage. Pay once for other cards. Queue orders and resolve draws immediately. Never rewrite the current possession, a shot in flight or a replay. Offensive instructions take effect on your next offense. Defensive instructions take effect on your next defense. |
| Made basket | Play continues immediately. The other side recovers the ball and brings it up. |
| Stoppage or timeout | Refresh to three Play Calls. Draw up to five if below five. Keep larger hands. Change either or both schemes. Allow **one** non-scheme card total. Allow up to three exchanges, each discarding one card and drawing a replacement. |
| Always | Hand limit ten. Show the discard pile and the remaining deck including copies. Never reveal future draw order. Multiple schemes can be in the deck. Only one per side is active and only setup or a stoppage can change it. |

All schemes cost **1**. Defense has five zones (3-2, 2-3, 1-3-1, 2-1-2, 1-2-2), Pressure Man, Sagging Man and four full-court presses (1-2-1-1, 2-2-1, 1-2-2, Pressure Man). Offense has Pick and Roll, Pick and Pop, Isolation, Space and Pace, Princeton, Motion, Read and React and Dribble-Drive. A scheme describes the system, never a guaranteed finish.

## Assignments

| Card | Cost | Instruction |
| --- | ---: | --- |
| The Box | 1 | Pick a defender to guard the opposing top scorer. The defender gets +5 Defense for three possessions. |
| Weak Link | 1 | Pick your attacker and an opposing defender. Seek that matchup. Gain +5 Driving and +5 Strength only while that defender guards the attacker. |
| Shut Down | 2 | Double the chosen opponent while they hold the ball. Costs one less during a stoppage. |
| Interim Point Guard | 1 | The selected player brings up the ball and gains +3 Passing through the end of the quarter. |
| Box Out | 1 | For four defensive possessions, gain +6 Rebound within two meters of the chosen opponent. |
| Chauffeur | 1 | The selected defender guards the opponent bringing up the ball. |
| 3&D | 1 | Move to the open-side wing and guard the chosen opponent. |

The Box, Chauffeur and 3&D replace each other on the same defender. Target selection previews the conflict.

## Adjustments

| Card | Cost | Instruction |
| --- | ---: | --- |
| Paint Bullies | 1 | Your center and power forward crowd the paint for every rebound. |
| Switch On | 2 | Two selected teammates exchange defensive assignments. Costs one less during a stoppage. |
| Safe Hands | 1 | The target gains +8 Passing until a timeout or quarter break. |
| Crash the Glass | 1 | Send extra players after offensive rebounds. Leave fewer defenders back. |
| Get Back | 1 | Retreat early to defend transition. Give up offensive rebounding chances. |

Crash the Glass and Get Back replace each other.

## Plays

Queue one called action per upcoming offense. Players still read coverage and passes can be intercepted.

| Card | Cost | Instruction |
| --- | ---: | --- |
| Backdoor | 1 | Send an off-ball player to the rim. Pass if open. |
| Give and Go | 1 | Pass to the selected teammate. The passer cuts for a return pass. |
| Post Up | 1 | Establish low-block position and look for an entry pass. |
| Alley-Oop | 2 | Send a teammate to the rim for a lob. |
| Green Light | 2 | Spot up until the targeted player's next open three. Apply +8 Three-Point at release, make or miss. Carries across quarters until the game ends. |

## Coaching Actions

| Card | Cost | Instruction |
| --- | ---: | --- |
| Reset | 2 | Draw two cards and clear Assignments. Costs one less at a stoppage. |
| Draw It Up | 1 | Draw two cards and keep Assignments. |

## Campaign rewards

Each act saves six pairs of events. Conditioning appears once before one of the first three games. Each act also offers two different stops from Free throw clinic, Second unit and Spotlight. Reloading or retrying keeps the same choices and results. Older saves can finish a Film room choice they already made.

| Training stop | Effect | Duration |
| --- | --- | --- |
| Conditioning | Everyone gains 1 Stamina, including reserves and later recruits. Each point adds 0.1 m/s to top speed. | Rest of the act |
| Free throw clinic | Everyone gains 6 percentage points on free throws. | Rest of the act |
| Second unit | Current reserves gain 3 OVR. | Rest of the season |
| Spotlight | Choose one player to gain 10 OVR. | Next game, including retries |
| Shooting trial | Make at least three of five shots for 4 OVR. Otherwise gain 1 OVR. | Rest of the season |
| Skills clinic | Choose one player to gain 3 OVR. | Rest of the season |
| Team workout | Everyone gains 5 OVR. | Next game, including retries |
| Extra reps | Draw two extra opening cards. | Next game, including retries |

The Draft or Tryouts node leads to the first fork. After each nonfinal win, open the reward node for a card and any extra bonus. Select a scheme, an Assignment or Adjustment, or a Play or Coaching Action. The previous menu sits out. Each group prioritizes unowned cards, then the least recently offered cards. Click once to add a card or skip. There is no deck size limit. Trim the playbook appears once per new act and can also appear as a mystery event. The Playbook lab exchanges cards of the same type. Rewards and exchanges respect profile unlocks.

The first two act titles award an unowned beneficial Tendency from Glue, Game Time, Steady Nerves and Winning Culture. Optional Team dinner draws blind from all unowned Tendencies and gives one extra opening card. The question mark is a separate optional stop. Its outcome stays hidden until commitment. Normal retries keep the same outcome. Season boosts cap at 99 OVR.

| Mystery event | Result |
| --- | --- |
| Trim the playbook | Select and confirm one copy to remove, or skip. |
| Rolled ankle | A starter loses 6 OVR for this fixture. |
| Argument at practice | The team gains Locker Room Issues. |
| Breakout practice | A starter gains 4 OVR this season. |
| Alumni clinic | Everyone gains 1 OVR this season. |
| National spotlight | A starter gains 6 OVR this season. The team gains Stage Fright. |
| Extra minutes for the star | A starter gains 6 OVR this season. The team gains Locker Room Issues. |

## Profile challenges

Each of three profiles starts with Ike Joel. A campaign win can qualify for several coaches at once. Save qualifying performances with the run. Apply new unlocks to the profile only after winning the National Championship or losing in Hardcore. Until then, the Compendium, rewards, Playbook lab, recruitment and Quick Game use the existing unlocks.

| Coach | Campaign challenge |
| --- | --- |
| Józef Seweryn | Win with at least 10 team rebounds. |
| Terance Caelan | Win with a zone installed at the final buzzer. |
| Harley Ramsey | Win with a press installed at the final buzzer. |
| Kyro Austin | Win the Island Invitational. |

| Unlock | Campaign challenge |
| --- | --- |
| Draw It Up | Win three games across runs. |
| Crash the Glass | Win the Island Invitational. |
| Alley-Oop | Win the Conference Championship. |
| Stretch Big (PF, C) | Win with five team threes. |
| Two-Way Wing (SG, SF) | Win with three team steals. |
| Floor General (PG, SG) | Win with eight team assists. |

A trophy counts every tournament won by that coach. A national title also archives the team and unlocks optional limits of one exchange per stoppage and two timeouts per half. Only the title screen shows the unlock popup. Keep it pending until dismissed. Normal losses keep the run active.

## Permanent Tendencies

| Name | Effect |
| --- | --- |
| Locker Room Issues | All players lose 1 Passing. |
| Stage Fright | All players lose 6 Free Throw. |
| Steady Nerves | All players gain 5 Free Throw. |
| Glue | All players gain 2 Passing. |
| Winning Culture | All players gain 2 Stamina while trailing. |
| Game Time | Add 10 Three-Point to attempts on your final offensive possession of the fourth quarter. Both teams get one eligible trip under the fixed schedule. |
| Off the Dribble | Ball handlers prefer shooting. Unassisted attempts get +1 Three-Point or +1 Mid-Range as applicable. Determine eligibility before the result, even on misses. |

## Coach abilities

| Coach | Ability |
| --- | --- |
| Józef Seweryn | Build a defensive bonus with consecutive rebounds. An opposing rebound resets it. |
| Ike Joel | Open threes gain +3 Three-Point. Double the bonus after a missed team three. |
| Terance Caelan | Improve contests in a Zone. |
| Harley Ramsey | Improve defense in a full-court Press. |
| Kyro Austin | Boost the ball handler off a screen. |

## Text and data

Edit names, descriptions, amounts, costs, tags, durations, starting cards and grants in JSON. Stable IDs keep wording separate from saved identity. Mark up named mechanics and stats so the interface can highlight them. Keep each description short and explicit about who receives an effect, what triggers it, the amount, and when it ends. Never show a promised make or ask for the finish. Validate references, targets and values before a match. New behavior still needs basketball code.

[resources/coaching.json](../resources/coaching.json) holds the cards and starter lists. [cards.js](../engine/cards.js) defines types, reward groups and card challenges. [profiles.js](../engine/profiles.js) records achievements and career results. See the [engine guide](../engine/README.md#editing-card-durations) for duration rules.
