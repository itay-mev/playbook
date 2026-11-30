class_name CourtView
extends Node2D

signal sequence_completed(play_id: StringName)

@export var catalog_sequences: Array[PlayAnimationSequence] = []

@onready var ball: CourtBall = $Ball
@onready var _players: Node2D = $Players

var _sequence_tween: Tween
var _starting_positions: Dictionary[CourtPlayer, Vector2] = {}


func _ready() -> void:
	for child in _players.get_children():
		var player := child as CourtPlayer
		_starting_positions[player] = player.position
	reset_formation()


func get_player(slot: StringName) -> CourtPlayer:
	return _players.get_node_or_null(NodePath(slot)) as CourtPlayer


func is_playing() -> bool:
	return _sequence_tween != null


func reset_formation() -> void:
	for player in _starting_positions:
		player.position = _starting_positions[player]
	ball.attach_to(get_player(&"PG"))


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
	_sequence_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for step in sequence.steps:
		if step.primitive == PlayAnimationStep.Primitive.KICK:
			var receiver := role_bindings[step.receiver_role]
			_sequence_tween.tween_callback(ball.begin_pass.bind(self))
			_sequence_tween.tween_method(ball.advance_pass.bind(receiver), 0.0, 1.0, step.duration)
			_sequence_tween.tween_callback(ball.attach_to.bind(receiver))
		else:
			var actor := role_bindings[step.actor_role]
			_sequence_tween.tween_property(actor, "position", step.destination, step.duration)

	_sequence_tween.finished.connect(_finish_sequence.bind(sequence.play_id))
	return true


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
	draw_arc(Vector2(390.0, 95.0), 10.0, 0.0, TAU, 24, markings, 2.0, true)
	draw_arc(Vector2(390.0, 580.0), 64.0, PI, TAU, 32, markings, 2.0, true)
