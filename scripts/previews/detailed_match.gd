extends "res://scripts/main.gd"

const Appearances := preload("res://scripts/starter_appearances.gd")
const PlayerArt := preload("res://scripts/previews/detailed_match_player.gd")
const ArenaArt := preload("res://scripts/previews/detailed_match_arena.gd")
const BallArt := preload("res://scripts/previews/detailed_match_ball.gd")

const DETAIL_BALL_OFFSET := Vector2(34, -20)
const SHOT_BALL_OFFSET := Vector2(30, -37)
const AWAY_APPEARANCE_ORDER := [2, 4, 0, 1, 3]

var starter_appearances: Appearances
var show_art_comparison := true

var _arena: ArenaArt
var _ball_art: BallArt
var _player_art: Dictionary[CourtPlayer, PlayerArt] = {}
var _original_offsets: Dictionary[CourtPlayer, Vector2] = {}
var _comparison: CheckButton
var _shooter: PlayerArt


func _ready() -> void:
	_arena = ArenaArt.new()
	_arena.name = "DetailedArena"
	_court.add_child(_arena)
	_court.move_child(_arena, 0)

	var home := starter_appearances if starter_appearances != null else Appearances.new()
	var away := Appearances.new()
	var slots := Player.Position.keys()
	for slot: int in slots.size():
		_add_player_art(_court.get_player(slots[slot]), home, slot)
		_add_player_art(_court.get_player(slots[slot], CourtPlayer.Team.AWAY), away, AWAY_APPEARANCE_ORDER[slot])

	_ball_art = BallArt.new()
	_ball_art.name = "DetailedBall"
	_court.ball.add_child(_ball_art)
	_set_detailed(true)

	_comparison = CheckButton.new()
	_comparison.name = "CompareOriginalArt"
	_comparison.text = "Original art"
	_comparison.visible = show_art_comparison
	_comparison.tooltip_text = "Compare the regular court and markers in the current match."
	%Calls.get_parent().add_child(_comparison)
	_comparison.toggled.connect(func(original: bool) -> void: _set_detailed(not original))

	super._ready()
	_court.beat_started.connect(_on_art_beat_started)
	_court.shot_landed.connect(_clear_shooter.unbind(1))
	_court.sequence_completed.connect(_clear_shooter.unbind(1))


func _add_player_art(marker: CourtPlayer, appearances: Appearances, index: int) -> void:
	var art := PlayerArt.new()
	art.name = "DetailedPlayer"
	art.configure(marker, appearances, index)
	marker.add_child(art)
	_player_art[marker] = art
	_original_offsets[marker] = marker.ball_offset


func _set_detailed(detailed: bool) -> void:
	var tint := Color(1, 1, 1, 0) if detailed else Color.WHITE
	_court.self_modulate = tint
	_court.ball.self_modulate = tint
	_arena.visible = detailed
	_ball_art.visible = detailed
	for marker: CourtPlayer in _player_art:
		marker.self_modulate = tint
		_player_art[marker].visible = detailed
		marker.ball_offset = DETAIL_BALL_OFFSET if detailed else _original_offsets[marker]
	if _court.ball.handler != null:
		_court.ball.position = _court.ball.handler.ball_offset


func _set_playback_input(locked: bool) -> void:
	super._set_playback_input(locked)
	_comparison.disabled = locked


func _on_art_beat_started(beat: Timeline.Beat) -> void:
	_clear_shooter()
	if beat.action == Action.SHOT:
		var marker := _replay_markers.get(beat.actor) as CourtPlayer
		_shooter = _player_art.get(marker)
		if _shooter != null:
			_shooter.shooting = true
			if not _comparison.button_pressed and _court.ball.handler == marker:
				_court.ball.position = SHOT_BALL_OFFSET


func _clear_shooter() -> void:
	if _shooter != null:
		_shooter.shooting = false
		_shooter = null
