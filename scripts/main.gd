extends "res://scripts/match_replay.gd"

@onready var _opening_help: Label = %OpeningHelp
@onready var _final_score: Label = %FinalScore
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

var _preferred_shooter: int
var _preferred_screener: int


func _ready() -> void:
	_hand.item_selected.connect(_select_card)
	_participant.item_selected.connect(_on_participant_selected)
	_screener.item_selected.connect(_on_screener_selected)
	_call_play.pressed.connect(_on_call_play)
	_pg_handoff.pressed.connect(_on_pg_handoff)
	super._ready()


func _start_game(seed: int = 0) -> void:
	_preferred_shooter = Player.Position.PG
	_preferred_screener = Player.Position.C
	super._start_game(seed)


func _focus_coaching_entry() -> void:
	_hand.grab_focus()


func _refresh(selection: int = 0) -> void:
	super._refresh(selection)
	_opening_help.visible = not game.is_final and game.possession_number == 1
	_offense.visible = not game.is_final
	_hand.clear()
	if game.is_final:
		return
	_refresh_pg_handoff()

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
		_hand.set_item_custom_fg_color(hand_index, PlaybookTheme.CARD_DISABLED if not unavailable.is_empty() else Color.WHITE)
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


func _selected_card() -> int:
	var selected := _hand.get_selected_items()
	return -1 if selected.is_empty() else selected[0]


func _selected_player(control: OptionButton) -> Player:
	return null if control.selected < 0 else game.roster[control.get_selected_id()]


func _set_playback_input(locked: bool) -> void:
	super._set_playback_input(locked)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_hand.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_participant.disabled = locked
	_screener.disabled = locked
	_call_play.disabled = locked
	_pg_handoff.disabled = locked


func _show_handoff(event: GameState.PossessionEvent) -> void:
	super._show_handoff(event)
	if event.side == GameState.Side.OPPONENT:
		_opening_help.hide()
		_court_read.text = "Opponent possession"


func _show_final_result() -> void:
	super._show_final_result()
	_final_score.text = "Final score   %s" % _score.text
