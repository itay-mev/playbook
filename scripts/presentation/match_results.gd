class_name MatchResultsView
extends Control
## End-of-match results screen (#165).
##
## Win: Add Cards to Deck — three cards, pick one, it flies into the deck
## (pack opening itself is DEFERRED per Q15: face-up pick, no sealed-pack
## animation), then Continue. Deck full: replace a card or skip
## the reward (Q17); every reward is always skippable.
## Lose: run summary — record, top scorer, best play, numbers only (Q16) —
## plus "Run it back". Champion: the same summary, no reward (there is no
## next game to carry a new play into).
##
## One card language (cream paper, thick ink outline), Deep Ember primary,
## motion 150-250ms, click-only, opaque paper card over a dimmed arena
## backdrop. The match arena stays visible behind the dim.

# Look: colors, fonts, and construction live in PlaybookTheme (scripts/theme.gd).

signal continue_to_bracket
signal run_it_back

const FLY_DURATION := 0.2
const FADE_DURATION := 0.2
enum RewardLayout { NONE, OFFER, REPLACE, RESOLVED }

const REWARD_SIZE := Vector2(888, 412)
const REPLACE_SIZE := Vector2(888, 498)
const RESOLVED_SIZE := Vector2(694, 290)

var _campaign: CampaignRun
var _candidates: Array[Play] = []
var _picked: Play
var _picked_card: PanelContainer
var _resolved := false
var _replace_target := ""
var _uses_reward_checkpoint := false
var _reward_layout := RewardLayout.NONE

var _modal: PanelContainer
var _backdrop: ColorRect
var _frame: VBoxContainer
var _status: Label
var _cards_row: HBoxContainer
var _reward_help: Label
var _selected_offer: VBoxContainer
var _resolution: PanelContainer
var _resolution_body: VBoxContainer
var _reward_error: Label
var _deck_pile: PanelContainer
var _deck_pile_label: Label
var _replace_section: VBoxContainer
var _replace_rows: VBoxContainer
var _skip_button: Button
var _continue_button: Button
var _run_it_back_button: Button
var _fade_tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.name = "ResultsBackdrop"
	backdrop.color = PlaybookTheme.BACKDROP
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	add_child(backdrop)
	_backdrop = backdrop
	_modal = PanelContainer.new()
	_modal.name = "ResultsModal"
	_modal.add_theme_stylebox_override("panel", _paper_box())
	add_child(_modal)
	var scroll := ScrollContainer.new()
	scroll.name = "ResultsScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_modal.add_child(scroll)
	_frame = VBoxContainer.new()
	_frame.name = "ResultsFrame"
	_frame.add_theme_constant_override("separation", 10)
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_frame)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	hide()


func show_win(campaign: CampaignRun, game: GameState) -> void:
	_show_win(campaign, game.player_score, game.opponent_score, game.overtime_number)


func show_saved_win(campaign: CampaignRun) -> void:
	var result := campaign.pending_lead_in_reward()
	_show_win(campaign, int(result.player_score), int(result.opponent_score), int(result.overtime))


func _show_win(campaign: CampaignRun, player_score: int, opponent_score: int, overtime: int) -> void:
	_campaign = campaign
	_uses_reward_checkpoint = campaign.has_pending_lead_in_reward()
	_picked = null
	_picked_card = null
	_resolved = false
	_replace_target = ""
	_candidates = []
	var rng := RandomNumberGenerator.new()
	rng.seed = campaign.reward_seed(maxi(campaign.current_round - 1, 0))
	_candidates = campaign.reward_candidates(rng)
	_clear_frame()
	_reward_layout = RewardLayout.OFFER
	_modal.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_box(24.0, 18.0))
	_add_reward_header(player_score, opponent_score, overtime)
	_reward_help = _add_label(_frame, "RewardSubtitle", "Choose one play to add.",
		PlaybookTheme.FONT_BODY, PlaybookTheme.ARENA_MUTED)
	_cards_row = HBoxContainer.new()
	_cards_row.name = "RewardCards"
	_cards_row.add_theme_constant_override("separation", 12)
	_frame.add_child(_cards_row)
	for play: Play in _candidates:
		var card := _make_reward_card(play)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards_row.add_child(card)
	_replace_section = _build_replace_section()
	_replace_section.hide()
	_frame.add_child(_replace_section)
	_resolution = PanelContainer.new()
	_resolution.name = "SavedReward"
	_resolution.add_theme_stylebox_override("panel", PlaybookTheme.dark_modal_tile_box(16.0, 10.0))
	_resolution_body = VBoxContainer.new()
	_resolution.add_child(_resolution_body)
	_resolution.hide()
	_frame.add_child(_resolution)
	_reward_error = _add_label(_frame, "RewardSaveError", "", PlaybookTheme.FONT_META, PlaybookTheme.WARNING)
	_reward_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_error.hide()
	_status = _add_label(_frame, "Status", "", PlaybookTheme.FONT_META, PlaybookTheme.WARNING)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.hide()
	var footer_space := Control.new()
	footer_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.add_child(footer_space)
	_build_reward_footer()
	_present()
	_skip_button.grab_focus()


