## PART 0 — THE DESIGN

### The game in one line
A roguelike deckbuilder where you're the coach: your deck is your playbook, your players are persistent units, and every game is a combat won on the scoreboard.

### Core loop
- One combat = one game. Four quarters schedule five possessions per side each, for 20 per side and 40 total.
- Higher score at the buzzer wins. The scoreboard is the health bar.
- A possession: draw 5 plays, spend Play Calls (energy), run plays to score; the defense answers on their possession.

### Act structure
- An act is a stretch of a tournament, bracket-style — March Madness format, not just 3 games + a boss. Exact number of rounds TBD.
- Boss games = rival teams with a gimmick (e.g. a team running a zone that shuts down your threes until you break it).
- Between games (Slay-the-Spire-style map): draft a new play after a win, rest/heal players at practice, sign free agents at the shop, events (trade deadline, press conference, injury scare).

### Energy ("Play Calls")
- 3 Play Calls per possession. Cards cost 1–3, Slay-the-Spire style.
- Some cards refund or generate extra calls (e.g. fast break gives +1 next possession).

### Players — the core system
- Players are persistent units on the court, not cards. 5 starters, each with a position and a passive.
- Positional abilities: running a play through a player triggers their bonus (PG gives X, C gives Y, etc.).
- Player combos matter: a pick-and-roll can involve SG+C or PG+PF, and each combination gives different benefits. The pair you run it with changes the outcome.
- Exhaustion: the more you use a player for plays, the more exhausted they get. Using your star every possession wears him down.
- Heat: every time a player scores, his heat level goes up.
- Heat Check plays: special plays only usable when a player's heat meter is maxed. The logo three — Dame pulling up from halfway, Luka, LeBron. Signature superstar moments.
- Team heat bar: a separate overall buff, 3 stages. Stage 1 maybe +5% to all player stats. Doesn't unlock abilities, just a flat buff. Exact numbers TBD.

### Chaining plays / synergies
- Plays should combine: pick-and-roll into a kick-out three should do something different than either alone.
- Need a reason to stack an archetype — e.g. build around 3-point shooting and always run kick-out threes. Systems must reward committing to a style.
- Implementation idea: track the last card played each possession — if it was a pick-and-roll, a kick-out three played after it gets a bonus. Synergy via sequencing, no special-casing every pair.

### Presentation
- Simulation-style, elevated sideline view of the full court. The camera follows the attacking direction between possessions. You coach from the playbook while the players execute the calls.
- Flow: you make your decision between plays, then the players execute it on the court.
- The game needs a system that animates any play you choose — a dynamic player entity slotted into whatever play was called.

### Animation (the crux)
- Don't animate every play combination — that's combinatorial and impossible.
- Build a small library of primitive movements (cut, screen, roll, pop, drive, kick, spot-up, close-out, contest) and compose every play out of them. A play = a sequence of primitives, so any combination animates automatically.
- Hand-animate only the signature moments: Heat Check plays, buzzer-beaters, big dunks.
- Players as simple rigged figures moving along paths with easing; the ball follows the play logic. Juice (screen shake, slow-mo on heat checks) sells it more than bespoke animation.
- Top-down view dodges walk cycles / dribble animation / facing — position + facing tick + shadow; bounce tween sells the dribble.
- Godot tech: Tweens for movement with easing, AnimationPlayer only for signature moves (heat-check shot, dunk, buzzer-beater), tiny per-player state machine (idle/moving/shooting/celebrating). Juice: screen shake, slow-mo on heat checks, floating score text, hit-stop.
- Alpha art: circles with jersey numbers. Readable movement matters, not real art.

### Engine + stack
- Godot 4, GDScript (reads like Python). C# also available in Godot via .NET if wanted later — same engine, no rewrite. Unity passed over: heavier, asset store is its main edge and isn't needed for a 2D card game.
- Stack: Godot 4 + GDScript, Git/GitHub, Aseprite for sprite cleanup, AI image gen with locked style guide, GodotSteam at ship time. Free SFX packs to start.

