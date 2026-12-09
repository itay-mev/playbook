extends SceneTree

const Bracket := preload("res://scenes/campaign_bracket.tscn")
const Draft := preload("res://scenes/campaign_draft.tscn")
const Match := preload("res://scenes/full_court_match.tscn")

var _failed := false
var _round_selected := -1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.gui_embed_subwindows = true
	var draw_frames := DisplayServer.get_name() != "headless"
	if draw_frames:
		DirAccess.make_dir_recursive_absolute("res://build/review-screens")
	var save_directory := "user://review_%d" % Time.get_ticks_usec()
	var run := CampaignRun.new(null, 510)
	run.save_directory = save_directory
	run.begin_draft()
	for pick: int in 7:
		if run.choose_draft_candidate(0) != OK:
			_fail("Could not complete the seeded draft at pick %d" % pick)
			return
	if run.save_to_slot(0) != OK:
		_fail("Could not set up an occupied campaign slot")
		return

	var draft = Draft.instantiate()
	draft.save_directory = save_directory
	root.add_child(draft)
	await _settle()
	draft._request_new_slot(0)
	await _settle()
	if not draft._overwrite_dialog.visible:
		_fail("The occupied slot did not open its confirmation dialog")
		return
	await _capture("221-overwrite-dialog", draw_frames)
	draft._overwrite_dialog.hide()
	draft.free()

	var bracket = Bracket.instantiate()
	bracket.run = run
	root.add_child(bracket)
	await _settle()
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		root.size = size
		await _settle()
		await _capture("224-bracket-%d" % size.x, draw_frames)
	bracket._open_roster()
	if not bracket._roster_panel.is_open:
		_fail("Bracket roster did not open")
		return
	bracket._roster_panel.close_roster()
	bracket.encounter_selected.connect(func(round_index: int) -> void: _round_selected = round_index)
	bracket._continue_match()
	if _round_selected != run.current_round:
		_fail("Bracket Continue did not select the current round")
		return
	bracket.free()
	root.size = Vector2i(1152, 648)

	var match_view = Match.instantiate()
	match_view.campaign_mode = true
	match_view.campaign_coach_id = CoachCatalog.MATH_GUY
	match_view.campaign_opponent_name = "Copper State"
	root.add_child(match_view)
	await _settle()
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(960, 540)]:
		root.size = size
		await _settle()
		match_view._update_score(102, 108)
		match_view._show_possession(5, 2, GameState.Side.OPPONENT)
		match_view.get_node("%Court").attack_direction = -1.0 if size.x == 1152 else 1.0
		match_view.get_node("%Feedback").text = "Corner Three made for 3 points."
		await _settle()
		await create_timer(0.35).timeout
		await _capture("225-scoreboard-%d" % size.x, draw_frames)
	root.size = Vector2i(1152, 648)
	await _settle()
	var clipboard: Control = match_view._clipboard
	clipboard._set_open(true, false)
	await _settle()
	var tile := clipboard.get_node("%PlayTiles").get_child(0) as Button
	tile.mouse_entered.emit()
	await _settle()
	var hint := clipboard.get_node("HintBubble") as Control
	var description := (hint.get_node("HintText") as Label).text
	if not hint.visible or description.is_empty() or not root.get_visible_rect().encloses(hint.get_global_rect()):
		_fail("The clipboard description did not fit the viewport")
		return
	await _capture("221-clipboard-description", draw_frames)
	clipboard.close_drawer()
	var team_roster: RosterRecoveryOverlay = match_view._roster_recovery
	team_roster._open_modal()
	await _settle()
	await _capture("227-team-roster-reference", draw_frames)
	team_roster._close_modal()
	var lead: CourtPlayer = match_view.get_node("%Court").get_player(&"PG")
	var live_position := lead.position
	match_view._on_timeout_pressed()
	var entry: Tween = match_view._intermission_tween
	if entry == null:
		_fail("Calling a timeout did not start the huddle animation")
		return
	entry.pause()
	entry.custom_step(0.40)
	await _settle()
	if lead.position.is_equal_approx(live_position) or match_view._roster_panel.is_open or match_view._coach_can_act():
		_fail("Timeout entry did not move the players with coaching locked and the modal closed")
		return
	await _capture("227-timeout-begin", draw_frames)
	entry.custom_step(2.0)
	await _settle()
	if not match_view._roster_panel.is_open or match_view._roster_panel._title_label.text != "Timeout":
		_fail("The huddle did not open the Timeout panel")
		return
	await _capture("227-timeout", draw_frames)
	var huddle_position := lead.position
	match_view.continue_after_timeout()
	var exit: Tween = match_view._intermission_tween
	if exit == null:
		_fail("Continuing a timeout did not animate the players back")
		return
	exit.pause()
	exit.custom_step(0.40)
	await _settle()
	if lead.position.is_equal_approx(huddle_position) or match_view._roster_panel.is_open or match_view._coach_can_act():
		_fail("Timeout exit did not move the players with coaching locked and the modal closed")
		return
	await _capture("227-timeout-end", draw_frames)
	exit.custom_step(2.0)
	await _settle()
	if match_view._roster_panel.is_open or not match_view._coach_can_act():
		_fail("The timeout did not return to live play")
		return
	match_view._enter_quarter_break()
	await _settle()
	if not match_view._roster_panel.is_open:
		_fail("The quarter break did not open the substitution roster")
		return
	await _capture("227-quarter-break", draw_frames)
	match_view.continue_after_quarter_break()
	await _settle()
	if match_view._roster_panel.is_open:
		_fail("The quarter break did not return to live play")
		return
	var shot: GameState.CallOffer
	for offer: GameState.CallOffer in match_view.game.get_legal_call_offers():
		if offer.make_percentage >= 0:
			shot = offer
			break
	if shot == null:
		_fail("No shooting call was available after returning to the match")
		return
	match_view.get_node("%Feedback").text = ""
	match_view._on_play_committed(shot)
	var court := match_view.get_node("%Court") as CourtView
	for sequence: int in 12:
		if not court.is_playing():
			break
		var playback := court._sequence_tween
		playback.pause()
		playback.custom_step(5.0)
		await process_frame
	if court.is_playing() or match_view.get_node("%Feedback").text.is_empty():
		_fail("The played possession did not produce a completed live ticker result")
		return
	print("Verified draft overwrite, bracket, scoreboard, timeout, quarter break, and a played possession.")
	quit(1 if _failed else 0)


func _settle() -> void:
	for frame: int in 4:
		await process_frame


func _capture(label: String, enabled: bool) -> void:
	if not enabled:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_failed = true
		push_error("No frame rendered for " + label)
		return
	var path := "res://build/review-screens/%s.png" % label
	if image.save_png(path) != OK:
		_failed = true
		push_error("Could not save " + path)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
