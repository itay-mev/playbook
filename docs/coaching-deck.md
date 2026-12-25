# Coaching deck preview

The campaign and its save slots keep the existing playbook. To run the new hand in an isolated match, preload `res://scripts/coaching_run.gd` as `Run` and supply the validated coaching catalog dictionary. The deck owns card accounting. The match controller owns basketball, timing and the application of accepted orders.

## Run and rewards

- `Run.new(catalog, coach_id, seed)` takes one copy of each base-deck entry plus every coach grant, including duplicates. An unknown coach cannot start a match.
- `run.draft(card_id)` adds a playable reward. `run.award_blind()` returns a previously unowned Tendency ID or an empty string when exhausted. `run.award(id)` supports known awards. Blind rewards use a separate random stream. They never occupy hand or deck slots. The prototype treats each permanent effect as unique.
- `run.to_dictionary()` and `Run.from_dictionary(catalog, data)` round-trip between-match checkpoints through JSON, including full seed precision, deck copies, coach, Tendencies and match count. Unknown IDs reject the checkpoint. A later grant edit changes only new runs. Capture a checkpoint before starting a match to replay its opening draw.
- `run.start_match()` creates a fresh match with the current deck and permanent effects. Further rewards apply in future matches. Scheme slots start empty so a bad draw can still run the default system.

## Match events

| Event | Controller action |
| --- | --- |
| Setup | The new match starts in a full stoppage with five cards, three Play Calls and three exchanges. |
| New possession, either team | Call `begin_possession(number)` once to refresh calls to three and resume live play. No refill. |
| Made basket | Wait for Continue. Keep the existing hand, budget and live card rules during the pause. |
| Timeout or period break | Call `begin_stoppage(number)` once to refresh calls and exchanges. Draw up to five, preserving larger hands. |
| Resume same possession | Call `resume()` to leave the stoppage with its remaining budget. |

Use separate increasing positive IDs for possessions and stoppages across all periods. The setup window uses ID zero. A duplicate event cannot refill the hand or grant extra Play Calls.

## Spending and exchanges

Read `deck.snapshot()` for a detached hand, energy, revision, installed schemes, stoppage flags, Tendencies, visible discard and remaining card counts. Cards are drawn randomly without replacement. The count view is sorted by ID and never reveals the next draw.

1. Call `preview(index, targets, allies, opponents)` with the hand index and ordered active player IDs. IDs are scoped by side. Two teammates must be different. Cancelling has no effect.
2. Commit with `play(index, targets, allies, opponents, revision)` using the displayed revision and the current lineups. Reject stale input without spending. A successful result carries `ok`, `id`, `kind`, `targets` and the amount paid in `cost`. Failed results carry a `reason`.
3. Apply accepted Assignments and Adjustments on the next applicable trip. Setup and full stoppages allow one such order total. Live play allows multiple affordable orders. Pay once at acceptance and resolve any card draw immediately, capped at ten in hand.
4. Only setup and full stoppages allow scheme changes or `exchange(index, revision)`. Replacing a scheme discards the old copy. The installed copy stays out of circulation.

On exhaustion, recycle the discard pile. A resolving card or an exchanged copy stays outside its own draw, so an exchange with no available replacement fails without spending an exchange. Separate copies of the same card may still replace one another. A draw effect with too few available cards takes as many as fit.