func _add_reward_header(player_score: int, opponent_score: int, overtime: int) -> void:
	var header := HBoxContainer.new()
	_frame.add_child(header)
	var title := _add_label(header, "ResultsTitle", "Add Cards to Deck", 38, PlaybookTheme.TEXT_ON_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var win := "WIN" if overtime <= 0 else "WIN OT%d" % overtime
	_add_label(header, "WinLabel", win, PlaybookTheme.FONT_BUTTON, PlaybookTheme.TEXT_ON_DARK)
	_add_label(header, "FinalScore", "%d – %d" % [player_score, opponent_score],
		PlaybookTheme.FONT_HEADING, PlaybookTheme.TEXT_ON_DARK)
	var rule := ColorRect.new()
	rule.name = "ResultsRule"
	rule.color = PlaybookTheme.PANEL_EDGE
	rule.custom_minimum_size.y = 1.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(rule)


func _build_reward_footer() -> void:
	var deck_row := HBoxContainer.new()
	deck_row.name = "DeckRow"
	deck_row.add_theme_constant_override("separation", 12)
	_frame.add_child(deck_row)
	_deck_pile = PanelContainer.new()
	_deck_pile.name = "DeckPile"
	_deck_pile.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	deck_row.add_child(_deck_pile)
	_deck_pile_label = _add_label(_deck_pile, "DeckPileLabel", _deck_count_text(),
		PlaybookTheme.FONT_BODY, PlaybookTheme.ARENA_MUTED)
	_deck_pile_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_row.add_child(space)
	_skip_button = _reward_button("Skip reward")
	_skip_button.name = "SkipReward"
	_skip_button.pressed.connect(_on_skip)
	deck_row.add_child(_skip_button)
	_continue_button = _reward_button("Continue", true)
	_continue_button.name = "ContinueToBracket"
	_continue_button.pressed.connect(func() -> void: continue_to_bracket.emit())
	_continue_button.hide()
	deck_row.add_child(_continue_button)


func _deck_count_text() -> String:
	return "Deck %d / %d" % [_campaign.deck_size(), CampaignRun.MAX_DECK_SIZE]


func _reward_button(text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 42)
	button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_PRIMARY_BUTTON)
	PlaybookTheme.style_dark_modal_button(button, primary)
	return button


func show_loss(campaign: CampaignRun, game: GameState) -> void:
	_show_summary(campaign, game, "RUN OVER", false)


