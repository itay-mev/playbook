# Queued coaching effects

The preview keeps one `scripts/coaching_effects.gd` instance per side per match. Both use the same rules and any active player can be the subject of a valid order. Load a validated catalog with stable card, coach and Tendency IDs. Use the current GameState for roster eligibility, scoring and shot context. The policy owns no cards, charges or random draws. It never overwrites a player resource.

## Match controller

1. Construct each policy with `new(game, side, catalog, coach_id, tendency_ids)`. Use an empty coach ID for a neutral comparison. The catalog contains `cards`, `coaches` and `tendencies` keyed by ID. Amounts come from each record’s `values`.
2. Before charging for an Assignment or Adjustment, call `can_queue(card_id, targets)` using the ordered array of player ID strings. Call `queue_order` with those arguments exactly once on successful payment. The hand manages costs, draws and scheme slots. The policy resolves each ID within the appropriate team and keeps the actual object. A substitute cannot inherit an instruction targeted at someone else.
3. Call `begin_trip(defense_scheme_id)` once per possession on offense, then on defense. The defending call accepts an optional second argument for the player bringing the ball up. Prefer the offensive `handler()` override if one exists. This distinction matters if the inbounder or last rebounder gives up the ball. Repeat calls on the same trip return false. A possession number identifies one trip **per team**.
4. Apply `matchups()` from the defense as an attacker-to-defender map. Clear old overrides before assigning a new map. Offensive `weak_links()` requests matchups. A request alone earns no bonus. The motion controller uses `wings()` for open-side movement, `double_team(holder)` for help while the specified opponent has possession and `crashers()` for the PF and C at either basket. These queries describe intent. The caller still resolves physical movement, spacing and opponents’ responses.
5. Call `track_floor(floor)` on offense after changes to the detached floor and before ranking each read. This captures who actually marks each attacker. Pass `prefers_shot(holder)` to the choice model separately from shooting accuracy. The caller determines the weight of that preference.
6. Sum the two policies’ `stat_bonus(player, stat, play)` in the match rating hook. The third argument is the actual PlayContext or null when considering a read. Clamp the combined rating once. After committing a batch of events, call `observe(events)` once per policy in event order. Do not feed playback to either policy.
7. Start another trip after live changes and substitutions. The live queue never changes a committed read. Stop using the policy when the match ends.

## Timing and conflicts

Orders entered before setup finishes can affect the opening possession. Live orders apply from the next trip on the relevant side. 3&D has both phases. Paint Bullies covers rebounds on both ends. Stale orders are discarded at the next boundary. Interim Point Guard expires when the quarter in which the card was played ends. Reset clears prior Assignments in play order at the next boundary and preserves Adjustments, schemes and later orders. Its draw belongs to the deck when paid.

Matchups start from occupied lineup slots. A specific defender takes an opponent by swapping with the defender currently guarding that player. Later instructions take precedence. Switch On exchanges two defenders’ current opponents, with successive exchanges applied in play order. The Box follows the highest scoring active opponent from the scoring log, including free throws. Ties favor the first player in lineup order. Only its rating bonus expires after the configured number of defensive trips. Replaying The Box or Chauffeur replaces the previous target. 3&D and Weak Link may cover several attackers, once each.

## Ratings and streaks

Use `effective_stat(player, stat, context)` to inspect a clamped rating without the campaign's heat multiplier. The optional dictionary takes `defender`, `screen_handler` and `screener` as Player references and `screening`, `open` and `unassisted` as booleans. The match hook infers these from the current screen, matchup and play. A tracked defender takes priority over a helper closing out. An open field goal has no remaining contest or carries the open-shot flag. An unassisted attempt has neither a current passer nor an eligible preceding pass to this shooter. This test happens before a make or miss.

Józef’s rebound streak counts both ends and ends on an opponent’s rebound. Ike’s bonus checks the most recent team three, ignoring other shots and opposing attempts. Zone and Press effects require a matching defensive tag. Kyro’s screen bonuses use the original screen driver and setter. Game Time applies on each team’s final offensive possession of the fourth quarter. The home team opens every period, so a single global last trip would only benefit the opponent. Overtime receives no bonus. Winning Culture uses the current score from the policy team’s perspective.

These rules can be checked independently with `tests/gut/test_coaching_effects.gd`. The live campaign uses its original rules until the preview controller is connected and approved.
