extends Node2D

const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action

var game: GameState

@onready var _score: Label = %Score
@onready var _court: CourtView = %Court
@onready var _possession: Label = %Possession
@onready var _calls: Label = %Calls
@onready var _opening_help: Label = %OpeningHelp
@onready var _court_read: Label = %CourtRead
@onready var _offense: VBoxContainer = %Offense
@onready var _hand: ItemList = %Hand
@onready var _participant_role: Label = %ParticipantRole
@onready var _participant: OptionButton = %Participant
@onready var _screener_controls: HBoxContainer = %ScreenerControls
@onready var _screener: OptionButton = %Screener
@onready var _card_detail: Label = %CardDetail
@onready var _starters: Label = %Starters
@onready var _call_play: Button = %CallPlay
@onready var _pg_handoff: Button = %PGHandoff
@onready var _end_possession: Button = %EndPossession
@onready var _feedback: Label = %Feedback
@onready var _result: VBoxContainer = %Result
@onready var _result_title: Label = %ResultTitle
@onready var _final_score: Label = %FinalScore
@onready var _restart: Button = %Restart

var _preferred_shooter: int
var _preferred_screener: int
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


func _ready() -> void:
	_hand.item_selected.connect(_select_card)
	_participant.item_selected.connect(_on_participant_selected)
	_screener.item_selected.connect(_on_screener_selected)
	_call_play.pressed.connect(_on_call_play)
	_pg_handoff.pressed.connect(_on_pg_handoff)
	_end_possession.pressed.connect(_on_end_possession)
	_restart.pressed.connect(_on_restart)
	_court.beat_started.connect(_on_beat_started)
	_court.shot_landed.connect(_on_shot_landed)
	_court.sequence_completed.connect(_on_sequence_completed)
	_start_game()


func _on_restart() -> void:
	if not _playback_locked and game.is_final:
		_start_game()


func _start_game(seed: int = 0) -> void:
	_pending_events.clear()
	_playing_event = null
	game = AlphaMatch.start([], seed, false)
	_bind_replay_rosters()
	_court.reset_formation(_court_player(game.ball_handler, game.active_side))
	_preferred_shooter = Player.Position.PG
	_preferred_screener = Player.Position.C
	_set_playback_input(false)
	_feedback.text = ""
	_refresh()
	_hand.grab_focus()


func _refresh(selection: int = 0) -> void:
	_update_score(game.player_score, game.opponent_score)
	_show_possession(game.quarter, game.quarter_possession_number, game.active_side)
	_calls.text = "Play Calls left: %d" % game.play_calls
	_score.visible = not game.is_final
	_calls.visible = not game.is_final
	_opening_help.visible = not game.is_final and game.possession_number == 1
	_court_read.visible = not game.is_final
	_offense.visible = not game.is_final
	_end_possession.visible = not game.is_final
	_result.visible = game.is_final
	_hand.clear()
	if game.is_final:
		_show_final_result()
		return

	_refresh_pg_handoff()
	var possession := game.possession_context
	_court_read.text = _phase_label(possession.phase).trim_prefix("a ").trim_prefix("an ").capitalize()
	if possession.transition_available:
		_court_read.text = "Transition available · First call"
	if possession.open_teammate != null:
		_court_read.text += " · Defense helps off %s" % _starter_label(possession.open_teammate)
	elif possession.phase == PossessionContext.Phase.SCREEN:
		_court_read.text += " · Defense stays home"

	var hand := game.hand
	for play in hand:
		var effect := "Setup" if play.resolution == Play.Resolution.SETUP else "%d pts" % play.points
		_hand.add_item("%s   ·   %d %s   ·   %s" % [
			play.display_name,
			play.call_cost,
			"Call" if play.call_cost == 1 else "Calls",
			effect,
		])
	selection = mini(selection, hand.size() - 1)
	if selection >= 0:
		_hand.select(selection)
	_select_card(selection)

	var starter_rows: PackedStringArray = []
	for player in game.roster:
		starter_rows.append("%s     Heat %d/%d     Exhaustion %d" % [
			_starter_label(player),
			game.get_player_heat(player),
			player.heat_cap,
			game.get_player_exhaustion(player),
		])
	_starters.text = "\n".join(starter_rows)


