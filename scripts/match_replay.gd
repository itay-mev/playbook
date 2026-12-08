extends Node2D

const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action

var game: GameState

@onready var _score: Label = %Score
@onready var _court: CourtView = %Court
@onready var _possession: Label = %Possession
@onready var _court_read: Label = %CourtRead
@onready var _end_possession: Button = get_node_or_null("%EndPossession") as Button
@onready var _feedback: Label = %Feedback
@onready var _result: VBoxContainer = %Result
@onready var _result_title: Label = %ResultTitle
@onready var _restart: Button = %Restart

var _pending_events: Array[GameState.PossessionEvent] = []
var _replay_adapter: PossessionReplayAdapter
var _replay_markers: Dictionary[StringName, CourtPlayer] = {}
var _replay_players: Dictionary[StringName, Player] = {}
var _replay_ids: Dictionary[CourtPlayer, StringName] = {}
var _playing_event: GameState.PossessionEvent
var _pending_selection: int
var _displayed_player_score: int
var _displayed_opponent_score: int
var _playback_locked := false
## The full-court match sets this: its ticker shows the last play result
## only (Q5), not the beat-by-beat narration. The legacy scene keeps the
## narration, and the existing tests assert it there.
var ticker_results_only := false


func _ready() -> void:
	PlaybookTheme.apply_default_font()
	if _end_possession != null:
		_end_possession.pressed.connect(_on_end_possession)
	_restart.pressed.connect(_on_restart)
	_court.beat_started.connect(_on_beat_started)
	_court.shot_landed.connect(_on_shot_landed)
	_court.sequence_completed.connect(_on_sequence_completed)
	_apply_scoreboard_fonts()
	_start_game()


## Scoreboard lines use the Wallpoet face (#190); everything else gets VT323
## from the project default font. The legend/coach labels exist only in the
## full-court scene, so look them up defensively for the legacy scene.
func _apply_scoreboard_fonts() -> void:
	PlaybookTheme.apply_scoreboard_font(_score)
	PlaybookTheme.apply_scoreboard_font(_possession)
	for unique_name in ["HomeLegend", "AwayLegend", "CoachInfo"]:
		var label := get_node_or_null("%" + unique_name) as Label
		if label != null:
			PlaybookTheme.apply_scoreboard_font(label)


func _refresh(_selection: int = 0) -> void:
	_update_score(game.player_score, game.opponent_score)
	_show_possession(game.quarter, game.quarter_possession_number, game.active_side)
	_score.visible = not game.is_final
	_court_read.visible = not game.is_final
	if _end_possession != null:
		_end_possession.visible = not game.is_final
	_result.visible = game.is_final
	if game.is_final:
		_show_final_result()
		return

	var possession := game.possession_context
	_court_read.text = _phase_label(possession.phase).trim_prefix("a ").trim_prefix("an ").capitalize()
	if possession.transition_available:
		_court_read.text = "Transition available"
	if possession.open_teammate != null:
		_court_read.text += " · Defense helps off %s" % _starter_label(possession.open_teammate)
	elif possession.phase == PossessionContext.Phase.SCREEN:
		_court_read.text += " · Defense stays home"
	_court_read.tooltip_text = _court_read.text


func _focus_coaching_entry() -> void:
	pass


func _on_restart() -> void:
	if not _playback_locked and game.is_final:
		_start_game()


func _start_game(seed: int = 0) -> void:
	_pending_events.clear()
	_playing_event = null
	game = AlphaMatch.start([], seed, false)
	_bind_replay_rosters()
	_court.reset_formation(_court_player(game.ball_handler, game.active_side))
	_set_playback_input(false)
	_feedback.text = ""
	_refresh()
	_focus_coaching_entry()


func _phase_label(phase: PossessionContext.Phase) -> String:
	match phase:
		PossessionContext.Phase.SET:
			return "a set offense"
		PossessionContext.Phase.SCREEN:
			return "a live screen"
		PossessionContext.Phase.OUTLET:
			return "an outlet catch"
		PossessionContext.Phase.POST:
			return "a post entry"
	return "an active possession"


func _coach_can_act() -> bool:
	return not _playback_locked and not game.is_final and game.active_side == GameState.Side.PLAYER


func _on_end_possession() -> void:
	if not _coach_can_act():
		return
	_capture_score()
	_start_playback(game.resolve_end_possession(), 0)


func _start_playback(events: Array[GameState.PossessionEvent], selection: int) -> void:
	_pending_selection = selection
	_pending_events = events
	_set_playback_input(true)
	_advance_playback()


