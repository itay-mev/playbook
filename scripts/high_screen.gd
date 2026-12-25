extends RefCounted
## Developer preview of one accepted high screen. Keep this resolver and its
## PossessionSteps together until the possession ends or the read expires.

const Floor := preload("res://scripts/possession_floor.gd")
const Steps := preload("res://scripts/possession_steps.gd")
const Defense := preload("res://scripts/screen_defense.gd")
const Spacing := preload("res://scripts/screen_spacing.gd")
const Judgment := preload("res://scripts/read_recognition.gd")
const Tendencies := preload("res://scripts/player_tendencies.gd")
const Action := Tendencies.Action
const Kind := GameState.EventKind
const Result := GameState.PlayResult
const PICK := preload("res://resources/plays/pick_and_roll.tres")
const PASS := preload("res://resources/plays/kick_out_pass.tres")
const PULL_UP := preload("res://resources/situational/outlet_jumper.tres")
const CATCH_SHOT := preload("res://resources/plays/catch_and_shoot.tres")
const TWO := preload("res://resources/plays/mid_range_pullup.tres")
const FINISH := preload("res://resources/plays/finish_drive.tres")
const RESET := preload("res://resources/plays/reset_offense.tres")
const MAX_PASSES := 2
const BALL_SPEED := 48.0 # Feet per second.
const TURN_CORNER := Vector2(10, 17)


class Read:
	var floor: Floor
	var defense: Defense.Read
	var judgment: Judgment.Offense
	var drive_path := PackedVector2Array()
	var catch_feet: Dictionary[Player, Vector2] = {}
	var execution: PlayContext
	var result: GameState.PlayResult
	var release: Floor


var floor: Floor
var coverage: Defense.Coverage
var spacing: Spacing
var rotation: Judgment.DefenseDecision
var reads: Array[Read] = []
## A match driver supplies a plan and legal screen pair for cardless trips.
var defensive_plan: DefensivePlan
var screener: Player
var pop := false
var on_read: Callable
var on_release: Callable
var on_result: Callable
var shot_preference := 1.0
var _game: GameState
var _seed: int
var _help: bool
var _route: Defense
var _seconds := Defense.TURN
var _recovering: Player
var _outlet: Player
var _receivers: Array[Player] = []
var _participants: Array[Player] = []
var _must_finish := false
var _second_chance := false
var _driver: Steps


func _init(
	game: GameState, decision_seed: int, route: Defense.Coverage,
	corner_help := false, initial_floor: Floor = null,
) -> void:
	_game = game
	# Even when a caller seeds both systems alike, choosing an action must
	# not reuse the first draw that determines whether it succeeds.
	_seed = decision_seed ^ 0x3254B8C7
	coverage = route
	_help = corner_help
	if initial_floor != null:
		floor = initial_floor.snapshot()
	else:
		var slots: Dictionary[Player, Player.Position] = {}
		for defender in game.possession_context.active_defenders():
			slots[defender] = game.get_player_lineup_slot(defender)
		floor = Floor.from_context(game.possession_context, null, slots)
	_driver = Steps.new(game, _next_read, floor, _recover)


func steps() -> Steps:
	return _driver


## A coached set can enter the same player reads without planting a screen.
func start_set(movement: Spacing, containment: Defense) -> void:
	spacing = movement
	_route = containment
	_participants = [floor.ball_handler]


func _recover(helper: Player, outlet: Player) -> void:
	_recovering = helper
	_outlet = outlet


func _can_start() -> bool:
	var context := _game.possession_context
	if floor == null or floor.side != _game.active_side or floor.in_flight \
			or floor.phase != PossessionContext.Phase.SET or context.phase != floor.phase \
			or floor.ball_handler != _game.ball_handler or coverage not in Defense.Coverage.values():
		return false
	if floor.attackers().size() != 5 or floor.defenders().size() != 5:
		return false
	var attackers := context.active_attackers()
	var defenders := context.active_defenders()
	for player in floor.attackers():
		if player not in attackers or floor.defender_for(player) not in defenders:
			return false
	if defensive_plan != null:
		return floor.can_receive(screener)
	return context.lineup_slot_for(floor.ball_handler) in [Player.Position.PG, Player.Position.SG]


