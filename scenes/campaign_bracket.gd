extends Control

const PauseOverlayScene := preload("res://scenes/pause_overlay.tscn")

signal encounter_selected(round_index: int)
signal back_requested

const RosterPanelScript := preload("res://scripts/presentation/roster_panel.gd")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).
const CARD_HEIGHT := 44.0

var run: CampaignRun
var preferences: CoachPreferences
var _round_columns: Array[VBoxContainer] = []
var _round_areas: Array[Control] = []
var _round_buttons: Array[Array] = []
var _status: Label
var _title: Label
var _roster_button: Button
var _roster_panel: RosterPanel
var _continue: Button
var _back: Button
var _pause_button: Button
var _pause: PauseOverlay
var _layout_queued := false


func _ready() -> void:
	PlaybookTheme.apply_default_font()
	anchors_preset = Control.PRESET_FULL_RECT
	_build()
	_setup_pause()
	_refresh()
	resized.connect(_queue_layout)
	call_deferred("_layout_bracket")


func _build() -> void:
	var background := ColorRect.new()
	background.color = PlaybookTheme.ARENA
	background.show_behind_parent = true
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 22)
	for edge: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	_title = Label.new()
	_title.text = "TOURNAMENT BRACKET"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 30)
	top.add_child(_title)
	_pause_button = Button.new()
	_pause_button.name = "PauseButton"
	_pause_button.text = "Pause"
	_pause_button.pressed.connect(open_pause)
	top.add_child(_pause_button)
	var rounds := HBoxContainer.new()
	rounds.name = "BracketRounds"
	rounds.add_theme_constant_override("separation", 10)
	rounds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rounds.resized.connect(_queue_layout)
	root.add_child(rounds)
	var labels := ["ROUND OF 16", "QUARTERFINALS", "SEMIFINALS", "CHAMPIONSHIP"]
	var counts := [8, 4, 2, 1]
	for round_index: int in 4:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 5)
		rounds.add_child(column)
		var heading := Label.new()
		heading.text = labels[round_index]
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", 15)
		heading.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
		column.add_child(heading)
		var area := Control.new()
		area.name = "MatchArea%d" % round_index
		area.size_flags_vertical = Control.SIZE_EXPAND_FILL
		area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		area.custom_minimum_size = Vector2(180, 300)
		area.resized.connect(_queue_layout)
		column.add_child(area)
		_round_columns.append(column)
		_round_areas.append(area)
		var round_buttons: Array[Button] = []
		for match_index: int in counts[round_index]:
			var button := Button.new()
			button.name = "Round%dMatch%d" % [round_index, match_index]
			button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
			# 17px Wallpoet keeps the two-line score card's minimum height
			# (~41px) under CARD_HEIGHT, so the 8 round-0 cards fit the
			# 403px area at 960x540 with room to spare; at 21px the card
			# minimum was 49px and the cards overlapped by a pixel.
			button.add_theme_font_size_override("font_size", 17)
			# Match cards show scores, so they use the scoreboard face (#190).
			PlaybookTheme.apply_scoreboard_font(button)
			button.autowrap_mode = TextServer.AUTOWRAP_OFF
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.pressed.connect(_select.bind(round_index))
			area.add_child(button)
			round_buttons.append(button)
		_round_buttons.append(round_buttons)
	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_color_override("font_color", PlaybookTheme.ARENA_MUTED)
	bottom.add_child(_status)
	_roster_button = Button.new()
	_roster_button.name = "RosterButton"
	_roster_button.text = "Roster"
	_roster_button.pressed.connect(_open_roster)
	bottom.add_child(_roster_button)
	_continue = Button.new()
	_continue.name = "ContinueToMatch"
	_continue.text = "Continue to Match"
	_continue.pressed.connect(_continue_match)
	bottom.add_child(_continue)
	_back = Button.new()
	_back.name = "ExitToLobby"
	_back.text = "Exit to Lobby"
	_back.pressed.connect(func() -> void: back_requested.emit())
	bottom.add_child(_back)
	# View-only roster (#161): the panel is a full-rect modal, so it sits
	# on top of the bracket and dismisses itself with Close, click-off,
	# or Esc. It reads the run's roster and bench; with no live match,
	# heat and exhaustion read as 0.
	_roster_panel = RosterPanelScript.new() as RosterPanel
	_roster_panel.name = "RosterPanel"
	add_child(_roster_panel)


func _open_roster() -> void:
	if run == null or _roster_panel.is_open:
		return
	_roster_panel.open_roster_view(run.roster, run.bench, "Roster")


func _setup_pause() -> void:
	_pause = PauseOverlayScene.instantiate() as PauseOverlay
	_pause.name = "Pause"
	_pause.preferences = preferences
	_pause.exit_requested.connect(func() -> void: back_requested.emit())
	add_child(_pause)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _pause.is_open():
		return
	get_viewport().set_input_as_handled()
	open_pause()


func open_pause() -> void:
	if _pause != null:
		_pause.open_pause()


