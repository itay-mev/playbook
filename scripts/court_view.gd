class_name CourtView
extends Node2D

signal sequence_completed(play_id: StringName)
signal beat_started(beat: Timeline.Beat)
signal shot_landed(beat: Timeline.Beat)

const Timeline := PossessionReplayAdapter.Timeline
const Action := Timeline.Action
const Primitive := PlayAnimationStep.Primitive
const Referee := preload("res://scripts/court_referee.gd")

const HOOP := Vector2(390.0, 95.0)
const DRIVE_FINISH := Vector2(420.0, 145.0)
const POST_BLOCK := Vector2(470.0, 168.0)
const SCREEN_SPOT := Vector2(426.0, 390.0)
const TRAIL_SPOT := Vector2(390.0, 405.0)
const TRANSITION_START := Vector2(390.0, 510.0)
const MIDCOURT := Vector2(390.0, 580.0)
const CROSSING_PACES := [0.0, 0.13, -0.12, 0.10, -0.10]
const MISSED_SHOT_BOUNCE := Vector2(458.0, 130.0)
const FREE_THROW_LINE := Vector2(390.0, 190.0)
## Free-throw spots in canonical coordinates (attack end at the top, hoop at
## HOOP). The lane runs x 275..505; players line up just outside it. Three
## defenders and two offensive players take the key; the other four wait
## behind the arc.
const KEY_DEFENSE_SPOTS := [
	Vector2(255.0, 130.0), Vector2(525.0, 130.0), Vector2(525.0, 240.0),
]
const KEY_OFFENSE_SPOTS := [Vector2(255.0, 185.0), Vector2(525.0, 185.0)]
const BACKCOURT_OFFENSE_SPOTS := [Vector2(290.0, 395.0), Vector2(490.0, 395.0)]
const BACKCOURT_DEFENSE_SPOTS := [Vector2(150.0, 395.0), Vector2(630.0, 395.0)]

@export var catalog_sequences: Array[PlayAnimationSequence] = []

@onready var ball: CourtBall = $Ball
@onready var _players: Node2D = $Players

var full_court := false
var attack_direction := -1.0
var final_rebounder: CourtPlayer:
	get:
		return _final_rebounder

var _sequence_tween: Tween
var _starting_positions: Dictionary[CourtPlayer, Vector2] = {}
var _offense_team := CourtPlayer.Team.HOME
var _formation_handler: CourtPlayer
var _final_rebounder: CourtPlayer
var _rebound_origin: Vector2
var _crossing_origins: Dictionary[CourtPlayer, Vector2] = {}
var _referee_pass_origin := Vector2.ZERO
var _referee_meet_offset := Vector2.ZERO
var _free_throw_origins: Dictionary[CourtPlayer, Vector2] = {}
var _free_throw_spots: Dictionary[CourtPlayer, Vector2] = {}
var _finish_origins: Dictionary[CourtPlayer, Vector2] = {}
var _finish_targets: Dictionary[CourtPlayer, Vector2] = {}
var referee: CourtReferee


func _ready() -> void:
	referee = Referee.new()
	referee.name = "Referee"
	referee.z_index = 2
	add_child(referee)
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
	if _final_rebounder != null:
		_final_rebounder.z_index = 0
		_final_rebounder = null
	_offense_team = handler.team if handler != null else CourtPlayer.Team.HOME
	attack_direction = _offense_direction()
	_formation_handler = handler if handler != null else get_player(&"PG")
	var destinations := formation_positions(_formation_handler)
	for player in destinations:
		player.position = destinations[player]
		player.presentation_height = 0.0
		player.dunk_pose = &""
		player.dunk_progress = 0.0
	ball.attach_to(_formation_handler)


func cancel_playback() -> void:
	if _sequence_tween != null:
		_sequence_tween.kill()
		_sequence_tween = null
	if is_instance_valid(referee):
		referee.position = referee.home_position
		referee.handoff_active = false
		referee.in_handoff = false
		referee.queue_redraw()


