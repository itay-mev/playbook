extends "res://scripts/match_replay.gd"

signal exit_to_lobby
signal campaign_result(player_score: int, opponent_score: int)
signal return_to_bracket
signal continue_to_next_tournament_game
signal run_it_back

const Appearances := preload("res://scripts/starter_appearances.gd")
const Clipboard := preload("res://scripts/presentation/coaching_clipboard.gd")
const Arena := preload("res://scripts/full_court_arena.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")
const OpponentAppearanceGenerator := preload("res://scripts/opponent_appearance_generator.gd")
const RosterPanelScript := preload("res://scripts/presentation/roster_panel.gd")
const EndOfQuarterCard := preload("res://scripts/presentation/end_of_quarter_card.gd")
const PlayCallIndicator := preload("res://scripts/presentation/play_call_indicator.gd")
const MatchResultsView := preload("res://scripts/presentation/match_results.gd")
const PossessionPips := preload("res://scripts/presentation/possession_pips.gd")

class BreakWhistle extends Control:
	func _draw() -> void:
		var center := size * 0.5
		var tile := StyleBoxFlat.new()
		tile.bg_color = PlaybookTheme.PAPER
		tile.border_color = PlaybookTheme.INK
		tile.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
		tile.set_corner_radius_all(PlaybookTheme.CORNER_BUTTON)
		draw_style_box(tile, Rect2(center - Vector2(17.0, 17.0), Vector2(34.0, 34.0)))
		draw_circle(center, 9.0, PlaybookTheme.INK)
		draw_circle(center, 6.0, PlaybookTheme.PAPER)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(4.0, -7.0), center + Vector2(8.0, -13.0),
			center + Vector2(14.0, -11.0), center + Vector2(14.0, -6.0),
			center + Vector2(8.0, -2.0),
		]), PlaybookTheme.INK)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(7.0, -7.0), center + Vector2(9.0, -10.0),
			center + Vector2(12.0, -9.0), center + Vector2(12.0, -7.0),
			center + Vector2(8.0, -4.0),
		]), PlaybookTheme.PAPER)
		draw_circle(center + Vector2(-3.0, 0.0), 1.5, PlaybookTheme.INK)

signal quarter_break_started(quarter: int)
signal quarter_break_continued(quarter: int)

const LedScore := preload("res://scripts/presentation/led_score.gd")

const SCOREBOARD_PANEL_PATH := "res://assets/sprites/scoreboard/scoreboard_panel.png"
const SCOREBOARD_PANEL_SIZE := Vector2(368, 116)

const HELD_BALL_OFFSET := Vector2(-1, 44)
const SHOT_BALL_OFFSET := Vector2(1, 42)
const AWAY_APPEARANCE_ORDER := [2, 4, 0, 1, 3]
const COURT_TOP_CLEARANCE := 140.0
const COURT_BOTTOM_CLEARANCE := 112.0
const COURT_SIDE_GUTTER := 10.0

@export var home_kit: PlayerKit = PlayerArt.HOME_KIT
@export var away_kit: PlayerKit = PlayerArt.AWAY_KIT

var starter_appearances: Appearances
## Optional campaign lineup and reserves, assigned before this scene enters the tree.
var starting_roster: Array[Player] = []
var campaign_lineup_slots: Array[Player.Position] = []
var starting_bench: Array[Player] = []
var team_roster: TeamRoster
var drafted_appearances: Dictionary = {}
## The run this match belongs to (campaign mode only). Owns the run deck and
## the record the results screen shows; assigned by the lobby before launch.
var campaign: CampaignRun
## The run deck this match draws from (campaign mode only). Null keeps the
## default starter playbook.
var run_deck: Deck
## Null keeps the default standalone lineup. This seed is independent of the gameplay seed.
var opponent_appearance_seed: Variant = null
var campaign_mode := false
var campaign_match_seed := 0
## Match phase and act context for campaign balancing and between-match systems.
var campaign_match_kind := "bracket"
var campaign_act_index := 0
var campaign_opponent_strength := -1
var campaign_opponent_name := ""
var campaign_starting_exhaustion: Dictionary = {}
var campaign_coach_id: StringName = &""
## Shared with the title screen so in-match display edits persist in one object.
var preferences: CoachPreferences