func _select_card(index: int) -> void:
	if not _coach_can_act():
		return
	_participant.clear()
	_screener.clear()
	_screener_controls.hide()
	if index < 0:
		_call_play.disabled = true
		_participant.disabled = true
		_participant_role.text = ""
		_card_detail.text = "No cards left. End your possession to continue."
		return

	var play := game.hand[index]
	var fixed_handler := _uses_fixed_handler(play)
	var is_pass := play.court_roles == Play.CourtRoles.PASS
	var is_reset := play.court_roles == Play.CourtRoles.RESET
	_participant_role.text = "Handler" if fixed_handler else ("Receiver" if is_pass else "Shooter")
	if is_reset:
		_participant_role.text = "New Handler"
	var preferred := _preferred_shooter
	if fixed_handler:
		if game.ball_handler != null:
			preferred = game.roster.find(game.ball_handler)
			_participant.add_item(_starter_label(game.ball_handler), preferred)
	else:
		for roster_index in range(game.roster.size()):
			var player := game.roster[roster_index]
			if is_pass and player == game.ball_handler:
				continue
			if is_reset and game.possession_context.location_of(player) == PossessionContext.Location.UNAVAILABLE:
				continue
			_participant.add_item(_starter_label(player), roster_index)
		if is_pass:
			preferred = game.roster.find(_default_receiver(index))
		elif is_reset:
			var reset_preview := game.preview_call(index)
			var handler := reset_preview.receiver if reset_preview.receiver != null else reset_preview.handler
			preferred = game.roster.find(handler)

	if _participant.item_count > 0:
		_participant.select(maxi(0, _participant.get_item_index(preferred)))
	_participant.disabled = fixed_handler or _participant.item_count == 0
	_screener_controls.visible = play.supports_partner()
	_update_screeners()
	_show_call_preview(index)


func _uses_fixed_handler(play: Play) -> bool:
	return (
		play.court_roles in [Play.CourtRoles.HANDLER, Play.CourtRoles.SCREEN, Play.CourtRoles.SCREEN_TO_SHOOTER]
		or (play.court_roles == Play.CourtRoles.LEGACY
			and game.possession_context.phase == PossessionContext.Phase.OUTLET)
	)


func _on_participant_selected(_selection: int) -> void:
	if not _coach_can_act():
		return
	var index := _selected_card()
	if index < 0:
		return
	if game.hand[index].court_roles == Play.CourtRoles.LEGACY:
		_preferred_shooter = _participant.get_selected_id()
	_update_screeners()
	_show_call_preview(index)


func _on_screener_selected(_selection: int) -> void:
	if not _coach_can_act():
		return
	_preferred_screener = _screener.get_selected_id()
	_show_call_preview(_selected_card())


func _update_screeners() -> void:
	_screener.clear()
	if not _screener_controls.visible:
		return
	for index in range(game.roster.size()):
		if index != _participant.get_selected_id():
			_screener.add_item(_starter_label(game.roster[index]), index)
	_screener.select(maxi(0, _screener.get_item_index(_preferred_screener)))
	_screener.disabled = _screener.item_count == 0