## Plays the walk to each bench without starting a possession replay.
func move_to_bench_huddles() -> Tween:
	var movement := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for player: CourtPlayer in _starting_positions:
		var slot := int(_role_of(player))
		var bench_end := 175.0 if player.team == CourtPlayer.Team.HOME else 985.0
		var destination := Vector2(
			768.0 + 25.0 * (slot % 2),
			bench_end + (slot - 2) * 39.0,
		)
		movement.tween_property(player, "position", destination, 0.90).set_delay(slot * 0.065)
	return movement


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
			Action.REFEREE_HANDOFF:
				_append_referee_handoff(beat, actor)
			Action.SPECIAL_SETUP:
				_append_special_setup(beat, actor)
			Action.DRIBBLE, Action.SCREEN, Action.ROLL:
				_append_screen_route(beat, play_id, actor, markers.get(beats[0].actor))
			Action.PASS:
				var receiver := markers.get(beat.receiver) as CourtPlayer
				if receiver == null:
					_append_transfer(null, beat.duration)
				else:
					if play != null and actor != null and beat.pass_variant != &"alley_oop":
						_append_call_movement(play.motion, actor, receiver)
					if play_id == &"workhorse" and actor != null:
						_append_workhorse_setup_run_up(actor, receiver)
					if beat.pass_variant == &"alley_oop":
						_append_lob_flight(receiver, beat.duration)
					else:
						_append_ball_flight(receiver, beat.duration)
			Action.EXCHANGE:
				var receiver := markers.get(beat.receiver) as CourtPlayer
				_append_call_movement(Play.Motion.HANDOFF, actor, receiver)
				_sequence_tween.tween_callback(ball.attach_to.bind(receiver))
			Action.SHOT:
				_append_shot(beat, actor, defender, play)
			Action.REBOUND:
				_append_rebound(actor, beat.duration)
			Action.HANDOFF:
				_offense_team = CourtPlayer.Team.AWAY if beat.team == Timeline.Team.AWAY else CourtPlayer.Team.HOME
				_formation_handler = actor
				_append_possession_change(beat, actor)
			Action.TURNOVER:
				_append_transfer(actor, beat.duration)
			Action.BUZZER:
				if full_court and beat.keep_rebounder_in_front:
					_sequence_tween.tween_property(ball, "presentation_height", CourtBall.FLOOR_BALL_HEIGHT, beat.duration)
				else:
					_sequence_tween.tween_interval(beat.duration)
			Action.RESET:
				if play_id == GameState.PG_HANDOFF_ID or (
					play != null and play.court_roles == Play.CourtRoles.RESET
				):
					_formation_handler = actor
				_append_formation(beat.duration)
			_:
				_sequence_tween.tween_interval(beat.duration)


func _begin_replay_beat(beat: Timeline.Beat, actor: CourtPlayer) -> void:
	match beat.action:
		Action.DRIBBLE, Action.PASS, Action.CATCH, Action.SHOT, Action.RESET, Action.EXCHANGE:
			if actor != null:
				ball.attach_to(actor)
			elif ball.handler != null:
				ball.begin_flight(self)
		Action.BUZZER:
			if beat.keep_rebounder_in_front:
				_final_rebounder = ball.handler
			ball.begin_flight(self)
			if _final_rebounder != null:
				_final_rebounder.z_index = CourtPlayer.FOREGROUND_Z_INDEX
	beat_started.emit(beat)


## The special-play owner comes to the ball and takes it before the play
## resolves (#114). Each special has its own destination; anything without
## one walks up to the current ball handler and takes the ball.
## The Workhorse is the exception: he runs up to meet a pass instead (#198),
## so his setup is a PASS beat (see the PASS branch in play_replay) and never
## reaches this default walk-up.
func _append_special_setup(beat: Timeline.Beat, actor: CourtPlayer) -> void:
	if actor == null:
		_sequence_tween.tween_interval(beat.duration)
		return
	var move_time := beat.duration * 0.7
	match beat.setup_scenario:
		&"poster_attempt", &"second_chance":
			_append_move(actor, DRIVE_FINISH, move_time)
		&"highlight_reel_alley_oop":
			_append_move(actor, DRIVE_FINISH, move_time)
		&"ice_in_his_veins":
			_append_move(actor, FREE_THROW_LINE, move_time)
		&"logo_three":
			_append_move(actor, Vector2(390.0, 520.0), move_time)
		&"captains_huddle":
			_append_move(actor, MIDCOURT, move_time)
		&"bully_ball":
			_append_move(actor, POST_BLOCK, move_time)
		_:
			var handler := ball.handler
			if handler != null and handler != actor:
				_sequence_tween.tween_property(actor, "position", handler.position, move_time)
			else:
				_sequence_tween.tween_interval(move_time)
	if beat.setup_scenario != &"highlight_reel_alley_oop":
		_sequence_tween.tween_callback(ball.attach_to.bind(actor))
	_sequence_tween.tween_interval(beat.duration * 0.3)


