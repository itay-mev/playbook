# Campaign balance

## College season

The season now spans five regular conference games and three tournaments with 8, 16 and 64 teams. Hardcore requires 18 straight wins. Normal retries retain the selected preparation and opponent after any loss. The route comparison below predates this schedule.

### Reward rotation

The campaign experiment on `fe1d73f` used 30 Normal seeds across seven coaching strategies and 100 Hardcore seeds across three. The same five coaches rotated through each group. These 510 seasons included 8,082 simulated games. All Normal runs finished, although one fixture required 68 attempts. The Normal strategy that drafted and played the four new cards won 390 of 540 fixtures on its first attempt. Playing schemes alone and skipping rewards won 388. These results depend on the automated coaching decisions.

When skipping every card, the same Assignment appeared in 352 of 480 consecutive offer pairs. The first random number from successive fixture seeds often selected the same slot. Replaying those same deck histories with least-recently-offered rotation produced zero consecutive Assignment repeats. A separate run of 14 Normal seasons across two seeds and seven strategies finished 347 games and saw zero consecutive Assignment repeats. The current menu also holds each card out for one win when only one unowned option remains. An owned alternative is marked as an extra copy.

The first study predates rotation. Its win counts do not measure the impact of the new offer order. Future tests should track open threes after Green Light, access to both schemes as decks grow and the cost of repeated losses in Normal.

### Space and Pace

Run `node pace-check.js 64` from the engine directory. Each side runs Space and Pace in 64 full games against Motion with the same seed list. Coverage cycles through Pressure Man, Pressure Man Court Press, 2-3 Zone and Sagging Man. The reference is commit 2c838e8.

| Side | Points per possession before | After | Field goals made / attempted | Three-point attempts | Center attempts | Cuts | Pump fakes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Home | 1.223 | 1.351 | 1093 / 1909 | 628 | 305 | 918 | 552 |
| Away | 1.199 | 1.372 | 1119 / 1998 | 617 | 382 | 864 | 612 |

The center occupies the weak-side block. A wing reads help before cutting. The ball handler can feed the cutter or center, fake a shot against a closeout, drive, or pass back out to an open shooter. No shot accuracy bonus was added. The sample measures this matchup and does not establish balance against every scheme.

## Earlier campaign baseline

The following results describe the previous three 16-team brackets. Running the same scripts today uses the college schedule, shuffled routes and revised offense. Conditioning has replaced Film room. The current mixed route prioritizes Conditioning, Team workout, Extra reps, Skills clinic, Shooting trial, Spotlight, Free throw clinic, Second unit, Trim the playbook and Playbook lab, in that order. The simulated coach skips optional removals.

## Matched fixtures

Run `node balance.js 360` in this directory. Each row plays the same 360 fixtures at 120 simulation steps per second. The sample rotates through five coaches, three acts and six rounds, choosing the higher-rated draft candidate. The script plays the first available scheme on each end, preferring a coach-specific scheme when available. It makes no live calls or substitutions. These are individual games with a fresh deck, independent of map availability.

| Event | Effect tested | Wins | Mean margin | Both scheme types in opening hand |
| --- | --- | ---: | ---: | ---: |
| No stop | Reference | 205 | +2.89 | 84% |
| Skills clinic | +3 OVR for the point guard all season | 212 | +3.04 | 84% |
| Shooting trial | Point guard gains +4 OVR for at least three makes in five, +1 otherwise | 206 | +2.82 | 84% |
| Extra reps | Seven opening cards | 211 | +3.46 | 97% |
| Team workout | +5 OVR for the entire roster for one fixture | 230 | +4.11 | 84% |
| Film room | Guarantee a preferred scheme among the five opening cards | 237 | +5.07 | 91% |

Film room moved the most wins in this policy. Extra reps supplied both types most often. The clinic and trial can pay off across subsequent fixtures. Ratings cap at 99. The trial uses rating and shooter specialty with a 70% ceiling per attempt. The result is fixed by player, fixture and campaign seed. Playbook lab replaces a card with another of the same type. Its effect depends on the swap and appears in the season runs below.

## Whole seasons

Run `node season-sim.js 60` for the same 60 seeds on each Hardcore route. The mixed route in the table prioritized Film room. The lab favors Pick and Roll. The coach uses opening discards to find missing schemes, takes team drills, skips card and personnel offers, and makes no live calls.

| Route | Games | Reached Summit Pass | Reached Midnight City | Champions |
| --- | ---: | ---: | ---: | ---: |
| Upper stops | 360 | 14 | 4 | 1 |
| Lower stops | 318 | 10 | 2 | 0 |
| Mixed | 337 | 10 | 5 | 0 |

The twelve consecutive bracket wins required by Knockout made it difficult for this simple strategy to reach later maps. Tour keeps the opponent and event on a loss and changes the match seed. In `node season-sim.js 12 tour`, all twelve mixed-route seasons reached the title in 367 games total. That averages 30.6 games including rematches. The sample is small and these results cannot measure human enjoyment or establish an optimal strategy.

Run `node campaign-check.js` for staged progression, reloads, trial rewards, rematches, caps and possession continuity. Run `node build.js` then `node campaign-look.js tour` with Edge installed for the rendered flow. The latter uses a temporary browser profile and previews later acts with staged save data.