func _advance_playback() -> void:
	while true:
		if _pending_events.is_empty():
			_pending_events = game.step_opponent()
			if _pending_events.is_empty():
				break
		var event: GameState.PossessionEvent = _pending_events.pop_front()
		var holder: StringName = _replay_ids.get(_court.ball.handler, &"")
		var beats := _replay_adapter.build_beats([event], holder, _shot_target)
		if beats.is_empty():
			continue
		_playing_event = event
		var defense := GameState.Side.PLAYER if event.side == GameState.Side.OPPONENT else GameState.Side.OPPONENT
		_court.play_replay(beats, event.play_id, _replay_markers, event.play, _court_player(event.defender, defense))
		return

	_playing_event = null
	_set_playback_input(false)
	_refresh(_pending_selection)
	if _coach_can_act():
		_focus_coaching_entry()


func _shot_target(event: GameState.PossessionEvent) -> Vector2:
	return CourtView.HOOP if event.kind in [GameState.EventKind.SHOT_MADE, GameState.EventKind.FREE_THROW_MADE] \
		else CourtView.HOOP + Vector2(22, -10)


## Result lines (makes, misses, turnovers, fouls, rebounds) always reach
## the ticker; narration lines (screens, passes, resets, setups) only when
## the scene is not in results-only ticker mode.
func _set_feedback(text: String, is_result: bool) -> void:
	if is_result or not ticker_results_only:
		_feedback.text = text


func _append_feedback(text: String, is_result: bool) -> void:
	if is_result or not ticker_results_only:
		_feedback.text += text


func _on_beat_started(beat: Timeline.Beat) -> void:
	var event := _playing_event
	var side := event.side
	var actor := _replay_label(beat.actor, side)
	match beat.action:
		Action.SCREEN:
			if side == GameState.Side.PLAYER:
				AlphaMatch.apply_demo_screen_coverage(game)
			var holder: StringName = _replay_ids.get(_court.ball.handler, &"")
			_set_feedback("%s sets a screen for %s." % [actor, _replay_label(holder, side)], false)
		Action.PASS:
			_set_feedback("%s passes to %s." % [actor, _replay_label(beat.receiver, side)], false)
		Action.EXCHANGE:
			_set_feedback("%s hands off to %s." % [actor, _replay_label(beat.receiver, side)], false)
		Action.CATCH:
			var shooting := event.play.resolution == Play.Resolution.SHOT
			_set_feedback("%s catches and shoots." % actor if shooting else "%s catches the pass." % actor, false)
		Action.SHOT:
			if event.kind in [GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED]:
				_set_feedback("%s shoots free throw %d of %d." % [
					_starter_label(event.shooter, event.side), event.attempt_number, event.attempt_count,
				], false)
			elif event.passer == null:
				_set_feedback("%s runs %s." % [actor, event.play.display_name], false)
		Action.REBOUND:
			if not beat.actor.is_empty():
				_append_feedback(" %s grabbed the rebound." % actor, true)
		Action.TURNOVER:
			var loser := GameState.Side.PLAYER if beat.team == Timeline.Team.AWAY else GameState.Side.OPPONENT
			_set_feedback("%s turned the ball over." % _side_name(loser), true)
		Action.HANDOFF:
			_show_handoff(event)
		Action.RESET:
			if event.kind == GameState.EventKind.SETUP_RESOLVED and event.play.motion != Play.Motion.HANDOFF:
				_set_feedback("%s resets the offense." % actor, false)
		Action.FOUL:
			_set_feedback("%s committed a foul (%d total)." % [
				_starter_label(event.actor, event.side), event.personal_fouls,
			], true)
		Action.SPECIAL_SETUP:
			_set_feedback(_special_setup_feedback(event), false)


func _on_shot_landed(shot: Timeline.Beat) -> void:
	var shooter := _starter_label(_playing_event.shooter, _playing_event.side)
	if _playing_event.kind in [GameState.EventKind.FREE_THROW_MADE, GameState.EventKind.FREE_THROW_MISSED]:
		_set_feedback("%s %s free throw %d of %d." % [
			shooter,
			"made" if shot.shot_result == Timeline.ShotResult.MAKE else "missed",
			_playing_event.attempt_number, _playing_event.attempt_count,
		], true)
		return
	var play_name := _playing_event.play.display_name
	if shot.shot_result == Timeline.ShotResult.MAKE:
		if shot.team == Timeline.Team.HOME:
			_displayed_player_score += shot.points
		else:
			_displayed_opponent_score += shot.points
		_update_score(_displayed_player_score, _displayed_opponent_score)
		_set_feedback("%s made %s for %d points." % [shooter, play_name, shot.points], true)
	elif _playing_event.blocked:
		_set_feedback("%s's %s was blocked." % [shooter, play_name], true)
	else:
		_set_feedback("%s missed %s." % [shooter, play_name], true)


