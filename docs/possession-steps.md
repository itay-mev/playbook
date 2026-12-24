# Stepping one preview possession

Start `PossessionSteps.new(game)` at possession start. The initial state is
`START`. A previous trip already emitted `POSSESSION_STARTED` on a change
of ends. The driver never repeats that event. Each `step()` commits one
autonomous action. Play the returned events in order. At `ACTION` call
`step()` again when ready. At `TERMINAL` play through the change of ends or
buzzer and retire this driver.

## One defensive read

With Pick and Roll, Kick-Out Three and Finish Drive in the opponent hand,
the first batch contains the following events.

1. `CALL_ACCEPTED` charges the screen.
2. `SETUP_RESOLVED` commits the handler, screener and defensive help.
3. `COACHING_OPPORTUNITY` marks the pause. Its side is the defending team.
   The receiver is the open teammate. No pass or shooter has been selected.

At `OPPORTUNITY`, `step()` waits. Inspect `view = steps.pending()` as often
as needed. It includes a detached floor for a complete lineup and references
to the current players. Treat player resources as read-only.

- `steps.respond(view.id, view.team)` continues automatically. In this example
  the next `CALL_ACCEPTED` is the kick-out.
- `steps.respond(view.id, view.team, PossessionSteps.RECOVER)` sends the
  helper back. `INSTRUCTION_APPLIED` precedes the next read. The help outlet
  is gone and the existing offense chooses the drive. The shot roll follows.

The renderer may send the automatic response when a timer expires. Use the
captured ID and side. Invalid responses return no events. After an external
change such as a substitution, retire the `INVALIDATED` driver. For headless
play, `run_to_end()` continues every opportunity. To replay an adjustment,
send the recorded instruction event's decision ID, side and instruction at
the matching opportunity in a fresh game with the same seed and inputs.

## Resolver contract

The default `GameState.step_autonomous` exercises existing calls for the
preview. It leaves the live campaign APIs alone. It uses the first supported
home offer or one existing opponent step. An empty opponent hand stops the
preview. Cardless possessions belong to #342.

For #333, supply a zero-argument callable as the second constructor argument.
Choose and commit one action only when called. Return the ordered
`Array[GameState.PossessionEvent]` and advance the game or context revision
through that action. Empty batches and unchanged revisions invalidate the
driver. Keep the action sequence bounded in the resolver. #334 can sample
the committed events without calling the resolver or advancing the seed.
