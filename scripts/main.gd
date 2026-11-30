extends Node2D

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
@onready var _end_possession: Button = %EndPossession
@onready var _feedback: Label = %Feedback
@onready var _result: VBoxContainer = %Result
@onready var _result_title: Label = %ResultTitle
@onready var _final_score: Label = %FinalScore
@onready var _restart: Button = %Restart

var _preferred_shooter: int
var _preferred_screener: int
var _pending_events: Array[GameState.PossessionEvent] = []
var _pending_shot: GameState.PossessionEvent
var _pending_play: Play
var _pending_selection: int
var _player_score_before: int
var _opponent_score_before: int


func _ready() -> void:
	_hand.item_selected.connect(_select_card)
	_participant.item_selected.connect(_on_participant_selected)
	_screener.item_selected.connect(_on_screener_selected)
	_call_play.pressed.connect(_on_call_play)
	_end_possession.pressed.connect(_on_end_possession)
	_restart.pressed.connect(_start_game)
	_court.shot_ready.connect(_on_shot_ready)
	_court.shot_landed.connect(_on_shot_landed)
	_court.sequence_completed.connect(_on_sequence_completed)
	_start_game()


func _start_game(seed: int = 0) -> void:
	_pending_events.clear()
	_pending_shot = null
	_pending_play = null
	game = AlphaMatch.start([], seed)
	_court.reset_formation(_court_player(game.ball_handler))
	_preferred_shooter = Player.Position.PG
	_preferred_screener = Player.Position.C
	_set_playback_input(false)
	_feedback.text = ""
	_refresh()
	_hand.grab_focus()


func _refresh(selection: int = 0) -> void:
	_update_score(game.player_score, game.opponent_score)
	_possession.text = "Possession %d of %d" % [game.possession_number, game.possessions_per_side]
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

	var possession := game.possession_context
	_court_read.text = _phase_label(possession.phase).trim_prefix("a ").trim_prefix("an ").capitalize()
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
	_participant_role.text = "Handler" if fixed_handler else ("Receiver" if is_pass else "Shooter")
	var preferred := _preferred_shooter
	if fixed_handler:
		if game.ball_handler != null:
			preferred = game.roster.find(game.ball_handler)
			_participant.add_item(_starter_label(game.ball_handler), preferred)
	else:
		for roster_index in range(game.roster.size()):
			var player := game.roster[roster_index]
			if not is_pass or player != game.ball_handler:
				_participant.add_item(_starter_label(player), roster_index)
		if is_pass:
			preferred = game.roster.find(game.possession_context.open_teammate)

	_participant.select(maxi(0, _participant.get_item_index(preferred)))
	_participant.disabled = fixed_handler or _participant.item_count == 0
	_screener_controls.visible = play.supports_partner()
	_update_screeners()
	_show_call_preview(index)


func _uses_fixed_handler(play: Play) -> bool:
	return (
		play.court_roles in [Play.CourtRoles.HANDLER, Play.CourtRoles.SCREEN]
		or (play.court_roles == Play.CourtRoles.LEGACY
			and game.possession_context.phase == PossessionContext.Phase.OUTLET)
	)


func _on_participant_selected(_selection: int) -> void:
	var index := _selected_card()
	if index < 0:
		return
	if game.hand[index].court_roles == Play.CourtRoles.LEGACY:
		_preferred_shooter = _participant.get_selected_id()
	_update_screeners()
	_show_call_preview(index)


