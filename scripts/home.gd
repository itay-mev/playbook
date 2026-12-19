extends Control

const Preferences := preload("res://scripts/coach_preferences.gd")
const OptionalSpriteSheet := preload("res://scripts/presentation/optional_sprite_sheet.gd")
const HOME_ARENA_PATH := "res://assets/sprites/backdrops/home_arena.png"
const HOME_ARENA_SIZE := Vector2i(1152, 648)
const LineupEditor := preload("res://scenes/previews/player_variations.gd")
const LineupScene := preload("res://scenes/previews/player_variations.tscn")
const CampaignDraftScene := preload("res://scenes/campaign_draft.tscn")
const CampaignBracketScene := preload("res://scenes/campaign_bracket.tscn")
const FreeAgentOfferView := preload("res://scripts/presentation/campaign_free_agent_offer.gd")
const TradeOfferView := preload("res://scripts/presentation/campaign_trade_offer.gd")
const TrainingCampView := preload("res://scripts/presentation/campaign_training_camp.gd")
const TryoutsView := preload("res://scripts/presentation/campaign_tryouts.gd")
const ButtonStateFeedbackScript := preload("res://scripts/presentation/button_state_feedback.gd")
const FullCourtMatchScene := preload("res://scenes/full_court_match.tscn")
const ItineraryView := preload("res://scripts/presentation/act_itinerary.gd")
const BusTravel := preload("res://scripts/presentation/bus_travel.gd")
const MatchResults := preload("res://scripts/presentation/match_results.gd")

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

enum Screen { HOME, SETTINGS, SETTINGS_LINEUP, CAMPAIGN_DRAFT, CAMPAIGN_BRACKET, MATCH, FREE_AGENT, TRADE, TRAINING_CAMP, TRYOUTS, ITINERARY, DECK_REWARD, BUS_TRAVEL }

var preferences := Preferences.new()
var campaign: CampaignRun
var campaign_save_directory := CampaignRun.SAVE_DIRECTORY
var _campaign_slot := -1
var _continue_slot := -1
var _screen := Screen.HOME
var _active_content: Node
var _arena_texture: Texture2D

@onready var _home: Control = %HomeMenu
@onready var _settings: Control = %SettingsMenu
@onready var _play: Button = %Play
@onready var _continue_button: Button = %Continue
@onready var _settings_button: Button = %Settings
@onready var _lineup: Button = %StartingFive
@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _window_size: OptionButton = %WindowSize
@onready var _bus_travel_fast: CheckButton = %BusTravelFast
@onready var _settings_status: Label = %SettingsStatus


func _ready() -> void:
	_arena_texture = OptionalSpriteSheet.load_texture(HOME_ARENA_PATH, HOME_ARENA_SIZE)
	PlaybookTheme.apply_default_font()
	theme = _make_theme()
	_settings_status.add_theme_color_override("font_color", PlaybookTheme.WARNING)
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
	_continue_button.pressed.connect(_continue_campaign)
	_settings_button.pressed.connect(_show_settings)
	%Exit.pressed.connect(get_tree().quit)
	%Back.pressed.connect(_go_back)
	_lineup.pressed.connect(_show_lineup)
	_fullscreen.toggled.connect(_set_fullscreen)
	_bus_travel_fast.toggled.connect(_set_bus_travel_fast)
	_window_size.item_selected.connect(_set_window_size)
	var state_feedback := ButtonStateFeedbackScript.new()
	state_feedback.name = "ButtonStateFeedback"
	add_child(state_feedback)
	state_feedback.configure_tree(self)
	_refresh_menu_state()
	if _continue_button.visible:
		_continue_button.grab_focus()
	else:
		_play.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _screen == Screen.HOME:
		return
	if _screen in [Screen.MATCH, Screen.FREE_AGENT, Screen.TRADE, Screen.TRAINING_CAMP, Screen.ITINERARY, Screen.DECK_REWARD, Screen.BUS_TRAVEL]:
		# The live match owns Esc so it can pause instead of dropping the possession.
		return
	get_viewport().set_input_as_handled()
	_go_back()


