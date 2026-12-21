# Menu and campaign backdrops

The menu backdrops follow the approved concourse and coach’s office studies for [#317](https://github.com/itay-mev/playbook/issues/317). Both artwork pairs are in [assets/sprites/backdrops](../assets/sprites/backdrops) as single-frame 1152 × 648 canvases. The source layers separate architecture, fixtures, foreground objects, and details. The import uses lossless compression, no mipmaps, and the project’s nearest filtering.

Menus and selection screens use the shared 68% near-black `PlaybookTheme.BACKDROP`. The bracket uses a flat tint behind the connectors. Pause, roster, and overwrite dialogs supply their own tint while open so the artwork is shaded once. Live play and bus travel remain at full brightness.

| Screen | Background |
| --- | --- |
| Main menu and save slots | Share the same concourse across the transition. The stands are seen through glass, above the concourse rail and tiled floor. |
| Act itinerary | Fixed coach’s office, with a trophy shelf, framed travel map, and night skyline. |
| Tournament bracket | Uses the current tournament venue. It prefers the venue’s bracket texture and otherwise uses that venue’s arena art with the bracket camera. The generic bracket texture is for a bracket opened without a run. |
| Main menu settings | The existing dimmer covers the concourse, with the same opaque settings panel. |
| Pause and its settings | The existing dimmer covers the active itinerary, bracket, or live match. |
| Coach selection | Fixed film room. |
| Roster draft and later-act tryouts | Share the draft stage. |
| Free-agent offer | Fixed signing office. |
| End-of-act trade offers | Fixed trade office. |
| Training camp and player focus | Fixed locker room. |
| Match results and resumed lead-in rewards | Share the results tunnel from [#318](https://github.com/itay-mev/playbook/issues/318). |
| Team Roster and in-game recovery roster | Keep the current venue or menu visible behind the modal dimmer. |
| Bus travel | Uses an exterior from the [road-scene pool](../resources/travel/road_scenes.tres): City Lights, Open Highway, Main Street, or Arena Approach. |

If an optional concourse or office PNG is missing, the main menu and itinerary use the theme’s solid arena color. Save slots can fall back to the draft scene’s existing backdrop. Selection and event art can fall back to the generic arena. The [selection and event asset inventory](../assets/sprites/events/README.md) describes the dedicated scenes.

To re-export, follow [the art pipeline](art-pipeline.md#batch-export-and-verification). The concourse layer stack separates the seating bowl, glass and beams, reflective tile and rail, foreground columns and bench, and team banners. The office layer stack separates the wall and skyline, trophies, framed map, desk, and lights.

## Recorded campaign route

Post-merge QA for [#314](https://github.com/itay-mev/playbook/issues/314) ran seed `4242` on main at `5626c01c9fbb02e5c40adf1baa99647b4e918e7b`, with the Developer coach and the first roster candidate at each pick. The Windows run used Godot 4.5.1 at 960 × 540. It captured 35 frames and logged `ROUTE COMPLETE` with empty stderr. The capture script, log, and frames are in the local QA output at `build/backgrounds-314/postmerge-324/`. Frame numbers below refer to that capture.

| Stop | Bus exterior | Destination | Frames |
| --- | --- | --- | --- |
| Act 1 easy lead-in | Main Street | PODA Center (`poda_center`), then the results tunnel and free-agent offer | 06–09 |
| Act 1 training camp | Open Highway | Locker room | 11–12 |
| Act 1 hard lead-in | Main Street | PODA Center, then the results tunnel and another free-agent offer | 14–17 |
| Act 1 tournament | Open Highway | PODA Center bracket | 19–20 |
| Tournament round 1 | — | PODA Center, then the results tunnel | 21–22 |
| Tournament round 2 | — | PODA Center, then the results tunnel | 23–24 |
| Tournament round 3 | — | PODA Center, then the results tunnel | 25–26 |
| Tournament round 4 | — | PODA Center, then the results tunnel | 27–28 |
| End-of-act trade | — | Trade office | 29 |
| Act 2 tryouts | Main Street | Draft stage | 31–32 |
| Act 2 easy lead-in | City Lights | PODA Center, visible on the court in frame 35 at tip-off. | 34–35 |

All six bus trips used exterior scenery, with no consecutive repeat. Main Street and Open Highway recurred on later trips. The tournament used the same venue for every round, with no bus between rounds. PODA Center is the only approved venue in the [active pool](../resources/arenas/arena_pool.tres), so both lead-ins used it as well. Visible stadium variety remains pending for the epic.

The script advanced bus transitions and supplied simulated 90–70 finals for both Act 1 lead-ins and all four tournament rounds. It skipped optional offers, rewards, and tryouts where prompted. This capture covers route presentation and venue continuity at 960 × 540. Save and resume, match outcomes under different art pools, both bus speeds, and a 1152 × 648 pass require separate evidence.
