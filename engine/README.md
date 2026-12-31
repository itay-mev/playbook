# Playbook 3D

## Windows game

Double-click Playbook.exe. The desktop build hosts the game inside a Windows Forms window using Microsoft WebView2. The game ships inside the EXE. No local server or separate browser is needed. WebGL 2 and the WebView2 runtime are required. F11 switches between windowed and fullscreen.

Build from the repository root with Playbook.cmd on Windows x64 with Node.js 22.12+ and .NET 9 SDK. To build just the offline HTML, run `npm ci` and `npm run build` in this directory and open `../build/sprint/Playbook.html`.

## Coaching

- Start opens the current profile's campaign and Quick Game. Compendium shows Coaches, Cards, Players and Career. Settings opens directly from the title screen. Exit closes the desktop game. Use Up and Down to choose a menu option and Enter to select it. Enter defaults to Start and begins tipoff at pregame. The team winning the tip has the opening possession. The other team opens quarters two and three, and the winner starts the fourth. Halftime switches baskets.
- Click a hand card to inspect it, then click outside to dismiss. Drag it to the court to play. Set schemes at setup and timeouts. Drag to Discard for a replacement. A targeted order waits for the final target. Number keys inspect, P plays and D discards.
- Active Assignments appear in purple above the schemes, Adjustments in green and Plays in orange. Hover for half a second to see affected players and stat changes. Coaching Actions draw cards immediately. Reset also clears Assignments at the next possession.
- Watch the huddle for opponent adjustments. A team can pressure shooters, protect the paint, double a scorer, attack the glass or trap in the backcourt. Timeouts show the calling team's huddle, crest, color and name. The Coach tab shows your own coach. Hover the current game on the map to see the opponent's coach and schemes. Each school keeps the same coach throughout a campaign.
- T requests one of four timeouts per half. An offensive rebound keeps the request queued. On a defensive rebound the clock stops at the catch and the rebounder lands before the huddle. The opposing coach can also call a timeout to interrupt a run or set up a late possession. Each coach has a separate budget. Use Enter or Continue to return. The second half starts with four new timeouts. Overtime keeps the remaining second-half budget.
- Play continues after baskets. Quarter breaks, halftime and overtime bring the teams to their benches. Change schemes, play an order, discard or substitute before choosing Continue. These breaks cost no timeout.
- After a basket, the inbounder collects the bouncing ball and carries it behind the baseline. Between free throws the lead official retrieves the ball and bounce-passes it to the shooter. A final miss is a live rebound.
- Players at least 1.93 m tall can finish with a two-handed dunk when they have room to gather and land. Both teams use the same approach and timing checks. A dunk can miss or draw a shooting foul.
- Click the scoreboard to toggle both box scores. The first five rows are the active lineups. FG, 3P and FT show makes and attempts. Inspecting cards, box scores and rosters leaves play running.
- BONUS appears under the team that will shoot two free throws on the next common defensive foul. The opponent has four fouls to give per quarter and three in overtime. Under [NBA Rule 12B, Section V](https://official.nba.com/rule-no-12-fouls-and-penalties/), at most one remains in the final two minutes. Scaled to these short periods, that window starts at 0:15 in regulation and 0:18 in overtime. Shooting fouls count toward the limit and retain their usual attempts. Charges do not count. Each period starts fresh.
- Open Roster and select an on-court player and a reserve in either order. At setup, timeouts and period breaks, the change happens immediately. Live requests wait at the scorer's table. Select a queued player to cancel. A foul or violation allows entry before the throw-in. For ordinary free throws, substitutes enter before the final attempt and the shooter stays in. A made field goal alone does not permit changes. See [NBA Rule 3, Section V](https://official.nba.com/rule-no-3-players-substitutes-and-coaches/).
- Menu or Escape suspends play. Settings adjusts master, court and interface volume and toggles fullscreen. Close resumes. Main Menu leaves the current game. Escape dismisses an open detail panel first. Space also opens Menu during play.
- The game uses four 90-second quarters, 45-second overtimes, a 24-second shot clock and a 14-second offensive rebound reset. Close contests can draw shooting fouls. A made shot earns one extra throw, a miss earns two or three. Non-shooting defensive fouls lead to a sideline inbound or two throws in the penalty. Charges give up the ball. Personal fouls, points and rebounds are on the roster. Six fouls trigger substitution when a reserve is eligible.

## Campaign

Choose Normal to retry any loss with the same event and opponent, or Hardcore to end the season on the first loss. Select a mascot and color, then a coach. Each visiting school's colors and badge are fixed for that season. Hover a draft prospect or their card to see base shooting chances before coverage and coaching modifiers. Rebounding is the height and specialty contribution to the rebound contest.

Draft five starters and two reserves. Three conference games lead into the eight-team Island Invitational. Two more conference games precede the 16-team Conference Championship. The National Championship starts with 64 teams. Existing saves finish their current bracket at its original size.

Scroll up the whiteboard to preview upcoming games and events. Hover any node for details. Choose a highlighted event, then select the basketball node to play. Each act shuffles the choices and saves the route. Choosing a stop commits the branch immediately. The solid line marks the path you took.

Conditioning gives the whole team +1 Stamina for the rest of the act. Watch the squad warm up, sprint and cool down on exercise bikes in the weight room, or choose Next to skip. In the shooting trial, choose a player for five shots on an empty practice court with a teammate collecting rebounds and returning the ball. Training results save before playback. Between-act tryouts use the same drill without awarding training. The whiteboard and roster show active team bonuses.

Use the profile icon at the top left of the title screen to switch between three independent profiles. Each has one resumable campaign. Hover or focus a locked coach in Compendium or coach selection to see the challenge. Quick Game shares the selected profile's unlocks.

Campaign wins can qualify for new coaches, cards and player archetypes. These become available after a national title or Hardcore elimination. A single popup on the title screen shows the new unlocks. Normal losses, retries and visits to the main menu leave your run in progress. Starting over before finishing discards pending coach and player challenges. Career records and previously granted unlocks stay on the profile.

Every coach starts with six shared cards and four signature cards. Click a card in the deck strip to inspect it, then choose Select to start drafting. Each tournament win adds a trophy to the coach in Compendium. Win the National Championship with a coach to unlock their alternate deck. Your first national title also unlocks optional limits of one exchange per stoppage and two timeouts per half. Career saves championship rosters, decks and Tendencies. See [profile challenges](../docs/coaching-rules.md#profile-challenges) for card and player unlocks. Hover or focus a closed padlock's tile to see its challenge.

Follow the path from the Draft or Tryouts node. After each nonfinal win, open the gift above the game for cards and any additional bonus. Choose a scheme, an Assignment or Adjustment, or a Play or Coaching Action. Cards sit out the next menu. The remaining choices favor missing and least recently offered cards. Click a reward to add it immediately or choose Skip below the cards. Trim the playbook lets you remove one card. It can appear as a map node or as a mystery event.

Click a card in the Compendium, an archived deck, your roster, a draw or discard pile, or the active effects list to expand it. Each copy has its own tile. In Playbook lab, click the artwork to inspect the card or the rest of the row to choose it. Close the preview with a click or Escape.

The first two tournament titles grant a beneficial Tendency. Team dinner appears once per act and gives a blind Tendency plus a sixth opening card for the next fixture. A question mark hides a [mystery event](../docs/coaching-rules.md#campaign-rewards) until you choose the stop. Normal retries keep the result.

See [campaign balance](campaign-balance.md) for simulation details.

Map pauses the current campaign match. Select its game node to resume, even after checking Roster or Deck. Returning to Main Menu or closing the game clears the in-memory match. Continuing the campaign starts that fixture at pregame.

Each draft choice and between-game decision saves locally. The Windows profile lives under `%LOCALAPPDATA%\Playbook\Courtside`. Browser saves belong to that browser profile. Godot saves remain separate and cannot be imported.

## Editing card durations

In [coaching.json](../resources/coaching.json), set `duration` on an Assignment or Adjustment. For example, `"duration": { "type": "offensive_possessions", "amount": 3 }` gives three offensive possessions. Put `{duration}` in the description for the number. The badge includes the current qualifying possession. A queued order starts at the next possession, and an offensive rebound keeps the current one going.

| Type | When the effect ends |
| --- | --- |
| `possessions` | After `amount` possessions on either end |
| `offensive_possessions`, `defensive_possessions` | After `amount` possessions on that end |
| `quarter`, `half` | At the end of that period or half. Each overtime is separate. |
| `until_stoppage` | At a timeout or period break |
| `conditional` | At the next possession boundary after the named condition. Set `condition` to `until_target_scores`, `until_team_scores` or `until_opponent_scores`. |
| `game` | At the end of the match. This is the default for ongoing orders. |
| `until_replaced` | When another copy replaces that order. Schemes always last until another scheme takes that slot. |
| `instant` | No persistent effect. Reset draws immediately and clears Assignments on the next possession. |

Replaying a card replaces the existing copy. Reset clears Assignments. Substituting a target cancels targeted orders. A new mechanic still needs simulation code. For The Box the custom engine reads `duration.amount`, and `values.possessions` remains for the legacy catalog.

## Engine

- `game.js` advances the basketball simulation at 120 fixed steps per second. `officials.js` owns the jump, foul and inbound sequences plus shared three-point geometry. A shot on the stripe counts as two.
- `arena.js` builds the Three.js arena and animates players, officials and the camera. `facilities.js` builds the weight room and practice court on first use. `coaches.js` defines each coach's figure and gestures by coach ID. Portraits and sideline figures use the same models. `geometry.js` provides shared mesh and limb helpers. X runs from basket to basket, Y is height and Z crosses the sidelines. Distances are meters.
- `build.js` embeds both SVGs from `cursors/` with their pointer hotspots. The arrow marks ordinary surfaces and locked choices. The hand marks clickable controls and cards.
- `card-studio.js` stages the match models for the card illustrations. From this directory, run `node render-cards.js` with local Edge to photograph all playable cards or append card IDs for individual shots. Commit the resulting 600 × 400 WebP files in `cards/`. The normal build embeds these stills and needs no extra renderer at runtime.
- `campaign.js` manages seeded teams, brackets, rewards and autosaves. Edit routes and event rules in `journey.js`. Map nodes and connections live in `atlas.js`. `events.js` draws training menus and progress, and `practice.js` animates the drills. Jerseys and introductions live in `cinema.js`. `teams.js` defines identities and colors. `ratings.js` supplies draft and simulation ratings. `main.js` connects UI, audio and the game clock. `options.js` handles the pause menu, confirmations and settings. Edit [coaching.json](../resources/coaching.json) and rebuild for new card copy.
- `desktop/` packages the Windows game. `node record.js take01` renders the jump and timeout sequence with local Edge into a new folder under build/sprint. Use a fresh name for each capture.

This campaign adapts the earlier progression. Player specialties, trades, injuries and fatigue do not have full legacy parity. The officiating is simplified. It does not cover every violation, review, NBA clock exception or exhausted-bench ruling. Contact and rebounds use positions and probability. Several tactical variants share movement patterns.
