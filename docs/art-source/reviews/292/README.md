# Match arena migration

Each half is a native 1152 × 648 Windows capture with the same frozen lineup.
The original renderer is on the left and the exported art is on the right.
The camera moves through its [left](left.png), [neutral](neutral.png) and
[right](right.png) views. The neutral artwork shears as the camera moves, so
nearest-neighbor edges and some antialiased outlines vary by a pixel.

[Export and fallback checks](checks.png) shows two temporary changes.

- Left — The exported floor has a maroon rectangle below the center mark.
  The markings still overlay the edited maple. The production source and
  export have been restored.
- Right — With the floor and hoops PNGs removed before a clean import,
  the match uses the apron under the lines and orange rim placeholders.

[Missing markings](missing-lines.png) keeps the boundary and midcourt visible.
