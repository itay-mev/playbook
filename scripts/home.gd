extends Control

const Preferences := preload("res://scripts/coach_preferences.gd")
const LineupEditor := preload("res://scenes/previews/player_variations.gd")
const LineupScene := preload("res://scenes/previews/player_variations.tscn")
const CampaignDraftScene := preload("res://scenes/campaign_draft.tscn")
const CampaignBracketScene := preload("res://scenes/campaign_bracket.tscn")
const FreeAgentOfferView := preload("res://scripts/presentation/campaign_free_agent_offer.gd")
const TradeOfferView := preload("res://scripts/presentation/campaign_trade_offer.gd")
const FullCourtMatchScene := preload("res://scenes/full_court_match.tscn")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

enum Screen { HOME, SETTINGS, SETTINGS_LINEUP, CAMPAIGN_DRAFT, CAMPAIGN_BRACKET, MATCH, FREE_AGENT, TRADE }

var preferences := Preferences.new()
var campaign: CampaignRun
var campaign_save_directory := CampaignRun.SAVE_DIRECTORY
var _campaign_slot := -1
var _screen := Screen.HOME
var _active_content: Node

@onready var _home: Control = %HomeMenu
@onready var _settings: Control = %SettingsMenu
@onready var _play: Button = %Play
@onready var _settings_button: Button = %Settings
@onready var _lineup: Button = %StartingFive
@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _window_size: OptionButton = %WindowSize
@onready var _settings_status: Label = %SettingsStatus


func _ready() -> void:
	PlaybookTheme.apply_default_font()
	theme = _make_theme()
	_settings_status.add_theme_color_override("font_color", PlaybookTheme.ACCENT)
	var current_size := get_window().size
	if Preferences.WINDOW_SIZES.has(current_size):
		preferences.window_size = current_size
	var result := preferences.load_saved()
	if result != OK and result != ERR_FILE_NOT_FOUND:
		_settings_status.text = "Saved settings could not be read."
	_apply_display()

	for dimensions: Vector2i in Preferences.WINDOW_SIZES:
		_window_size.add_item("%d × %d" % [dimensions.x, dimensions.y])
	_play.pressed.connect(_show_campaign)
	_settings_button.pressed.connect(_show_settings)
	%Exit.pressed.connect(get_tree().quit)
	%Back.pressed.connect(_go_back)
	_lineup.pressed.connect(_show_lineup)
	_fullscreen.toggled.connect(_set_fullscreen)
	_window_size.item_selected.connect(_set_window_size)
	_play.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _screen == Screen.HOME:
		return
	if _screen == Screen.MATCH:
		# The live match owns Esc so it can pause instead of dropping the possession.
		return
	get_viewport().set_input_as_handled()
	_go_back()


func _show_home(focus: Button) -> void:
	_replace_content()
	campaign = null
	_screen = Screen.HOME
	_settings.hide()
	_home.show()
	focus.grab_focus()
	queue_redraw()


func _show_settings(focus: Button = null) -> void:
	_replace_content()
	_screen = Screen.SETTINGS
	_home.hide()
	_settings.show()
	_fullscreen.set_pressed_no_signal(preferences.fullscreen)
	_window_size.select(Preferences.WINDOW_SIZES.find(preferences.window_size))
	_window_size.disabled = preferences.fullscreen
	_fullscreen.text = "On" if preferences.fullscreen else "Off"
	var focus_target: Button = _fullscreen if focus == null else focus
	focus_target.grab_focus()
	queue_redraw()


func _show_lineup() -> void:
	var lineup := LineupScene.instantiate() as LineupEditor
	lineup.mode = LineupEditor.Mode.SETTINGS
	lineup.appearances = preferences.starter_appearances
	lineup.appearance_changed.connect(_save_preferences)
	_screen = Screen.SETTINGS_LINEUP
	lineup.back_requested.connect(_go_back)
	_home.hide()
	_settings.hide()
	_replace_content(lineup)
	queue_redraw()


