extends Node2D

var game: GameState

@onready var _score: Label = %Score
@onready var _court: CourtView = %Court
@onready var _possession: Label = %Possession
@onready var _calls: Label = %Calls
@onready var _opening_help: Label = %OpeningHelp
@onready var _offense: VBoxContainer = %Offense
@onready var _hand: ItemList = %Hand
@onready var _shooter: OptionButton = %Shooter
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


func _ready() -> void:
	_hand.item_selected.connect(_show_selected_play)
	_shooter.item_selected.connect(_update_screeners)
	_call_play.pressed.connect(_on_call_play)
	_end_possession.pressed.connect(_on_end_possession)
	_restart.pressed.connect(_start_game)
	_start_game()


func _start_game() -> void:
	game = AlphaMatch.start()
	_court.reset_formation()
	_shooter.clear()
	for index in range(game.roster.size()):
		_shooter.add_item(_starter_label(game.roster[index]), index)
	_shooter.select(0)
	_screener.clear()
	_update_screeners()
	_feedback.text = ""
	_refresh()
	_hand.grab_focus()


func _refresh(selection: int = 0) -> void:
	_score.text = "You %d  –  %d Opponent" % [game.player_score, game.opponent_score]
	_possession.text = "Possession %d of %d" % [game.possession_number, game.possessions_per_side]
	_calls.text = "Play Calls left: %d" % game.play_calls
	_score.visible = not game.is_final
	_calls.visible = not game.is_final
	_opening_help.visible = not game.is_final and game.possession_number == 1
	_offense.visible = not game.is_final
	_end_possession.visible = not game.is_final
	_result.visible = game.is_final
	_hand.clear()
	if game.is_final:
		_show_final_result()
		return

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
	_show_selected_play(selection)

	var starter_rows: PackedStringArray = []
	for player in game.roster:
		starter_rows.append("%s     Heat %d/%d     Exhaustion %d" % [
			_starter_label(player),
			game.get_player_heat(player),
			player.heat_cap,
			game.get_player_exhaustion(player),
		])
	_starters.text = "\n".join(starter_rows)


func _update_screeners(_selection: int = -1) -> void:
	var previous_id := Player.Position.C if _screener.selected < 0 else _screener.get_selected_id()
	_screener.clear()
	for index in range(game.roster.size()):
		if index != _shooter.get_selected_id():
			_screener.add_item(_starter_label(game.roster[index]), index)
	var previous_index := _screener.get_item_index(previous_id)
	_screener.select(maxi(previous_index, 0))


func _show_selected_play(index: int) -> void:
	_call_play.disabled = index < 0
	_shooter.disabled = index < 0
	_screener_controls.hide()
	if index < 0:
		_card_detail.text = "No cards left. End your possession to continue."
		return
	var play := game.hand[index]
	_screener_controls.visible = play.supports_partner()
	if play.resolution == Play.Resolution.SETUP:
		_card_detail.text = "Develops the play without taking a shot."
	elif play.is_heat_check:
		_card_detail.text = "Heat Check: the shooter needs full heat."
	elif play.grants_next_possession_call:
		_card_detail.text = "Adds 1 Play Call to your next possession."
	elif game.previous_play_has_tag(play.previous_play_tag):
		_card_detail.text = "The previous play boosts this shot's make chance."
	else:
		_card_detail.text = "Base make chance: %d%%" % roundi(play.make_chance * 100)