### Art style
- Must be AI-generatable — the human can't draw. Needs a style AI can iterate on consistently.
- NOT pasted-in AI images — those always look out of place and don't fit.
- Pick: pixel art with a fixed palette, generated as sprite sheets with a locked style guide — not one-off images. Cuphead-style rubber-hose looks great but AI struggles to keep it consistent (hands, faces, squash-and-stretch).
- Pipeline: (1) one-page style guide (palette hex, outline/proportion/shading rules); (2) generate with style guide in every prompt + fixed prompt template; (3) clean up in Aseprite; (4) sprite sheets; (5) reject misfits — nothing goes straight from generator into game.
- Alpha needs ~20 assets: 5 player sprites (palette-swapped jerseys), court tiles, ball, card frames, icons. Fallback: geometric shapes if AI art won't stay consistent.
- The [living art style sheet](art-style.md) defines the shared direction. The [player sprite preview](player-style.md) includes the original 16 × 18 reference and production review steps.

### Style guide — "Arena at night" (APPROVED Dec 3, 2026)

Theme decision: Itay rejected both the salmon (`#ef987d`, menu) and gold (`#c08a4b`, clipboard) accents as they stood. References: Batomon Showdown (too colorful — take the construction, not the look) and Die in the Dungeon. What makes both cohesive is not a color: it is one construction language — thick outlines, flat fills, one card language, a scene behind the UI, color with a job.

#### Theme
- "Arena at night": a dark arena with crowd silhouettes and court glow behind every screen. A scene, never a void. Menus, bracket, and results all sit in the arena; the court is the third surface (warm wood + maroon).
- The clipboard language extends everywhere: all UI cards/panels are cream paper with a thick ink outline. The clipboard is no longer the only paper object — it is the template for every panel.
- **Decision Dec 3 (Itay): A — cream everything, confirmed.** The cream-vs-night question was assessed with three mocks (cream everything / dark panels / hybrid); A won.

#### Construction (the rules, not the look)
- Thick ink outlines on every panel, card, and button. Flat fills, no gradients, no thin 1px borders on a void.
- One card language: same paper, same outline, same corner treatment, same shadow — menu, clipboard, roster, bracket cards, results, draft.
- Color has a job: every color means one thing, used the same way everywhere. (Batomon model: yellow = bench, pink = team, green = HP, red = battle. Die in the Dungeon model: red = damage, green = heal, blue = block, purple = boost.)
- The court gets the same outline treatment as the UI so menus and gameplay feel like one game.

#### Palette (roles; exact hexes locked in the art pass)
- Ink: near-black — outlines and text.
- Paper: cream — all cards/panels.
- Wood + maroon: the court.
- Arena: deep charcoal/navy — backgrounds, crowd, glow.
- Primary accent: LOCKED at `#D9481C` (Deep Ember) for primary actions (Call Play, Continue, the battle-equivalent). Warm ember orange-red, arena-lights family. Decided by Itay Dec 3 (questionnaire Q1, swatch B). Salmon `#ef987d` and gold `#c08a4b` are retired as UI chrome.
- Heat: amber-orange glow, kept from #82 (maxed heat = glowing orange-yellow aura). Heat is a game signal, not UI chrome — it keeps its own color.
- No blue in UI chrome. Blue stays a jersey color only (it leaked into dropdowns and buttons; killed in the clipboard fixes).