func _focus_box() -> StyleBoxFlat:
	var style := _box(Color.TRANSPARENT, PlaybookTheme.ACCENT, PlaybookTheme.OUTLINE_MEDIUM)
	style.shadow_color = PlaybookTheme.ACCENT
	style.shadow_size = 2
	style.shadow_offset = Vector2.ZERO
	style.set_expand_margin_all(3.0)
	return style


func _show_home(focus: Button) -> void:
	_replace_content()
	campaign = null
	_screen = Screen.HOME
	_settings.hide()
	_home.show()
	_refresh_menu_state()
	focus.grab_focus()
	queue_redraw()


## Menu state (#158): Continue appears only with an unfinished saved
## campaign (first loadable slot). While Continue is up it is the primary
## action and Play steps back to a plain cream button.
func _refresh_menu_state() -> void:
	var run: CampaignRun = null
	var slot := CampaignRun.first_saved_slot(campaign_save_directory)
	if slot >= 0:
		var loaded := CampaignRun.new()
		loaded.save_directory = campaign_save_directory
		if loaded.load_from_slot(slot) == OK:
			run = loaded
			_continue_slot = slot
		else:
			_continue_slot = -1
	else:
		_continue_slot = -1
	_continue_button.visible = run != null and not run.is_finished()
	_play.theme_type_variation = &"" if _continue_button.visible else &"PrimaryButton"


func _continue_campaign() -> void:
	if _continue_slot < 0:
		return
	var run := CampaignRun.new()
	run.save_directory = campaign_save_directory
	if run.load_from_slot(_continue_slot) != OK:
		_refresh_menu_state()
		return
	_on_campaign_ready(run)


func _show_settings(focus: Button = null) -> void:
	_replace_content()
	_screen = Screen.SETTINGS
	_home.hide()
	_settings.show()
	_fullscreen.set_pressed_no_signal(preferences.fullscreen)
	_window_size.select(Preferences.WINDOW_SIZES.find(preferences.window_size))
	_window_size.disabled = preferences.fullscreen
	_fullscreen.text = "On" if preferences.fullscreen else "Off"
	_bus_travel_fast.set_pressed_no_signal(preferences.bus_travel_fast)
	_bus_travel_fast.text = "On" if preferences.bus_travel_fast else "Off"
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
	if campaign == null:
		return
	_home.hide()
	if campaign.has_pending_lead_in_reward():
		var reward := MatchResults.new()
		reward.continue_to_bracket.connect(_show_campaign_progress)
		_screen = Screen.DECK_REWARD
		_replace_content(reward)
		reward.show_saved_win(campaign)
		queue_redraw()
		return
	# Rewards and roster offers resolve before the team travels to the next stop.
	if campaign.has_between_match_event() and campaign.between_match_event_type() == "trade":
		var trade := TradeOfferView.new()
		trade.decided.connect(_on_trade_decided.bind(trade))
		trade.skipped.connect(_on_trade_skipped.bind(trade))
		_screen = Screen.TRADE
		_replace_content(trade)
		trade.show_offer(campaign)
		queue_redraw()
		return
	if campaign.has_between_match_event():
		var offer := FreeAgentOfferView.new()
		offer.decided.connect(_on_free_agent_decided.bind(offer))
		_screen = Screen.FREE_AGENT
		_replace_content(offer)
		offer.show_offer(campaign.free_agent_player(), campaign.can_sign_free_agent(),
			campaign.starter_appearances, campaign.free_agent_appearance())
		queue_redraw()
		return
	if campaign.next_act_stop() != CampaignRun.ActStop.NONE:
		_show_act_itinerary()
	else:
		_show_bracket()


func _show_act_itinerary() -> void:
	var itinerary := ItineraryView.new()
	itinerary.run = campaign
	itinerary.preferences = preferences
	itinerary.advance_requested.connect(_advance_itinerary)
	itinerary.back_requested.connect(_show_home.bind(_play))
	_screen = Screen.ITINERARY
	_replace_content(itinerary)
	queue_redraw()