func _show_campaign() -> void:
	var draft := CampaignDraftScene.instantiate()
	draft.save_directory = campaign_save_directory
	draft.campaign_ready.connect(_on_campaign_ready)
	draft.back_requested.connect(_go_back)
	_screen = Screen.CAMPAIGN_DRAFT
	_home.hide()
	_settings.hide()
	_replace_content(draft)
	queue_redraw()


func _on_campaign_ready(run: CampaignRun) -> void:
	campaign = run
	_campaign_slot = _find_campaign_slot(run)
	_show_campaign_progress()


func _show_campaign_progress() -> void:
	if campaign == null or not campaign.has_between_match_event():
		_show_bracket()
		return
	if campaign.between_match_event_type() == "trade":
		var trade := TradeOfferView.new()
		trade.decided.connect(_on_trade_decided.bind(trade))
		trade.skipped.connect(_on_trade_skipped.bind(trade))
		_screen = Screen.TRADE
		_replace_content(trade)
		trade.show_offer(campaign)
		queue_redraw()
		return
	var offer := FreeAgentOfferView.new()
	offer.decided.connect(_on_free_agent_decided.bind(offer))
	_screen = Screen.FREE_AGENT
	_replace_content(offer)
	offer.show_offer(campaign.free_agent_player(), campaign.can_sign_free_agent())
	queue_redraw()


func _on_free_agent_decided(sign_player: bool, offer: FreeAgentOfferView) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.resolve_free_agent_offer(sign_player)
	if result != OK:
		offer.show_save_error(result)
		return
	_show_bracket()


func _on_trade_decided(outgoing_id: String, incoming_index: int, offer: Node) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.resolve_trade_offer(outgoing_id, incoming_index)
	if result != OK:
		offer.call("show_error", result)
		return
	_show_bracket()


func _on_trade_skipped(offer: Node) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.skip_between_match_event()
	if result != OK:
		offer.call("show_error", result)
		return
	_show_bracket()


func _show_bracket() -> void:
	if campaign == null:
		return
	var bracket := CampaignBracketScene.instantiate()
	bracket.run = campaign
	bracket.encounter_selected.connect(_launch_campaign_match)
	bracket.back_requested.connect(_show_home.bind(_play))
	_screen = Screen.CAMPAIGN_BRACKET
	_replace_content(bracket)
	queue_redraw()


func _launch_campaign_match(round_index: int) -> void:
	if campaign == null or not campaign.can_launch(round_index):
		return
	var match_view := FullCourtMatchScene.instantiate()
	match_view.starting_roster = campaign.roster.duplicate()
	match_view.campaign_lineup_slots.clear()
	for slot: int in campaign.roster.size():
		match_view.campaign_lineup_slots.append(Player.Position.values()[slot])
	match_view.starting_bench = campaign.bench.duplicate()
	match_view.starter_appearances = campaign.starter_appearances
	match_view.drafted_appearances = campaign.player_appearances
	match_view.opponent_appearance_seed = campaign.encounter_seed(round_index)
	match_view.campaign_mode = true
	match_view.campaign = campaign
	match_view.run_deck = campaign.run_deck()
	match_view.campaign_coach_id = StringName(campaign.coach_id)
	match_view.campaign_match_seed = campaign.encounter_seed(round_index)
	match_view.campaign_opponent_name = campaign.encounter_opponent_name(round_index)
	match_view.preferences = preferences
	match_view.campaign_result.connect(_on_campaign_result.bind(round_index))
	match_view.return_to_bracket.connect(_return_to_bracket)
	match_view.run_it_back.connect(_show_campaign)
	match_view.exit_to_lobby.connect(_on_match_exit.bind(round_index))
	_screen = Screen.MATCH
	_replace_content(match_view)
	queue_redraw()


func _on_campaign_result(player_score: int, opponent_score: int, round_index: int) -> void:
	if campaign == null or round_index != campaign.current_round:
		return
	if player_score != opponent_score:
		var result := campaign.record_result(round_index, player_score, opponent_score)
		if result != OK and result != ERR_ALREADY_EXISTS:
			return
	if _campaign_slot >= 0:
		var saved := campaign.save_to_slot(_campaign_slot, true)
		if saved != OK:
			var active_match := _active_content as Node
			if active_match != null:
				active_match.call("show_campaign_save_error", saved)