func _plant(events: Array[GameState.PossessionEvent]) -> void:
	if not _can_start():
		return
	var roller := screener
	if defensive_plan == null:
		var index := _game.hand.find_custom(func(play: Play) -> bool:
			return play != null and play.id == PICK.id
		)
		if index < 0:
			return
		roller = floor.attackers()[Player.Position.C]
		var setup := _game.preview_call(index, floor.ball_handler, roller)
		if setup.reason != PlayContext.IllegalReason.NONE:
			return
		_game._resolve_context_inner(setup, index, events)
	else:
		var setup := PlayContext.new(PICK)
		if _game._resolve_roles(setup, floor.ball_handler, roller, null) != PlayContext.IllegalReason.NONE:
			return
		setup.call_cost = 0
		_game._resolve_context_inner(setup, -1, events, false, true)
	_participants = [floor.ball_handler, roller]
	floor.move_player(roller, Vector2(2, 24))
	floor.start_screen(roller)
	var turn := Vector2(5, 25)
	var roll := Vector2(-8, 25) if pop else Vector2(2, 12)
	spacing = Spacing.plan(floor, turn, roll)
	var tag := spacing.corner if _help else null
	if _help:
		spacing = Spacing.plan(floor, turn, roll, tag)
	if defensive_plan == null:
		_route = Defense.plan(floor, spacing.feet_at, coverage, tag)
	else:
		_route = defensive_plan.screen(floor, spacing.feet_at, tag)
		coverage = _route.coverage
	var defense := _route.apply_at(floor, _seconds)
	_sync(defense)
	var response := _game._add_event(events, Kind.SCREEN_RESPONSE, _game._other_side())
	response.coverage = coverage
	response.handler = spacing.handler
	response.screener = roller
	response.defender = floor.defender_for(spacing.handler)
	response.actor = defense.context.helping_defender
	response.receiver = defense.context.open_teammate


func _sync(defense: Defense.Read) -> void:
	var context := _game.possession_context
	for player in floor.attackers():
		context.set_location(player, defense.context.location_of(player))
		context.set_passing_lane_blocked(player, defense.context.passing_lane_is_blocked(player))
	context.set_defensive_read(defense.context.helping_defender, defense.context.open_teammate)


func _next_read() -> Array[GameState.PossessionEvent]:
	var events: Array[GameState.PossessionEvent] = []
	if spacing == null:
		_plant(events)
		return events
	if reads.is_empty():
		var opening := _route.inspect_floor(floor, _seconds)
		rotation = Judgment.defense(opening, spacing.corner, _seed)
		_advance(0.05)
	if on_read.is_valid():
		on_read.call(floor)
	var read := Read.new()
	read.floor = floor.snapshot()
	read.defense = _route.inspect_floor(floor, _seconds)
	_sync(read.defense)
	read.judgment = Judgment.offense(floor.ball_handler, _options(read), _seed + reads.size())
	reads.append(read)
	var choice := read.judgment.chosen
	var event := _game._add_event(events, Kind.PLAYER_CHOICE, floor.side)
	event.actor = floor.ball_handler
	event.action = choice.action
	event.receiver = choice.receiver
	match choice.action:
		Action.RESET:
			# A stall buys one more look. It cannot restart the play.
			_must_finish = true
			read.execution = PlayContext.new(RESET)
			read.execution.handler = floor.ball_handler
			read.execution.call_cost = 0
			read.result = Result.SETUP
			_advance(0.45)
			_sync(_route.inspect_floor(floor, _seconds))
			_game.possession_context._invalidate_read()
		Action.PASS:
			_pass(read, events)
		_:
			_shoot(read, events)
			if on_result.is_valid():
				on_result.call(events)
	if _game._events_end_possession(events):
		_game._apply_play_exhaustion(read.execution, events, _participants)
	return events