func _on_call_play() -> void:
	var selected := _hand.get_selected_items()
	if game.is_final or _court.is_playing() or selected.is_empty():
		return
	var index := selected[0]
	var play := game.hand[index]
	var shooter := game.roster[_shooter.get_selected_id()]
	var screener: Player
	if play.supports_partner():
		screener = game.roster[_screener.get_selected_id()]

	var possession_before := game.possession_number
	var player_score_before := game.player_score
	var opponent_score_before := game.opponent_score
	var outcome := game.call_play(index, shooter, screener)
	var feedback: String
	match outcome:
		GameState.PlayResult.ILLEGAL:
			var reason := game.preview_call(index, shooter, screener).reason
			_feedback.text = _illegal_call_feedback(reason, play, shooter)
			return
		GameState.PlayResult.MAKE:
			feedback = "%s made %s for %d points." % [
				shooter.display_name, play.display_name, game.player_score - player_score_before,
			]
		GameState.PlayResult.MISS:
			feedback = "%s missed %s." % [shooter.display_name, play.display_name]
		GameState.PlayResult.REBOUND:
			feedback = "%s grabbed the offensive rebound." % game.ball_handler.display_name
		GameState.PlayResult.SETUP:
			feedback = "%s set up the offense." % play.display_name
		GameState.PlayResult.TURNOVER:
			feedback = "Turnover on %s." % play.display_name

	_court.reset_formation()
	var bindings: Dictionary[StringName, CourtPlayer] = {&"handler": _court_player(shooter)}
	if screener != null:
		bindings[&"screener"] = _court_player(screener)
	var animated := _court.play_named(play, bindings)
	if animated:
		_feedback.text = "Running %s…" % play.display_name
		_set_playback_input(true)
		await _court.sequence_completed
		_set_playback_input(false)

	_feedback.text = feedback
	if game.is_final or game.possession_number != possession_before:
		_feedback.text += " " + _opponent_outcome(opponent_score_before)
		_court.reset_formation()
		_refresh()
	else:
		_refresh(index)
	if animated and not game.is_final:
		_hand.grab_focus()


func _illegal_call_feedback(reason: PlayContext.IllegalReason, play: Play, shooter: Player) -> String:
	match reason:
		PlayContext.IllegalReason.INSUFFICIENT_HEAT:
			return "%s needs full heat to call %s." % [shooter.display_name, play.display_name]
		PlayContext.IllegalReason.INSUFFICIENT_CALLS:
			return "You need more Play Calls to run %s with these players." % play.display_name
		PlayContext.IllegalReason.WRONG_PHASE:
			return "%s is unavailable in the current offense." % play.display_name
		PlayContext.IllegalReason.WRONG_HANDLER:
			return "%s must run %s as the current ball handler." % [
				game.ball_handler.display_name, play.display_name,
			]
		PlayContext.IllegalReason.NO_HELP_READ:
			return "The defense is staying with its assignments."
		PlayContext.IllegalReason.PASSING_LANE_CLOSED:
			return "The passing lane to %s is closed." % shooter.display_name
		PlayContext.IllegalReason.RECEIVER_NOT_SPACED:
			return "%s needs to be on the perimeter." % shooter.display_name
		PlayContext.IllegalReason.SELF_PASS:
			return "Select a teammate to receive the pass."
	return "%s is unavailable with these players." % play.display_name


func _on_end_possession() -> void:
	if game.is_final or _court.is_playing():
		return
	var opponent_score_before := game.opponent_score
	game.end_possession()
	_court.reset_formation()
	_feedback.text = _opponent_outcome(opponent_score_before)
	_refresh()


func _court_player(player: Player) -> CourtPlayer:
	return _court.get_player(StringName(Player.Position.keys()[player.position]))


func _starter_label(player: Player) -> String:
	return "%s  #%d" % [player.display_name, _court_player(player).jersey_number]


func _set_playback_input(locked: bool) -> void:
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_hand.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	_shooter.disabled = locked
	_screener.disabled = locked
	_call_play.disabled = locked
	_end_possession.disabled = locked


func _opponent_outcome(previous_score: int) -> String:
	var points := game.opponent_score - previous_score
	return "Opponent scored %d points." % points if points > 0 else "Opponent went scoreless."


func _show_final_result() -> void:
	if game.player_score > game.opponent_score:
		_result_title.text = "You won"
	elif game.player_score < game.opponent_score:
		_result_title.text = "You lost"
	else:
		_result_title.text = "Tie game"
	_final_score.text = "Final score   %s" % _score.text
	_restart.grab_focus()