@onready var _area: Control = %CourtArea
@onready var _clipboard: Clipboard = %Clipboard
@onready var _away_score: LedScore = %AwayScore
@onready var _pips: PossessionPips = %PossessionPips
@onready var _pause: PauseOverlay = %Pause
@onready var _pause_button: Button = %PauseButton
@onready var _timeout_button: Button = %TimeoutButton
@onready var _roster_recovery: RosterRecoveryOverlay = $OverlayLayer/Overlay/RosterRecoveryOverlay

var _arena: Arena
var _standalone_venue_stop := 0
var _shooter: PlayerArt
var _roster_panel: RosterPanel
var _break_whistle: BreakWhistle
var _quarter_card: EndOfQuarterCard
var _quarter_card_open: bool = false
var _call_indicator: PlayCallIndicator
var _results_view: MatchResultsView
var _results_shown := false
var _pending_save_error := -1
var _timeout_open: bool = false
var _timeout_queued := false:
	set(value):
		_timeout_queued = value
		%TimeoutQueued.visible = value
var _last_presented_quarter: int = 1
var _intermission_tween: Tween
var _campaign_result_reported := false


func _ready() -> void:
	# The ticker shows the last play result only (Q5); set before the base
	# _ready starts the game so no narration line ever reaches it.
	ticker_results_only = true
	_apply_scoreboard_theme()
	_court.full_court = true
	_court.ball.uses_floor_projection = true
	_court.hide()

	_arena = Arena.new()
	_arena.name = "BroadcastArena"
	_arena.court = _court
	_arena.home_kit = home_kit if home_kit != null else PlayerArt.HOME_KIT
	_arena.away_kit = away_kit if away_kit != null else PlayerArt.AWAY_KIT
	_area.add_child(_arena)
	_area.resized.connect(_fit_arena)
	_fit_arena()
	_roster_recovery.opened.connect(_clipboard.close_drawer)
	_clipboard.play_committed.connect(_on_play_committed)
	_clipboard.audible_requested.connect(_on_audible_requested)
	_clipboard.hard_foul_toggle_requested.connect(_on_hard_foul_toggle_requested)
	_pause.preferences = preferences
	_pause.resumed.connect(_on_pause_resumed)
	_pause.exit_requested.connect(_on_pause_exit)
	_pause_button.pressed.connect(open_pause)
	_timeout_button.pressed.connect(_on_timeout_pressed)
	%ReturnToBracket.pressed.connect(func() -> void: return_to_bracket.emit())
	%ReturnToBracket.visible = campaign_mode
	_style_result_panel()
	_results_view = MatchResultsView.new()
	_results_view.name = "MatchResults"
	get_node("OverlayLayer/Overlay").add_child(_results_view)
	_results_view.continue_to_bracket.connect(_on_results_continue)
	_results_view.run_it_back.connect(func() -> void: run_it_back.emit())
	# The roster panel is a full-rect modal (DeckViewer pattern): it sizes
	# and centers itself, so the host only adds it.
	_roster_panel = RosterPanelScript.new() as RosterPanel
	_roster_panel.name = "RosterPanel"
	_roster_panel.match_appearances = starter_appearances if starter_appearances != null else Appearances.new()
	_roster_panel.match_profiles = drafted_appearances
	get_node("OverlayLayer/Overlay").add_child(_roster_panel)
	_break_whistle = BreakWhistle.new()
	_break_whistle.name = "BreakWhistle"
	_break_whistle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_break_whistle.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_break_whistle.offset_left = 16.0
	_break_whistle.offset_top = 12.0
	_break_whistle.offset_right = 58.0
	_break_whistle.offset_bottom = 48.0
	_break_whistle.visible = false
	get_node("OverlayLayer/Overlay").add_child(_break_whistle)
	_quarter_card = EndOfQuarterCard.new()
	_quarter_card.name = "QuarterCard"
	_quarter_card.visible = false
	get_node("OverlayLayer/Overlay").add_child(_quarter_card)
	_quarter_card.continue_requested.connect(_on_quarter_card_continue)
	# The play-call basketball lives bottom-right of the match screen (#187):
	# it replaces the scoreboard "N Calls" text.
	_call_indicator = PlayCallIndicator.new()
	_call_indicator.name = "PlayCallIndicator"
	_call_indicator.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_call_indicator.offset_left = -116.0
	_call_indicator.offset_top = -116.0
	_call_indicator.offset_right = -16.0
	_call_indicator.offset_bottom = -16.0
	# Keep the counter under drawers, modal backdrops and their content.
	var overlay := get_node("OverlayLayer/Overlay")
	overlay.add_child(_call_indicator)
	overlay.move_child(_call_indicator, _clipboard.get_index())
	_roster_panel.substitute_requested.connect(_on_substitute_requested)
	_roster_panel.continue_requested.connect(_on_roster_continue_requested)
	quarter_break_continued.connect(_on_quarter_break_continued)

	var home := starter_appearances if starter_appearances != null else Appearances.new()
	var slots := Player.Position.keys()
	for slot: int in slots.size():
		_add_player_art(_court.get_player(slots[slot]), home, slot)

	_court.beat_started.connect(_on_art_beat_started)
	_court.shot_landed.connect(_on_art_shot_landed)
	_court.sequence_completed.connect(_clear_shooter.unbind(1))
	super._ready()
	_arena.update_projection()


