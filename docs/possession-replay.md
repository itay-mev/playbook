# Possession replay preview

From the repository root, run the standalone scene with the pinned Godot editor.

```bash
"$GODOT_BIN" --path . res://scenes/previews/possession_replay.tscn
```

Play animates both sides from the opening home dribble through an away miss and home rebound. Pause freezes the same timeline. Advance Beat completes one action and holds its resulting score and ownership. Restart returns to the original formation, handler and score.

`possession_replay_fixture.gd` supplies stable IDs, team and jersey metadata, starting ground anchors, and ordered beats. A beat identifies its acting player, positive duration and any concurrent movement destinations. A pass supplies the receiver ID. A shot supplies a landing, make or miss result, and score delta. Catch, rebound, turnover and possession handoff name the actor who gains control at the event. A dribble handoff supplies a separate receiver for the direct exchange. The timeline samples the supplied paths and updates visible score when the shot lands.

## Gameplay event adapter

Construct one `PossessionReplayAdapter` per match from the two `GameState` rosters. Use `player_id(side, player)` to bind the exact roster reference to a presentation ID. `teams` supplies the timeline's team map. Provide timeline starting anchors and any jersey metadata using the same IDs.

Pass the ordered events from `resolve_call()` or `resolve_end_possession()` to `build_beats(events, first_holder, shot_landing_for, destinations_for)`. Supply the visual holder before those events and a `shot_landing_for(event)` callback that returns the landing point. The optional `destinations_for(event, action)` callback returns the player anchors for that beat, including concurrent movement by either team. For separate batches, use the visual holder at the end of the preceding batch as the next `first_holder`. A named shot launches from the recorded shooter. An unnamed shooter still updates the score for the recorded side at landing. The terminal buzzer clears the holder.

## Live match

`Main` feeds both teams’ queued events through the same adapter. Once the court finishes the queued beats, it can play the next event or request the next opponent call. Input stays locked until those queues finish. `CourtView` stages the adapter’s actors with the configured Pick and Roll routes and each contextual call's court tweens. Its shot landing signal supplies the beat’s team, make or miss, and exact point delta to the scoreboard. A possession start can shift both formations while keeping the ball with the confirmed rebounder or turnover recipient. A live-ball regain stages that handler for the first transition call. When the offense keeps the ball on a rebound, the catch is followed by the existing formation reset.

The match uses the alpha player markers and the standalone preview uses code-drawn poses while production art awaits human approval. Restart cancels live tweens and creates a new roster binding. The seeded `test_match_flow.gd` scene tests drive the current playbook through 40 scheduled possessions, including each quarter handoff, the buzzer, and restart.

### Referee presentation

`CourtView` owns one persistent `CourtReferee` presentation entity. It stands beyond the left sideline during play and has reserved `call_foul` and `announce` hooks for future presentation roles. `FullCourtArena` projects that entity with the players and ball while the source court is hidden. The replay adapter inserts a `REFEREE_HANDOFF` beat before every free-throw shot; the court view walks the official to the shooter, visibly passes the ball, and returns the official to the sideline. During that same beat the court resets into free-throw position (`CourtView.free_throw_positions`): the shooter goes to the line, three defenders and two offensive players take the key, and the other four wait behind the arc. The handoff beat runs 0.95s so the reset reads before the shot. The projected hand marker uses the ball's elevated handoff projection so the visible pass begins at the official. This entity is presentation-only and is not a gameplay participant or collider. The foul replay regression test checks the handoff ordering for every attempt.