func _advance_itinerary() -> void:
	if campaign == null or _screen != Screen.ITINERARY:
		return
	var travel := BusTravel.new()
	travel.coach_id = campaign.coach_id
	travel.fast = preferences.bus_travel_fast
	travel.arrived.connect(_arrive_at_stop.bind(campaign.next_act_stop()), CONNECT_ONE_SHOT)
	_screen = Screen.BUS_TRAVEL
	_replace_content(travel)
	queue_redraw()


func _arrive_at_stop(stop: CampaignRun.ActStop) -> void:
	match stop:
		CampaignRun.ActStop.CAMP:
			var camp := TrainingCampView.new()
			camp.decided.connect(_on_training_camp_decided.bind(camp))
			_screen = Screen.TRAINING_CAMP
			_replace_content(camp)
			camp.show_camp(campaign)
			queue_redraw()
		CampaignRun.ActStop.TRYOUTS:
			var tryouts := TryoutsView.new()
			tryouts.decided.connect(_on_tryouts_decided.bind(tryouts))
			_screen = Screen.TRYOUTS
			_replace_content(tryouts)
			tryouts.show_board(campaign)
			queue_redraw()
		CampaignRun.ActStop.EASY, CampaignRun.ActStop.HARD:
			_launch_campaign_match(campaign.current_round)
		CampaignRun.ActStop.TOURNAMENT:
			_show_bracket()


func _on_tryouts_decided(selected_indices: Array[int], replacement_ids: Array[String],
		tryouts: TryoutsView) -> void:
	if campaign == null or tryouts != _active_content:
		return
	var result := campaign.resolve_tryouts(selected_indices, replacement_ids)
	if result != OK:
		tryouts.show_error(result)
		return
	_show_campaign_progress()


func _on_free_agent_decided(sign_player: bool, offer: FreeAgentOfferView) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.resolve_free_agent_offer(sign_player)
	if result != OK:
		offer.show_save_error(result)
		return
	offer.closed.connect(_show_campaign_progress, CONNECT_ONE_SHOT)
	offer.close()


func _on_training_camp_decided(choice: CampaignRun.CampChoice, player_id: String,
		option_index: int, camp: TrainingCampView) -> void:
	if campaign == null or camp != _active_content:
		return
	var result := campaign.resolve_training_camp(choice, player_id, option_index)
	if result != OK:
		camp.show_save_error(result)
		return
	camp.closed.connect(_show_campaign_progress, CONNECT_ONE_SHOT)
	camp.close()


func _on_trade_decided(outgoing_id: String, incoming_index: int, offer: TradeOfferView) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.resolve_trade_offer(outgoing_id, incoming_index)
	if result != OK:
		offer.call("show_error", result)
		return
	offer.closed.connect(_show_campaign_progress, CONNECT_ONE_SHOT)
	offer.close()


func _on_trade_skipped(offer: TradeOfferView) -> void:
	if campaign == null or offer != _active_content:
		return
	var result := campaign.skip_between_match_event()
	if result != OK:
		offer.call("show_error", result)
		return
	offer.closed.connect(_show_campaign_progress, CONNECT_ONE_SHOT)
	offer.close()


func _show_bracket() -> void:
	if campaign == null:
		return
	var bracket := CampaignBracketScene.instantiate()
	bracket.run = campaign
	bracket.preferences = preferences
	bracket.encounter_selected.connect(_launch_campaign_match)
	bracket.back_requested.connect(_show_home.bind(_play))
	_screen = Screen.CAMPAIGN_BRACKET
	_replace_content(bracket)
	queue_redraw()


func _launch_campaign_match(round_index: int) -> void:
	if campaign == null or campaign.has_training_camp() or not campaign.can_launch(round_index):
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
	match_view.campaign_match_kind = campaign.current_match_kind()
	match_view.campaign_act_index = campaign.current_act()
	match_view.campaign_opponent_strength = campaign.encounter_strength(round_index)
	match_view.campaign_opponent_name = campaign.encounter_opponent_name(round_index)
	match_view.campaign_starting_exhaustion = campaign.match_start_exhaustion()
	match_view.preferences = preferences
	match_view.campaign_result.connect(_on_campaign_result.bind(round_index,
		campaign.current_match_kind(), campaign.current_act()))
	match_view.return_to_bracket.connect(_return_to_bracket)
	match_view.continue_to_next_tournament_game.connect(_return_to_bracket.bind(true))
	match_view.run_it_back.connect(_show_campaign)
	match_view.exit_to_lobby.connect(_on_match_exit.bind(round_index))
	_screen = Screen.MATCH
	_replace_content(match_view)
	queue_redraw()