func _show_call_preview(index: int) -> void:
	if index < 0:
		return
	var participant := _selected_player(_participant)
	var screener := _selected_player(_screener)
	var preview := game.preview_matchup(index, participant, screener)
	for hand_index in range(game.hand.size()):
		var card_preview := preview if hand_index == index else _default_preview(hand_index)
		var unavailable := _call_reason(card_preview)
		# Keep unavailable cards selectable so keyboard users can inspect the reason.
		_hand.set_item_custom_fg_color(hand_index, Color("#adb7c1") if not unavailable.is_empty() else Color.WHITE)
		_hand.set_item_tooltip(hand_index, unavailable)

	var reason := _call_reason(preview)
	_call_play.disabled = not reason.is_empty()
	if _call_play.disabled:
		_card_detail.text = reason
		return

	var roles := ""
	if preview.screener != null and preview.shooter == preview.screener:
		roles = "%s handles · %s screens, pops and shoots" % [
			_starter_label(preview.handler), _starter_label(preview.shooter),
		]
	elif preview.play.court_roles == Play.CourtRoles.RESET and preview.receiver != null:
		roles = "%s passes · %s resets the offense" % [
			_starter_label(preview.passer), _starter_label(preview.receiver),
		]
	elif preview.passer != null:
		var receiver_role := "receives and shoots" if preview.shooter != null else "receives"
		var exchange := "hands off" if preview.play.motion == Play.Motion.HANDOFF else "passes"
		roles = "%s %s · %s %s" % [
			_starter_label(preview.passer), exchange, _starter_label(preview.receiver), receiver_role,
		]
	elif preview.screener != null:
		roles = "%s handles · %s screens" % [
			_starter_label(preview.handler), _starter_label(preview.screener),
		]
	elif preview.shooter != null:
		roles = "%s shoots" % _starter_label(preview.shooter)
	else:
		roles = "%s resets the offense" % _starter_label(preview.handler)

	var call_cost := "%d Play Call%s" % [
		preview.effective_cost, "" if preview.effective_cost == 1 else "s",
	]
	if preview.shooter != null:
		call_cost += " · %d%% make chance" % roundi(clampf(preview.make_chance, 0, 1) * 100)
	if preview.play.grants_next_possession_call:
		call_cost += " · +1 Play Call next possession"
	_card_detail.text = "%s\n%s" % [roles, call_cost]


func _default_preview(index: int) -> PlayContext:
	var play := game.hand[index]
	var participant: Player
	if play.court_roles == Play.CourtRoles.PASS:
		participant = _default_receiver(index)
	elif (
		play.court_roles != Play.CourtRoles.RESET
		and not _uses_fixed_handler(play) and not game.roster.is_empty()
	):
		participant = game.roster[_preferred_shooter]
	return game.preview_matchup(index, participant)


func _default_receiver(index: int) -> Player:
	var fallback: Player
	for player in game.roster:
		if player == game.ball_handler:
			continue
		var preview := game.preview_matchup(index, player)
		if preview.reason in [PlayContext.IllegalReason.NONE, PlayContext.IllegalReason.INSUFFICIENT_CALLS]:
			return player
		if fallback == null:
			fallback = player
	return fallback


func _call_reason(preview: PlayContext) -> String:
	match preview.reason:
		PlayContext.IllegalReason.NONE:
			return ""
		PlayContext.IllegalReason.WRONG_PHASE:
			var phases: PackedStringArray = []
			for phase in preview.play.required_phases:
				phases.append(_phase_label(phase))
			return "Requires %s." % " or ".join(phases)
		PlayContext.IllegalReason.NO_TRANSITION:
			return "Call first after a defensive rebound or steal."
		PlayContext.IllegalReason.RECEIVER_NOT_IN_POST:
			return "The receiver must be in the paint."
		PlayContext.IllegalReason.INSUFFICIENT_CALLS:
			return "Insufficient Play Calls. Needs %d." % preview.effective_cost
		PlayContext.IllegalReason.INSUFFICIENT_HEAT:
			return "%s needs full heat." % _starter_label(preview.shooter)
		PlayContext.IllegalReason.NO_HELP_READ:
			return "No open kick-out receiver. The defense stays home."
		PlayContext.IllegalReason.PASSING_LANE_CLOSED:
			return "The passing lane to this teammate is closed."
		PlayContext.IllegalReason.RECEIVER_NOT_SPACED:
			return "The receiver must be on the perimeter."
		PlayContext.IllegalReason.RECEIVER_REQUIRED, PlayContext.IllegalReason.SELF_PASS:
			return "Select a teammate to receive the pass."
		PlayContext.IllegalReason.NO_SCREENER:
			return "No eligible teammate can set a screen."
		PlayContext.IllegalReason.INELIGIBLE_PARTNER:
			return "This teammate cannot set the screen."
		PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT:
			return "Select an available offensive teammate."
		PlayContext.IllegalReason.NO_HANDLER:
			return "No ball handler is available."
		PlayContext.IllegalReason.WRONG_HANDLER:
			return "This play requires the current ball handler."
		PlayContext.IllegalReason.PG_ALREADY_HAS_BALL:
			return "The PG already has the ball."
		PlayContext.IllegalReason.NO_AVAILABLE_PG:
			return "No point guard is available to receive the handoff."
		PlayContext.IllegalReason.HANDOFF_TOO_LATE:
			return "Call the handoff before the first play of the possession."
		PlayContext.IllegalReason.WRONG_RETURN_TARGET:
			return "The return pass must go to the original driver."
	return "This call is unavailable."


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