## The Workhorse runs up to meet the setup pass instead of taking the ball
## (#198). He closes half the gap to the ball handler, then the pass comes
## to him at the meeting spot.
func _append_workhorse_setup_run_up(handler: CourtPlayer, receiver: CourtPlayer) -> void:
	var meet := handler.position.lerp(receiver.position, 0.5)
	_sequence_tween.tween_property(receiver, "position", meet, 0.35)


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
			_append_move(mover, step.destination, step.duration)
			if step.primitive in [Primitive.CUT, Primitive.DRIVE]:
				_sequence_tween.parallel().tween_method(_bounce_dribble, 0.0, 1.0, step.duration)


func _bounce_dribble(progress: float) -> void:
	if ball.handler != null:
		ball.advance_dribble(progress)


func _append_rebound(actor: CourtPlayer, duration: float) -> void:
	if actor == null:
		_sequence_tween.tween_interval(duration)
		return
	if full_court:
		# Rebound approach starts at the current sample, after the shot bounce.
		_sequence_tween.tween_callback(_start_rebound.bind(actor))
		_sequence_tween.tween_method(_advance_rebound.bind(actor), 0.0, 1.0, duration * 0.55)
	else:
		var catch_position := to_local(ball.global_position) - actor.ball_offset
		_sequence_tween.tween_property(actor, "position", catch_position, duration * 0.55)
	_sequence_tween.tween_callback(ball.attach_to.bind(actor))
	_sequence_tween.tween_interval(duration * 0.45)


func _start_rebound(actor: CourtPlayer) -> void:
	_rebound_origin = actor.position


func _advance_rebound(progress: float, actor: CourtPlayer) -> void:
	var catch_position := to_local(ball.global_position) - actor.ball_offset
	actor.position = _rebound_origin.lerp(catch_position, progress)


func _append_transfer(actor: CourtPlayer, duration: float) -> void:
	if actor == null:
		_sequence_tween.tween_callback(ball.begin_flight.bind(self))
		_sequence_tween.tween_interval(duration)
	else:
		_append_pass(actor, duration)


func _append_possession_change(beat: Timeline.Beat, actor: CourtPlayer) -> void:
	if full_court and not beat.retains_holder:
		# Pick up the loose ball while the receiving player is still at this end.
		_append_transfer(actor, 0.30)
	_append_formation(beat.duration * 2.0 if full_court else beat.duration, beat.transition_available)
	if not full_court and not beat.retains_holder:
		_append_transfer(actor, 0.30)


func _append_formation(duration: float, in_transition: bool = false) -> void:
	var destinations := formation_positions(_formation_handler, in_transition)
	if full_court and attack_direction != _offense_direction():
		_sequence_tween.tween_callback(_start_crossing.bind(destinations))
		_sequence_tween.tween_property(self, "attack_direction", _offense_direction(), duration)
		_sequence_tween.parallel().tween_method(_advance_crossing.bind(destinations), 0.0, 1.0, duration)
		return

	# Tween origins are sampled at playback time, after preceding moves in this sequence.
	_sequence_tween.tween_interval(duration)
	for player in destinations:
		_sequence_tween.parallel().tween_property(player, "position", destinations[player], duration)


func _start_crossing(destinations: Dictionary[CourtPlayer, Vector2]) -> void:
	for player in destinations:
		_crossing_origins[player] = player.position