func _start_game(seed: int = 0) -> void:
	_timeout_queued = false
	_pending_events.clear()
	_playing_event = null
	var effective_seed := campaign_match_seed if campaign_mode else seed
	if campaign != null:
		_arena.set_venue(campaign.current_venue())
	else:
		_arena.set_venue(ArenaPool.load_default().venue_for_stop(effective_seed, _standalone_venue_stop))
		_standalone_venue_stop += 1
	game = AlphaMatch.start(
		starting_roster, effective_seed, false, starting_bench, campaign_mode,
		campaign_coach_id,
		campaign_lineup_slots,
		run_deck,
		campaign_opponent_strength,
		campaign_starting_exhaustion,
	)
	if campaign_mode and campaign != null:
		game.add_team_heat(GameState.Side.PLAYER, campaign.training_camp_heat_stage())
	team_roster = TeamRoster.new(game)
	_last_presented_quarter = game.quarter
	_bind_replay_rosters()
	_court.reset_formation(_court_player(game.ball_handler, game.active_side))
	_set_playback_input(false)
	_feedback.text = ""
	_refresh()
	_focus_coaching_entry()
	_resolve_empty_player_possession()


func _advance_playback() -> void:
	super._advance_playback()
	if _playback_locked:
		_timeout_button.disabled = not _can_queue_timeout()
		if _playing_event.quarter != _last_presented_quarter:
			_timeout_queued = false
		return
	if game == null or game.is_final:
		_timeout_queued = false
		return
	if game.quarter > _last_presented_quarter:
		_timeout_queued = false
		_last_presented_quarter = game.quarter
		_show_quarter_summary(game.quarter - 1)
		_timeout_button.disabled = true
		return
	if _timeout_queued and _coach_can_act():
		_timeout_queued = false
		_on_timeout_pressed()
	_resolve_empty_player_possession()


## The quarter ends on a card first (#162): score, top scorer, biggest
## run. Its Continue opens the quarter-break roster panel.
func _show_quarter_summary(ended_quarter: int) -> void:
	var summary := QuarterSummary.summarize(
		game.get_quarter_scoring(ended_quarter),
		game.period_label_for(ended_quarter),
		game.player_score, game.opponent_score,
	)
	_quarter_card_open = true
	_quarter_card.open_card(summary)


func _on_quarter_card_continue() -> void:
	if not _quarter_card_open:
		return
	_quarter_card_open = false
	_quarter_card.close_card()
	_enter_quarter_break()


func _enter_quarter_break() -> void:
	if team_roster == null or team_roster.substitution_window_open:
		return
	var pre_recovery := _exhaustion_snapshot()
	game.recover_active_exhaustion(game.intermission_recovery_amount())
	team_roster.open_between_quarters()
	_clipboard.set_active(false)
	_roster_panel.open_roster(team_roster, game, "Quarter break · Roster", false, false,
		_recovered_map(pre_recovery))
	_update_roster_break_status()
	_intermission_tween = _court.move_to_bench_huddles()
	_arena.set_crowd_reacting(true)
	quarter_break_started.emit(game.quarter)


