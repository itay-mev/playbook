# High screen replay reference

![Start, help and catch positions for a right turn and a corner kick-out](positions.svg)

The solid green paths show player movement since the previous frame. The dashed
orange line shows one possible pass. These samples use the same rim-relative
feet on either end. Positive Y points toward half court.

| Time from plant | PG | C | PF slot | SG | SF |
| --- | --- | --- | --- | --- | --- |
| 0.00 s | (0, 27) | (2, 24) | (-7, 12) | (16, 20) | (-17, 19) |
| 1.00 s | (5, 25) | (2, 12) | (-23, 4) | (16, 20) | (-17, 19) |
| 1.50 s to 2.00 s | (5, 25) | (2, 12) | (-23, 0) | (16, 20) | (-17, 19) |

The [spacing test](../../tests/gut/test_screen_spacing.gd) puts a substitute
in the PF slot. Their defender tags the roller at (0, 10). A second defender
at (-13, 12.5) stands 0.80 ft from the original passing lane. The drift
increases that clearance to 2.66 ft. Without help the corner stays at (-23, 4).

Sample [ScreenSpacing](../../scripts/screen_spacing.gd) with the active player
reference and seconds since the plant. The example releases the pass at 1.50 s
and records a catch at 2.00 s. The possession owns both events.