#### Typography
- One display face (titles, scores, big numbers — bold) and one body face. Numbers big and tabular.
- Stat labels in small caps, grouped in the six 2K categories — never a raw attribute dump (the pause-menu caps soup is the anti-pattern).
- Pixelated fonts throughout (#190, Itay picked pairing C Dec 3): VT323 is the display/body face for ALL UI text — big bold text is a bigger version of the same face — and Wallpoet (dot-matrix LED style) is the scoreboard face for the scoreboard and anywhere scores show. VT323 proved readable at body size in the mockups, which is why body text went pixel too; Press Start 2P (fails at body size) and Silkscreen (no lowercase glyphs) were rejected. Both faces are vendored under assets/fonts/ and wired through PlaybookTheme — at most two faces total.

#### Buttons
- Flat rectangles, thick ink border, accent fill for the primary action, dark/paper for secondary.
- Hover: slight brighten. Press: scale 0.99. Transitions ~130ms.
- Click-only interactions everywhere. No hover-open (the clipboard lesson).

#### Motion
- 150–250ms, slides and fades, ease-out. Clipboard slides up from the bottom; overlays fade in; score changes pop.
- No pulses, no bounces, no gimmicks. prefers-reduced-motion honored.

#### Interaction rules
- Every overlay is opaque — no court bleeding through (the #133/#109 lesson).
- Dismiss by clicking off or Esc. Nothing overlaps anything (the commentary line gets its own ticker home under the scoreboard).
- Every screen usable at 1152x648, the default window size.

#### Per-screen rules
- Menu: split layout kept (title left, board right). Right board = animated play diagram (APPROVED Dec 3: the diagram draws itself on a loop; the roster alternative was rejected). Add Continue for an in-progress campaign + record under the title (no team name for now — team is "Home"; record only, no round/stage).
- In game: scoreboard as a broadcast bug — score big, quarter + possession as pips. Play Calls read as a cream-and-ink basketball icon bottom-right, showing N/X and depleting like a pie with a ripped-paper wedge as calls are used (#187, approved mockups Dec 3). "Set Offense" lives inside the scoreboard. Commentary ticker under the scoreboard. Clipboard IS the hand: each card's face is its play diagram, name at the top, cost number bottom-right, description only in the hover hint bubble. Roster button bottom-left. Team heat shown in the roster popup, next to the players' heat rings, displayed the same way as per-player heat — checkable in a menu, not always visible.
- Quarters: quarter end is a moment — short "End of Qn" card (score, top scorer, any run), then the opaque quarter-break roster panel with one Continue.
- Timeouts: huddle overlay (the Timeout · Roster panel); show the recovery — rings ticking down, "-1 exhaustion" — not applied silently.
- Bracket: highlight your path; final scores on completed games; opponent identity on matchup cards (record, style, gimmick); roster accessible from the bracket.
- End of match: win → draft-a-play reward that feels like opening a pack (three cards, pick one, it flies into the deck) → bracket. Lose → run summary (how far, what to try next) + "Run it back".
- Draft: headshots on top, less wordy (#116) — cards follow the one card language.

#### What this replaces
- The salmon-vs-gold question is closed by construction: accents are chosen by job, and the two old accents are retired as UI chrome. The clipboard fixes (11 fixes, Dec 2) were the first pass; this guide stops the next clipboard situation.

### Positional abilities (alpha defaults, tunable)
- Rule: an ability changes HOW you play, not just numbers. Triggers when a play runs through that player.
- PG — Floor General: first play through the PG each possession costs 1 less Play Call.
- SG — Sharpshooter: 3-point plays through the SG get +15% make chance.
- SF — Lockdown: defensive plays through the SF can force a turnover (keep the ball).
- PF — Glass Cleaner: missed shot through the PF can be rebounded offensively, keeping the possession.
- C — Rim Protector: enemy scoring plays worth less when the C contests; post plays through the C are high-percentage but build extra exhaustion.

### Ability acquisition
- Starters begin with their one positional ability. More via: (a) free agents (signing brings their ability); (b) badges for in-game feats; (c) training at rest stops. Alpha: (a) only.

### Game start (alpha default)
- Fixed starters, straight into game 1 vs a weak team. First possession is a soft tutorial (suggested play, Play Calls explained). Win → draft a new play → next game. Lose → run over. Option to test later: draft 5 starters from a pool of 10 pre-run.

### Code pattern
- Abilities as separate swappable objects, not baked into the player class (Godot Resources = Unity ScriptableObjects). Base ability class with an `on_play_through(player, ctx)` hook; concrete abilities override it (e.g. FloorGeneral refunds 1 energy on the first play through the PG).

### Scope — alpha vs later
- Alpha (1–2 weeks, the fun test): one four-quarter game, one AI team, ~15 plays, 5 players with 1 ability each, heat + exhaustion + heat checks, primitive animation, placeholder art. No map/shop/bracket. Play 20 times. The alpha's only job: is calling plays fun?
- v0.2: bracket (4 games), draft-a-play between games, 3 enemy teams + 1 boss, shop, ~30 plays.
- Later: events, free-agent signing, badges, training, team heat, manager layer.

### Parked for later
- Heist deckbuilder (crew/tools/plans, heat as a second resource, each run is one big job).
- Courtroom deckbuilder (arguments/evidence vs witnesses/prosecutors).
- FM-style basketball manager: no basketball game does the coaching side well (Basketball GM has no plays/schemes at all; Pro Basketball Manager is small-indie). The deckbuilder could become the match engine / tactical layer of a basketball manager later. Front office (trades, draft, cap) bolts on top.

### Open questions / numbers to tune
- Tune the five scheduled possessions per side per quarter based on playtest pacing.
- Bracket size / games per act.
- Team heat stage numbers (stage 1 ~+5% all stats?).
- Card pool size: ~30 plays to start.
- Enemy teams: ~8 with simple AI + boss gimmicks.