## Exhaustion per roster + bench player, for the recovery map.
func _exhaustion_snapshot() -> Dictionary:
	var snapshot := {}
	if game == null:
		return snapshot
	for player: Player in game.roster:
		snapshot[player] = game.get_player_exhaustion(player)
	for player: Player in game.get_bench_roster():
		snapshot[player] = game.get_player_exhaustion(player)
	return snapshot


## Players whose exhaustion dropped since the snapshot, with pips recovered.
func _recovered_map(snapshot: Dictionary) -> Dictionary:
	var recovered := {}
	if game == null:
		return recovered
	for player: Player in snapshot:
		var before := int(snapshot[player])
		var after := game.get_player_exhaustion(player)
		if after < before:
			recovered[player] = before - after
	return recovered


func continue_after_quarter_break() -> void:
	if get_tree().paused or _timeout_open or team_roster == null or not team_roster.substitution_window_open:
		return
	team_roster.close_window()
	_roster_panel.close_roster()
	_update_roster_break_status()
	quarter_break_continued.emit(game.quarter)
	_court.reset_formation(_court_player(game.ball_handler, GameState.Side.PLAYER))
	_refresh()
	_focus_coaching_entry()
	_resolve_empty_player_possession()


# The simulation may already have dealt the next quarter. Use the replay
# side and the whistles still displayed for this period until playback ends.
func _can_queue_timeout() -> bool:
	return (
		_playback_locked and _playing_event != null
		and _playing_event.side == GameState.Side.OPPONENT
		and _playing_event.quarter == _last_presented_quarter
		and %HomeTimeouts.remaining > 0
		and not _timeout_queued and not get_tree().paused
	)


func _on_timeout_pressed() -> void:
	if _can_queue_timeout():
		_timeout_queued = true
		_timeout_button.release_focus()
		_timeout_button.disabled = true
		return
	if not _coach_can_act() or game == null or not game.call_timeout():
		return
	_timeout_open = true
	team_roster.open_for_timeout()
	_clipboard.set_active(false)
	_refresh()
	_intermission_tween = _court.move_to_bench_huddles()
	_intermission_tween.finished.connect(_show_timeout_roster)


func _show_timeout_roster() -> void:
	_intermission_tween = null
	_roster_panel.open_roster(team_roster, game, "Timeout", true)


func _on_roster_continue_requested() -> void:
	if _timeout_open:
		continue_after_timeout()
	else:
		continue_after_quarter_break()


func continue_after_timeout() -> void:
	if get_tree().paused or not _timeout_open or not _roster_panel.is_open:
		return
	_roster_panel.close_roster()
	team_roster.close_window()
	var handler := _court_player(game.ball_handler, GameState.Side.PLAYER)
	_intermission_tween = _court.return_from_bench_huddles(handler)
	_intermission_tween.finished.connect(_finish_timeout)


func _finish_timeout() -> void:
	_intermission_tween = null
	_timeout_open = false
	_refresh()
	_focus_coaching_entry()
	_resolve_empty_player_possession()


func _resolve_empty_player_possession() -> void:
	if not _coach_can_act() or game.quarter != _last_presented_quarter:
		return
	if _has_actionable_call_offer():
		return
	_capture_score()
	_start_playback(game.resolve_end_possession(), 0)


func _has_actionable_call_offer() -> bool:
	return not game.get_legal_call_offers().is_empty()


func _on_substitute_requested(starter_index: int, bench_index: int) -> void:
	if get_tree().paused or not _roster_panel.is_open:
		return
	if team_roster == null or not team_roster.substitute(starter_index, bench_index):
		return
	_bind_replay_rosters()
	_refresh_heat_auras()
	var title := "Timeout" if _timeout_open else "Quarter break · Roster"
	_roster_panel.open_roster(team_roster, game, title, _timeout_open)
	_roster_panel.stop_recovery_animation()
	_update_roster_break_status()


func _update_roster_break_status() -> void:
	if _break_whistle == null or game == null:
		return
	var break_open := not game.is_final and (_timeout_open or (team_roster != null and team_roster.substitution_window_open))
	_break_whistle.visible = break_open