func _advance_crossing(progress: float, destinations: Dictionary[CourtPlayer, Vector2]) -> void:
	var lane_weight := sin(progress * PI)
	for player in destinations:
		# A half-turn would converge at midcourt. Defenders run ahead and each slot takes a lane.
		var role := _role_of(player)
		var defending := player.team != _offense_team
		var pace := float(CROSSING_PACES[role]) + (0.105 if defending else -0.105)
		var leg_progress := clampf(progress + lane_weight * pace, 0.0, 1.0)
		var point := _crossing_origins[player].lerp(destinations[player], leg_progress)
		var lane := lerpf(92.0, 688.0, float(role) / float(Player.Position.C))
		lane += -25.0 if defending else 25.0
		point.x = lerpf(point.x, lane, lane_weight * 0.86)
		player.position = point


func formation_positions(
	handler: CourtPlayer = null, in_transition: bool = false,
) -> Dictionary[CourtPlayer, Vector2]:
	var lead_role := Player.Position.PG if handler == null else _role_of(handler)
	var destinations: Dictionary[CourtPlayer, Vector2] = {}
	for player in _starting_positions:
		var role := _role_of(player)
		if player.team == _offense_team:
			var spot := LineupFormation.spot_for(role, lead_role)
			var anchor := get_player(StringName(Player.Position.keys()[spot]), CourtPlayer.Team.HOME)
			destinations[player] = TRANSITION_START if in_transition and player == handler \
				else _starting_positions[anchor]
		else:
			var anchor := get_player(StringName(Player.Position.keys()[role]), CourtPlayer.Team.AWAY)
			destinations[player] = _starting_positions[anchor]
		destinations[player] = _at_attack_end(destinations[player])
	return destinations


func free_throw_positions(shooter: CourtPlayer) -> Dictionary[CourtPlayer, Vector2]:
	var spots: Dictionary[CourtPlayer, Vector2] = {}
	if shooter == null:
		return spots
	spots[shooter] = _at_attack_end(FREE_THROW_LINE)
	var offense: Array[CourtPlayer] = []
	var defense: Array[CourtPlayer] = []
	for player in _starting_positions:
		if player == shooter:
			continue
		if player.team == shooter.team:
			offense.append(player)
		else:
			defense.append(player)
	offense.sort_custom(func(a: CourtPlayer, b: CourtPlayer) -> bool: return _role_of(a) < _role_of(b))
	defense.sort_custom(func(a: CourtPlayer, b: CourtPlayer) -> bool: return _role_of(a) < _role_of(b))
	for index in range(mini(defense.size(), KEY_DEFENSE_SPOTS.size())):
		spots[defense[index]] = _at_attack_end(KEY_DEFENSE_SPOTS[index])
	for index in range(mini(offense.size(), KEY_OFFENSE_SPOTS.size())):
		spots[offense[index]] = _at_attack_end(KEY_OFFENSE_SPOTS[index])
	for index in range(KEY_DEFENSE_SPOTS.size(), defense.size()):
		var back_index := index - KEY_DEFENSE_SPOTS.size()
		if back_index >= BACKCOURT_DEFENSE_SPOTS.size():
			break
		spots[defense[index]] = _at_attack_end(BACKCOURT_DEFENSE_SPOTS[back_index])
	for index in range(KEY_OFFENSE_SPOTS.size(), offense.size()):
		var back_index := index - KEY_OFFENSE_SPOTS.size()
		if back_index >= BACKCOURT_OFFENSE_SPOTS.size():
			break
		spots[offense[index]] = _at_attack_end(BACKCOURT_OFFENSE_SPOTS[back_index])
	return spots


func _offense_direction() -> float:
	return -1.0 if _offense_team == CourtPlayer.Team.HOME else 1.0


func _at_attack_end(canonical: Vector2) -> Vector2:
	if full_court and _offense_team == CourtPlayer.Team.AWAY:
		return 2.0 * MIDCOURT - canonical
	return canonical


func _role_of(player: CourtPlayer) -> Player.Position:
	var slot := String(player.name).trim_prefix("Away")
	return Player.Position[slot]


