class_name CourtView
extends Node2D

signal sequence_completed(play_id: StringName)
signal shot_ready
signal shot_landed

const HOOP := Vector2(390.0, 95.0)
const DRIVE_FINISH := Vector2(420.0, 145.0)
const POST_BLOCK := Vector2(470.0, 168.0)
const SCREEN_SPOT := Vector2(426.0, 390.0)
const TRAIL_SPOT := Vector2(390.0, 405.0)
const TRANSITION_START := Vector2(390.0, 510.0)
const MISSED_SHOT_BOUNCE := Vector2(458.0, 130.0)

@export var catalog_sequences: Array[PlayAnimationSequence] = []

@onready var ball: CourtBall = $Ball
@onready var _players: Node2D = $Players

var _sequence_tween: Tween
var _starting_positions: Dictionary[CourtPlayer, Vector2] = {}
var _offense_team := CourtPlayer.Team.HOME


func _ready() -> void:
	for child in _players.get_children():
		var player := child as CourtPlayer
		_starting_positions[player] = player.position
	reset_formation()


func get_player(slot: StringName, team: CourtPlayer.Team = CourtPlayer.Team.HOME) -> CourtPlayer:
	var prefix := "Away" if team == CourtPlayer.Team.AWAY else ""
	return _players.get_node_or_null(NodePath(prefix + String(slot))) as CourtPlayer


func is_playing() -> bool:
	return _sequence_tween != null


func reset_formation(handler: CourtPlayer = null) -> void:
	cancel_playback()
	_offense_team = handler.team if handler != null else CourtPlayer.Team.HOME
	for player in _starting_positions:
		player.position = _formation_position(player)
	ball.attach_to(handler if handler != null else get_player(&"PG"))


func cancel_playback() -> void:
	if _sequence_tween != null:
		_sequence_tween.kill()
		_sequence_tween = null


func play_reset(play_id: StringName, handler: CourtPlayer) -> void:
	_begin_sequence(play_id)
	ball.attach_to(handler)
	_append_formation()


## Both teams attack the displayed basket. Swap positional spots when the offense changes.
func play_handoff(handler: CourtPlayer, in_transition: bool = false) -> void:
	_begin_sequence(&"possession_started")
	_offense_team = handler.team
	_append_formation(handler if in_transition else null)
	if ball.handler != handler:
		_append_pass(handler, 0.30)
	_sequence_tween.tween_interval(0.18)


func play_ball_transfer(
	play_id: StringName, receiver: CourtPlayer, rebound: bool, retained: bool = false,
) -> void:
	_begin_sequence(play_id)
	if rebound:
		var catch_position := to_local(ball.global_position) - receiver.ball_offset
		_sequence_tween.tween_property(receiver, "position", catch_position, 0.30)
		_sequence_tween.tween_callback(ball.attach_to.bind(receiver))
		if retained:
			_append_formation()
	elif ball.handler != receiver:
		_append_pass(receiver, 0.30)
	_sequence_tween.tween_interval(0.30)


func play_pass(
	play_id: StringName, passer: CourtPlayer, receiver: CourtPlayer, reset: bool,
	motion: Play.Motion = Play.Motion.NONE,
) -> void:
	_begin_sequence(play_id)
	ball.attach_to(passer)
	_append_call_movement(motion, passer, receiver)
	if motion == Play.Motion.HANDOFF:
		_sequence_tween.tween_callback(ball.attach_to.bind(receiver))
	else:
		_append_pass(receiver, 0.35)
	if reset:
		_append_formation()
	_sequence_tween.tween_interval(0.30)


func _append_formation(transition_handler: CourtPlayer = null) -> void:
	# The interval makes the new formation readable even if all players are already spaced.
	_sequence_tween.tween_interval(0.35)
	for player in _starting_positions:
		var destination := _formation_position(player)
		if player == transition_handler:
			destination = TRANSITION_START
		if player.position != destination:
			_sequence_tween.parallel().tween_property(player, "position", destination, 0.35)