func _on_quarter_break_continued(_quarter: int) -> void:
	if _intermission_tween != null and _intermission_tween.is_running():
		_intermission_tween.kill()
	_intermission_tween = null
	_arena.set_crowd_reacting(false)


func _apply_scoreboard_fonts() -> void:
	for label: Label in [%HomeLegend, %AwayLegend, %Possession, %CourtRead]:
		label.add_theme_font_override("font", PlaybookTheme.DISPLAY_FONT)
		label.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)


func _apply_scoreboard_theme() -> void:
	%Scoreboard.add_theme_stylebox_override("panel", _scoreboard_style())
	%CourtRead.add_theme_constant_override("outline_size", 0)


static func _scoreboard_style(path: String = SCOREBOARD_PANEL_PATH) -> StyleBox:
	var texture: Texture2D
	if (not OS.has_feature("editor") or FileAccess.file_exists(path)) and ResourceLoader.exists(path, "Texture2D"):
		texture = ResourceLoader.load(path, "Texture2D") as Texture2D

	var panel: StyleBox
	if texture != null and texture.get_size() == SCOREBOARD_PANEL_SIZE:
		var art := StyleBoxTexture.new()
		art.texture = texture
		# The 360 × 108 board begins at (2, 1) on the art canvas.
		# Keep the four corners and their shadow at 1× when the panel grows.
		art.set_expand_margin(SIDE_LEFT, 2)
		art.set_expand_margin(SIDE_TOP, 1)
		art.set_expand_margin(SIDE_RIGHT, 6)
		art.set_expand_margin(SIDE_BOTTOM, 7)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			art.set_texture_margin(side, 12)
		panel = art
	else:
		var fallback := StyleBoxFlat.new()
		fallback.bg_color = Color.BLACK
		fallback.border_color = PlaybookTheme.INK
		fallback.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
		fallback.set_corner_radius_all(4)
		fallback.shadow_color = PlaybookTheme.SHADOW
		fallback.shadow_size = 4
		fallback.shadow_offset = Vector2(2, 3)
		panel = fallback

	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 3
	panel.content_margin_bottom = 3
	return panel


func _fit_arena() -> void:
	# Fit the playable floor, not the full arena canvas: the seats and stands
	# are background art that can crop while the game surface stays large.
	var play_rect := Arena.CameraProjection.FLOOR.grow(2.0)
	var play_bounds := _project_play_bounds(play_rect)
	var band := Rect2(
		Vector2(COURT_SIDE_GUTTER, COURT_TOP_CLEARANCE),
		Vector2(
			maxf(1.0, _area.size.x - COURT_SIDE_GUTTER * 2.0),
			maxf(1.0, _area.size.y - COURT_TOP_CLEARANCE - COURT_BOTTOM_CLEARANCE),
		),
	)
	var zoom := minf(band.size.x / play_bounds.size.x, band.size.y / play_bounds.size.y)
	_arena.scale = Vector2.ONE * zoom
	_arena.position = Vector2(
		band.position.x + (band.size.x - play_bounds.size.x * zoom) * 0.5 - play_bounds.position.x * zoom,
		band.position.y + (band.size.y - play_bounds.size.y * zoom) * 0.5 - play_bounds.position.y * zoom,
	).round()


func _project_play_bounds(play_rect: Rect2) -> Rect2:
	var camera := Arena.CameraProjection.new()
	var bounds := Rect2()
	var has_point := false
	for direction: float in [-1.0, 1.0]:
		camera.attack_direction = direction
		for corner: Vector2 in [
			play_rect.position,
			Vector2(play_rect.end.x, play_rect.position.y),
			play_rect.end,
			Vector2(play_rect.position.x, play_rect.end.y),
		]:
			var projected := camera.project(corner)
			if not has_point:
				bounds = Rect2(projected, Vector2.ZERO)
				has_point = true
			else:
				bounds = bounds.expand(projected)
	return bounds