func _on_call_play() -> void:
	if not _coach_can_act() or _call_play.disabled:
		return
	var index := _selected_card()
	if index < 0:
		return
	_capture_score()
	var participant := _selected_player(_participant)
	var screener := _selected_player(_screener)
	var preview := game.preview_matchup(index, participant, screener)
	var outcome := game.resolve_call(index, participant, screener, preview.defender)
	if outcome.result == GameState.PlayResult.ILLEGAL:
		_show_call_preview(index)
		return
	_start_playback(outcome.events, index)


func _refresh_pg_handoff() -> void:
	var preview := game.preview_pg_handoff()
	var reason := _call_reason(preview)
	_pg_handoff.disabled = not _coach_can_act() or not reason.is_empty()
	_pg_handoff.tooltip_text = reason if not reason.is_empty() else "%s hands off to %s · 1 Play Call" % [
		_starter_label(preview.passer), _starter_label(preview.receiver),
	]


func _on_pg_handoff() -> void:
	if not _coach_can_act() or _pg_handoff.disabled:
		return
	_capture_score()
	var outcome := game.resolve_pg_handoff()
	if outcome.result == GameState.PlayResult.ILLEGAL:
		_refresh_pg_handoff()
		return
	_start_playback(outcome.events, _selected_card())


func _on_end_possession() -> void:
	if not _coach_can_act():
		return
	_capture_score()
	_start_playback(game.resolve_end_possession(), 0)


func _coach_can_act() -> bool:
	return not _playback_locked and not game.is_final and game.active_side == GameState.Side.PLAYER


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
		_hand.grab_focus()


func _shot_target(event: GameState.PossessionEvent) -> Vector2:
	return CourtView.HOOP if event.kind == GameState.EventKind.SHOT_MADE else CourtView.HOOP + Vector2(22, -10)


func _on_beat_started(beat: Timeline.Beat) -> void:
	var event := _playing_event
	var side := event.side
	var actor := _replay_label(beat.actor, side)
	match beat.action:
		Action.SCREEN:
			if side == GameState.Side.PLAYER:
				AlphaMatch.apply_demo_screen_coverage(game)
			var holder: StringName = _replay_ids.get(_court.ball.handler, &"")
			_feedback.text = "%s sets a screen for %s." % [actor, _replay_label(holder, side)]
		Action.PASS:
			_feedback.text = "%s passes to %s." % [actor, _replay_label(beat.receiver, side)]
		Action.EXCHANGE:
			_feedback.text = "%s hands off to %s." % [actor, _replay_label(beat.receiver, side)]
		Action.CATCH:
			var shooting := event.play.resolution == Play.Resolution.SHOT
			_feedback.text = "%s catches and shoots." % actor if shooting else "%s catches the pass." % actor
		Action.SHOT:
			if event.passer == null:
				_feedback.text = "%s runs %s." % [actor, event.play.display_name]
		Action.REBOUND:
			if not beat.actor.is_empty():
				_feedback.text += " %s grabbed the rebound." % actor
		Action.TURNOVER:
			var loser := "You" if beat.team == Timeline.Team.AWAY else "Opponent"
			_feedback.text = "%s turned the ball over." % loser
		Action.HANDOFF:
			_show_handoff(event)
		Action.RESET:
			if event.kind == GameState.EventKind.SETUP_RESOLVED and event.play.motion != Play.Motion.HANDOFF:
				_feedback.text = "%s resets the offense." % actor


