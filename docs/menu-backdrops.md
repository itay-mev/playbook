# Menu and campaign backdrops

The menu backdrops follow the approved concourse and coach’s office studies for [#317](https://github.com/itay-mev/playbook/issues/317). Both artwork pairs are in [assets/sprites/backdrops](../assets/sprites/backdrops) as single-frame 1152 × 648 canvases. The source layers separate architecture, fixtures, foreground objects, and details. The import uses lossless compression, no mipmaps, and the project’s nearest filtering.

Every menu uses the same 68% near-black `PlaybookTheme.BACKDROP` over its artwork. The bracket uses a flat tint behind the connectors. Pause, roster and overwrite dialogs supply their own tint while open so the artwork is shaded once. Selection screens, including tryouts, keep the same treatment. Live play and bus travel remain at full brightness.

| Screen | Background |
| --- | --- |
| Main menu and save slots | Share the same concourse across the transition. The stands are seen through glass, above the concourse rail and tiled floor. |
| Act itinerary | Coach’s office. The trophy shelf, framed travel map, and night skyline give the campaign hub a fixed location throughout the run. |
| Tournament bracket | Uses the current tournament venue. It prefers the venue’s bracket texture and otherwise uses that venue’s arena art with the bracket camera. The generic bracket texture is for a bracket opened without a run. |
| Main menu settings | The existing dimmer covers the concourse, with the same opaque settings panel. |
| Pause and its settings | The existing dimmer covers the active itinerary, bracket, or live match. |
| Resumed lead-in reward | Keeps the original home-arena backdrop in this ticket. Its separate presentation is covered by [#318](https://github.com/itay-mev/playbook/issues/318). |
| Coach selection, roster draft and campaign offers | Previously shared the generic arena. [#318](https://github.com/itay-mev/playbook/issues/318) covers their backdrop changes. |
| Bus travel | Previously used the generic arena. [#316](https://github.com/itay-mev/playbook/issues/316) covers the road scenery. |

If an optional concourse or office PNG is missing, the main menu and itinerary use the theme’s solid arena color. Save slots can fall back to the draft scene’s existing backdrop. This keeps controls usable without either export.

To re-export, follow [the art pipeline](art-pipeline.md#batch-export-and-verification). The concourse layer stack separates the seating bowl, glass and beams, reflective tile and rail, foreground columns and bench, and team banners. The office layer stack separates the wall and skyline, trophies, framed map, desk, and lights.