func _formation_position(player: CourtPlayer) -> Vector2:
	if _offense_team == CourtPlayer.Team.HOME:
		return _starting_positions[player]
	var slot := StringName(String(player.name).trim_prefix("Away"))
	var other_team := CourtPlayer.Team.AWAY if player.team == CourtPlayer.Team.HOME else CourtPlayer.Team.HOME
	return _starting_positions.get(get_player(slot, other_team), _starting_positions[player])


func play_shot(
	play: Play, shooter: CourtPlayer, passer: CourtPlayer, made: bool, defender: CourtPlayer = null,
) -> void:
	_begin_sequence(play.id)
	if passer != null:
		ball.attach_to(passer)
		_append_call_movement(play.motion, passer, shooter)
		_append_pass(shooter, 0.35)
		_sequence_tween.tween_callback(shot_ready.emit)
		_sequence_tween.tween_interval(0.35)
	else:
		ball.attach_to(shooter)
		_append_call_movement(play.motion, shooter)
	if play.motion == Play.Motion.NONE and &"drive" in play.tags:
		_append_move(shooter, DRIVE_FINISH, 0.35)
	if defender != null:
		# Step toward the resolved shooter without covering either player marker.
		if passer != null or play.motion != Play.Motion.NONE or &"drive" in play.tags:
			_sequence_tween.parallel()
		_sequence_tween.tween_method(_advance_contest.bind(defender, shooter, defender.position),
			0.0, 1.0, 0.18)

	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	var target := HOOP if made else HOOP + Vector2(22.0, -10.0)
	_sequence_tween.tween_method(ball.advance_shot.bind(to_global(target)), 0.0, 1.0, 0.50)
	if not made:
		_sequence_tween.tween_property(ball, "global_position", to_global(MISSED_SHOT_BOUNCE), 0.18)
	_sequence_tween.tween_callback(shot_landed.emit)
	_sequence_tween.tween_interval(0.55)


func _append_call_movement(
	motion: Play.Motion, handler: CourtPlayer, receiver: CourtPlayer = null,
) -> void:
	match motion:
		Play.Motion.DRIVE:
			_append_move(handler, DRIVE_FINISH, 0.35)
		Play.Motion.CORNER:
			var corner := Vector2(700, 92) if receiver.position.x >= HOOP.x else Vector2(80, 92)
			_append_move(receiver, corner, 0.42)
		Play.Motion.RUNOUT:
			_append_move(handler, Vector2(455, 302), 0.30)
			_append_move(handler, DRIVE_FINISH, 0.32)
		Play.Motion.TRAIL:
			_append_move(handler, Vector2(480, 228), 0.46)
			_sequence_tween.parallel().tween_property(receiver, "position", TRAIL_SPOT, 0.46)
		Play.Motion.HANDOFF:
			_append_move(handler, Vector2(389, 408), 0.45)
			_sequence_tween.parallel().tween_property(receiver, "position", SCREEN_SPOT, 0.45)
		Play.Motion.POP:
			_append_move(handler, Vector2(390, 414), 0.33)
			_append_move(receiver, SCREEN_SPOT, 0.38)
			_append_move(handler, Vector2(476, 310), 0.35)
			_append_move(receiver, Vector2(583, 332), 0.35)
		Play.Motion.POST_ENTRY:
			_append_move(receiver, POST_BLOCK, 0.32)
		Play.Motion.FADEAWAY:
			_append_move(handler, POST_BLOCK + Vector2(60, 35), 0.28)
		Play.Motion.REVERSE:
			_append_move(handler, Vector2(435, 110), 0.25)
			_append_move(handler, Vector2(350, 119), 0.30)
		Play.Motion.LOGO:
			_append_move(handler, Vector2(390, 520), 0.30)


func _append_move(actor: CourtPlayer, destination: Vector2, duration: float) -> void:
	_sequence_tween.tween_property(actor, "position", destination, duration)


func _advance_contest(
	progress: float, defender: CourtPlayer, shooter: CourtPlayer, start: Vector2,
) -> void:
	var direction := start.direction_to(shooter.position)
	var distance := maxf(start.distance_to(shooter.position) - CourtPlayer.MARKER_RADIUS * 2.0, 0.0)
	defender.position = start + direction * minf(distance, 28.0) * progress