## Continue the timed routes from the committed turn. A new assignment or
## an early recovery changes future feet only, even after a long coach pause.
func _advance(delta: float) -> void:
	_seconds += delta
	for player in floor.attackers():
		floor.move_player(player, spacing.feet_at(player, _seconds))
		var defender := floor.defender_for(player)
		var feet := _route.feet_at(defender, _seconds)
		if defender == _recovering:
			var spot := spacing.feet_at(_outlet, _seconds).move_toward(Vector2.ZERO, Defense.TIGHT)
			feet = floor.feet_of(defender).move_toward(spot, Defense.RECOVERY_SPEED * delta * 1.5)
		elif defender == rotation.defender and rotation.recognized:
			feet = _rotate(defender, delta, feet)
		floor.move_player(defender, feet)


func _rotate(defender: Player, delta: float, planned: Vector2) -> Vector2:
	if is_zero_approx(rotation.timing_delta):
		return planned
	var start := floor.feet_of(defender)
	if rotation.action == Judgment.Rotation.RECOVER:
		var time := maxf(Defense.TURN, _seconds - rotation.timing_delta)
		# Limit an early break to what a defender can cover since the pause.
		return start.move_toward(_route.feet_at(defender, time), Defense.RECOVERY_SPEED * delta * 1.25)
	# An early read buys time to step off the planned route and tag the roll.
	var elapsed := _seconds - Defense.TURN - delta
	var help_time := clampf(-rotation.timing_delta - elapsed, 0.0, delta)
	var tag := spacing.feet_at(rotation.threat, _seconds)
	var step := start.move_toward(tag, Defense.RECOVERY_SPEED * help_time)
	return step.move_toward(planned, Defense.RECOVERY_SPEED * (delta - help_time))


func _flight_seconds(receiver: Player) -> float:
	return floor.feet_of(floor.ball_handler).distance_to(floor.feet_of(receiver)) / BALL_SPEED


func _options(read: Read) -> Tendencies.Look:
	var defense := read.defense
	var handler := floor.ball_handler
	var look := Tendencies.Look.new()
	look.stat_bonus = _game._trip_stat_bonus
	look.shot_preference = shot_preference
	look.separation_feet = defense.separation[handler]
	look.three_available = CourtGeometry.points(floor.feet_of(handler)) == 3
	look.midrange_available = not look.three_available
	look.reset_available = not _must_finish
	if _must_finish:
		return look
	# An open shoulder lets a guard turn the corner around a dropping big.
	if floor.lane_clearance(CourtGeometry.FINISH) > Defense.PASS_REACH:
		read.drive_path.append(CourtGeometry.FINISH)
	elif handler == spacing.handler and floor.lane_clearance(TURN_CORNER) > Defense.PASS_REACH:
		read.drive_path.append(TURN_CORNER)
		read.drive_path.append(CourtGeometry.FINISH)
	look.rim_path_open = not read.drive_path.is_empty()
	if _receivers.size() < MAX_PASSES:
		for player in floor.attackers():
			if not floor.can_receive(player) or player in _receivers \
					or defense.context.passing_lane_is_blocked(player):
				continue
			var destination := spacing.feet_at(player, _seconds + _flight_seconds(player))
			if floor.lane_clearance(destination) <= Defense.PASS_REACH:
				continue
			read.catch_feet[player] = destination
			look.eligible_receivers.append(player)
			if defense.separation[player] >= Defense.OPEN:
				look.receiver_advantage[player] = 1.0
	return look