func show_tournament_win(campaign: CampaignRun, game: GameState) -> void:
	_campaign = campaign
	_resolved = true
	_clear_frame()
	_add_header("YOU WIN" if game.overtime_number <= 0 else "YOU WIN IN OT%d" % game.overtime_number,
		game.player_score, game.opponent_score)
	var actions := HBoxContainer.new()
	actions.name = "SummaryActions"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_frame.add_child(actions)
	_continue_button = _accent_button("Continue to Next Game")
	_continue_button.name = "ContinueToBracket"
	_continue_button.pressed.connect(func() -> void: continue_to_bracket.emit())
	actions.add_child(_continue_button)
	_status = _add_label(_frame, "Status", "", PlaybookTheme.FONT_META, PlaybookTheme.PAPER_MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.hide()
	_present()
	_continue_button.grab_focus()


func show_lead_in(campaign: CampaignRun, game: GameState, match_kind: String) -> void:
	_show_summary(campaign, game, "%s LEAD-IN COMPLETE" % match_kind.to_upper(), false, true)


func show_champion(campaign: CampaignRun, game: GameState) -> void:
	_show_summary(campaign, game, "CHAMPIONS", true)


func show_save_error(error_code: int) -> void:
	if _status == null:
		return
	var label := _reward_error if _reward_layout != RewardLayout.NONE else _status
	label.text = "Checkpoint save failed (error %d). Continue retries the save." % error_code
	label.show()


func focus_primary() -> void:
	if _continue_button != null and _continue_button.visible:
		_continue_button.grab_focus()
	elif _run_it_back_button != null and _run_it_back_button.visible:
		_run_it_back_button.grab_focus()
	elif _skip_button != null and _skip_button.visible:
		_skip_button.grab_focus()


func _show_summary(campaign: CampaignRun, game: GameState, title: String, is_champion: bool,
		is_lead_in := false) -> void:
	_campaign = campaign
	_resolved = true
	_clear_frame()
	_add_header(title, game.player_score, game.opponent_score)
	var champion_copy := "Champions — three acts complete." if campaign.orchestrated_campaign \
		else "Champions — four wins, run complete."
	var subtitle := champion_copy if is_champion else (
		"Lead-in complete. Continue to the next game." if is_lead_in else "Eliminated — the run ends here."
	)
	_add_label(_frame, "SummarySubtitle", subtitle,
		PlaybookTheme.FONT_BODY, PlaybookTheme.INK)
	var record := campaign.record()
	_add_summary_row("Record", "%d–%d" % [int(record.wins), int(record.losses)])
	var players := game.roster.duplicate()
	players.append_array(game.get_bench_roster())
	var scorer := game.top_scorer(players)
	if scorer.is_empty():
		_add_summary_row("Top scorer", "—")
	else:
		var scorer_player: Player = scorer.player
		_add_summary_row("Top scorer", "%s · %d PTS" % [scorer_player.display_name, int(scorer.points)])
	var best := game.best_play()
	if best.is_empty():
		_add_summary_row("Best play", "—")
	else:
		var best_play: Play = best.play
		_add_summary_row("Best play", "%s · %d PTS" % [best_play.display_name, int(best.points)])
	var actions := HBoxContainer.new()
	actions.name = "SummaryActions"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	_frame.add_child(actions)
	if is_lead_in:
		_continue_button = _accent_button("Continue to Next Game")
		_continue_button.name = "ContinueToNextGame"
		_continue_button.pressed.connect(func() -> void: continue_to_bracket.emit())
		actions.add_child(_continue_button)
	else:
		_run_it_back_button = _accent_button("Run it back")
		_run_it_back_button.name = "RunItBack"
		_run_it_back_button.pressed.connect(func() -> void: run_it_back.emit())
		actions.add_child(_run_it_back_button)
		var view_bracket := _secondary_button("View Bracket")
		view_bracket.name = "ViewBracket"
		view_bracket.pressed.connect(func() -> void: continue_to_bracket.emit())
		actions.add_child(view_bracket)
	_status = _add_label(_frame, "Status", "", PlaybookTheme.FONT_META, PlaybookTheme.PAPER_MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.hide()
	_present()
	if _continue_button != null:
		_continue_button.grab_focus()
	elif _run_it_back_button != null:
		_run_it_back_button.grab_focus()


func _add_header(title: String, player_score: int, opponent_score: int) -> void:
	var heading := _add_label(_frame, "ResultsTitle", title, PlaybookTheme.FONT_TITLE, PlaybookTheme.INK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var accent := ColorRect.new()
	accent.name = "ResultsRule"
	accent.color = PlaybookTheme.ACCENT
	accent.custom_minimum_size.y = PlaybookTheme.OUTLINE_THICK
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(accent)
	var score := _add_label(_frame, "FinalScore",
		"%d – %d" % [player_score, opponent_score],
		PlaybookTheme.FONT_TITLE, PlaybookTheme.INK)
	PlaybookTheme.apply_scoreboard_font(score)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _add_summary_row(label_text: String, value_text: String) -> void:
	var row := HBoxContainer.new()
	row.name = "SummaryRow"
	row.add_theme_constant_override("separation", 12)
	_frame.add_child(row)
	var label := Label.new()
	label.name = "SummaryLabel"
	label.text = label_text
	label.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	label.add_theme_color_override("font_color", PlaybookTheme.PAPER_MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := Label.new()
	value.name = "SummaryValue"
	value.text = value_text
	value.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BODY)
	value.add_theme_color_override("font_color", PlaybookTheme.INK)
	row.add_child(value)


func _build_replace_section() -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "ReplaceSection"
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	section.add_child(columns)
	_selected_offer = VBoxContainer.new()
	_selected_offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selected_offer.size_flags_stretch_ratio = 0.55
	columns.add_child(_selected_offer)
	_add_label(_selected_offer, "SelectedPlay", "Selected play", PlaybookTheme.FONT_BODY, PlaybookTheme.ARENA_MUTED)
	var replacements := VBoxContainer.new()
	replacements.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(replacements)
	var header := _add_label(replacements, "ReplaceHeader", "Deck full · Choose a play to replace",
		PlaybookTheme.FONT_BODY, PlaybookTheme.TEXT_ON_DARK)
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.name = "ReplaceScroll"
	scroll.custom_minimum_size.y = 245.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	replacements.add_child(scroll)
	_replace_rows = VBoxContainer.new()
	_replace_rows.name = "ReplaceRows"
	_replace_rows.add_theme_constant_override("separation", 6)
	_replace_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_replace_rows)
	var scroll_bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = PlaybookTheme.ARENA_LINE
	track.content_margin_left = 5.0
	var thumb := track.duplicate() as StyleBoxFlat
	thumb.bg_color = PlaybookTheme.PANEL_EDGE
	scroll_bar.add_theme_stylebox_override("scroll", track)
	for style: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		scroll_bar.add_theme_stylebox_override(style, thumb)
	return section

func _make_reward_card(play: Play) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "RewardCard"
	card.custom_minimum_size.y = 198.0
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("panel", _card_box())
	var body := VBoxContainer.new()
	body.name = "RewardCardBody"
	body.add_theme_constant_override("separation", 6)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	var card_name := _add_label(body, "RewardCardName", play.display_name,
		PlaybookTheme.FONT_HEADING, PlaybookTheme.TEXT_ON_DARK)
	card_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_label(body, "RewardCardMeta", _reward_meta(play), PlaybookTheme.FONT_BUTTON, PlaybookTheme.ARENA_MUTED)
	if play.is_heat_check:
		_add_label(body, "RewardCardTag", "HEAT CHECK", PlaybookTheme.FONT_CAPTION, PlaybookTheme.HEAT)
	elif _campaign.deck_play_paths().has(play.resource_path):
		_add_label(body, "RewardCardTag", "2ND COPY", PlaybookTheme.FONT_CAPTION, PlaybookTheme.ARENA_MUTED)
	var divider := ColorRect.new()
	divider.color = PlaybookTheme.ARENA_LINE
	divider.custom_minimum_size.y = 1.0
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(divider)
	var effect := _add_label(body, "RewardCardEffect", play.description if not play.description.is_empty() else "—",
		PlaybookTheme.FONT_BUTTON, PlaybookTheme.TEXT_ON_DARK)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.mouse_entered.connect(func() -> void: _hover_card(card, true))
	card.mouse_exited.connect(func() -> void: _hover_card(card, false))
	card.gui_input.connect(_on_card_input.bind(card, play))
	return card


func _reward_meta(play: Play) -> String:
	return "%d %s · %d %s" % [play.call_cost, "CALL" if play.call_cost == 1 else "CALLS",
		play.points, "PT" if play.points == 1 else "PTS"]


func _make_replace_row(play: Play, path: String) -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "ReplaceRow"
	row.custom_minimum_size.y = 43.0
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_theme_stylebox_override("panel", _row_box())
	var body := HBoxContainer.new()
	body.name = "ReplaceRowBody"
	body.add_theme_constant_override("separation", 8)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(body)
	var row_name := _add_label(body, "ReplaceRowName", play.display_name,
		PlaybookTheme.FONT_PRIMARY_BUTTON, PlaybookTheme.TEXT_ON_DARK)
	row_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_add_label(body, "ReplaceRowMeta", _reward_meta(play), PlaybookTheme.FONT_META, PlaybookTheme.ARENA_MUTED)
	row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", _row_hover_box()))
	row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", _row_box()))
	row.gui_input.connect(_on_replace_row_input.bind(path))
	return row

func _on_card_input(event: InputEvent, card: PanelContainer, play: Play) -> void:
	if _resolved or _picked != null:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			_on_pick(card, play)


func _on_pick(card: PanelContainer, play: Play) -> void:
	_picked = play
	_picked_card = card
	card.add_theme_stylebox_override("panel", _card_picked_box())
	for child: Node in _cards_row.get_children():
		if child is PanelContainer and child != card:
			(child as PanelContainer).modulate.a = 0.45
	if _campaign.is_deck_full():
		_show_replace_step()
		return
	_fly_card_to_deck(card)


func _show_replace_step() -> void:
	_reward_layout = RewardLayout.REPLACE
	_reward_help.hide()
	if _picked_card.get_parent() != _selected_offer:
		_picked_card.reparent(_selected_offer, false)
		_picked_card.custom_minimum_size.y = 245.0
		for path: String in _campaign.deck_play_paths():
			var play := load(path) as Play
			if play != null:
				_replace_rows.add_child(_make_replace_row(play, path))
	_cards_row.hide()
	_replace_section.show()
	_fit_to_viewport()
	_skip_button.grab_focus()

func _on_replace_row_input(event: InputEvent, path: String) -> void:
	if _resolved or _picked == null or _skip_button.disabled:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			_replace_target = path
			_fly_card_to_deck(_picked_card)


func _fly_card_to_deck(card: PanelContainer) -> void:
	if card == null or _picked == null:
		return
	_skip_button.disabled = true
	var ghost := _make_reward_card(_picked)
	ghost.name = "RewardGhost"
	ghost.z_index = 10
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ghost)
	var card_rect := card.get_global_rect()
	var to_local := get_global_transform_with_canvas().affine_inverse()
	ghost.position = to_local * card_rect.position
	ghost.size = card.size
	ghost.pivot_offset = ghost.size * 0.5
	card.modulate.a = 0.25
	var target: Vector2 = to_local * _deck_pile.get_global_rect().get_center() - ghost.size * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ghost, "position", target, FLY_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "scale", Vector2(0.4, 0.4), FLY_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "modulate:a", 0.0, FLY_DURATION)
	tween.chain().tween_callback(_on_fly_finished.bind(ghost))


