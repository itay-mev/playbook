# Playbook 3D

The simulation advances at 120 fixed steps per second. It updates ten players, accelerations, matchups, ball ownership, screens, shot quality and rebounds. The renderer uses Three.js for WebGL, procedural meshes and lighting. Court geometry, character posing, motion, camera, gameplay, sound and controls live here. No Godot runtime or external server is used.

## Play

Build with Node.js 22.12 or newer. From this directory, run `npm ci` once and `npm run build` after edits. Open `../build/sprint/Playbook.html` or use the root Windows launcher. The HTML contains the catalog, fonts and game. A GPU with WebGL 2 support is required.

- Before the match, select a coach or keep Kyro Austin. Drag Pick and Roll onto offense and Pressure Man onto defense. Enter tips off. You can leave the team to play on its own.
- Inspect with a click or number key. Click off the card to dismiss it. P plays the inspected hand card and D discards it when legal. Dragging directly to Discard replaces one card. Three discards are available at setup and each timeout.
- T calls timeout at the next possession boundary. Enter resumes. Space or Esc manually pauses with no hand refresh. Opening Roster or inspecting a card leaves the live clock running. Quarter changes and made shots never wait for input.
- Four timeouts per half. The second half starts with four. Overtime keeps the unused second-half budget. The 90-second quarters, 18-second shot clock and 45-second overtimes are initial pacing choices.
- Rewards carry through the next match in this session. Reloading starts over.

## Where to edit

- `game.js` owns the live game and coaching state. The ball follows passes, dribbles and shots. A contest is evaluated at release and a rebound is awarded near the loose ball. A bucket triggers recovery and outlet play.
- `arena.js` builds the floor, stands, baskets, articulated player rigs and camera. Positions are in meters. X runs from basket to basket, Y is height and Z crosses the sidelines.
- `main.js` connects the clock, input, sound and menus. `style.css` controls the hand and scoreboard. Edit [coaching.json](../resources/coaching.json) and rebuild for new copy.
- `node film.js take01` renders the opening sequence into a new folder in build/sprint with local Edge. Give each take a new name.

## Work still open

This is a playable match prototype. The legacy campaign, draft, save files, fouls, complete stat system and replay have not been ported. Several tactics use approximations. Press variants share a pressure behavior, some sets share movement, and coach effects use provisional modifiers. Numeric tuning of every effect is not yet driven by the catalog. The score model still chooses makes at release and the net and glass are visual. More work remains on foot planting, collisions, inbound plays, off-ball cuts and shot variety.