func _refresh() -> void:
	if run == null:
		return
	_title.text = "TOURNAMENT BRACKET  ·  %d of 4 wins" % run.current_round
	for round_index: int in 4:
		for match_index: int in _round_buttons[round_index].size():
			var button := _round_buttons[round_index][match_index] as Button
			var on_path := match_index == 0
			var result := _result_for_round(round_index)
			var complete := not result.is_empty()
			var off_path: Dictionary = run.off_path_match(round_index, match_index)
			button.disabled = true
			button.text = _match_label(round_index, match_index, on_path, complete)
			if on_path and run.can_launch(round_index) and match_index == 0:
				button.disabled = false
				button.text = "▶  %s\nvs %s" % ["You" if round_index == 0 else "Winner of prior round",
					run.encounter_opponent_name(round_index)]
			elif complete and on_path:
				button.text = "✓  %s\n%d – %d" % [str(result.opponent),
					int(result.player_score), int(result.opponent_score)]
			elif not off_path.is_empty():
				var winner_score := int(off_path.home_score) if off_path.winner == off_path.home else int(off_path.away_score)
				var loser_score := int(off_path.away_score) if off_path.winner == off_path.home else int(off_path.home_score)
				button.text = "✓  %s\n%d – %d  ·  %s" % [str(off_path.winner),
					winner_score, loser_score, str(off_path.away if off_path.winner == off_path.home else off_path.home)]
			button.tooltip_text = button.text
	if run.champion:
		_status.text = "CHAMPIONS! Four wins complete."
		_continue.hide()
	elif run.eliminated:
		_status.text = "Run over · eliminated in round %d." % (run.current_round + 1)
		_continue.hide()
	else:
		_status.text = "Round %d · Your next game: %s" % [run.current_round + 1,
			run.encounter_opponent_name()]
		_continue.show()
		_continue.disabled = not run.can_launch(run.current_round)
	_queue_layout()


func _match_label(round_index: int, match_index: int, on_path: bool, complete: bool) -> String:
	if round_index == 0:
		var team_index := match_index * 2
		var home_name := "You" if team_index == 0 else run.bracket_teams[team_index]
		var away_name := run.bracket_teams[team_index + 1]
		return ("● " if on_path else "· ") + home_name + "\nvs " + away_name
	if on_path and complete:
		return "✓  Completed"
	if on_path:
		return "🔒  Awaiting prior round"
	return "🔒  %s matchup" % ["QF" if round_index == 1 else "SF" if round_index == 2 else "Final"]


func _result_for_round(round_index: int) -> Dictionary:
	for result: Dictionary in run.results:
		if int(result.get("round", -1)) == round_index:
			return result
	return {}


func _select(round_index: int) -> void:
	if run != null and run.can_launch(round_index):
		encounter_selected.emit(round_index)


func _continue_match() -> void:
	if run != null and run.can_launch(run.current_round):
		encounter_selected.emit(run.current_round)


func _draw() -> void:
	if _round_buttons.size() != 4 or _round_areas.size() != 4:
		return
	for round_index: int in 3:
		for target_index: int in _round_buttons[round_index + 1].size():
			var first := _round_buttons[round_index][target_index * 2] as Control
			var second := _round_buttons[round_index][target_index * 2 + 1] as Control
			var target := _round_buttons[round_index + 1][target_index] as Control
			if first.size == Vector2.ZERO or second.size == Vector2.ZERO or target.size == Vector2.ZERO:
				continue
			var first_rect := first.get_global_rect()
			var second_rect := second.get_global_rect()
			var target_rect := target.get_global_rect()
			var first_point: Vector2 = _local_point(Vector2(first_rect.end.x, first_rect.get_center().y))
			var second_point: Vector2 = _local_point(Vector2(second_rect.end.x, second_rect.get_center().y))
			var target_point: Vector2 = _local_point(Vector2(target_rect.position.x, target_rect.get_center().y))
			var joint_x := (first_point.x + target_point.x) * 0.5
			var color := PlaybookTheme.ACCENT if target_index == 0 and run.current_round > round_index else PlaybookTheme.ARENA_LINE
			draw_line(first_point, Vector2(joint_x, first_point.y), color, 2.0, true)
			draw_line(second_point, Vector2(joint_x, second_point.y), color, 2.0, true)
			draw_line(Vector2(joint_x, first_point.y), Vector2(joint_x, second_point.y), color, 2.0, true)
			draw_line(Vector2(joint_x, target_point.y), target_point, color, 2.0, true)


func _local_point(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point


func _queue_layout() -> void:
	if _layout_queued:
		return
	_layout_queued = true
	call_deferred("_layout_bracket")


func _layout_bracket() -> void:
	_layout_queued = false
	if _round_areas.size() != 4:
		return
	for round_index: int in 4:
		var area := _round_areas[round_index]
		var buttons: Array = _round_buttons[round_index]
		var count := buttons.size()
		if area.size.x <= 0.0 or area.size.y <= 0.0 or count == 0:
			continue
		var button_height := CARD_HEIGHT
		for match_index: int in count:
			var button := buttons[match_index] as Button
			var center_y := area.size.y * (float(match_index) + 0.5) / count
			if round_index > 0:
				var feeder_buttons: Array = _round_buttons[round_index - 1]
				var first_feeder := feeder_buttons[match_index * 2] as Control
				var second_feeder := feeder_buttons[match_index * 2 + 1] as Control
				center_y = ((first_feeder.get_global_rect().get_center().y
					+ second_feeder.get_global_rect().get_center().y) * 0.5
					- area.get_global_rect().position.y)
			button.position = Vector2(0.0, center_y - button_height * 0.5)
			button.size = Vector2(area.size.x, button_height)
	queue_redraw()
