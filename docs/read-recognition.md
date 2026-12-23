# Reading a high screen

Use one committed floor sample for each decision. Keep the result for replay.
The preview never spends a Play Call or advances the match random generator.

## Offense

Build a `PlayerTendencies.Look` from the current holder, release point,
defenders and passing lanes. Supply only active receivers with clear lanes.
A positive `receiver_advantage` identifies a visible window to test.

`ReadRecognition.offense(handler, look, decision_seed)` records the legal
options and the initial rating-based preference. The intended receiver
gets the handler's attention first. Neutral readers notice that target
and have a 50% chance to notice each other opening. Each point of Game IQ
above or below 50 shifts those chances by 0.8 percentage points, capped at
100%. A missing rating retains the original seeded preference.

A missed receiver is unavailable for this read. Above neutral IQ a player
who sees an opening may also give up a jumper with less than six feet of
space. Either change allows one fallback draw using the same preference
rules on the remaining options. Only `chosen` proceeds to execution.
For example, a recognized corner followed by a missed pull-up means the
guard saw the pass and declined it. The decision trace distinguishes that
from a missed read. The shot result comes from the resolver.

## Weak-side defender

Call `ReadRecognition.defense(read, corner, decision_seed)` with a
`ScreenDefense.Read` and the attacker in the weak-side corner. The defender
assigned to that player can notice the free roller and help, or see the
exposed corner and recover. A closed lane provides no cue. The prototype
uses the same peripheral recognition curve as the offense.

The result describes a possible reaction to the sample. It never moves the
players or revises the committed coverage. `STAY` leaves the route alone.
For a recognized cue, `timing_delta` is an optional offset in seconds from
the normal reaction time. It ranges from 0.2 seconds late at IQ 0 to 0.196
seconds early at IQ 99. Neutral or missing IQ leaves route timing unchanged.
The caller owns subsequent movement and must preserve travel distances.

## Repeating the comparison

`test_read_recognition.gd` logs both teams at seeds 0 through 511.
The offense and defense samples vary one player's IQ at a time on the
same floor. The log separates missed reads, recognized windows, passes,
three-point choices and defensive reactions. These are decisions before
execution. The fixed-release check compares the same GameState shot and
defender across IQ extremes.
