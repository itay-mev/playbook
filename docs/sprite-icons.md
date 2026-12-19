# Skill and HUD icon atlas

Edit the layers in `assets/sprites/icons/icons.aseprite` and export the whole 240 × 180 canvas as `icons.png`. Follow the [sprite export pipeline](art-pipeline.md#batch-export-and-verification) to preserve transparency and refresh the manifest.

The 12 columns follow `PlayerSkill.SkillId` order. Each skill cell is 20 × 14 px. The four rows contain ink base, ink plus, cream base, and cream plus. Place the 12 px skill mark at the left of its cell. The separate 5 × 5 plus mark starts at x=14 within a plus cell.

| Region | Offset | Dimensions |
| --- | --- | --- |
| Filled possession pip | (0, 60) | 14 × 14 |
| Spent possession pip | (16, 60) | 14 × 14 |
| Timeout whistle | (36, 60) | 20 × 12 |
| Bench seats | (0, 82) | 106 × 26 |
| Player meter track, heat, exhaustion | (0, 112), (30, 112), (60, 112) | 28 × 28 each |
| Team meter track, heat, exhaustion | (0, 144), (36, 144), (72, 144) | 34 × 34 each |

Live meter values set the visible angle and center number. The atlas supplies the track and fill pixels.
