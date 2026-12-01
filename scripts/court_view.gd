class_name CourtView
extends Node2D

signal sequence_completed(play_id: StringName)
signal beat_started(beat: Timeline.Beat)
signal shot_landed(beat: Timeline.Beat)

const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action
const Primitive := PlayAnimationStep.Primitive

const HOOP := Vector2(390.0, 95.0)
const DRIVE_FINISH := Vector2(420.0, 145.0)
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


func play_replay(
	beats: Array[Timeline.Beat], play_id: StringName, markers: Dictionary[StringName, CourtPlayer],
	play: Play, defender: CourtPlayer,
) -> void:
	_begin_sequence(play_id)
	for index in range(beats.size()):
		var beat := beats[index]
		var actor := markers.get(beat.actor) as CourtPlayer
		if index == 0:
			_begin_replay_beat(beat, actor)
		else:
			_sequence_tween.tween_callback(_begin_replay_beat.bind(beat, actor))
		match beat.action:
			Action.DRIBBLE, Action.SCREEN, Action.ROLL:
				_append_screen_route(beat, play_id, actor, markers.get(beats[0].actor))
			Action.PASS:
				var receiver := markers.get(beat.receiver) as CourtPlayer
				if receiver == null:
					_append_transfer(null, beat.duration)
				else:
					_append_ball_flight(receiver, beat.duration)
			Action.SHOT:
				_append_shot(beat, actor, defender, play)
			Action.REBOUND:
				_append_rebound(actor, beat.duration)
			Action.HANDOFF:
				# Both teams attack the displayed basket and swap spots when possession changes.
				_offense_team = CourtPlayer.Team.AWAY if beat.team == Timeline.Team.AWAY else CourtPlayer.Team.HOME
				_append_formation(beat.duration)
				if not beat.retains_holder:
					_append_transfer(actor, 0.30)
			Action.TURNOVER:
				_append_transfer(actor, beat.duration)
			Action.RESET:
				_append_formation(beat.duration)
			_:
				_sequence_tween.tween_interval(beat.duration)


func _begin_replay_beat(beat: Timeline.Beat, actor: CourtPlayer) -> void:
	match beat.action:
		Action.DRIBBLE, Action.PASS, Action.CATCH, Action.SHOT, Action.RESET:
			if actor != null:
				ball.attach_to(actor)
			elif ball.handler != null:
				ball.begin_flight(self)
		Action.BUZZER:
			ball.begin_flight(self)
	beat_started.emit(beat)


func _append_screen_route(
	beat: Timeline.Beat, play_id: StringName, actor: CourtPlayer, handler: CourtPlayer,
) -> void:
	var sequence := _named_sequence(play_id)
	if sequence == null:
		_sequence_tween.tween_interval(beat.duration)
		return
	for step in sequence.steps:
		var mover: CourtPlayer
		match beat.action:
			Action.DRIBBLE:
				if step.primitive == Primitive.CUT:
					mover = actor
			Action.SCREEN:
				if step.primitive == Primitive.SCREEN:
					mover = actor
			Action.ROLL:
				if step.primitive == Primitive.DRIVE:
					mover = handler
				elif step.primitive == Primitive.ROLL:
					mover = actor
		if mover != null:
			_sequence_tween.tween_property(mover, "position", step.destination, step.duration)
			if step.primitive in [Primitive.CUT, Primitive.DRIVE]:
				_sequence_tween.parallel().tween_method(_bounce_dribble, 0.0, 1.0, step.duration)


func _bounce_dribble(progress: float) -> void:
	if ball.handler != null:
		ball.position = ball.handler.ball_offset + Vector2.DOWN * sin(progress * PI) * 15.0


func _append_rebound(actor: CourtPlayer, duration: float) -> void:
	if actor == null:
		_sequence_tween.tween_interval(duration)
		return
	var catch_position := to_local(ball.global_position) - actor.ball_offset
	_sequence_tween.tween_property(actor, "position", catch_position, duration * 0.55)
	_sequence_tween.tween_callback(ball.attach_to.bind(actor))
	_sequence_tween.tween_interval(duration * 0.45)


func _append_transfer(actor: CourtPlayer, duration: float) -> void:
	if actor == null:
		_sequence_tween.tween_callback(ball.begin_flight.bind(self))
		_sequence_tween.tween_interval(duration)
	else:
		_append_pass(actor, duration)


func _append_formation(duration: float) -> void:
	# The interval makes the new formation readable even if all players are already spaced.
	_sequence_tween.tween_interval(duration)
	for player in _starting_positions:
		var destination := _formation_position(player)
		if player.position != destination:
			_sequence_tween.parallel().tween_property(player, "position", destination, duration)


func _formation_position(player: CourtPlayer) -> Vector2:
	if _offense_team == CourtPlayer.Team.HOME:
		return _starting_positions[player]
	var slot := StringName(String(player.name).trim_prefix("Away"))
	var other_team := CourtPlayer.Team.AWAY if player.team == CourtPlayer.Team.HOME else CourtPlayer.Team.HOME
	return _starting_positions.get(get_player(slot, other_team), _starting_positions[player])


func _append_shot(
	beat: Timeline.Beat, shooter: CourtPlayer, defender: CourtPlayer, play: Play,
) -> void:
	var preparation := beat.duration * (0.35 / 0.85)
	if shooter != null and play != null and &"drive" in play.tags:
		_sequence_tween.tween_property(shooter, "position", DRIVE_FINISH, preparation)
	else:
		_sequence_tween.tween_interval(preparation)
	if shooter != null and defender != null:
		# Step toward the resolved shooter without covering either player marker.
		_sequence_tween.parallel().tween_method(_advance_contest.bind(defender, shooter, defender.position),
			0.0, 1.0, 0.18)

	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_method(ball.advance_shot.bind(to_global(beat.landing)),
		0.0, 1.0, beat.duration - preparation)
	if beat.shot_result == Timeline.ShotResult.MISS:
		_sequence_tween.tween_property(ball, "global_position", to_global(MISSED_SHOT_BOUNCE), 0.18)
	_sequence_tween.tween_callback(shot_landed.emit.bind(beat))
	_sequence_tween.tween_interval(0.55)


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
	return play_sequence(_named_sequence(play.id), role_bindings)


func _named_sequence(play_id: StringName) -> PlayAnimationSequence:
	for sequence in catalog_sequences:
		if sequence != null and sequence.play_id == play_id:
			return sequence
	return null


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
			_sequence_tween.tween_property(actor, "position", step.destination, step.duration)
	return true


func _begin_sequence(play_id: StringName) -> void:
	_sequence_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sequence_tween.finished.connect(_finish_sequence.bind(play_id))


func _append_pass(receiver: CourtPlayer, duration: float) -> void:
	_append_ball_flight(receiver, duration)
	_sequence_tween.tween_callback(ball.attach_to.bind(receiver))


func _append_ball_flight(receiver: CourtPlayer, duration: float) -> void:
	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_method(ball.advance_pass.bind(receiver), 0.0, 1.0, duration)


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
