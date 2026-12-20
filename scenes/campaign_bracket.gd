extends Control

const PauseOverlayScene := preload("res://scenes/pause_overlay.tscn")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")

signal encounter_selected(round_index: int)
signal back_requested

const RosterPanelScript := preload("res://scripts/presentation/roster_panel.gd")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).
# Match cards are two lines at 17px Wallpoet (~41px minimum height), so the
# card box keeps zero vertical content margins: the 8 round-0 cards fit the
# 403px area at 960x540 with room to spare, and the scouting strip below
# still leaves each slot taller than the card.
const CARD_HEIGHT := 44.0

var _arena: Node2D
var run: CampaignRun
var preferences: CoachPreferences
var _round_columns: Array[VBoxContainer] = []
var _round_areas: Array[Control] = []
var _round_buttons: Array[Array] = []
var _title: Label
var _roster_button: Button
var _roster_panel: RosterPanel
var _continue: Button
var _pause: PauseOverlay
var _layout_queued := false


func _ready() -> void:
	PlaybookTheme.apply_default_font()
	anchors_preset = Control.PRESET_FULL_RECT
	# Defer loading the match presentation until the bracket enters the tree.
	_arena = load("res://scripts/presentation/bracket_arena.gd").new()
	if run != null:
		_arena.set_venue(run.current_venue())
	_arena.show_behind_parent = true
	add_child(_arena)
	_fit_arena()
	resized.connect(_fit_arena)
	_build()
	_setup_pause()
	_refresh()
	var state_feedback := ButtonStateFeedbackScript.new()
	state_feedback.name = "ButtonStateFeedback"
	add_child(state_feedback)
	var menu_buttons: Array[Button] = [_roster_button, _continue]
	for optional_button_name: String in ["PauseButton", "ExitToLobby"]:
		var optional_button := find_child(optional_button_name, true, false) as Button
		if optional_button != null:
			menu_buttons.append(optional_button)
	for round_buttons: Array in _round_buttons:
		for button: Button in round_buttons:
			menu_buttons.append(button)
	state_feedback.configure_buttons(menu_buttons)
	resized.connect(_queue_layout)
	call_deferred("_layout_bracket")