func _return_to_bracket() -> void:
	if campaign != null and _campaign_slot >= 0:
		var saved := campaign.save_to_slot(_campaign_slot, true)
		if saved != OK:
			var active_match := _active_content as Node
			if active_match != null:
				active_match.call("show_campaign_save_error", saved)
			return
	_show_campaign_progress()


func _on_match_exit(round_index: int) -> void:
	var active_match := _active_content as Node
	var active_game := active_match.get("game") as GameState if active_match != null else null
	var result_drained := bool(active_match.get("_campaign_result_reported")) if active_match != null else false
	if active_game != null and active_game.is_final and result_drained:
		_on_campaign_result(active_game.player_score, active_game.opponent_score, round_index)
	_return_to_bracket()


func _find_campaign_slot(run: CampaignRun) -> int:
	return run.slot_index


func _go_back() -> void:
	match _screen:
		Screen.SETTINGS:
			_show_home(_settings_button)
		Screen.SETTINGS_LINEUP:
			_show_settings(_lineup)
		Screen.CAMPAIGN_DRAFT, Screen.CAMPAIGN_BRACKET, Screen.MATCH, Screen.FREE_AGENT, Screen.TRADE:
			_show_home(_play)


func _replace_content(content: Node = null) -> void:
	if _active_content != null:
		remove_child(_active_content)
		_active_content.queue_free()
	_active_content = content
	if _active_content != null:
		add_child(_active_content)


func _set_fullscreen(enabled: bool) -> void:
	preferences.fullscreen = enabled
	_fullscreen.text = "On" if enabled else "Off"
	_window_size.disabled = enabled
	_apply_display()
	_save_preferences()


func _set_window_size(index: int) -> void:
	preferences.window_size = Preferences.WINDOW_SIZES[index]
	_apply_display()
	_save_preferences()


func _apply_display() -> void:
	preferences.apply_display(get_window())


func _save_preferences() -> void:
	var result := preferences.save()
	_settings_status.text = "" if result == OK else "Settings could not be saved."


func _draw() -> void:
	if _screen in [Screen.SETTINGS_LINEUP, Screen.CAMPAIGN_DRAFT, Screen.CAMPAIGN_BRACKET,
			Screen.MATCH, Screen.FREE_AGENT, Screen.TRADE]:
		return
	draw_rect(Rect2(Vector2.ZERO, size), PlaybookTheme.ARENA)
	if _screen == Screen.HOME:
		draw_rect(Rect2(74, 166, 46, 5), PlaybookTheme.ACCENT)
		_draw_court()
	else:
		draw_rect(Rect2(74, 69, 46, 5), PlaybookTheme.ACCENT)
		draw_rect(Rect2(74, 193, 1004, 311), PlaybookTheme.ARENA_PANEL)
		draw_rect(Rect2(74, 193, 1004, 311), PlaybookTheme.ARENA_LINE, false, 1.0)
		for y: float in [272.0, 352.0, 432.0]:
			draw_line(Vector2(101, y), Vector2(1051, y), PlaybookTheme.ARENA_LINE, 1.0)


