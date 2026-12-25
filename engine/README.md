# Playbook 3D

## Windows game

Double-click Playbook.exe. The desktop build hosts the game inside a Windows Forms window using Microsoft WebView2. The game ships inside the EXE. No local server or separate browser is needed. WebGL 2 and the WebView2 runtime are required. F11 switches between windowed and fullscreen.

Build from the repository root with Playbook.cmd on Windows x64 with Node.js 22.12+ and .NET 9 SDK. To build just the offline HTML, run `npm ci` and `npm run build` in this directory and open `../build/sprint/Playbook.html`.

## Coaching

- Start a quick game or choose Campaign and select one of three slots. Enter starts the jump. The team winning the tip has the opening possession. The other team opens quarters two and three, and the winner starts the fourth. Halftime switches baskets.
- Click a hand card to inspect it, then click outside to dismiss. Drag it to the court to play. Set schemes at setup and timeouts. Drag to Discard for a replacement. A targeted order waits for the final target. Number keys inspect, P plays and D discards.
- T requests one of four timeouts per half. The team finishes its trip, then both teams huddle on their sidelines. Replace a starter in Roster by selecting the starter and a reserve. Use Enter or Continue to return. The second half starts with four new timeouts. Overtime keeps the remaining second-half budget.
- There is one playback speed. Scores and quarter changes continue automatically. Space or Esc pauses manually. Inspecting cards and opening the roster leave live play running.
- The game uses four 90-second quarters, 45-second overtimes, a 24-second shot clock and a 14-second offensive rebound reset. Close contests can draw shooting fouls. A made shot earns one extra throw, a miss earns two or three. Non-shooting defensive fouls lead to a sideline inbound or two throws in the penalty. Charges give up the ball. Personal fouls, points and rebounds are on the roster. Six fouls trigger substitution when a reserve is eligible.

## Campaign

Choose **Tour** for rematches or **Knockout** for single elimination. Existing seasons keep Knockout rules. Draft five starters and two reserves. Each act has two safe lead-in games and a 16-team bracket. Win the final in act three to become champion. Training, signings, trades, tryouts and post-win cards can develop the team. The deck caps at twenty. Tryouts and signings allow up to five reserves.

Each map has six forks. Open **Route guide** to preview the stops. Pick one stop per game by clicking a highlighted node or its button. Back out before selecting a player, choosing a card or confirming a workout to change your mind. Your choice stays locked on a Tour rematch. The rematch has a fresh draw against the same opponent. Rewards and bracket advancement happen once per win.

The opening **Shooting trial** is automatic. Pick a player, then watch the five attempts or press Continue to skip the film. The result saves before playback. Between-act tryout films are scouting previews and grant no training. Click or press a key to skip lineup introductions. Reduced motion follows the system setting.

See [campaign balance](campaign-balance.md) for the tested event effects and route comparisons.

Each draft choice and between-game decision saves locally. Reloading during a match returns to pregame. The Windows profile lives under `%LOCALAPPDATA%\Playbook\Courtside`. Browser saves belong to that browser profile. Godot saves remain separate and cannot be imported.

## Engine

- `game.js` advances the basketball simulation at 120 fixed steps per second. `officials.js` owns the jump, foul and inbound sequences plus shared three-point geometry. A shot on the stripe counts as two.
- `arena.js` builds and animates players, coaches, officials, hardwood, benches, baskets and the camera in Three.js. X runs from basket to basket, Y is height and Z crosses the sidelines. Distances are meters.
- `campaign.js` manages seeded teams, brackets, rewards and autosaves. Edit routes and event rules in `journey.js`. Map illustrations and travel live in `atlas.js`. Jerseys, introductions and trial film live in `cinema.js`. `main.js` connects UI, audio and the game clock. Edit [coaching.json](../resources/coaching.json) and rebuild for new card copy.
- `desktop/` packages the Windows game. `node record.js take01` renders the jump and timeout sequence with local Edge into a new folder under build/sprint. Use a fresh name for each capture.

This campaign adapts the earlier progression. Player specialties, trades, injuries and fatigue do not have full legacy parity. The officiating is simplified. It does not cover every violation, review, NBA clock exception or exhausted-bench ruling. Contact and rebounds use positions and probability. Several tactical variants share movement patterns. The current opponents do not adapt mid-game.