func _append_shot(
	beat: Timeline.Beat, shooter: CourtPlayer, defender: CourtPlayer, play: Play,
) -> void:
	var preparation := beat.duration * (0.35 / 0.85)
	if beat.free_throw:
		if shooter != null:
			_append_move(shooter, FREE_THROW_LINE, preparation)
		else:
			_sequence_tween.tween_interval(preparation)
		_sequence_tween.tween_callback(ball.begin_flight.bind(self))
		_sequence_tween.tween_method(ball.advance_shot.bind(to_global(_at_attack_end(HOOP))),
			0.0, 1.0, beat.duration - preparation)
		if beat.free_throw_rebound:
			var bounce := to_global(_at_attack_end(MISSED_SHOT_BOUNCE))
			if full_court:
				_sequence_tween.tween_callback(ball.begin_flight.bind(self))
				_sequence_tween.tween_method(ball.advance_miss.bind(bounce), 0.0, 1.0, 0.18)
			else:
				_sequence_tween.tween_property(ball, "global_position", bounce, 0.18)
		_sequence_tween.tween_callback(shot_landed.emit.bind(beat))
		if full_court and beat.shot_result == Timeline.ShotResult.MAKE:
			_sequence_tween.tween_method(ball.drop_through_rim, 0.0, 1.0, 0.36)
			_sequence_tween.tween_interval(0.19)
		else:
			_sequence_tween.tween_interval(0.55)
		return
	var motion := play.motion if shooter != null and play != null else Play.Motion.NONE
	var finish_style: StringName = beat.finish_style
	if finish_style == &"poster_attempt":
		finish_style = &"poster"
	elif finish_style == &"highlight_reel" and beat.shot_variant == &"alley_oop":
		finish_style = &"two_hand"
	elif finish_style.is_empty() and play != null and play.id == &"alley_oop":
		finish_style = &"two_hand"
	elif finish_style == &"bully_ball":
		finish_style = &"bully"
	elif finish_style.is_empty() and play != null and play.id in [&"finish_drive", &"fast_break"]:
		finish_style = &"standard"
	var alley_oop_finish := play != null and play.special_effect == &"highlight_reel" \
		and beat.shot_variant == &"alley_oop"
	if play != null and play.shot_motion != Play.Motion.NONE and not alley_oop_finish:
		# Presentation-only shot movement (#125): the play reads as a drive
		# finish without becoming a drive for the rules (drive fouls, drive
		# skills, turnover protection all key off `motion`/`tags`).
		motion = play.shot_motion
	if play != null and play.special_effect == &"instant_offense" and beat.shot_variant == &"three":
		# The three-point variant is a perimeter shot; only the default
		# two-point attempt drives to the rim.
		motion = Play.Motion.NONE
	if alley_oop_finish:
		# The catch already brings the receiver to the rim; starting the generic
		# presentation drive here would pull them away from the lob finish.
		motion = Play.Motion.NONE
	if motion in [Play.Motion.DRIVE, Play.Motion.RUNOUT, Play.Motion.FADEAWAY,
		Play.Motion.REVERSE, Play.Motion.LOGO]:
		_append_call_movement(motion, shooter)
	elif motion == Play.Motion.NONE and shooter != null and play != null and &"drive" in play.tags:
		_append_move(shooter, DRIVE_FINISH, preparation)
	else:
		_sequence_tween.tween_interval(preparation)
	if shooter != null and defender != null and finish_style != &"bully":
		# Step toward the resolved shooter without covering either player marker.
		_sequence_tween.parallel().tween_method(_advance_contest.bind(defender, shooter, defender.position),
			0.0, 1.0, 0.18)
	if finish_style == &"bully" and shooter != null and defender != null:
		_sequence_tween.tween_callback(_capture_finish_contact.bind(shooter, defender, &"bully"))
		_sequence_tween.tween_method(_advance_finish_contact.bind(shooter, defender, &"bully"),
			0.0, 1.0, 0.20)
	if shooter != null and beat.shot_result == Timeline.ShotResult.MAKE:
		if finish_style == &"poster":
			_append_signature_dunk(beat, shooter, defender, &"poster")
		elif finish_style == &"bully":
			# Bump the defender at the post, then carry the finish to the rim.
			_append_move(shooter, DRIVE_FINISH, 0.22)
			_append_signature_dunk(beat, shooter, defender, &"bully")
		elif finish_style == &"two_hand":
			_append_signature_dunk(beat, shooter, defender, &"two_hand")
		elif finish_style == &"standard":
			var style := &"windmill" if play != null and play.id == &"fast_break" else &"standard"
			_append_signature_dunk(beat, shooter, defender, style)
		else:
			_append_standard_shot_flight(beat, preparation)
	else:
		_append_standard_shot_flight(beat, preparation)
	return