func _on_fly_finished(ghost: PanelContainer) -> void:
	ghost.queue_free()
	_commit_reward()


func _commit_reward() -> void:
	var error: Error
	if _uses_reward_checkpoint:
		error = _campaign.resolve_lead_in_reward(_picked, _replace_target)
	elif not _replace_target.is_empty():
		error = _campaign.replace_reward_play(_picked, _replace_target)
	else:
		error = _campaign.add_reward_play(_picked)
	_skip_button.disabled = false
	if error == OK:
		_finish_reward()
		return
	_picked_card.modulate.a = 1.0
	if not _replace_target.is_empty():
		_replace_target = ""
		_show_replace_step()
	else:
		_picked_card.add_theme_stylebox_override("panel", _card_box())
		_picked = null
		_picked_card = null
		for child: PanelContainer in _cards_row.get_children():
			child.modulate.a = 1.0
	_show_reward_save_error(error)


func _show_reward_save_error(error: Error) -> void:
	_reward_error.text = "Could not save the reward choice (error %d). Try again." % error
	_reward_error.show()


func _finish_reward() -> void:
	_resolve_reward("%s added" % _picked.display_name, _reward_meta(_picked))


func _on_skip() -> void:
	if _resolved or _skip_button.disabled:
		return
	if _uses_reward_checkpoint:
		var saved := _campaign.resolve_lead_in_reward()
		if saved != OK:
			_show_reward_save_error(saved)
			return
	_resolve_reward("Reward skipped", "Your deck is unchanged.")


