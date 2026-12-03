# Special plays and supporting rules (alpha proposal)

This document defines proposed rules for the skills in [issue #93](https://github.com/itay-mev/playbook/issues/93)
and traits in [issue #94](https://github.com/itay-mev/playbook/issues/94). It is
design only. It defines supporting rules and special-play behavior, not the
skill or trait catalog itself. Baseline implementation notes below describe
the branch base at `72ec5da`. Other tickets may change shipped code without
changing these proposals. Values marked **tunable alpha default** are starting
values for playtesting, not balance commitments.

## Rules this proposal builds on

- A regulation match has four quarters and five scheduled possessions per side
  per quarter: 20 possessions per side. Possessions alternate sides.
- A side draws up to five cards at the start of each scheduled possession and
  receives three Play Calls. Play cards cost 1–3 Play Calls. Cards played during
  a possession go to that side's discard pile; the draw pile is reshuffled from
  discard only when needed. The remaining hand and calls do not carry across a
  made-shot handoff.
- The live engine has individual heat (default cap 3), exhaustion, shot and
  setup calls, transition reads after defensive rebounds/forced turnovers,
  Fast Break's once-per-shot-attempt next-possession bonus, and a Logo Three
  Heat Check. Fast Break's bonus does not apply if the break is intercepted.
  A Heat Check spends the shooter's heat when its shot is attempted.
- See the [alpha design](design.md) and [possession flow](possession-flow.md)
  for the shipped alpha contract. New rules below are future proposals unless
  explicitly marked as existing.
- An offensive rebound retains the current possession, hand, calls, and prior
  play tag. The live alpha has foul/free-throw resolution (#126, #139, #140), team
  heat, trait/skill rules, and shot-range categories (close, mid-range, three-point). A “chain” currently means a prior-play tag and authored make bonus.
- Players have 19 attributes on the 0–99 scale from #81 plus #127 (Aggression as the 19th); 50 is neutral.
  Five starters plus up to five bench players, quarter-break substitutions, and
  one exhaustion recovery for active and benched players at each break come
  from #83/#84. Recovery is 1 exhaustion point per quarter break.

All special-play costs below are **effective Play Calls before any applicable
Floor General discount**. A discount cannot reduce cost below 0; costs are
paid on acceptance. Unless noted, a play that shoots ends on a make, while a
miss can continue on an offensive rebound under the existing flow.

## Special plays

| Special play / owner | Trigger and eligibility | Cost | Effect (tunable alpha default) | Counterplay or drawback |
| --- | --- | ---: | --- | --- |
| **Bully Ball** / Hot Headed | Set or post phase; the Hot Headed player must be handler or post receiver, with a distinct teammate as screener optional. | 2 | Aggressive two-point post finish. Add +15 percentage points to base make chance; the opposing defender's shooting-foul chance also rises by +5 percentage points. Use Close Shot, Strength, and contact defense as usual. | Hot Headed's separate 10% offensive-foul risk applies; if the defender fouls, use the shared free-throw rule. Two calls and the offensive-foul risk make it costly. |
| **Poster Attempt** / Hot Headed | Paint finish through a named defender; the Hot Headed player must be the shooter. | 2 | Contact dunk attempt for 2 points. Add +10 percentage points to make chance and +10 percentage points to the opposing defender's shooting-foul chance, on top of #81 and skill/ability modifiers. | Hot Headed's separate 10% offensive-foul risk applies; a miss can be blocked and gives the defense its normal board opportunity. |
| **Ice in His Veins** / Stoic | In close-and-late state; Stoic is the shooter on a field-goal call. The Stoic also ignores pressure automatically when taking any awarded free throws. | 1 for the field-goal call; free throws cost no extra call | The field goal ignores the pressure penalty. A shooting-foul trip is the whole awarded set of free throws, not one card per attempt. | Only the field-goal call requires close-and-late; normal contest, attributes, and foul trouble still apply. It does not restore heat or erase exhaustion. |
| **Captain's Huddle** / Leader | Any live offensive phase; Leader is active and has not used this play this game. | 1 | Setup: add 1 point to the team's heat meter (tunable). May be used once per Leader per game. | Spends a card/call without a shot and can be stopped by a forced turnover on the call. Huddle heat does not stack above the team-heat cap. |
| **Hero Ball** / Ball Hog | Set phase; Ball Hog has the ball and no partner is selected. | 2 | High-variance isolation shot for 2 points: +20 percentage points make chance, then +10 exhaustion immediately after the attempt (tunable). | No pass or chain bonus applies; use the higher Ball Hog turnover risk while doubled. Misses remain reboundable. |
| **Audible** / Coach on the Floor | Once per possession, before any call is accepted; Coach on the Floor is on court. | 1 | Choose one card in hand, discard it, and draw the top card of the same side's draw pile. If empty, shuffle that side's discard first. The replacement cannot be played until the next decision. | Does not refund the discarded card or Play Call; may draw an unusable card. Cannot be repeated that possession. |
| **Quarterback** / Coach on the Floor | First call on a transition read after a defensive rebound or forced turnover; trait holder is the handler or passer. | 1 | A deep outlet setup that makes a teammate the fast-break handler. It keeps the transition read open for exactly one subsequent transition finish call. This is the only exception to the first-call-only window. It grants no additional call by itself. | Interception or forced turnover ends the transition and earns no Fast Break bonus. If no transition finish is called next, the window closes. |
| **Second Chance** / Hustler | Immediately after an offensive rebound, Hustler is the rebounder or an eligible paint finisher. | 1 | Putback for 2 points; +15 percentage points make chance. It uses the same possession, hand, calls, and chain state. | Must be chosen before any other call after the board; named defender can force a turnover, and normal block/rebound resolution applies. |
| **Logo Three** / Gunner | Set phase; shooter has full individual heat. The existing playbook card is available to any player who draws it. Gunner's trait bonus applies if the shooter is a Gunner. | 3 (existing resource default) | Attempt a deep three for 3 points at the authored Logo Three base chance (currently 84%), plus Gunner's +10-point three bonus. Spend all shooter heat when the attempt resolves. Deep range does not add points. | Full heat is required and spent on the attempt even on a miss; a defender can contest/block. No four-point shot in alpha. |
| **Workhorse** / Iron Man | Iron Man is the shooter on this special's field-goal attempt; not a free throw or setup. | 3 | Set the authored base make chance to 100%; the play automatically awards its base 2 points with no shot roll, extra points, or additional make-chance modifiers. Heat, exhaustion, and normal made-shot events apply. | A named defender can still force a turnover before the shot. The three-call cost leaves no other call at the normal budget; this cannot be used for a three. |
| **Highlight Reel** / Showman | Showman is passer or shooter; set phase; distinct receiver required for the alley-oop version. | 2 | Choose alley-oop or no-look pass at call time. Alley-oop is a 2-point paint shot; a make gives shooter +2 individual heat total (including the normal made-shot heat) and +1 team heat. No-look pass sets up the receiver; a made shot on the next call this possession gives that shooter +2 individual heat total and +1 team heat. | Double the call's normal interception/turnover chance. A missed alley-oop only creates a transition if the defense secures the rebound; a failed pass creates one if the defense takes possession. No automatic extra Play Call. |
| **Hard Foul** / Enforcer | Defensive reaction when the Enforcer contests an opponent's field-goal attempt; once per possession. | 0 (reaction) | Cancel the field-goal result, charge Enforcer one personal foul, and award the shooter the normal shooting-foul free throws (2 on a two-point attempt, 3 on a three-point attempt). Resolve the full trip in place of the shot. | Free throws can score; foul trouble can remove the Enforcer. This costs no offensive Play Calls because it is a defensive reaction, not a called offensive card. |
| **Intimidator** / Enforcer | Passive while an Enforcer with this trait is on court; applies against the opposing offense. | N/A (passive) | Opposing players gain individual heat at half rate, with fractional progress carried until it reaches one whole heat point. It does not remove existing heat or affect team heat. | Does not reduce shot chance, team heat, or free-throw success. Substitution off court ends it. |
| **Dagger** / Silent Assassin | Close-and-late state; Silent Assassin is shooter on a three-point play. | 2 | Attempt a three; on a make, drain 1 individual heat from the opponent's active player with the most heat (tie: first in roster order). Team heat is never a target. | Normal contest applies; a miss has no heat drain. If all opponents have 0 heat, there is nothing to drain. Individual heat cannot go below 0. |
| **Instant Offense** / Spark Plug | Spark Plug enters from bench at a quarter-break substitution and has not used the play since entering. | 1 | Take a 2- or 3-point shot through the Spark Plug; +20 percentage points to make chance on this shot. Once per bench entry. This stacks with the existing +15% first-possession trait bonus, subject to the outcome cap. | No setup/chain bonus; normal contest and exhaustion apply. The special is unavailable to a starter who has not entered from the bench. |

### Shared interpretation for specials

- Eligibility rules compose: a special-play unlock does not bypass phase, role,
  spacing, availability, passing-lane, defender, or affordability checks. A
  trait restriction (including Ball Hog's passing drawback) still applies when
  another trait unlocks a play.
- An unlocked special contributes one copy to its side's playbook. Duplicate
  unlocks of the same named special do not add copies. It follows normal draw
  and discard rules and is usable only while an eligible owner is active.
- Preserve the shipped #81 shot calculation order: begin with authored make
  chance, add any authored `chain_make_bonus`, subtract exhaustion, then apply
  the #81 attribute multiplier and existing positional ability effects. New
  flat percentage-point effects from #93 skills, #94 traits, and these special
  plays add after the #81 multiplier. Clamp final chance to 0–100%. This keeps
  current chains and the shipped attribute scaling intact. Effects that change
  turnover, contest, or exhaustion apply to those outcomes directly. Only a
  play explicitly marked “automatic” removes the shot roll.
- Any effect that occurs “on attempt” happens only after the call is accepted
  and the shot is reached; a turnover before the shot does not spend a Heat Check
  or award its attempt effect. Made shots still end possessions immediately.

## Supporting systems

Every numeric value in this section is a **tunable alpha default**.

| System | Alpha rule and defaults | Interaction / boundary |
| --- | --- | --- |
| **Fouls and foul trouble** | A drive-tagged finish has an 8% base defensive contact-foul chance. Aggression shifts this by 0.1 percentage points per stat point from neutral; Hot Headed doubles drive contact and shooting-foul chances. Ordinary contested shots retain a 5% shooting-foul chance; Enforcer starts at 10%. Aggression applies to both, and Bully Ball/Poster Attempt add their authored shooting-foul chance, capped at 100%. A missed shooting attempt awards 2 throws for a two or 3 for a three; a made attempt scores first and awards exactly one and-one. Each throw uses the shooter Free Throw attribute from #81. Hard Foul cancels a make as well as a miss and always awards the full 2/3 trip. Hot Headed still has a separate 10% offensive-foul chance on an aggressive finish; resolve it first, charge one personal foul, and turn the ball over without free throws. Offensive fouls do not count toward team bonus. Team fouls accrue to the defense each quarter; after the fourth, a drive contact foul awards a fixed two-shot bonus trip. Earlier drive contact is non-shooting and retains possession plus the remaining hand and calls, but the accepted drive card and its cost are spent. Four personal fouls marks “foul trouble” and requires the player to sit for the rest of the current quarter; the player may return at the next quarter break if a roster slot is available. The fifth foul disqualifies the player for the game. Personal fouls persist across quarters; team fouls reset at quarter breaks. | Shooting and bonus trips share the same free-throw resolver. Resolve every awarded throw; only the final throw can cause a rebound check. On a final miss, an offensive rebound resumes the same scheduled possession with its remaining calls and hand; a defensive rebound hands off. Made final throws hand off possession. A non-bonus drive foul emits its foul event, spends that accepted card and call cost, and returns control to the offense for another legal call or the usual end-possession flow. No extra scheduled possessions are created. Four team fouls is the short-quarter alpha threshold: it lets repeat drives create a bonus before that side's fifth scheduled possession. A player who reaches four or five fouls is replaced at the resolution boundary by the first same-position bench player, or else the first bench player; if none is available, the side plays shorthanded. |
| **Fast breaks** | A defensive rebound or forced turnover gives the incoming side one transition read for its first accepted call (existing rule). A block or failed Highlight Reel creates the same read only if the defense takes possession. Fast Break's existing +1 is banked only after a shot attempt, including a miss, and not if intercepted. | At most one extra call can be banked by a side for its next scheduled possession, matching the current boolean bank. An awarded extra call is consumed at that possession's start; no fast-break event generates a nested bank. |
| **Heat Checks** | Individual heat is 0–3 by default. Scoring a field goal gives the shooter +1; Heat Check attempts spend all whole heat, even on a miss. A Heat Check requires full heat unless the play explicitly says otherwise. | Clutch Plus unlocks one heat step below that player's cap (2 by default). It does not change other players' threshold. Stoic, Iron Man, and Intimidator each apply a 0.5 heat-gain multiplier to affected individual heat gains. Track fractional progress in half-heat steps across calls and possessions; when it totals one point, add one whole heat and clear the fraction. Fractions cannot push heat above the cap and are cleared when heat is spent. Multiple applicable slowdown sources still use one 0.5 multiplier. |
| **Chaining bonuses** | A chain is a play's `previous_play_tag` match. Apply that play's authored `chain_make_bonus` once in the existing order before the #81 attribute multiplier. Preserve the authored pairs: Pick and Roll → Kick-Out Three +28 percentage points; Post Up → Post Fadeaway +22; Post Up → Baseline Reverse +17; Cut → Alley-Oop +22; Motion → Backdoor Cut +21. Values remain tunable per play, but this design does not rebalance them. | The next accepted play replaces the previous-play tag; a mismatch gets no bonus. Handoff, turnover, or end of possession breaks the chain. Offensive rebounds preserve the previous-play tag as in the current flow. A chain bonus changes make chance, not cost or heat. |
| **Play Call refunds** | A qualifying refund banks +1 for the same side's next scheduled possession: Brick Wall Plus on a made pick-and-roll shot; Ankle Breaker Plus on a made isolation; Board Crasher Plus on a secured offensive board; Eraser Plus on a block; Fast Break after its shot attempt. | Per trigger award at most +1; the aggregate pending bank is capped at +1 per side, matching the current boolean bank. Starting budget is 3 or 4. Floor General discounts cost before spending and cannot make a negative cost. A made shot ends the current possession, so refunds never replenish its calls. |
| **Team heat** | Separate 0–3 meter starting at 0; gain +1 on a made flashy play, Captain's Huddle, or Showman's made alley-oop. One event can award only one point even if it matches more than one trigger. Each Leader may use Captain's Huddle once per game. Values 0, 1, 2, and 3 are its stages. Stage buffs all active players' 18 attributes by +0%, +5%, +10%, or +15% respectively (tunable). Scale each attribute, round to nearest integer, then cap it at 99 before applying the existing #81 attribute formula. | Cap at 3 and never unlock a Heat Check. Dagger drains 1 individual heat from the opponent's hottest active player, not team heat; if all opposing active players are at 0, it has no heat to drain. A quarter break does not change team heat. |
| **Bench recovery** | At each quarter break, every rostered player recovers 1 exhaustion point whether active or benched, matching #83/#84 and the current recovery hooks. There is no other between-possession recovery. | A player who sits for the whole quarter gets the same 1-point break recovery, not one point per benched possession plus the break point. Substitution happens at the existing quarter-break window; timeouts and free-throw substitution windows remain out of alpha. |
| **Hand and draw** | Draw up to 5 at the start of each scheduled possession from the side's playbook draw pile; cards called go to discard. Reshuffle discard only when the draw pile is empty and another draw is required. Audible costs 1 and is once per possession: choose a card in hand, shuffle the existing discard into an empty draw pile if needed, then move the chosen card to discard and draw the top card. The replacement is available at the next call decision in that possession. | No redraw after a make or between accepted calls. An offensive board retains the current hand; a side change starts a new hand. If the draw pile and other discard cards are empty, Audible is illegal and the selected card stays in hand. |
| **Pressure and momentum** | `trailing` means own score is below opponent score at the call. `cold` means the shooter has 0 individual heat. `close-and-late` means the score gap is at most 5 and the game is in its last two scheduled possessions total (including the current possession). A shooter who is trailing or cold takes one −5 percentage-point pressure penalty (not two); close-and-late does not add another penalty. | Stoic ignores that penalty and the penalty on free throws. Clutch and Silent Assassin use close-and-late, matching #93's final-two-possession wording. Pressure does not alter Play Calls, turnover, or defense. The exact pressure penalty and trait-specific overrides are tunable. |
| **Deep-three range** | Deep/logo is a three-point attempt from the marked logo zone beyond the normal three-point arc; use the same 3 points as any other three and the same Three-Point attribute/contest. The existing Logo Three card's authored make chance is the starting deep-shot baseline and the card remains available as shipped. | Deep range alone gives no scoring multiplier. A Gunner shooter gets the trait's +10 percentage points on threes. No 4-point shots in alpha. Court zone, distance, and animation are not implemented. Whether #94's Gunner unlock gates the existing Logo Three card or only future deep-shot options remains an explicit open decision. |

## Suggested implementation sequence

Implement as separate follow-up tickets, in dependency order; these are suggested
scopes, not tickets created by this design change:

1. [**Core match state**](#supporting-systems): shared foul/FT resolution, per-player foul counts and
   forced benching; team heat; close/late and pressure context; precise deep-shot
   zone; single-owner refund bank/cap. These are prerequisites for several rules.
2. **Play economy and sequence:** hand/draw/Audible state; chain tags and bonus
   resolution; Fast Break/Quarterback and block/failed-showman transition
   handoff integration. This builds on current possession flow.
3. [**Skills (#93)**](https://github.com/itay-mev/playbook/issues/93): optional skill/Plus model, additive composition, and each of
   the 12 skill triggers, after core outcomes and refund banking are settled.
4. [**Traits (#94)**](https://github.com/itay-mev/playbook/issues/94): trait model, eligibility/unlock evaluation, restrictions and
   each of the 12 trait triggers, after skills can compose with them.
5. [**Special plays**](#special-plays): add the 15 plays and their availability, effects, and
   presentation after their prerequisite trait/skill rules are implemented.

## Open design decisions

- Whether defensive blocks should assign possession to the blocker immediately
  or resolve a separate loose-ball/rebound check before creating a transition.
- Whether stage 3's +15% all-attribute buff is too strong; this proposal uses
  that as the tunable alpha default.
- Whether a deep shot needs its own court-zone visual and what exact court
  distance counts as logo range; points remain three either way.
- How an opponent using Hard Foul or other specials selects reactions in the
  current policy; this design defines the triggers and effects, not AI policy.
- Whether refunds should ever stack above the one-call pending bank, or change
  a draw instead of the numeric budget. This proposal fixes the alpha default at
  one pending call and no redraw.
- Decide whether #94's Gunner unlock applies to the existing Logo Three card or
  only to future deep-shot options.

These rules do not add free throws, foul stoppages, skill or trait storage, team
heat, new court zones, a stats UI, campaign draft, or bespoke artwork to the
current alpha. Implementations need separate scoped tickets and GUT coverage;
this document does not authorize or create them.
