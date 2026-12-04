extends RefCounted
## Samples a visual timeline. Its roster, movements, and outcomes are supplied by the caller.

enum Action {
	DRIBBLE, SCREEN, ROLL, PASS, CATCH, SHOT, REBOUND, HANDOFF, TURNOVER, BUZZER, RESET, EXCHANGE, FOUL,
	REFEREE_HANDOFF,
	## A special play's setup beat: the owner comes to the ball and takes it (#114).
	SPECIAL_SETUP,
}
enum Team { HOME, AWAY, UNSPECIFIED }
enum ShotResult { MISS, MAKE }

const ACTION_NAMES := [
	"Dribble", "Screen", "Roll", "Pass", "Catch", "Shot", "Rebound", "Handoff", "Turnover", "Buzzer",
	"Reset", "Exchange", "Foul", "Referee handoff", "Special setup",
]
const HAND_OFFSET := Vector2(19.0, -15.0)

class Beat:
	var action: Action
	var actor: StringName
	var duration: float
	var destinations: Dictionary[StringName, Vector2]
	var receiver: StringName
	var landing: Vector2
	var points: int
	var team := Team.UNSPECIFIED
	var shot_result: ShotResult
	var free_throw := false
	var free_throw_rebound := false
	var retains_holder := false
	var transition_available := false
	var keep_rebounder_in_front := false
	## Which special-play setup scenario this beat plays (#114): the play's
	## special_effect id (e.g. "poster_attempt", "hard_foul"). Empty otherwise.
	var setup_scenario: StringName = &""
	## Which special variant this shot beat resolves (e.g. "three" for
	## Instant Offense). Empty for non-variant shots; the court uses it to
	## pick the shot movement (#125).
	var shot_variant: StringName = &""
	## Variant for a pass beat (Highlight Reel's alley-oop lob).
	var pass_variant: StringName = &""
	## Signature finish identity from the resolved play, for presentation only.
	var finish_style: StringName = &""

	func _init(
		kind: Action,
		actor_id: StringName,
		seconds: float,
		moves: Dictionary[StringName, Vector2] = {},
		receiver_id: StringName = &"",
		shot_landing: Vector2 = Vector2.ZERO,
		shot_points: int = 0
	) -> void:
		action = kind
		actor = actor_id
		duration = seconds
		destinations = moves
		receiver = receiver_id
		landing = shot_landing
		points = shot_points
		shot_result = ShotResult.MAKE if shot_points != 0 else ShotResult.MISS


var beats: Array[Beat]
var positions: Dictionary[StringName, Vector2]
var score := Vector2i.ZERO
var holder: StringName
var ball_floor: Vector2
var ball_height := 0.0
var index := 0
var elapsed := 0.0

var _starts: Dictionary[StringName, Vector2]
var _teams: Dictionary[StringName, Team]
var _first_holder: StringName
var _origins: Dictionary[StringName, Vector2]
var _ball_origin: Vector2
var _beat_started := false


func _init(
	starts: Dictionary[StringName, Vector2],
	teams: Dictionary[StringName, Team],
	first_holder: StringName,
	scripted_beats: Array[Beat]
) -> void:
	_starts = starts.duplicate()
	_teams = teams.duplicate()
	_first_holder = first_holder
	beats = scripted_beats
	restart()


func restart() -> void:
	positions = _starts.duplicate()
	score = Vector2i.ZERO
	holder = _first_holder
	ball_floor = Vector2.ZERO
	ball_height = 0.0
	index = 0
	elapsed = 0.0
	_beat_started = false
	_attach_ball()


func current_beat() -> Beat:
	return beats[index] if index < beats.size() else null


func team_of(id: StringName) -> Team:
	return _teams[id]


func progress() -> float:
	var beat := current_beat()
	return elapsed / beat.duration if beat != null else 1.0


func has_started_beat() -> bool:
	return _beat_started


func advance_to_next_beat() -> void:
	var beat := current_beat()
	if beat != null:
		advance(beat.duration - elapsed)


func advance(seconds: float) -> void:
	while seconds > 0.0 and index < beats.size():
		var beat := beats[index]
		if not _beat_started:
			_begin_beat(beat)
		var remaining := beat.duration - elapsed
		if seconds < remaining:
			elapsed += seconds
			_sample(beat, progress())
			return

		_sample(beat, 1.0)
		_finish_beat(beat)
		seconds -= remaining
		index += 1
		elapsed = 0.0
		_beat_started = false


func _begin_beat(beat: Beat) -> void:
	_origins = positions.duplicate()
	_ball_origin = ball_floor
	_beat_started = true
	match beat.action:
		Action.DRIBBLE, Action.RESET, Action.EXCHANGE, Action.SPECIAL_SETUP:
			holder = beat.actor
		Action.PASS, Action.SHOT:
			if not beat.actor.is_empty():
				_ball_origin = _hand_position(beat.actor)
			holder = &""
		Action.HANDOFF:
			if not beat.retains_holder:
				holder = &""
		Action.REBOUND, Action.TURNOVER, Action.BUZZER:
			holder = &""


func _sample(beat: Beat, fraction: float) -> void:
	var eased := smoothstep(0.0, 1.0, fraction)
	for id in beat.destinations:
		positions[id] = _origins[id].lerp(beat.destinations[id], eased)

	ball_height = 0.0
	var arc := sin(fraction * PI)
	match beat.action:
		Action.PASS:
			ball_floor = _ball_origin.lerp(_hand_position(beat.receiver), fraction)
			ball_height = arc * 13.0
		Action.SHOT:
			ball_floor = _ball_origin.lerp(beat.landing, fraction)
			ball_height = arc * 56.0
		Action.REBOUND, Action.HANDOFF, Action.TURNOVER:
			if beat.retains_holder:
				_attach_ball()
			elif not beat.actor.is_empty():
				ball_floor = _ball_origin.lerp(_hand_position(beat.actor), fraction)
				ball_height = arc * 22.0
		_:
			_attach_ball()
			if beat.action == Action.DRIBBLE:
				ball_floor.y += 15.0
				ball_height = absf(cos(fraction * TAU * 2.0)) * 15.0


func _finish_beat(beat: Beat) -> void:
	ball_height = 0.0
	match beat.action:
		Action.CATCH, Action.REBOUND, Action.HANDOFF, Action.TURNOVER, Action.SPECIAL_SETUP:
			holder = beat.actor
		Action.EXCHANGE:
			holder = beat.receiver
		Action.SHOT:
			if beat.shot_result == ShotResult.MAKE:
				var team: Team = _teams.get(beat.actor, Team.UNSPECIFIED) if (
					beat.team == Team.UNSPECIFIED
				) else beat.team
				if team == Team.HOME:
					score.x += beat.points
				elif team == Team.AWAY:
					score.y += beat.points
	_attach_ball()


func _attach_ball() -> void:
	if not holder.is_empty():
		ball_floor = _hand_position(holder)


func _hand_position(id: StringName) -> Vector2:
	var side := 1.0 if _teams[id] == Team.HOME else -1.0
	return positions[id] + Vector2(HAND_OFFSET.x * side, HAND_OFFSET.y)