func _append_standard_shot_flight(beat: Timeline.Beat, preparation: float) -> void:
	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_method(ball.advance_shot.bind(to_global(_at_attack_end(beat.landing))),
		0.0, 1.0, beat.duration - preparation)
	if beat.shot_result == Timeline.ShotResult.MISS:
		var bounce := to_global(_at_attack_end(MISSED_SHOT_BOUNCE))
		if full_court:
			_sequence_tween.tween_callback(ball.begin_flight.bind(self))
			_sequence_tween.tween_method(ball.advance_miss.bind(bounce), 0.0, 1.0, 0.18)
		else:
			_sequence_tween.tween_property(ball, "global_position", bounce, 0.18)
	_sequence_tween.tween_callback(shot_landed.emit.bind(beat))
	if full_court and beat.shot_result == Timeline.ShotResult.MAKE:
		_sequence_tween.tween_method(ball.drop_through_rim, 0.0, 1.0, 0.36)
		_sequence_tween.tween_interval(0.19)
	else:
		_sequence_tween.tween_interval(0.55)


## Compose signature finishes from the same movement and height tweens used by
## ordinary replay beats. The named style changes timing and contact, not rules.
func _append_signature_dunk(
	beat: Timeline.Beat, shooter: CourtPlayer, defender: CourtPlayer, style: StringName,
) -> void:
	var pose: StringName = &"tomahawk" if style == &"poster" else style
	if pose == &"bully":
		pose = &"standard"
	var sweep := pose in [&"tomahawk", &"windmill"]
	var rise := 0.32 if pose == &"windmill" else 0.24 if sweep else 0.12
	var jump_height := 9.0 if sweep else 8.0 if pose == &"two_hand" else 6.0
	var hang := 0.20 if pose == &"two_hand" else 0.13 if sweep else 0.04
	var landing := 0.24 if sweep else 0.20
	if style == &"poster" and defender != null:
		_sequence_tween.tween_callback(_capture_finish_contact.bind(shooter, defender, &"poster"))
		_sequence_tween.tween_method(_advance_finish_contact.bind(shooter, defender, &"poster"),
			0.0, 1.0, 0.16)
	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_callback(_set_dunk_pose.bind(shooter, pose))
	var rim := to_global(_at_attack_end(HOOP))
	if sweep:
		var sweep_direction := global_transform.basis_xform(Vector2.DOWN).normalized() * attack_direction
		_sequence_tween.tween_method(ball.advance_signature_dunk.bind(
			rim, CourtBall.RIM_HEIGHT, pose, sweep_direction), 0.0, 1.0, rise)
		_sequence_tween.parallel().tween_property(shooter, "dunk_progress", 1.0, rise)
	else:
		_sequence_tween.tween_method(ball.advance_dunk.bind(
			rim, CourtBall.RIM_HEIGHT), 0.0, 1.0, rise)
	var lift := _sequence_tween.parallel().tween_property(shooter, "presentation_height", jump_height, rise)
	if sweep:
		lift.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_sequence_tween.tween_interval(hang)
	_sequence_tween.tween_callback(shot_landed.emit.bind(beat))
	_sequence_tween.tween_method(ball.drop_through_rim, 0.0, 1.0, landing)
	_sequence_tween.parallel().tween_property(shooter, "presentation_height", 0.0, landing)
	_sequence_tween.tween_callback(_set_dunk_pose.bind(shooter, &""))
	if defender != null and style in [&"poster", &"bully"]:
		_sequence_tween.parallel().tween_property(defender, "presentation_height", 0.0, 0.24)


## Resolve contact origins when the tween actually starts, after a special setup
## has moved the owner and the defense has taken its live positions.
func _capture_finish_contact(
	shooter: CourtPlayer, defender: CourtPlayer, style: StringName,
) -> void:
	_finish_origins = {shooter: shooter.position, defender: defender.position}
	var shoulder := shooter.position.direction_to(defender.position) * 15.0
	if style == &"poster":
		_finish_targets = {
			shooter: shooter.position,
			defender: defender.position + defender.position.direction_to(shooter.position) * -55.0,
		}
	else:
		_finish_targets = {
			shooter: shooter.position + shoulder,
			defender: defender.position + shoulder * -2.0 + Vector2(0, 10),
		}


