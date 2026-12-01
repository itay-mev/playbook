extends "res://scripts/main.gd"

const Appearances := preload("res://scripts/starter_appearances.gd")
const Arena := preload("res://scripts/full_court_arena.gd")
const PlayerArt := preload("res://scripts/presentation/broadcast_player.gd")

const HELD_BALL_OFFSET := Vector2(-1, 44)
const SHOT_BALL_OFFSET := Vector2(1, 42)
const AWAY_APPEARANCE_ORDER := [2, 4, 0, 1, 3]

@export var home_kit: PlayerKit = PlayerArt.HOME_KIT
@export var away_kit: PlayerKit = PlayerArt.AWAY_KIT

var starter_appearances: Appearances
var _arena: Arena
var _shooter: PlayerArt


func _ready() -> void:
	_court.full_court = true
	_court.ball.uses_floor_projection = true
	_court.hide()

	var area := _court.get_parent() as Control
	area.clip_contents = true
	_arena = Arena.new()
	_arena.name = "BroadcastArena"
	_arena.court = _court
	_arena.home_kit = home_kit if home_kit != null else PlayerArt.HOME_KIT
	_arena.away_kit = away_kit if away_kit != null else PlayerArt.AWAY_KIT
	_apply_kit_legend(%HomeLegend, "You", _arena.home_kit)
	_apply_kit_legend(%AwayLegend, "Opponent", _arena.away_kit)
	area.add_child(_arena)
	area.move_child(_arena, _court.get_index() + 1)

	var home := starter_appearances if starter_appearances != null else Appearances.new()
	var away := Appearances.new()
	var slots := Player.Position.keys()
	for slot: int in slots.size():
		_add_player_art(_court.get_player(slots[slot]), home, slot)
		_add_player_art(_court.get_player(slots[slot], CourtPlayer.Team.AWAY), away, AWAY_APPEARANCE_ORDER[slot])

	_court.beat_started.connect(_on_art_beat_started)
	_court.shot_landed.connect(_clear_shooter.unbind(1))
	_court.sequence_completed.connect(_clear_shooter.unbind(1))
	super._ready()
	_arena.update_projection()


func _apply_kit_legend(label: Label, side: String, kit: PlayerKit) -> void:
	var kit_name := kit.legend_name.strip_edges()
	label.text = side if kit_name.is_empty() else "%s · %s" % [side, kit_name]
	label.add_theme_color_override("font_color", kit.trim)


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
			if _court.ball.handler == marker:
				_court.ball.raise_for_shot(_hand_offset(marker, SHOT_BALL_OFFSET))


func _hand_offset(marker: CourtPlayer, offset: Vector2) -> Vector2:
	return Vector2(offset.x, -offset.y if marker.team == CourtPlayer.Team.HOME else offset.y)


func _clear_shooter() -> void:
	if _shooter != null:
		_shooter.shooting = false
		_shooter = null