func _resolve_reward(title: String, detail: String) -> void:
	_resolved = true
	_reward_layout = RewardLayout.RESOLVED
	_reward_help.hide()
	_cards_row.hide()
	_replace_section.hide()
	_reward_error.hide()
	_status.reparent(_resolution_body, false)
	_status.text = title
	_status.add_theme_font_size_override("font_size", PlaybookTheme.FONT_TITLE)
	_status.add_theme_color_override("font_color", PlaybookTheme.TEXT_ON_DARK)
	_status.show()
	_add_label(_resolution_body, "RewardConfirmationDetails", detail, PlaybookTheme.FONT_META, PlaybookTheme.ARENA_MUTED)
	_resolution.show()
	_deck_pile_label.text = _deck_count_text()
	_skip_button.hide()
	_continue_button.show()
	_continue_button.grab_focus()
	_fit_to_viewport()

func _hover_card(card: PanelContainer, hovering: bool) -> void:
	if _picked != null and card == _picked_card:
		return
	card.add_theme_stylebox_override("panel", _card_hover_box() if hovering else _card_box())


func _present() -> void:
	show()
	_fit_to_viewport()
	if _fade_tween != null and _fade_tween.is_running():
		_fade_tween.kill()
	modulate = Color(1, 1, 1, 0)
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0, FADE_DURATION)


