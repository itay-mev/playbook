# Selection, event and results backdrops

These scenes use fixed locations for their part of the campaign. Every source
has one 1152 × 648 frame with named architecture, lighting and prop layers.
Export the whole canvas at 1× using the [art pipeline](../../../docs/art-pipeline.md).
The backdrop control fits the texture to the viewport with nearest filtering.

| Screen | Backdrop | Continuity |
| --- | --- | --- |
| Coach pick | film_room | Fixed film room with a projection screen, projector and theater seats. |
| Draft and Act 2/3 tryouts | draft_stage | Shared stage for player selection, with curtains, spotlights and a lectern. |
| Free-agent offer | signing_office | Fixed signing desk, contract and skyline. |
| End-of-act trade offers | trade_office | Fixed front office with a magnetic board, phones and binders. |
| Training camp | locker_room | Fixed locker room for camp choices and the player-focus view. |
| Match results | results_tunnel | Shared tunnel for exhibition finals, campaign lead-ins, card rewards, losses, championship summaries and score-only tournament wins. |
| Team Roster and in-game recovery roster | Host scene | Keep the current venue or menu visible through the existing modal dimmer. |

The event windows retain their shared dimmer and animation. The approved
December 20 boards informed the composition and muted warm palette. The runtime
sprites register each panel to an even pixel grid and separate architectural
detail and props into editable layers.