## The setup beat names the special's owner and the moment (#114). Each
## special gets its own line; anything unlisted falls back to the generic one.
func _special_setup_feedback(event: GameState.PossessionEvent) -> String:
	var owner := _starter_label(event.actor, event.side)
	var effect := event.play.special_effect if event.play != null else &""
	match effect:
		&"poster_attempt":
			return "%s sizes up the rim for the Poster Attempt." % owner
		&"ice_in_his_veins":
			return "%s walks to the line, ice in his veins." % owner
		&"logo_three":
			return "%s pulls up from the logo." % owner
		&"captains_huddle":
			return "%s calls the huddle." % owner
		&"hero_ball":
			return "%s waves everyone off for Hero Ball." % owner
		&"hard_foul":
			return "%s steps in to take the foul." % owner
		&"bully_ball":
			return "%s backs his man down for Bully Ball." % owner
		&"second_chance":
			return "%s crashes the glass for the Second Chance." % owner
		&"highlight_reel":
			return "%s calls for the lob — Highlight Reel." % owner
		&"dagger":
			return "%s sets up for the Dagger." % owner
		&"instant_offense":
			return "%s checks in hot for Instant Offense." % owner
		&"quarterback":
			return "%s looks deep for the Quarterback outlet." % owner
		&"workhorse":
			return "%s goes to work." % owner
	if event.play != null:
		return "%s steps up for %s." % [owner, event.play.display_name]
	return "%s steps up." % owner


func _show_handoff(event: GameState.PossessionEvent) -> void:
	_pending_selection = 0
	_show_possession(event.quarter, event.quarter_possession_number, event.side)
	if event.side == GameState.Side.OPPONENT:
		_court_read.text = ""


func _on_sequence_completed(_play_id: StringName) -> void:
	_advance_playback()


func _bind_replay_rosters() -> void:
	var home_players := game.roster.duplicate()
	home_players.append_array(game.get_bench_roster())
	_replay_adapter = PossessionReplayAdapter.new(home_players, game.opponent_roster)
	_replay_markers.clear()
	_replay_players.clear()
	_replay_ids.clear()
	_bind_replay_team(game.roster, GameState.Side.PLAYER)
	_bind_replay_team(game.get_bench_roster(), GameState.Side.PLAYER, true)
	_bind_replay_team(game.opponent_roster, GameState.Side.OPPONENT)


func _bind_replay_team(roster: Array[Player], side: GameState.Side, display_only: bool = false) -> void:
	var team := CourtPlayer.Team.AWAY if side == GameState.Side.OPPONENT else CourtPlayer.Team.HOME
	var slots := Player.Position.keys()
	for player in roster:
		var id := _replay_adapter.player_id(side, player)
		if id.is_empty() or _replay_players.has(id):
			continue
		_replay_players[id] = player
		if display_only:
			continue
		var lineup_slot := player.position
		if side == GameState.Side.PLAYER and game != null:
			lineup_slot = game.get_player_lineup_slot(player)
		var marker := _court.get_player(slots[lineup_slot], team)
		if _replay_ids.has(marker):
			for slot in slots:
				var alternate := _court.get_player(slot, team)
				if not _replay_ids.has(alternate):
					marker = alternate
					break
		if marker != null and not _replay_ids.has(marker):
			_replay_markers[id] = marker
			_replay_ids[marker] = id


func _court_player(player: Player, side: int) -> CourtPlayer:
	return _replay_markers.get(_replay_adapter.player_id(side, player))


func _replay_label(id: StringName, side: int) -> String:
	return _starter_label(_replay_players.get(id), side)


func _starter_label(player: Player, side: int = GameState.Side.PLAYER) -> String:
	if player == null:
		return _side_name(side)
	var marker := _court_player(player, side)
	return "%s #%d" % [player.display_name, marker.jersey_number] if marker != null else player.display_name


func _side_name(side: int) -> String:
	return "Opponent" if side == GameState.Side.OPPONENT else "You"

func _set_playback_input(locked: bool) -> void:
	_playback_locked = locked
	if _end_possession != null:
		_end_possession.disabled = locked


func _capture_score() -> void:
	_displayed_player_score = game.player_score
	_displayed_opponent_score = game.opponent_score


func _show_possession(quarter: int, quarter_possession_number: int, side: int) -> void:
	if quarter > game.quarter_count:
		_possession.text = "%s · Possession %d of %d" % [
			game.period_label_for(quarter), quarter_possession_number, game.possessions_in_period(quarter),
		]
	else:
		_possession.text = "Q%d of %d · Possession %d of %d" % [
			quarter, game.quarter_count, quarter_possession_number, game.possessions_per_side_per_quarter,
		]
	if side == GameState.Side.OPPONENT and not game.is_final:
		_possession.text += " · Opponent"


func _update_score(player_score: int, opponent_score: int) -> void:
	_score.text = "You %d  –  %d Opponent" % [player_score, opponent_score]


func _show_final_result() -> void:
	if game.player_score == game.opponent_score:
		_result_title.text = "Tie game"
	elif game.overtime_number > 0:
		if game.player_score > game.opponent_score:
			_result_title.text = "You won in OT%d" % game.overtime_number
		else:
			_result_title.text = "You lost in OT%d" % game.overtime_number
	elif game.player_score > game.opponent_score:
		_result_title.text = "You won"
	else:
		_result_title.text = "You lost"
	_restart.grab_focus()