func _try_debug_shortcut(key: InputEventKey) -> bool:
	if not ProjectSettings.get_setting("debug/playbook/cheats_enabled", false):
		return false
	if not key.pressed or key.echo or not key.ctrl_pressed or not key.shift_pressed \
			or key.alt_pressed or key.meta_pressed or not _coach_can_act():
		return false
	match key.keycode:
		KEY_1, KEY_2:
			game.debug_finish_match(key.keycode == KEY_1)
		KEY_3, KEY_4:
			game.debug_skip_period(key.keycode == KEY_4)
			if not game.is_final:
				_court.reset_formation(_court_player(game.ball_handler, game.active_side))
		_:
			return false
	_feedback.text = ""
	_pending_selection = 0
	_advance_playback()
	return true


## Esc pauses a live match instead of dropping it — unless a break panel
## or the End of Qn card is open, where Esc dismisses it (Continue).
## The overlay owns the resume path.
func _unhandled_key_input(event: InputEvent) -> void:
	if _pause.is_open():
		return
	if event is InputEventKey and _try_debug_shortcut(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _quarter_card_open:
			_on_quarter_card_continue()
		elif _roster_panel.is_open:
			_on_roster_continue_requested()
		else:
			open_pause()


func open_pause() -> void:
	if _pause.is_open():
		return
	_pause.open_pause()


func _on_pause_resumed() -> void:
	if game.is_final:
		if campaign_mode and _results_shown:
			_results_view.focus_primary()
		else:
			_restart.grab_focus()
	elif _coach_can_act():
		_focus_coaching_entry()


func _on_pause_exit() -> void:
	exit_to_lobby.emit()


func show_campaign_save_error(error_code: int) -> void:
	if _results_shown and _results_view != null and _results_view.visible:
		_results_view.show_save_error(error_code)
		return
	# The result may still be recording (the view is built right after the
	# campaign_result emit in _refresh): stash it and apply on show.
	_pending_save_error = error_code
	%CampaignSaveStatus.text = "Checkpoint save failed (error %d). Back retries the save." % error_code
	%CampaignSaveStatus.show()


func _refresh(selection: int = 0) -> void:
	# Campaign finals use the results screen (#165); the legacy panel only
	# serves standalone matches.
	%ResultPanel.visible = game.is_final and not campaign_mode
	%ResultDimmer.visible = %ResultPanel.visible
	%ReturnToBracket.visible = false
	_restart.visible = not campaign_mode
	super._refresh(selection)
	_refresh_heat_auras()
	_score.show()
	_call_indicator.set_calls(game.play_calls, game.play_calls_total)
	_call_indicator.visible = not game.is_final
	_timeout_button.visible = not game.is_final
	_timeout_button.disabled = not _coach_can_act() or not game.can_call_timeout()
	_roster_recovery.set_roster(
		game, starter_appearances if starter_appearances != null else Appearances.new(),
		drafted_appearances,
	)
	var can_coach := _coach_can_act()
	_roster_recovery.set_view_enabled(can_coach)
	_clipboard.set_active(can_coach)
	_clipboard.set_hard_foul_option(
		game.get_armable_hard_foul_player() != null,
		game.get_armed_hard_foul() != null,
	)
	if can_coach:
		_clipboard.present(game.get_legal_call_offers(), selection, _picker_label, game.hand)
	if campaign_mode and game.is_final and not _playback_locked:
		if not _campaign_result_reported:
			_campaign_result_reported = true
			# Record first so the results screen's record includes this game.
			campaign_result.emit(game.player_score, game.opponent_score)
		_show_results_view()
	if campaign_mode and not campaign_opponent_name.is_empty():
		%AwayLegend.text = campaign_opponent_name
	_update_roster_break_status()


func _focus_coaching_entry() -> void:
	_clipboard.focus_entry()


func _set_playback_input(locked: bool) -> void:
	super._set_playback_input(locked)
	if locked:
		_roster_recovery.set_view_enabled(false)
		_clipboard.set_active(false)


func _coach_can_act() -> bool:
	return (
		not _quarter_card_open
		and not _timeout_open
		and not get_tree().paused
		and (team_roster == null or not team_roster.substitution_window_open)
		and super._coach_can_act()
	)


func _on_play_committed(offer: GameState.CallOffer) -> void:
	if not _coach_can_act():
		return
	_capture_score()
	var outcome := game.resolve_offer(offer)
	if outcome.result == GameState.PlayResult.ILLEGAL:
		_refresh(offer.hand_index)
		return
	_bind_replay_rosters()
	_start_playback(outcome.events, maxi(offer.hand_index, 0))


func _on_audible_requested(audible_hand_index: int, discard_hand_index: int) -> void:
	if game.use_audible(audible_hand_index, discard_hand_index):
		# No ticker line here (Q5): the redrawn hand is the confirmation.
		_refresh()
		_resolve_empty_player_possession()


func _on_hard_foul_toggle_requested() -> void:
	var armed := game.get_armed_hard_foul()
	var success := game.arm_hard_foul(null) if armed != null else game.arm_hard_foul(
		game.get_armable_hard_foul_player(),
	)
	if success:
		# No ticker line here (Q5): the button flipping to
		# "Disarm Hard Foul" is the confirmation.
		_refresh()


func _show_possession(quarter: int, quarter_possession_number: int, _side: int) -> void:
	if not _playback_locked:
		%HomeTimeouts.remaining = game.timeouts_remaining()
	%AwayTimeouts.remaining = game.opponent_timeouts_remaining()
	if game.is_final and not _playback_locked:
		_possession.text = "FINAL"
		_pips.visible = false
		return
	_possession.text = game.period_label_for(quarter)
	var total := game.possessions_in_period(quarter)
	_pips.set_possessions(
		PossessionPips.remaining_possessions(quarter_possession_number, total), total,
	)
	_pips.visible = true


func _side_name(side: int) -> String:
	return "Away" if side == GameState.Side.OPPONENT else "Home"


func _starter_label(player: Player, side: int = GameState.Side.PLAYER) -> String:
	var label := super._starter_label(player, side)
	if side == GameState.Side.OPPONENT and label.begins_with("Opponent "):
		return "Away " + label.trim_prefix("Opponent ")
	return label


## Clipboard picker label: exactly "First Last, jersey number, position"
## (e.g. "Morgan Carter 12 PG"). The jersey lives on the court marker,
## not on the player, so it comes from the marker when one exists.
func _picker_label(player: Player) -> String:
	if player == null:
		return ""
	var marker := _court_player(player, GameState.Side.PLAYER)
	var position: String = Player.Position.keys()[player.position]
	if marker == null:
		return "%s %s" % [player.display_name, position]
	return "%s %d %s" % [player.display_name, marker.jersey_number, position]


func _update_score(player_score: int, opponent_score: int) -> void:
	(_score as LedScore).set_score(player_score)
	_away_score.set_score(opponent_score)


func _show_final_result() -> void:
	if game.player_score == game.opponent_score:
		_result_title.text = "Tie game"
	elif game.overtime_number > 0:
		if game.player_score > game.opponent_score:
			_result_title.text = "Home wins in OT%d" % game.overtime_number
		else:
			_result_title.text = "Away wins in OT%d" % game.overtime_number
	else:
		_result_title.text = "Home wins" if game.player_score > game.opponent_score else "Away wins"
	if campaign_mode:
		# The results screen owns focus in campaign mode.
		return
	_restart.grab_focus()


## End-of-match results screen (#165). Built once, after the result is
## recorded so the record and deck state include this game.
func _show_results_view() -> void:
	if _results_shown or campaign == null or _results_view == null:
		return
	_results_shown = true
	if campaign_match_kind != "bracket" and game.player_score < game.opponent_score:
		_results_view.show_lead_in(campaign, game, campaign_match_kind)
	elif campaign_match_kind == "bracket" and game.player_score > game.opponent_score \
			and not campaign.champion:
		_results_view.show_tournament_win(campaign, game)
	elif game.player_score > game.opponent_score and not campaign.champion:
		_results_view.show_win(campaign, game)
	elif campaign.champion:
		_results_view.show_champion(campaign, game)
	else:
		_results_view.show_loss(campaign, game)
	if _pending_save_error >= 0:
		_results_view.show_save_error(_pending_save_error)
		_pending_save_error = -1


func _on_results_continue() -> void:
	if campaign_match_kind == "bracket" and game.player_score > game.opponent_score \
			and not campaign.champion:
		continue_to_next_tournament_game.emit()
	else:
		return_to_bracket.emit()


## Standalone finals use the same dark treatment as campaign results.
func _style_result_panel() -> void:
	var panel := %ResultPanel as PanelContainer
	panel.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_box(24.0, 18.0))
	%ResultDimmer.color = PlaybookTheme.BACKDROP
	var tunnel := ArenaBackdrop.new()
	tunnel.backdrop_scene = ArenaBackdrop.Scene.RESULTS_TUNNEL
	tunnel.show_behind_parent = true
	%ResultDimmer.add_child(tunnel)
	_result_title.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	for button: Button in [_restart, %ReturnToBracket]:
		button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
		PlaybookTheme.style_dark_modal_button(button, true)

