# Game IQ in the coaching preview

`PlayerStats.Stat.GAME_IQ` is ID 19. Read it with `Player.stat_value`.
Ratings use the existing 0 to 99 scale. A missing sheet or missing rating
returns 50. Version 10 campaign slots still use numeric string keys.
`CampaignRun._stats_to_data` and `_stats_from_data` include the full enum.
They preserve the original keys 0 through 18 and accept old offers and saves.
The [pre-IQ fixture](../tests/fixtures/pre_iq/slot_1.json) came from
`cd4194e` with seed 4371, Film Room, alternating picks and a 61 to 65 loss.
The next stop is the hard lead-in.

Campaign candidates and opponents roll IQ on a separate random generator
seeded by the run or match seed and player ID. The prototype uses the same
12-point variation as draft ratings, centered on 50. Fixed position sheets
start at 50. Loading a player never rerolls IQ.

## Decisions before including IQ in live balance

`PlayerStats.LIVE_STAT_COUNT` covers the original 19 ratings. The following
systems still use those ratings.

| System | What would change if IQ were included |
| --- | --- |
| Draft and offers | Adding a draw in `CampaignRun._candidate` shifts specialties, appearances, skills and later candidates. Changing `_apply_specialty` changes the points redistributed. |
| Overall | `PlayerStats.overall_for` feeds roster, free agent, trade and tryout ratings. The draft averages its own displayed labels. Both averages would need the same weights. |
| Trades and tryouts | A new average changes end-of-act trade targets and prospect boosts. Including IQ in `_cap_overall` also changes which ratings tryouts lose to meet the 70 and 75 caps. |
| Opponents | `AlphaMatch._tune_opponent_overall` finds and applies one offset. Including IQ changes that offset and can change every other rating. |
| Training and scouting | `resolve_training_camp` validates individual choices and applies category boosts. Training and roster details share short labels and groups. The draft has separate labels and groups. The recovery overlay has its own six category averages. |

No authored shot, live decision or player-facing display uses IQ in this preview.
