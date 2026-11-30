# Possession replay preview

From the repository root, run the standalone scene with the pinned Godot editor.

```bash
"$GODOT_BIN" --path . res://scenes/previews/possession_replay.tscn
```

Play animates both sides from the opening home dribble through an away miss and home rebound. Pause freezes the same timeline. Advance Beat completes one action and holds its resulting score and ownership. Restart returns to the original formation, handler and score.

`possession_replay_fixture.gd` supplies stable IDs, team and jersey metadata, starting ground anchors, and ordered beats. A beat identifies its acting player, positive duration and any concurrent movement destinations. A pass supplies the receiver ID. A shot supplies a rim landing and score delta (zero marks a miss). Catch, rebound and handoff name the exact actor who gains control when the animation reaches the event. The timeline samples the authored paths and updates visible score only when the supplied shot lands.

At the gameplay integration checkpoint after #22 and #23, map authoritative outcome events and resolved role IDs to this presentation shape. In #24 and #25, verify ordered release, catch, visible result, rebound and handoff boundaries against the actual gameplay sequence, and replace fixture roster lookups with match roster data. The fixture remains an isolated preview. It uses code-drawn placeholder poses pending the human-gated production sprite process.
