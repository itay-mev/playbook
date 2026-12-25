> **Coaching overhaul**  Read [Coaching a campaign](coaching-rules.md) for the current preview rules and editable card catalog. The design below describes the legacy game and its earlier proposals. The new rules take precedence for the overhaul.

# Coaching clipboard

Click the spring clamp at the bottom of the court, or focus it with Tab and press Enter or Space. The clipboard slides over the floor. Hovering the clamp only highlights it — the drawer never opens on hover. Click the clamp again, or click anywhere else on the screen, to close it.

Each diagram shows an affordable play with at least one legal assignment. Select a diagram to see the play description, effective cost, and a make-chance meter for a shot — the bar fills to the real chance but never prints the number, so chances read as a feel, not a spreadsheet. Setups with no shot hide the meter. Under the description, each role the play uses has its own row: the role name stays fixed and the player holding it is picked right there, in place. The rows sit flush with no gap between them, and clicking anywhere on a row — the label or the empty space beside the picker — opens that picker's popup. Player names in the pickers read "First Last, jersey number, position" (for example "Morgan Carter 12 PG"). When a play has more than one special variant for the same roles (Standard, No-look pass, Alley-oop, Three-pointer), a variant picker appears under the role rows. Pass to PG uses the same list and Call Play action. When no legal call remains, the live match automatically ends the possession and plays back the standard turnover and handoff events. The clipboard retracts while the court plays back an accepted call and returns for the next home decision.

The "Roster" button sits in the bottom-left corner of the viewport, separate from the clipboard. Opening the roster modal closes the clipboard, so the drawer can never render over the modal; closing the modal leaves the clipboard closed.

The "Timeout" button sits at the top right, next to Pause, and shows how many timeouts are left this quarter ("Timeout (1 left)"). The player team gets one timeout per quarter — use it or lose it; unused timeouts never carry over. Calling a timeout rests the team (active and bench players each recover one exhaustion point) and opens the roster panel for substitutions, reusing the quarter-break drag-and-drop UI. Play stays paused until Continue. The button disables once the quarter's timeout is spent and is unavailable after the buzzer.

The live scoreboard uses the Home and Away labels, colored by each kit’s trim.

## Verification

Use the Godot 4.5.1 and Windows export commands in the [full-court match guide](full-court-match.md). Check the following in a rendered window at 1152 × 648 and 960 × 540.

- Both baskets and the Home/Away scoreboard remain visible with the clipboard retracted.
- Hover over the clamp and confirm the clipboard stays closed, then open it with click and keyboard. Click off the clipboard and confirm it closes. Select a legal diagram and change a role assignment using the in-place role rows.
- Check the description, effective cost, and make-chance meter. Call Pick and Roll with the center as screener and follow with Kick-Out Three.
- Open the roster modal while the clipboard is open and confirm the clipboard closes and the modal is not covered. Close the modal and confirm the clipboard stays closed.
- Call a timeout and confirm the panel opens with the Timeout title, exhausted players recover one point, and a substitution made there takes effect when play resumes. Confirm the button then reads "Timeout (0 left)" and is disabled, and that the next quarter offers a timeout again.
- During playback, verify the scoreboard and court feedback and confirm the clipboard accepts no input.
- Play through the buzzer and use Restart. The score, play-call budget, and ball owner return to the opening state.