func _build() -> void:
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
	var top := Control.new()
	root.add_child(top)
	_title = Label.new()
	_title.text = "ROUND 1"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.add_theme_font_size_override("font_size", 36)
	_title.add_theme_color_override("font_color", PlaybookTheme.PAPER)
	top.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_button = Button.new()
	_roster_button.name = "RosterButton"
	_roster_button.text = "Roster"
	_roster_button.custom_minimum_size = Vector2(108.0, 36.0)
	_roster_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_roster_button.pressed.connect(_open_roster)
	_style_card_button(_roster_button)
	top.add_child(_roster_button)
	top.custom_minimum_size.y = maxf(_roster_button.get_combined_minimum_size().y,
		_title.get_combined_minimum_size().y)
	_roster_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	var roster_size := _roster_button.get_combined_minimum_size()
	_roster_button.offset_left = -roster_size.x
	_roster_button.offset_top = -roster_size.y * 0.5
	_roster_button.offset_bottom = roster_size.y * 0.5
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
			# 15px Wallpoet: the longest card line ("Summit College ·
			# 12–4", ~193px; "You vs Summit College", ~202px) fits the
			# 205px inner width at 960x540, and two lines (~36px) stay
			# under CARD_HEIGHT. At 17px the lines fit at 1152x648 but
			# the longest pairings truncated at 960x540.
			button.add_theme_font_size_override("font_size", 15)
			# Match cards show scores, so they use the scoreboard face (#190).
			PlaybookTheme.apply_scoreboard_font(button)
			button.autowrap_mode = TextServer.AUTOWRAP_OFF
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.pressed.connect(_select.bind(round_index))
			_style_match_card(button, PlaybookTheme.PAPER, PlaybookTheme.INK, false)
			area.add_child(button)
			round_buttons.append(button)
		_round_buttons.append(round_buttons)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(bottom)
	_continue = Button.new()
	_continue.name = "ContinueToMatch"
	_continue.text = "Continue"
	_continue.custom_minimum_size = Vector2(184.0, 46.0)
	_continue.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	_continue.pressed.connect(_continue_match)
	_style_accent_button(_continue)
	bottom.add_child(_continue)
	# View-only roster (#161): the panel is a full-rect modal, so it sits
	# on top of the bracket and dismisses itself with Close, click-off,
	# or Esc. It reads the run's roster and bench; with no live match,
	# heat and exhaustion read as 0.
	_roster_panel = RosterPanelScript.new() as RosterPanel
	_roster_panel.name = "RosterPanel"
	if run != null:
		_roster_panel.match_appearances = run.starter_appearances
		_roster_panel.match_profiles = run.player_appearances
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
	var phase_label := run.current_match_kind().to_upper()
	_title.text = "ACT %d · %s" % [run.current_act() + 1,
		"ROUND %d" % (run.current_round + 1) if phase_label == "BRACKET" else "%s LEAD-IN" % phase_label]
	for round_index: int in 4:
		for match_index: int in _round_buttons[round_index].size():
			var button := _round_buttons[round_index][match_index] as Button
			var on_path := match_index == 0
			var result := _result_for_round(round_index)
			var complete := not result.is_empty()
			var off_path: Dictionary = run.off_path_match(round_index, match_index)
			button.disabled = true
			if run.current_match_kind() != "bracket" and round_index == 0 and match_index == 0 and run.can_launch(run.current_round):
				button.disabled = false
				button.text = "You vs %s\n%s · OVR %d" % [run.encounter_opponent_name(), phase_label,
					run.encounter_strength()]
				button.tooltip_text = button.text
				_style_match_card(button, PlaybookTheme.ACCENT, PlaybookTheme.INK, true)
			elif on_path and run.current_match_kind() == "bracket" and run.can_launch(round_index):
				# Your next game: ember card, no marker glyph needed — the
				# fill is the signal. Wallpoet has no ▶/✓/● glyphs.
				var opponent := run.encounter_opponent_name(round_index)
				var identity := run.opponent_identity(opponent)
				button.disabled = false
				button.text = "You vs %s\n%s · %s" % [opponent,
					str(identity.record), str(identity.style)]
				button.tooltip_text = _identity_line(opponent)
				_style_match_card(button, PlaybookTheme.ACCENT, PlaybookTheme.INK, true)
			elif complete and on_path:
				# Compact score, no spaces around the dash, matching
				# the off-path cards.
				button.text = "%s\n%d–%d" % [str(result.opponent),
					int(result.player_score), int(result.opponent_score)]
				button.tooltip_text = button.text
				_style_match_card(button, PlaybookTheme.PAPER, PlaybookTheme.INK, false)
			elif not off_path.is_empty():
				# Winner + score only: "60–56 · Summit College" is
				# ~214px at 15px Wallpoet and truncates in the 205px
				# inner width at 960x540 whenever the loser has a long
				# name. The full result lives in the tooltip.
				var winner_score := int(off_path.home_score) if off_path.winner == off_path.home else int(off_path.away_score)
				var loser_score := int(off_path.away_score) if off_path.winner == off_path.home else int(off_path.home_score)
				var loser_name := str(off_path.away if off_path.winner == off_path.home else off_path.home)
				button.text = "%s\n%d–%d" % [str(off_path.winner),
					winner_score, loser_score]
				button.tooltip_text = "%s beat %s %d–%d" % [str(off_path.winner),
					loser_name, winner_score, loser_score]
				_style_match_card(button, PlaybookTheme.PAPER, PlaybookTheme.INK, false)
			elif round_index == 0:
				# Two-line names: "Home vs Away" on one line is up to
				# 30 chars (~276px at 15px) and truncates even at
				# 1152x648. Names on separate lines always fit; the
				# away record rides on line 2. Style + gimmick live in
				# the tooltip and, for the next opponent, the scout strip.
				var home_name := "You" if match_index == 0 else run.bracket_teams[match_index * 2]
				var away_name := run.bracket_teams[match_index * 2 + 1]
				var identity := run.opponent_identity(away_name)
				button.text = "%s\n%s · %s" % [home_name, away_name,
					str(identity.record)]
				button.tooltip_text = "%s\n%s" % [_identity_line(home_name), _identity_line(away_name)]
				_style_match_card(button, PlaybookTheme.PAPER, PlaybookTheme.INK, false)
			else:
				# Future-round boxes stay blank (Dec 3 locked decision): no
				# lock, no "Awaiting prior round" / "QF matchup" placeholder.
				button.text = ""
				button.tooltip_text = ""
				_style_match_card(button, PlaybookTheme.PAPER,
					PlaybookTheme.ACCENT if on_path else PlaybookTheme.INK, false)
	_continue.visible = not run.champion and not run.eliminated
	_continue.disabled = not run.can_launch(run.current_round)
	_queue_layout()


func _identity_line(team_name: String) -> String:
	if team_name == "You":
		return "You"
	var identity := run.opponent_identity(team_name)
	return "%s · %s · %s · %s" % [team_name, str(identity.record),
		str(identity.style), str(identity.gimmick)]


func _result_for_round(round_index: int) -> Dictionary:
	for result: Dictionary in run.results:
		if int(result.get("round", -1)) == round_index \
				and int(result.get("act", 0)) == run.current_act() \
				and str(result.get("match_kind", "bracket")) == "bracket":
			return result
	return {}


func _select(round_index: int) -> void:
	if run != null and run.can_launch(round_index):
		encounter_selected.emit(round_index)


func _continue_match() -> void:
	if run != null and run.can_launch(run.current_round):
		encounter_selected.emit(run.current_round)


## One card language (draft's _card_box): cream paper, thick ink outline,
## shadow. Match cards keep zero vertical content margins so two 15px
## Wallpoet lines still fit CARD_HEIGHT; bottom buttons use the default.
func _card_box(fill: Color, border: Color, content_top := 4, content_bottom := 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	style.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
	style.shadow_color = PlaybookTheme.SHADOW
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = content_top
	style.content_margin_bottom = content_bottom
	return style


func _style_card_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _card_box(PlaybookTheme.PAPER, PlaybookTheme.INK))
	button.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.PAPER.lightened(0.035), PlaybookTheme.ACCENT))
	button.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.PAPER.darkened(0.04), PlaybookTheme.ACCENT))
	button.add_theme_color_override("font_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_hover_color", PlaybookTheme.INK)
	button.add_theme_color_override("font_pressed_color", PlaybookTheme.INK)
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT))