func _on_shot_landed(shot: Timeline.Beat) -> void:
	var shooter := _replay_label(shot.actor, _playing_event.side)
	var play_name := _playing_event.play.display_name
	if shot.shot_result == Timeline.ShotResult.MAKE:
		if shot.team == Timeline.Team.HOME:
			_displayed_player_score += shot.points
		else:
			_displayed_opponent_score += shot.points
		_update_score(_displayed_player_score, _displayed_opponent_score)
		_feedback.text = "%s made %s for %d points." % [shooter, play_name, shot.points]
	else:
		_feedback.text = "%s missed %s." % [shooter, play_name]


func _show_handoff(event: GameState.PossessionEvent) -> void:
	_pending_selection = 0
	_show_possession(event.quarter, event.quarter_possession_number, event.side)
	if event.side == GameState.Side.OPPONENT:
		_opening_help.hide()
		_court_read.text = "Opponent possession"
		_calls.hide()


func _on_sequence_completed(_play_id: StringName) -> void:
	_advance_playback()


func _selected_card() -> int:
	var selected := _hand.get_selected_items()
	return -1 if selected.is_empty() else selected[0]


func _selected_player(control: OptionButton) -> Player:
	return null if control.selected < 0 else game.roster[control.get_selected_id()]


func _bind_replay_rosters() -> void:
	_replay_adapter = PossessionReplayAdapter.new(game.roster, game.opponent_roster)
	_replay_markers.clear()
	_replay_players.clear()
	_replay_ids.clear()
	_bind_replay_team(game.roster, GameState.Side.PLAYER)
	_bind_replay_team(game.opponent_roster, GameState.Side.OPPONENT)


func _bind_replay_team(roster: Array[Player], side: GameState.Side) -> void:
	var team := CourtPlayer.Team.AWAY if side == GameState.Side.OPPONENT else CourtPlayer.Team.HOME
	var slots := Player.Position.keys()
	for player in roster:
		var id := _replay_adapter.player_id(side, player)
		if id.is_empty() or _replay_players.has(id):
			continue
		_replay_players[id] = player
		var marker := _court.get_player(slots[player.position], team)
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
		return "Opponent" if side == GameState.Side.OPPONENT else "You"
	var marker := _court_player(player, side)
	return "%s #%d" % [player.display_name, marker.jersey_number] if marker != null else player.display_name


func _set_playback_input(locked: bool) -> void:
	_playback_locked = locked
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_hand.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_participant.disabled = locked
	_screener.disabled = locked
	_call_play.disabled = locked
	_pg_handoff.disabled = locked
	_end_possession.disabled = locked


func _capture_score() -> void:
	_displayed_player_score = game.player_score
	_displayed_opponent_score = game.opponent_score


func _show_possession(quarter: int, quarter_possession_number: int, side: int) -> void:
	_possession.text = "Q%d of %d · Possession %d of %d" % [
		quarter, game.quarter_count, quarter_possession_number, game.possessions_per_side_per_quarter,
	]
	if side == GameState.Side.OPPONENT and not game.is_final:
		_possession.text += " · Opponent"


func _update_score(player_score: int, opponent_score: int) -> void:
	_score.text = "You %d  –  %d Opponent" % [player_score, opponent_score]


func _show_final_result() -> void:
	if game.player_score > game.opponent_score:
		_result_title.text = "You won"
	elif game.player_score < game.opponent_score:
		_result_title.text = "You lost"
	else:
		_result_title.text = "Tie game"
	_final_score.text = "Final score   %s" % _score.text
	_restart.grab_focus()