func _on_campaign_result(player_score: int, opponent_score: int, round_index: int,
		match_kind: String, act_index: int) -> void:
	if campaign == null or round_index != campaign.current_round \
			or match_kind != campaign.current_match_kind() or act_index != campaign.current_act():
		return
	if player_score != opponent_score:
		var match_exhaustion: Dictionary = {}
		var match_view: Node = _active_content
		var match_game := match_view.get("game") as GameState if match_view != null else null
		if match_game != null:
			match_exhaustion = campaign.match_exhaustion_snapshot(
				match_game, match_kind)
		var result := campaign.record_result(round_index, player_score, opponent_score,
			match_exhaustion)
		if result != OK and result != ERR_ALREADY_EXISTS:
			return
		if result == OK and player_score > opponent_score and match_kind in ["easy", "hard"]:
			campaign.queue_lead_in_reward(match_game.overtime_number if match_game != null else 0)
	if _campaign_slot >= 0:
		var saved := campaign.save_to_slot(_campaign_slot, true)
		if saved != OK:
			var active_match := _active_content as Node
			if active_match != null:
				active_match.call("show_campaign_save_error", saved)


func _return_to_bracket(advance_to_next_game := false) -> void:
	if campaign != null and _campaign_slot >= 0:
		var saved := campaign.save_to_slot(_campaign_slot, true)
		if saved != OK:
			var active_match := _active_content as Node
			if active_match != null:
				active_match.call("show_campaign_save_error", saved)
			return
	if advance_to_next_game and campaign != null and campaign.current_match_kind() == "bracket" \
			and not campaign.champion and not campaign.has_between_match_event():
		_launch_campaign_match(campaign.current_round)
	else:
		_show_campaign_progress()


func _on_match_exit(round_index: int) -> void:
	# The results signal records the final score before the exit signal. Replaying it
	# here is unsafe for easy/hard matches because those phases share round zero.
	_return_to_bracket()


func _find_campaign_slot(run: CampaignRun) -> int:
	return run.slot_index


func _go_back() -> void:
	match _screen:
		Screen.SETTINGS:
			_show_home(_settings_button)
		Screen.SETTINGS_LINEUP:
			_show_settings(_lineup)
		Screen.CAMPAIGN_DRAFT, Screen.CAMPAIGN_BRACKET, Screen.MATCH, Screen.FREE_AGENT, Screen.TRADE, Screen.TRYOUTS:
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


func _set_bus_travel_fast(enabled: bool) -> void:
	preferences.bus_travel_fast = enabled
	_bus_travel_fast.text = "On" if enabled else "Off"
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
			Screen.MATCH, Screen.FREE_AGENT, Screen.TRADE, Screen.TRAINING_CAMP, Screen.TRYOUTS,
			Screen.ITINERARY, Screen.BUS_TRAVEL]:
		return
	var arena_rect := Rect2(Vector2.ZERO, size)
	if _arena_texture != null:
		draw_texture_rect(_arena_texture, arena_rect, false)
	else:
		draw_rect(arena_rect, PlaybookTheme.ARENA)
		_draw_crowd()
		_draw_court_glow()
	if _screen == Screen.DECK_REWARD:
		return
	if _screen == Screen.HOME:
		draw_rect(Rect2(74, 166, 46, 5), PlaybookTheme.ACCENT)
	else:
		draw_rect(Rect2(74, 69, 46, 5), PlaybookTheme.ACCENT)
		var panel := Rect2(74, 193, 1004, 329)
		draw_rect(panel, PlaybookTheme.PAPER)
		draw_rect(panel, PlaybookTheme.INK, false, PlaybookTheme.OUTLINE_THICK)
		for y: float in [272.0, 352.0, 432.0]:
			draw_line(Vector2(101, y), Vector2(1051, y), PlaybookTheme.PAPER_BORDER, 1.0)