func _advance_finish_contact(
	progress: float, shooter: CourtPlayer, defender: CourtPlayer, style: StringName,
) -> void:
	var shooter_origin: Vector2 = _finish_origins[shooter]
	var defender_origin: Vector2 = _finish_origins[defender]
	var shooter_target: Vector2 = _finish_targets[shooter]
	var defender_target: Vector2 = _finish_targets[defender]
	shooter.position = shooter_origin.lerp(shooter_target, progress)
	defender.position = defender_origin.lerp(defender_target, progress)
	defender.presentation_height = 2.5 * sin(progress * PI) if style == &"poster" else 1.8 * sin(progress * PI)


func _set_dunk_pose(shooter: CourtPlayer, pose: StringName) -> void:
	shooter.dunk_pose = pose
	shooter.dunk_progress = 0.0


func _append_referee_handoff(beat: Timeline.Beat, shooter: CourtPlayer) -> void:
	if shooter == null:
		_sequence_tween.tween_interval(beat.duration)
		return
	var destination: Vector2 = beat.destinations.get(beat.actor, FREE_THROW_LINE)
	_sequence_tween.tween_callback(_begin_referee_approach.bind(shooter, destination))
	_sequence_tween.tween_callback(_begin_free_throw_reset.bind(shooter))
	_sequence_tween.tween_method(
		_advance_referee_approach.bind(shooter), 0.0, 1.0, beat.duration * 0.38)
	_sequence_tween.parallel().tween_property(shooter, "position", destination, beat.duration * 0.38)
	_sequence_tween.parallel().tween_method(_advance_free_throw_reset, 0.0, 0.38, beat.duration * 0.38)
	_sequence_tween.tween_callback(_begin_referee_pass.bind(shooter))
	_sequence_tween.tween_method(_advance_referee_pass.bind(shooter), 0.0, 1.0, beat.duration * 0.24)
	_sequence_tween.parallel().tween_method(_advance_free_throw_reset, 0.38, 0.62, beat.duration * 0.24)
	_sequence_tween.tween_callback(ball.attach_to.bind(shooter))
	_sequence_tween.tween_property(referee, "position", referee.home_position, beat.duration * 0.38)
	_sequence_tween.parallel().tween_method(_advance_free_throw_reset, 0.62, 1.0, beat.duration * 0.38)
	_sequence_tween.tween_callback(_finish_referee_handoff)
	_sequence_tween.parallel().tween_property(shooter, "position", destination, beat.duration * 0.38)
	_sequence_tween.tween_callback(_begin_referee_pass.bind(shooter))
	_sequence_tween.tween_method(_advance_referee_pass.bind(shooter), 0.0, 1.0, beat.duration * 0.24)
	_sequence_tween.tween_callback(ball.attach_to.bind(shooter))
	_sequence_tween.tween_property(referee, "position", referee.home_position, beat.duration * 0.38)
	_sequence_tween.tween_callback(_finish_referee_handoff)


func _begin_referee_approach(shooter: CourtPlayer, destination: Vector2) -> void:
	referee.in_handoff = true
	_referee_meet_offset = _referee_meet_offset_for(shooter, destination)


## Snapshots where everyone stands as the free-throw reset begins, so the
## reset can glide them to their spots across the whole handoff beat. The
## shooter is excluded: their own tween walks them to the line.
func _begin_free_throw_reset(shooter: CourtPlayer) -> void:
	_free_throw_spots = free_throw_positions(shooter)
	_free_throw_origins.clear()
	for player in _free_throw_spots:
		if player != shooter:
			_free_throw_origins[player] = player.position


func _advance_free_throw_reset(progress: float) -> void:
	var eased := smoothstep(0.0, 1.0, progress)
	for player in _free_throw_origins:
		player.position = _free_throw_origins[player].lerp(_free_throw_spots[player], eased)


func _advance_referee_approach(progress: float, shooter: CourtPlayer) -> void:
	var meet := shooter.position + _referee_meet_offset
	referee.position = referee.home_position.lerp(meet, smoothstep(0.0, 1.0, progress))