func _clear_frame() -> void:
	_cards_row = null
	_reward_layout = RewardLayout.NONE
	_modal.add_theme_stylebox_override("panel", _paper_box())
	_reward_help = null
	_selected_offer = null
	_resolution = null
	_resolution_body = null
	_reward_error = null
	_deck_pile = null
	_deck_pile_label = null
	_replace_section = null
	_replace_rows = null
	_skip_button = null
	_continue_button = null
	_run_it_back_button = null
	_status = null
	for child: Node in _frame.get_children():
		_frame.remove_child(child)
		child.queue_free()


func _fit_to_viewport() -> void:
	if not is_inside_tree() or _modal == null:
		return
	var viewport_size := get_viewport_rect().size
	_backdrop.size = viewport_size
	var modal_size := Vector2(minf(viewport_size.x - 32.0, 780.0), minf(viewport_size.y - 40.0, 560.0))
	modal_size.x = maxf(modal_size.x, 360.0)
	modal_size.y = maxf(modal_size.y, 300.0)
	if _reward_layout != RewardLayout.NONE:
		var target := REWARD_SIZE
		match _reward_layout:
			RewardLayout.REPLACE:
				target = REPLACE_SIZE
			RewardLayout.RESOLVED:
				target = RESOLVED_SIZE
		modal_size = target.min(viewport_size - Vector2(32.0, 32.0))
	_modal.size = modal_size
	_modal.position = (viewport_size - _modal.size) * 0.5


func _paper_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PlaybookTheme.PAPER
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_MODAL)
	box.set_content_margin_all(16.0)
	box.shadow_color = PlaybookTheme.SHADOW
	box.shadow_size = 6
	return box


func _card_box() -> StyleBoxFlat:
	return PlaybookTheme.dark_modal_tile_box(14.0, 12.0)


func _card_hover_box() -> StyleBoxFlat:
	var box := _card_box()
	box.bg_color = PlaybookTheme.ARENA_HOVER
	box.border_color = PlaybookTheme.PANEL_EDGE
	return box


func _card_picked_box() -> StyleBoxFlat:
	var box := _card_box()
	box.bg_color = PlaybookTheme.CARD_DARK.lerp(PlaybookTheme.ACCENT, 0.09)
	box.border_color = PlaybookTheme.ACCENT
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	return box


func _row_box() -> StyleBoxFlat:
	return PlaybookTheme.dark_modal_tile_box(12.0, 6.0)


func _row_hover_box() -> StyleBoxFlat:
	var box := _row_box()
	box.bg_color = PlaybookTheme.ARENA_HOVER
	box.border_color = PlaybookTheme.PANEL_EDGE
	return box

func _accent_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, Color.WHITE)
	button.add_theme_stylebox_override("normal", _accent_box(PlaybookTheme.ACCENT))
	button.add_theme_stylebox_override("hover", _accent_box(PlaybookTheme.ACCENT_HOVER))
	button.add_theme_stylebox_override("pressed", _accent_box(PlaybookTheme.ACCENT.darkened(0.11)))
	return button


func _secondary_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", PlaybookTheme.FONT_BUTTON)
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(key, PlaybookTheme.INK)
	button.add_theme_stylebox_override("normal", _paper_button_box())
	button.add_theme_stylebox_override("hover", _paper_button_hover_box())
	button.add_theme_stylebox_override("pressed", _paper_button_box(PlaybookTheme.PAPER_TILE_DEEP))
	return button


func _accent_box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_THICK)
	box.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _paper_button_box(fill: Color = PlaybookTheme.PAPER_DEEP) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = PlaybookTheme.INK
	box.set_border_width_all(PlaybookTheme.OUTLINE_MEDIUM)
	box.set_corner_radius_all(PlaybookTheme.CORNER_CARD)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _paper_button_hover_box() -> StyleBoxFlat:
	return _paper_button_box(PlaybookTheme.PAPER_TILE)


func _add_label(parent: Container, label_name: String, copy: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
