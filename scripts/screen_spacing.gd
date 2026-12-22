class_name ScreenSpacing
extends RefCounted
## A high screen sampled in attacking-rim feet. The caller supplies the chosen
## destinations and the attacker whose defender left to help. No pass is implied.

const Floor := preload("res://scripts/possession_floor.gd")
const READ_SECONDS := 1.0
const PLANT_SECONDS := 0.25
const RUN_FEET_PER_SECOND := 16.0
const DRIFT_FEET_PER_SECOND := 8.0

var handler: Player
var roller: Player
var corner: Player
var near_wing: Player
var weak_wing: Player

var _start: Dictionary[Player, Vector2] = {}
var _read: Dictionary[Player, Vector2] = {}
var _finish: Dictionary[Player, Vector2] = {}


static func plan(
	floor_state: Floor, handler_to: Vector2, roller_to: Vector2, helped: Player = null,
) -> ScreenSpacing:
	if floor_state == null or floor_state.in_flight or floor_state.screener == null:
		return null
	if not CourtGeometry.on_floor(handler_to) or not CourtGeometry.on_floor(roller_to):
		return null
	if helped != null and not floor_state.can_receive(helped):
		return null
	var spacing := ScreenSpacing.new()
	spacing.handler = floor_state.ball_handler
	spacing.roller = floor_state.screener
	for player in floor_state.attackers():
		spacing._start[player] = floor_state.feet_of(player)
	spacing._routes(floor_state.attackers(), handler_to, roller_to, helped)
	return spacing


func _routes(
	off_ball: Array[Player], handler_to: Vector2, roller_to: Vector2, helped: Player,
) -> void:
	# Assign space by the live formation. A substitute may play out of position.
	off_ball.erase(handler)
	off_ball.erase(roller)
	# The middle player clears to the corner on their own side. When a wing
	# screens, the outer player on that flank fills the vacant wing instead.
	var turn := -1.0 if handler_to.x < _start[handler].x else 1.0
	off_ball.sort_custom(func(a: Player, b: Player) -> bool:
		return _start[a].x * turn > _start[b].x * turn
	)
	near_wing = off_ball[0]
	corner = off_ball[1]
	weak_wing = off_ball[2]

	var corner_side := signf(_start[corner].x)
	if corner_side == 0.0:
		corner_side = -turn
	var baseline := (
		handler_to.y <= CourtGeometry.JOIN
		and absf(handler_to.x) > CourtGeometry.LANE_WIDTH / 2
	)
	_read = _start.duplicate()
	_read[handler] = Vector2(turn * 5, 25) if baseline else handler_to
	_read[roller] = roller_to
	for wing: Player in [near_wing, weak_wing]:
		if CourtGeometry.in_lane(_start[wing]):
			var spot := Player.Position.SG if _start[wing].x > 0 else Player.Position.SF
			_read[wing] = LineupFormation.OFFENSE[spot]
	_read[corner] = Vector2(corner_side * (CourtGeometry.CORNER + 1.0), 4)

	_finish = _read.duplicate()
	_finish[handler] = handler_to
	if baseline or helped == near_wing:
		_finish[near_wing] = Vector2(turn * 12, 24)
	if helped == weak_wing:
		_finish[weak_wing] = Vector2(-turn * 12, 24)
	if baseline and corner_side == turn:
		# Vacate the driving corner below the lifting wing, even on help.
		_finish[corner] = Vector2(_read[corner].x, 15)
	elif helped == corner:
		_finish[corner] = Vector2(_read[corner].x, 0)


## Time starts at the plant. Sampling out of order never advances the floor.
func feet_at(player: Player, elapsed_seconds: float) -> Vector2:
	if not _start.has(player):
		return Vector2.INF
	if player == roller:
		var distance := maxf(0.0, elapsed_seconds - PLANT_SECONDS) * RUN_FEET_PER_SECOND
		return _start[player].move_toward(_read[player], distance)
	if elapsed_seconds <= READ_SECONDS:
		var progress := clampf(elapsed_seconds / READ_SECONDS, 0.0, 1.0)
		return _start[player].lerp(_read[player], progress)
	var speed := DRIFT_FEET_PER_SECOND if player == corner else RUN_FEET_PER_SECOND
	return _read[player].move_toward(_finish[player], (elapsed_seconds - READ_SECONDS) * speed)