func _on_screener_selected(_selection: int) -> void:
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
	var preview := game.preview_call(index, participant, screener)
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
	if preview.passer != null:
		var receiver_role := "receives and shoots" if preview.shooter != null else "receives"
		roles = "%s passes · %s %s" % [
			_starter_label(preview.passer), _starter_label(preview.receiver), receiver_role,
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
	_card_detail.text = "%s\n%s" % [roles, call_cost]


func _default_preview(index: int) -> PlayContext:
	var play := game.hand[index]
	var participant: Player
	if play.court_roles == Play.CourtRoles.PASS:
		participant = game.possession_context.open_teammate
		if participant == null:
			for player in game.roster:
				if player != game.ball_handler:
					participant = player
					break
	elif not _uses_fixed_handler(play) and not game.roster.is_empty():
		participant = game.roster[_preferred_shooter]
	return game.preview_call(index, participant)


func _call_reason(preview: PlayContext) -> String:
	match preview.reason:
		PlayContext.IllegalReason.NONE:
			return ""
		PlayContext.IllegalReason.WRONG_PHASE:
			var phases: PackedStringArray = []
			for phase in preview.play.required_phases:
				phases.append(_phase_label(phase))
			return "Requires %s." % " or ".join(phases)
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
		PlayContext.IllegalReason.NO_HANDLER:
			return "No ball handler is available."
		PlayContext.IllegalReason.WRONG_HANDLER:
			return "This play requires the current ball handler."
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
	return "an active possession"


func _on_call_play() -> void:
	var index := _selected_card()
	if game.is_final or _court.is_playing() or _call_play.disabled or index < 0:
		return
	var play := game.hand[index]
	var participant := _selected_player(_participant)
	var screener := _selected_player(_screener)
	_capture_score()
	var outcome := game.resolve_call(index, participant, screener)
	if outcome.result == GameState.PlayResult.ILLEGAL:
		_show_call_preview(index)
		return

	_pending_play = play
	_pending_selection = index
	_pending_events = outcome.events
	_set_playback_input(true)
	for event in _pending_events:
		if event.side != GameState.Side.PLAYER:
			continue
		match event.kind:
			GameState.EventKind.SETUP_RESOLVED:
				if _play_setup(event):
					return
			GameState.EventKind.SHOT_MADE, GameState.EventKind.SHOT_MISSED:
				_play_shot(event)
				return
	_finish_playback()


func _play_setup(event: GameState.PossessionEvent) -> bool:
	if _pending_play.setup_phase == PossessionContext.Phase.SCREEN:
		AlphaMatch.apply_demo_screen_coverage(game)
	var handler := _court_player(event.handler)
	if _pending_play.setup_phase == PossessionContext.Phase.SET and handler != null:
		_feedback.text = "%s resets the offense." % _starter_label(event.handler)
		_court.play_reset(event.play_id, handler)
		return true

	var bindings: Dictionary[StringName, CourtPlayer] = {&"handler": handler}
	if event.screener != null:
		bindings[&"screener"] = _court_player(event.screener)
	if _court.play_named(_pending_play, bindings):
		_feedback.text = "%s sets a screen for %s." % [
			_starter_label(event.screener), _starter_label(event.handler),
		]
		return true
	return false


func _play_shot(event: GameState.PossessionEvent) -> void:
	_pending_shot = event
	if event.passer != null:
		_feedback.text = "%s passes to %s." % [
			_starter_label(event.passer), _starter_label(event.receiver),
		]
	else:
		_feedback.text = "%s runs %s." % [_starter_label(event.shooter), _pending_play.display_name]
	_court.play_shot(
		_pending_play,
		_court_player(event.shooter),
		_court_player(event.passer),
		event.kind == GameState.EventKind.SHOT_MADE,
	)


func _on_shot_ready() -> void:
	_feedback.text = "%s catches and shoots." % _starter_label(_pending_shot.shooter)


func _on_shot_landed() -> void:
	var shooter := _starter_label(_pending_shot.shooter)
	if _pending_shot.kind == GameState.EventKind.SHOT_MADE:
		_update_score(_player_score_before + _pending_shot.points, _opponent_score_before)
		_feedback.text = "%s made %s for %d points." % [
			shooter, _pending_play.display_name, _pending_shot.points,
		]
	else:
		_feedback.text = "%s missed %s." % [shooter, _pending_play.display_name]
	_pending_shot = null


func _on_sequence_completed(_play_id: StringName) -> void:
	_finish_playback()


func _finish_playback() -> void:
	var opponent_points := 0
	var opponent_finished := false
	var selection := _pending_selection
	for event in _pending_events:
		match event.kind:
			GameState.EventKind.REBOUND:
				if event.side == GameState.Side.PLAYER and event.actor != null:
					_court.ball.attach_to(_court_player(event.actor))
					_feedback.text += " %s grabbed the rebound." % _starter_label(event.actor)
			GameState.EventKind.TURNOVER:
				if event.side == GameState.Side.OPPONENT:
					_feedback.text = "You turned the ball over."
			GameState.EventKind.SHOT_MADE:
				if event.side == GameState.Side.OPPONENT:
					opponent_points += event.points
			GameState.EventKind.POSSESSION_ENDED:
				if event.side == GameState.Side.OPPONENT:
					opponent_finished = true
			GameState.EventKind.POSSESSION_STARTED:
				if event.side == GameState.Side.PLAYER:
					_court.reset_formation(_court_player(event.ball_handler))
					selection = 0
	if opponent_finished:
		if opponent_points > 0:
			_feedback.text += " Opponent scored %d points." % opponent_points
		else:
			_feedback.text += " Opponent went scoreless."
	_pending_events.clear()
	_pending_play = null
	_set_playback_input(false)
	_refresh(selection)
	if not game.is_final:
		_hand.grab_focus()


func _on_end_possession() -> void:
	if game.is_final or _court.is_playing():
		return
	_capture_score()
	_pending_selection = 0
	_pending_events = game.resolve_end_possession()
	_finish_playback()


func _selected_card() -> int:
	var selected := _hand.get_selected_items()
	return -1 if selected.is_empty() else selected[0]


func _selected_player(control: OptionButton) -> Player:
	return null if control.selected < 0 else game.roster[control.get_selected_id()]


func _court_player(player: Player) -> CourtPlayer:
	if player == null:
		return null
	return _court.get_player(StringName(Player.Position.keys()[player.position]))


func _starter_label(player: Player) -> String:
	return "%s #%d" % [player.display_name, _court_player(player).jersey_number]


func _set_playback_input(locked: bool) -> void:
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_hand.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_participant.disabled = locked
	_screener.disabled = locked
	_call_play.disabled = locked
	_end_possession.disabled = locked


func _capture_score() -> void:
	_player_score_before = game.player_score
	_opponent_score_before = game.opponent_score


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