func _pass(read: Read, events: Array[GameState.PossessionEvent]) -> void:
	var pass_play := PlayContext.new(PASS)
	read.execution = pass_play
	pass_play.passer = floor.ball_handler
	pass_play.handler = pass_play.passer
	pass_play.receiver = read.judgment.chosen.receiver
	pass_play.actor = pass_play.receiver
	var origin := floor.feet_of(pass_play.passer)
	var duration := _flight_seconds(pass_play.receiver)
	var destination := read.catch_feet[pass_play.receiver]
	var nearest := INF
	for defender in floor.defenders():
		var feet := floor.feet_of(defender)
		var distance := feet.distance_to(Geometry2D.get_closest_point_to_segment(feet, origin, destination))
		if distance < nearest:
			pass_play.defender = defender
			nearest = distance
	_game._price_execution(pass_play, true)
	var release := _game._add_play_event(events, Kind.PASS, pass_play)
	release.release_feet = origin
	release.catch_feet = destination
	floor.pass_to(pass_play.receiver, destination)
	read.release = floor.snapshot()
	_participants.append_array([pass_play.receiver, pass_play.defender])
	read.result = _game._resolve_context_inner(pass_play, -1, events, false, true)
	if read.result == Result.TURNOVER:
		floor.recover(pass_play.defender, Floor.Recovery.STEAL)
		return
	_advance(duration)
	floor.recover(pass_play.receiver, Floor.Recovery.CATCH)
	events[-1].catch_feet = floor.feet_of(pass_play.receiver)
	_receivers.append(pass_play.receiver)
	_sync(_route.inspect_floor(floor, _seconds))


func _drive(read: Read) -> void:
	var shooter := floor.ball_handler
	var defender := floor.defender_for(shooter)
	for waypoint in read.drive_path:
		var start := floor.feet_of(defender)
		var distance := floor.feet_of(shooter).distance_to(waypoint)
		var duration := distance / Spacing.RUN_FEET_PER_SECOND
		_advance(duration)
		floor.move_player(shooter, waypoint)
		var contest := waypoint + Vector2(Defense.TIGHT, 0)
		floor.move_player(defender, start.move_toward(contest, Defense.RECOVERY_SPEED * duration))


func _shoot(read: Read, events: Array[GameState.PossessionEvent]) -> void:
	var shooter := floor.ball_handler
	var play := TWO
	if read.judgment.chosen.action == Action.DRIVE:
		play = FINISH
		_drive(read)
	elif read.judgment.chosen.action == Action.PULL_UP_THREE:
		play = PULL_UP if _receivers.is_empty() or _second_chance else CATCH_SHOT
	var shot := PlayContext.new(play)
	read.execution = shot
	shot.handler = shooter
	shot.actor = shooter
	shot.shooter = shooter
	var contest := _route.inspect_floor(floor, _seconds)
	_sync(contest)
	contest.apply_contest(shot)
	if on_release.is_valid():
		on_release.call(floor, shot)
	_game._price_execution(shot, true)
	# Bound the preview to a single second chance, even with a guaranteed board.
	if _second_chance:
		shot.rebound_chance = 0.0
	read.release = floor.snapshot()
	_participants.append(shot.defender)
	var assist := _game._possession_last_passer
	var defenders := _game._roster_for_side(_game._other_side())
	var defender_index := defenders.find(shot.defender)
	read.result = _game._resolve_context_inner(shot, -1, events, false, true)
	# A personal foul can exchange a starter before free throws or a new
	# read. Update the live assignment without altering the release snapshot.
	var replacement := defenders[defender_index]
	if not _game.can_player_enter(replacement):
		replacement = null
	if replacement != shot.defender:
		floor.replace_fouled_defender(shot.defender, replacement)
		if not _game._events_end_possession(events):
			_game.possession_context._defenders = floor.defenders()
	if shot.attempted_field_goal:
		floor.shoot()
	for event in events:
		match event.kind:
			Kind.SHOT_MADE:
				event.passer = assist
			Kind.FREE_THROW_MISSED, Kind.FREE_THROW_MADE:
				if not floor.in_flight:
					floor.shoot()
			Kind.REBOUND:
				floor.recover(event.actor, Floor.Recovery.REBOUND)
			Kind.TURNOVER:
				floor.recover(event.actor, Floor.Recovery.DEFLECTION if floor.in_flight else Floor.Recovery.STEAL)
	if read.result in [Result.REBOUND, Result.SETUP]:
		_sync(_route.inspect_floor(floor, _seconds))
		_must_finish = true
		_second_chance = read.result == Result.REBOUND
		_game._possession_last_passer = null
		_game._possession_last_pass_receiver = null