func _bind_replay_rosters() -> void:
	super._bind_replay_rosters()
	_bind_drafted_appearances()
	var away := Appearances.new()
	var players_at_markers: Dictionary[CourtPlayer, Player] = {}
	for player: Player in game.opponent_roster:
		var marker := _court_player(player, GameState.Side.OPPONENT)
		if marker != null:
			players_at_markers[marker] = player

	var slots := Player.Position.keys()
	for slot: int in slots.size():
		var marker := _court.get_player(slots[slot], CourtPlayer.Team.AWAY)
		var appearance_index: int = AWAY_APPEARANCE_ORDER[slot]
		var player := players_at_markers.get(marker) as Player
		if opponent_appearance_seed is int and player != null:
			_apply_opponent_appearance(away, appearance_index, player)
		_add_player_art(marker, away, appearance_index)


func _bind_drafted_appearances() -> void:
	if drafted_appearances.is_empty():
		return
	var appearance := Appearances.new()
	for player: Player in game.roster:
		var profile: Dictionary = drafted_appearances.get(String(player.id), {})
		var marker := _court_player(player, GameState.Side.PLAYER)
		if profile.is_empty() or marker == null:
			continue
		var index := int(player.position)
		appearance.reset(index)
		for field: String in profile:
			appearance.set_id(index, field, profile[field])
		_add_player_art(marker, appearance, index)