func _draw_court() -> void:
	var court := Rect2(559, 64, 519, 520)
	draw_rect(court, Color("#272122"))
	for row: int in 26:
		var stripe := Color("#302528") if row % 3 == 0 else Color("#2c2426")
		draw_rect(Rect2(559, 64 + row * 20, 519, 17), stripe)
	var marking := Color("#6a5150")
	draw_rect(court, marking, false, 2.0)
	draw_arc(Vector2(559, 324), 75.0, -PI / 2.0, PI / 2.0, 48, marking, 2.0, true)

	var key := Rect2(883, 249, 195, 150)
	draw_rect(key, Color("#392729"))
	draw_rect(key, marking, false, 2.0)
	draw_arc(Vector2(883, 324), 75.0, PI / 2.0, 3.0 * PI / 2.0, 48, marking, 2.0, true)
	var rim := Vector2(1014, 324)
	draw_arc(rim, 215.0, 0.47 * PI, 1.53 * PI, 96, marking, 2.0, true)
	for y: float in [109.95, 538.05]:
		draw_line(Vector2(1034, y), Vector2(1078, y), marking, 2.0, true)
	draw_line(Vector2(1037, 302), Vector2(1037, 346), Color("#b67a69"), 3.0)
	draw_arc(rim, 12.0, 0.0, TAU, 36, Color("#cd826d"), 2.0, true)

	var diagram := Color("#c58675")
	var route := PackedVector2Array([
		Vector2(694, 410), Vector2(743, 410), Vector2(766, 391),
		Vector2(802, 308), Vector2(821, 289), Vector2(845, 285), Vector2(960, 285),
	])
	draw_polyline(route, diagram, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(947, 274), route[-1], Vector2(947, 296)]), diagram, 2.0, true)
	draw_line(Vector2(838, 382), Vector2(817, 334), diagram, 2.0, true)
	draw_line(Vector2(807, 338), Vector2(827, 329), diagram, 2.0, true)
	for point: Vector2 in [Vector2(679, 410), Vector2(844, 396), Vector2(701, 184), Vector2(959, 489), Vector2(966, 161)]:
		draw_circle(point, 11.0, Color("#312425"), true, -1.0, true)
		draw_circle(point, 11.0, diagram, false, 2.0, true)


func _make_theme() -> Theme:
	var menu_theme := Theme.new()
	menu_theme.default_font = PlaybookTheme.DISPLAY_FONT
	menu_theme.default_font_size = PlaybookTheme.FONT_HEADING
	menu_theme.set_color("font_color", "Label", PlaybookTheme.TEXT_ON_DARK)
	_add_button_theme(menu_theme, "Button", PlaybookTheme.ARENA_PANEL, PlaybookTheme.TEXT_ON_DARK, PlaybookTheme.ARENA_LINE, PlaybookTheme.ARENA_HOVER)
	_add_button_theme(menu_theme, "OptionButton", PlaybookTheme.ARENA_PANEL, PlaybookTheme.TEXT_ON_DARK, PlaybookTheme.ARENA_LINE, PlaybookTheme.ARENA_HOVER)
	_add_button_theme(menu_theme, "CheckButton", PlaybookTheme.ARENA_PANEL, PlaybookTheme.TEXT_ON_DARK, PlaybookTheme.ARENA_LINE, PlaybookTheme.ARENA_HOVER)
	menu_theme.set_type_variation("PrimaryButton", "Button")
	_add_button_theme(menu_theme, "PrimaryButton", PlaybookTheme.ACCENT, PlaybookTheme.ARENA, PlaybookTheme.ACCENT, PlaybookTheme.ACCENT_HOVER)
	menu_theme.set_stylebox("panel", "PopupMenu", _box(PlaybookTheme.ARENA_PANEL, PlaybookTheme.ARENA_LINE))
	menu_theme.set_stylebox("hover", "PopupMenu", _box(PlaybookTheme.ARENA_HOVER, PlaybookTheme.ACCENT))
	menu_theme.set_color("font_color", "PopupMenu", PlaybookTheme.TEXT_ON_DARK)
	menu_theme.set_constant("v_separation", "PopupMenu", 15)
	return menu_theme


func _add_button_theme(
	output: Theme, type: String, fill: Color, text: Color, border: Color, hover: Color
) -> void:
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		output.set_color(key, type, text)
	output.set_color("font_disabled_color", type, PlaybookTheme.ARENA_MUTED)
	output.set_stylebox("normal", type, _box(fill, border))
	output.set_stylebox("hover", type, _box(hover, PlaybookTheme.ACCENT))
	output.set_stylebox("pressed", type, _box(fill.darkened(0.11), border))
	output.set_stylebox("disabled", type, _box(PlaybookTheme.ARENA_PANEL, PlaybookTheme.ARENA_LINE))
	output.set_stylebox("focus", type, _box(Color.TRANSPARENT, PlaybookTheme.TEXT_ON_DARK, PlaybookTheme.OUTLINE_MEDIUM))


func _box(fill: Color, border: Color, stroke := PlaybookTheme.OUTLINE_FINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(stroke)
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style