## Arena crowd (#158): deterministic silhouette rows across the top of the
## screen, same crowd on every draw. The board covers the right-hand rows;
## the left rows show above the title.
func _draw_crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 158
	var far := PlaybookTheme.ARENA.lightened(0.05)
	var near := PlaybookTheme.ARENA.lightened(0.09)
	for row: int in range(4):
		var y := 20.0 + row * 30.0
		var tone := far if row == 0 else near
		var x := 8.0 + row * 13.0
		while x < size.x - 8.0:
			var head_radius := rng.randf_range(5.0, 7.0)
			var head_x := x + rng.randf_range(-2.0, 2.0)
			draw_circle(Vector2(head_x, y), head_radius, tone)
			draw_rect(Rect2(x - 9.0, y + head_radius - 1.0, 18.0, 12.0), tone)
			x += rng.randf_range(26.0, 40.0)


## Warm light pooling behind the diagram board and along the floor.
func _draw_court_glow() -> void:
	var board := Rect2(559, 64, 519, 520)
	draw_rect(board.grow(30), Color(PlaybookTheme.ACCENT, 0.05))
	draw_rect(board.grow(14), Color(PlaybookTheme.ACCENT, 0.05))
	draw_rect(Rect2(0, size.y - 44, size.x, 44), Color(PlaybookTheme.HEAT, 0.06))


func _make_theme() -> Theme:
	var menu_theme := Theme.new()
	menu_theme.default_font = PlaybookTheme.DISPLAY_FONT
	menu_theme.default_font_size = PlaybookTheme.FONT_HEADING
	# Labels sit on cream panels by default; titles on the dark arena carry
	# their own TEXT_ON_DARK override in home.tscn.
	menu_theme.set_color("font_color", "Label", PlaybookTheme.INK)
	_add_button_theme(menu_theme, "Button", PlaybookTheme.PAPER, PlaybookTheme.INK,
		PlaybookTheme.INK, PlaybookTheme.PAPER_TILE)
	_add_button_theme(menu_theme, "OptionButton", PlaybookTheme.PAPER_DEEP, PlaybookTheme.INK,
		PlaybookTheme.PAPER_BORDER, PlaybookTheme.PAPER_TILE)
	_add_button_theme(menu_theme, "CheckButton", PlaybookTheme.PAPER_DEEP, PlaybookTheme.INK,
		PlaybookTheme.PAPER_BORDER, PlaybookTheme.PAPER_TILE)
	menu_theme.set_color("font_hover_pressed_color", "CheckButton", PlaybookTheme.INK)
	menu_theme.set_stylebox("hover_pressed", "CheckButton",
		menu_theme.get_stylebox("hover", "CheckButton"))
	menu_theme.set_type_variation("PrimaryButton", "Button")
	_add_button_theme(menu_theme, "PrimaryButton", PlaybookTheme.ACCENT, PlaybookTheme.ARENA,
		PlaybookTheme.INK, PlaybookTheme.ACCENT_HOVER)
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
	output.set_color("font_disabled_color", type, PlaybookTheme.PAPER_DISABLED_TEXT)
	output.set_stylebox("normal", type, _box(fill, border))
	output.set_stylebox("hover", type, _box(hover, PlaybookTheme.ACCENT))
	output.set_stylebox("pressed", type, _box(fill.darkened(0.11), border))
	output.set_stylebox("disabled", type, _box(PlaybookTheme.PAPER_DISABLED, PlaybookTheme.PAPER_DISABLED_BORDER))
	output.set_stylebox("focus", type, _focus_box())


func _box(fill: Color, border: Color, stroke := PlaybookTheme.OUTLINE_THICK,
		corner := PlaybookTheme.CORNER_BUTTON) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(stroke)
	style.set_corner_radius_all(corner)
	style.shadow_color = PlaybookTheme.SHADOW
	style.shadow_size = 5
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style