func _apply_opponent_appearance(away: Appearances, appearance_index: int, player: Player) -> void:
	# Authored players can also use their saved resource path if they have no explicit ID.
	# Anonymous in-memory players keep the slot's default look instead of using an unstable ID.
	var player_id := String(player.id)
	if player_id.is_empty():
		if player.resource_path.is_empty():
			return
		player_id = "resource:" + player.resource_path

	var profile := OpponentAppearanceGenerator.generate(
		int(opponent_appearance_seed), AlphaMatch.OPPONENT_TEAM_ID, player_id, away.catalog,
	)
	for field: String in profile:
		away.set_id(appearance_index, field, profile[field])


func _add_player_art(marker: CourtPlayer, appearances: Appearances, index: int) -> void:
	marker.ball_offset = _hand_offset(marker, HELD_BALL_OFFSET)
	_arena.add_player(marker, appearances, index)


func _on_art_beat_started(beat: Timeline.Beat) -> void:
	_clear_shooter()
	if beat.action == Action.SHOT:
		var marker := _replay_markers.get(beat.actor) as CourtPlayer
		_shooter = _arena.players.get(marker)
		if _shooter != null:
			_shooter.shooting = true
			if _playing_event.play.is_heat_check:
				_shooter.has_heat_aura = false
			if _court.ball.handler == marker:
				_court.ball.raise_for_shot(_hand_offset(marker, SHOT_BALL_OFFSET))


func _on_art_shot_landed(_shot: Timeline.Beat) -> void:
	_update_heat_aura(_playing_event.shooter, _playing_event.side)
	_clear_shooter()


func _refresh_heat_auras() -> void:
	for player: Player in game.roster:
		_update_heat_aura(player, GameState.Side.PLAYER)
	for player: Player in game.opponent_roster:
		_update_heat_aura(player, GameState.Side.OPPONENT)


func _update_heat_aura(player: Player, side: int) -> void:
	if player == null:
		return
	var art := _arena.players.get(_court_player(player, side)) as PlayerArt
	if art != null:
		art.has_heat_aura = game.has_full_heat(player, side)


func _hand_offset(marker: CourtPlayer, offset: Vector2) -> Vector2:
	return Vector2(offset.x, -offset.y if marker.team == CourtPlayer.Team.HOME else offset.y)


func _clear_shooter() -> void:
	if _shooter != null:
		_shooter.shooting = false
		_shooter = null