## Start the configured animation for the play ID with the caller's role bindings.
func play_named(play: Play, role_bindings: Dictionary[StringName, CourtPlayer]) -> bool:
	if play == null:
		return false
	for sequence in catalog_sequences:
		if sequence != null and sequence.play_id == play.id:
			return play_sequence(sequence, role_bindings)
	return false


func play_sequence(
	sequence: PlayAnimationSequence, role_bindings: Dictionary[StringName, CourtPlayer]
) -> bool:
	if not is_node_ready() or is_playing() or not _can_play(sequence, role_bindings):
		return false

	ball.attach_to(role_bindings[sequence.initial_handler_role])
	_begin_sequence(sequence.play_id)
	for step in sequence.steps:
		if step.primitive == PlayAnimationStep.Primitive.KICK:
			_append_pass(role_bindings[step.receiver_role], step.duration)
		else:
			var actor := role_bindings[step.actor_role]
			_append_move(actor, step.destination, step.duration)
	return true


func _begin_sequence(play_id: StringName) -> void:
	_sequence_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sequence_tween.finished.connect(_finish_sequence.bind(play_id))


func _append_pass(receiver: CourtPlayer, duration: float) -> void:
	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_method(ball.advance_pass.bind(receiver), 0.0, 1.0, duration)
	_sequence_tween.tween_callback(ball.attach_to.bind(receiver))


func _can_play(
	sequence: PlayAnimationSequence, role_bindings: Dictionary[StringName, CourtPlayer]
) -> bool:
	if sequence == null or sequence.play_id.is_empty() or sequence.steps.is_empty():
		return false

	var handler_role := sequence.initial_handler_role
	var required_roles: Array[StringName] = [handler_role]
	for step in sequence.steps:
		if step == null or not is_finite(step.duration) or step.duration <= 0.0:
			return false
		if step.actor_role not in required_roles:
			required_roles.append(step.actor_role)
		match step.primitive:
			PlayAnimationStep.Primitive.KICK:
				if step.actor_role != handler_role or step.receiver_role == handler_role:
					return false
				handler_role = step.receiver_role
				if handler_role not in required_roles:
					required_roles.append(handler_role)
			PlayAnimationStep.Primitive.CUT, PlayAnimationStep.Primitive.SCREEN, \
			PlayAnimationStep.Primitive.ROLL, PlayAnimationStep.Primitive.DRIVE:
				if not step.destination.is_finite():
					return false
			_:
				return false

	var bound_players: Array[CourtPlayer] = []
	for role in required_roles:
		var player := role_bindings.get(role) as CourtPlayer
		if role.is_empty() or not is_instance_valid(player):
			return false
		if player.get_parent() != _players or player in bound_players:
			return false
		bound_players.append(player)
	return true


func _finish_sequence(play_id: StringName) -> void:
	_sequence_tween = null
	sequence_completed.emit(play_id)


func _draw() -> void:
	var floor_rect := Rect2(40.0, 40.0, 700.0, 540.0)
	var markings := Color(0.9, 0.86, 0.77)
	draw_rect(floor_rect, Color("#9c6546"))
	draw_rect(Rect2(275.0, 40.0, 230.0, 220.0), Color("#805039"))
	draw_rect(floor_rect, markings, false, 2.0)
	draw_rect(Rect2(275.0, 40.0, 230.0, 220.0), markings, false, 2.0)
	draw_arc(Vector2(390.0, 260.0), 64.0, 0.0, PI, 32, markings, 2.0, true)
	draw_arc(Vector2(390.0, 95.0), 285.0, 0.0, PI, 64, markings, 2.0, true)
	draw_line(Vector2(105.0, 40.0), Vector2(105.0, 95.0), markings, 2.0)
	draw_line(Vector2(675.0, 40.0), Vector2(675.0, 95.0), markings, 2.0)
	draw_line(Vector2(365.0, 77.0), Vector2(415.0, 77.0), markings, 3.0)
	draw_arc(HOOP, 10.0, 0.0, TAU, 24, markings, 2.0, true)
	draw_arc(Vector2(390.0, 580.0), 64.0, PI, TAU, 32, markings, 2.0, true)
