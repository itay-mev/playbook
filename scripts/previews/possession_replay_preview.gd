extends Control

const Fixture := preload("res://scripts/previews/possession_replay_fixture.gd")
const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const ReplayCourt := preload("res://scripts/previews/possession_replay_court.gd")
const Action := Timeline.Action

@onready var _court: ReplayCourt = %Court
@onready var _court_frame: Control = %CourtFrame
@onready var _home_score: Label = %HomeScore
@onready var _away_score: Label = %AwayScore
@onready var _ownership: Label = %Ownership
@onready var _action_label: Label = %ActionLabel
@onready var _result: Label = %Result
@onready var _progress: ProgressBar = %Progress
@onready var _play: Button = %Play
@onready var _step: Button = %Step
@onready var _restart_button: Button = %Restart

var _replay := Fixture.create()
var _playing := false


func _ready() -> void:
	_court.replay = _replay
	_court.jersey_numbers = Fixture.JERSEYS
	_court_frame.resized.connect(_fit_court)
	_play.pressed.connect(_toggle_play)
	_step.pressed.connect(_step_once)
	_restart_button.pressed.connect(_restart)
	_progress.max_value = _replay.beats.size()
	_fit_court()
	_refresh()


func _process(delta: float) -> void:
	if _playing:
		_replay.advance(delta)
		_refresh()


func _fit_court() -> void:
	var factor := minf(_court_frame.size.x / ReplayCourt.SIZE.x,
		_court_frame.size.y / ReplayCourt.SIZE.y)
	factor = minf(1.0, factor)
	_court.scale = Vector2.ONE * factor
	_court.position = (_court_frame.size - ReplayCourt.SIZE * factor) / 2.0


func _toggle_play() -> void:
	if _replay.current_beat() == null:
		_replay.restart()
	_playing = not _playing
	_refresh()


func _step_once() -> void:
	_playing = false
	_replay.advance_to_next_beat()
	_refresh()


func _restart() -> void:
	_playing = false
	_replay.restart()
	_refresh()


func _refresh() -> void:
	var beat := _replay.current_beat()
	if beat == null:
		_playing = false
	_home_score.text = "%02d" % _replay.score.x
	_away_score.text = "%02d" % _replay.score.y
	_ownership.text = _ownership_text(beat)
	_action_label.text = _action_text(beat)
	_result.text = _last_result()
	_progress.value = _replay.index + (_replay.progress() if beat != null else 0.0)
	_play.text = _play_text(beat)
	_step.disabled = _playing or beat == null
	_court.queue_redraw()


func _ownership_text(beat: Timeline.Beat) -> String:
	if not _replay.holder.is_empty():
		return "Ball · " + _player(_replay.holder)
	if beat != null and _replay.has_started_beat() and beat.action == Action.SHOT:
		return "Ball · Shot in flight"
	if beat != null and beat.action in [Action.PASS, Action.CATCH]:
		return "Ball · Between players"
	return "Ball · Loose"


func _action_text(beat: Timeline.Beat) -> String:
	if beat == null:
		return "Replay complete"
	var roles := _player(beat.actor)
	if beat.action == Action.PASS:
		roles += " → " + _player(beat.receiver)
	return _with_player(Timeline.ACTION_NAMES[beat.action], roles)


func _last_result() -> String:
	for i in range(_replay.index - 1, -1, -1):
		var beat := _replay.beats[i]
		match beat.action:
			Action.REBOUND:
				return _with_player("Rebound", _player(beat.actor))
			Action.SHOT:
				var result := "Make +%d" % beat.points if (
					beat.shot_result == Timeline.ShotResult.MAKE
				) else "Miss"
				return _with_player(result, _player(beat.actor))
	return ""


func _play_text(beat: Timeline.Beat) -> String:
	if _playing:
		return "Pause"
	return "Play again" if beat == null else "Play"


func _player(id: StringName) -> String:
	if not Fixture.JERSEYS.has(id):
		return ""
	var side := "Home" if _replay.team_of(id) == Timeline.Team.HOME else "Away"
	return "%s #%s" % [side, Fixture.JERSEYS[id]]


func _with_player(label: String, player: String) -> String:
	return label if player.is_empty() else "%s · %s" % [label, player]