## Primary action on a cream card: ember fill, ink outline, cream text.
func _style_accent_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _card_box(PlaybookTheme.ACCENT, PlaybookTheme.INK))
	button.add_theme_stylebox_override("hover", _card_box(PlaybookTheme.ACCENT_HOVER, PlaybookTheme.INK))
	button.add_theme_stylebox_override("pressed", _card_box(PlaybookTheme.ACCENT.darkened(0.11), PlaybookTheme.INK))
	button.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	button.add_theme_color_override("font_hover_color", PlaybookTheme.TEXT_ON_DARK)
	button.add_theme_color_override("font_pressed_color", PlaybookTheme.TEXT_ON_DARK)
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT))


## Match card in the one card language. Disabled cards keep ink text: they
## are information, not unavailable actions. The playable card is the ember
## primary; on-path cards carry the accent border so the path reads at a
## glance even where the connectors are dotted.
func _style_match_card(button: Button, fill: Color, border: Color, primary: bool) -> void:
	var font := PlaybookTheme.TEXT_ON_DARK if primary else PlaybookTheme.INK
	var hover_fill := PlaybookTheme.ACCENT_HOVER if primary else fill.lightened(0.035)
	var disabled_fill := fill
	var disabled_border := border
	if button.disabled and button.text.is_empty():
		disabled_fill = PlaybookTheme.ARENA_PANEL
		disabled_border = PlaybookTheme.ARENA_LINE
	button.add_theme_stylebox_override("normal", _card_box(fill, border, 0, 0))
	button.add_theme_stylebox_override("hover", _card_box(hover_fill, border, 0, 0))
	button.add_theme_stylebox_override("pressed", _card_box(fill.darkened(0.04), border, 0, 0))
	# Completed and off-path results remain readable paper cards, while the
	# disabled state has no hover/focus affordance and cannot be activated.
	button.add_theme_stylebox_override("disabled",
		_card_box(disabled_fill, disabled_border, 0, 0))
	button.add_theme_color_override("font_color", font)
	button.add_theme_color_override("font_hover_color", font)
	button.add_theme_color_override("font_pressed_color", font)
	button.add_theme_color_override("font_disabled_color", font)
	button.add_theme_stylebox_override("focus", _card_box(Color.TRANSPARENT, PlaybookTheme.ACCENT, 0, 0))
	button.focus_mode = Control.FOCUS_ALL if not button.disabled else Control.FOCUS_NONE


func _draw() -> void:
	_draw_arena_backdrop()
	if _round_buttons.size() != 4 or _round_areas.size() != 4 or run == null:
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
			# Q18: the path actually taken is solid ember; the future path
			# is dotted ember; everything else stays a thin dark line.
			var on_path := target_index == 0
			var taken := run.current_round > round_index
			var color := PlaybookTheme.ACCENT if on_path else PlaybookTheme.ARENA_LINE
			var width := 3.0 if on_path and taken else 2.0
			var dashed := on_path and not taken
			_draw_connector(first_point, second_point, target_point, joint_x, color, width, dashed)


func _draw_connector(first_point: Vector2, second_point: Vector2, target_point: Vector2,
		joint_x: float, color: Color, width: float, dashed: bool) -> void:
	_draw_segment(first_point, Vector2(joint_x, first_point.y), color, width, dashed)
	_draw_segment(second_point, Vector2(joint_x, second_point.y), color, width, dashed)
	_draw_segment(Vector2(joint_x, first_point.y), Vector2(joint_x, second_point.y), color, width, dashed)
	_draw_segment(Vector2(joint_x, target_point.y), target_point, color, width, dashed)


func _draw_segment(from: Vector2, to: Vector2, color: Color, width: float, dashed: bool) -> void:
	if dashed:
		draw_dashed_line(from, to, color, width, 6.0)
	else:
		draw_line(from, to, color, width, true)


func _fit_arena() -> void:
	_arena.fit_frame(size)
	queue_redraw()


func _draw_arena_backdrop() -> void:
	# Shade the headings and hardwood more than the crowd between them.
	var stops := [0.0, 0.18, 0.34, 0.49, 0.85, 1.0]
	var opacity := [0.68, 0.62, 0.24, 0.54, 0.50, 0.64]
	for i: int in range(stops.size() - 1):
		var top: float = size.y * stops[i]
		var bottom: float = size.y * stops[i + 1]
		var a := Color("#100f18", opacity[i])
		var b := Color("#100f18", opacity[i + 1])
		draw_polygon(PackedVector2Array([
			Vector2(0, top), Vector2(size.x, top), Vector2(size.x, bottom), Vector2(0, bottom),
		]), PackedColorArray([a, a, b, b]))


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