func _referee_meet_offset_for(shooter: CourtPlayer, shooter_destination: Vector2) -> Vector2:
	if not full_court:
		return Vector2(-36.0, 0.0)
	var candidates := [Vector2(0.0, -48.0), Vector2(0.0, 48.0)]
	var bounds := Rect2(40.0, 40.0, 700.0, 540.0)
	var best_offset := candidates[0] as Vector2
	var best_clearance := -1.0
	for offset: Vector2 in candidates:
		var meet := shooter_destination + offset
		if not bounds.has_point(meet):
			continue
		var clearance := INF
		for player: CourtPlayer in _starting_positions:
			if player != shooter:
				clearance = minf(clearance, meet.distance_to(player.position))
		if clearance > best_clearance:
			best_clearance = clearance
			best_offset = offset
	return best_offset


func _begin_referee_pass(shooter: CourtPlayer) -> void:
	ball.begin_flight(self)
	ball.global_position = referee.hand_position()
	ball.presentation_height = CourtBall.HAND_HEIGHT
	_referee_pass_origin = ball.global_position
	referee.handoff_active = true
	referee.queue_redraw()


func _advance_referee_pass(progress: float, shooter: CourtPlayer) -> void:
	ball.global_position = _referee_pass_origin.lerp(shooter.ball_position(), progress)
	ball.presentation_height = CourtBall.HAND_HEIGHT
	if progress >= 1.0:
		referee.handoff_active = false
		referee.queue_redraw()


func _finish_referee_handoff() -> void:
	referee.in_handoff = false


func _append_call_movement(
	motion: Play.Motion, handler: CourtPlayer, receiver: CourtPlayer = null,
) -> void:
	match motion:
		Play.Motion.DRIVE:
			_append_move(handler, DRIVE_FINISH, 0.35)
		Play.Motion.CORNER:
			var corner := Vector2(700, 92) if _at_attack_end(receiver.position).x >= HOOP.x else Vector2(80, 92)
			_append_move(receiver, corner, 0.42)
		Play.Motion.RUNOUT:
			_append_move(handler, Vector2(455, 302), 0.30)
			_append_move(handler, DRIVE_FINISH, 0.32)
		Play.Motion.TRAIL:
			_append_move(handler, Vector2(480, 228), 0.46)
			_sequence_tween.parallel().tween_property(receiver, "position", _at_attack_end(TRAIL_SPOT), 0.46)
		Play.Motion.HANDOFF:
			_append_move(handler, Vector2(389, 408), 0.45)
			_sequence_tween.parallel().tween_property(receiver, "position", _at_attack_end(SCREEN_SPOT), 0.45)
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
	_sequence_tween.tween_property(actor, "position", _at_attack_end(destination), duration)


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
			_append_move(actor, step.destination, step.duration)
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


func _append_lob_flight(receiver: CourtPlayer, duration: float) -> void:
	_sequence_tween.tween_callback(ball.begin_flight.bind(self))
	_sequence_tween.tween_method(ball.advance_lob.bind(receiver), 0.0, 1.0, duration)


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
	# Same outline treatment as the UI (#159): the thick ink width
	# (PlaybookTheme.OUTLINE_THICK), not thin 2px lines.
	var outline := float(PlaybookTheme.OUTLINE_THICK)
	draw_rect(floor_rect, Color("#9c6546"))
	draw_rect(Rect2(275.0, 40.0, 230.0, 220.0), Color("#805039"))
	draw_rect(floor_rect, markings, false, outline)
	draw_rect(Rect2(275.0, 40.0, 230.0, 220.0), markings, false, outline)
	draw_arc(Vector2(390.0, 260.0), 64.0, 0.0, PI, 32, markings, outline, true)
	draw_arc(Vector2(390.0, 95.0), 285.0, 0.0, PI, 64, markings, outline, true)
	draw_line(Vector2(105.0, 40.0), Vector2(105.0, 95.0), markings, outline)
	draw_line(Vector2(675.0, 40.0), Vector2(675.0, 95.0), markings, outline)
	draw_line(Vector2(365.0, 77.0), Vector2(415.0, 77.0), markings, outline)
	draw_arc(HOOP, 10.0, 0.0, TAU, 24, markings, outline, true)
	draw_arc(Vector2(390.0, 580.0), 64.0, PI, TAU, 32, markings, outline, true)
