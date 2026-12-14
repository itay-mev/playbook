class_name EndOfQuarterCard
extends Control
## "End of Qn" card (#162): the quarter ends on a card — score, top scorer,
## biggest run — then one Continue opens the quarter-break roster panel.
## Uses the dark modal treatment. Esc or clicking
## outside the card is the same as Continue.

signal continue_requested

const SCORE_FONT_SIZE := 44
const CARD_SIZE := Vector2(600.0, 346.0)

var is_open: bool = false
var _title: Label
var _score: Label
var _scorer_key: Label
var _top_scorer: Label
var _run_row: HBoxContainer
var _run: Label
var _card: PanelContainer
var _backdrop: ColorRect
var _continue_button: Button
var _fade: Tween


func _ready() -> void:
	# Anchor presets resolve against the parent's size, which is not final
	# while the scene is still being readied (the card used to land centred
	# on the window origin). Layout is set explicitly in open_card(), when
	# the viewport size is final; the anchors here are only a fallback.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var backdrop := ColorRect.new()
	backdrop.name = "CardBackdrop"
	backdrop.color = PlaybookTheme.BACKDROP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)
	_backdrop = backdrop
	var card := PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_box(24.0, 18.0))
	add_child(card)
	# TOP_LEFT anchors: the real layout is explicit in _fit_to_viewport()
	# (open_card), because centre/full-rect presets set in _ready()
	# resolve against a parent with no final size yet.
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card = card
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", 6)
	card.add_child(frame)
	_title = _make_label(frame, "Title", 38, PlaybookTheme.TEXT_ON_DARK)
	var rule := ColorRect.new()
	rule.color = PlaybookTheme.PANEL_EDGE
	rule.custom_minimum_size.y = 1.0
	frame.add_child(rule)
	_score = _make_label(frame, "Score", SCORE_FONT_SIZE, PlaybookTheme.TEXT_ON_DARK)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PlaybookTheme.apply_scoreboard_font(_score)
	var caption := _make_label(frame, "ScoreCaption", PlaybookTheme.FONT_META, PlaybookTheme.ARENA_MUTED)
	caption.text = "HOME  –  AWAY"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scorer_row := HBoxContainer.new()
	scorer_row.name = "TopScorerRow"
	frame.add_child(scorer_row)
	_scorer_key = _make_label(scorer_row, "TopScorerKey", PlaybookTheme.FONT_BODY, PlaybookTheme.ARENA_MUTED)
	_scorer_key.text = "Top scorer"
	_top_scorer = _make_label(scorer_row, "TopScorer", PlaybookTheme.FONT_BODY, PlaybookTheme.TEXT_ON_DARK)
	_top_scorer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_top_scorer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_scorer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_run_row = HBoxContainer.new()
	_run_row.name = "RunRow"
	frame.add_child(_run_row)
	var run_key := _make_label(_run_row, "RunKey", PlaybookTheme.FONT_BODY, PlaybookTheme.ARENA_MUTED)
	run_key.text = "Biggest run"
	_run = _make_label(_run_row, "Run", PlaybookTheme.FONT_BODY, PlaybookTheme.TEXT_ON_DARK)
	_run.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(space)
	var actions := HBoxContainer.new()
	actions.name = "ActionRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	frame.add_child(actions)
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "Continue"
	_continue_button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
	_continue_button.custom_minimum_size = Vector2(138.0, 42.0)
	PlaybookTheme.style_dark_modal_button(_continue_button, true)
	_continue_button.pressed.connect(_on_continue_pressed)
	actions.add_child(_continue_button)


func open_card(summary: Dictionary) -> void:
	_title.text = "End of %s" % str(summary.get("quarter_label", "Q1"))
	_score.text = "%d  –  %d" % [int(summary.get("player_score", 0)), int(summary.get("opponent_score", 0))]
	var top_points := int(summary.get("top_scorer_points", 0))
	_scorer_key.visible = top_points > 0
	_top_scorer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if top_points > 0 else HORIZONTAL_ALIGNMENT_CENTER
	if top_points > 0:
		var side_name := "Home" if int(summary.get("top_scorer_side", 0)) == GameState.Side.PLAYER else "Away"
		_top_scorer.text = "%s (%s) · %d pts" % [
			str(summary.get("top_scorer_name", "")), side_name, top_points,
		]
	else:
		_top_scorer.text = "No scoring this quarter"
	var run_text := str(summary.get("run_text", ""))
	_run.text = run_text
	_run_row.visible = not run_text.is_empty()
	_fit_to_viewport()
	is_open = true
	visible = true
	modulate.a = 0.0
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, PlaybookTheme.SLIDE_DURATION)
	_continue_button.grab_focus()


func close_card() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	is_open = false
	visible = false


## Lay the card out from the live viewport size, fully explicitly.
## Anchor presets set in _ready() resolve while the scene is still being
## readied, when the parent has no final size yet — the card used to
## render centred on the window origin with a zero-size backdrop, and
## re-asserting the presets at open time did not move it either (the
## rect is only recomputed on a later layout pass). So everything here
## uses TOP_LEFT anchors with an explicit position and size, which the
## engine applies immediately and never overrides (opposite anchors are
## equal). Doing it at open time, mid-game, the viewport size is final,
## so the card is centred and the backdrop actually covers the screen
## (click-off works everywhere).
func _fit_to_viewport() -> void:
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = vp_size
	if _backdrop != null:
		_backdrop.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_backdrop.position = Vector2.ZERO
		_backdrop.size = vp_size
	if _card != null:
		_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_card.size = CARD_SIZE.min(vp_size - Vector2(32.0, 32.0))
		_card.position = (vp_size - _card.size) * 0.5


func _make_label(parent: Control, node_name: String, font_size: int, font_color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	parent.add_child(label)
	return label


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		continue_requested.emit()


func _on_continue_pressed() -> void:
	continue_requested.emit()
