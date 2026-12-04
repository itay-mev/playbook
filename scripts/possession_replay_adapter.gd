class_name PossessionReplayAdapter
extends RefCounted
## Converts finalized match events to visual replay beats for either side.

const Timeline := preload("res://scripts/previews/possession_replay_timeline.gd")
const Action := Timeline.Action
const EventKind := GameState.EventKind
const DURATIONS := {
	Action.DRIBBLE: 0.45, Action.SCREEN: 0.65, Action.ROLL: 0.70,
	Action.PASS: 0.50, Action.CATCH: 0.25, Action.SHOT: 0.85,
	Action.REBOUND: 0.55, Action.HANDOFF: 0.55, Action.TURNOVER: 0.55,
	Action.BUZZER: 0.15, Action.RESET: 0.35, Action.EXCHANGE: 0.45, Action.FOUL: 0.55,
	# The handoff beat also carries the free-throw reset (five on the key,
	# shooter to the line), so it runs long enough for the reset to read.
	Action.REFEREE_HANDOFF: 0.95,
	# A special-play setup beat stays short: the owner walks up, takes the
	# ball, and the play starts. Short enough to never slow the game down.
	Action.SPECIAL_SETUP: 0.85,
}

var teams: Dictionary[StringName, Timeline.Team]:
	get:
		return _teams.duplicate()

var _teams: Dictionary[StringName, Timeline.Team] = {}
var _home_ids: Dictionary[Player, StringName]
var _away_ids: Dictionary[Player, StringName]


func _init(home_roster: Array[Player], away_roster: Array[Player]) -> void:
	_home_ids = _bind_roster(home_roster, Timeline.Team.HOME, "home")
	_away_ids = _bind_roster(away_roster, Timeline.Team.AWAY, "away")


func player_id(side: int, player: Player) -> StringName:
	var ids := _home_ids if side == GameState.Side.PLAYER else _away_ids
	return ids.get(player, &"") if player != null else &""


## Provide the visual holder before the first event and a landing callable with signature
## (event) -> Vector2. An optional (event, action) -> Dictionary[StringName, Vector2]
## supplies destinations keyed by the same presentation IDs as the timeline's starting anchors.
func build_beats(
	events: Array[GameState.PossessionEvent], first_holder: StringName,
	shot_landing_for: Callable, destinations_for: Callable = Callable(),
) -> Array[Timeline.Beat]:
	var beats: Array[Timeline.Beat] = []
	var holder := first_holder
	for event in events:
		var owner := player_id(event.side, event.ball_handler)
		match event.kind:
			EventKind.SPECIAL_SETUP:
				# The Workhorse runs up and receives a pass from the ball
				# handler instead of coming to the ball and taking it
				# (#198). Every other special keeps the walk-up setup
				# beat (#114).
				var setup_owner := player_id(event.side, event.actor)
				if event.play != null and event.play.special_effect == &"workhorse" \
					and not setup_owner.is_empty() and not holder.is_empty() and holder != setup_owner:
					var pass_beat := _beat(event, Action.PASS, holder, destinations_for)
					pass_beat.receiver = setup_owner
					beats.append(pass_beat)
					beats.append(_beat(event, Action.CATCH, setup_owner, destinations_for))
					holder = setup_owner
				else:
					# The setup opens the special's sequence: the owner comes to
					# the ball and takes it before the play resolves (#114).
					# The scenario is the special's own id, so every special
					# gets a distinct setup beat.
					var setup := _beat(event, Action.SPECIAL_SETUP, setup_owner, destinations_for)
					setup.setup_scenario = event.play.special_effect if event.play != null else &""
					if event.play != null and event.play.special_effect == &"highlight_reel" \
						and event.special_variant == &"alley_oop":
						setup.setup_scenario = &"highlight_reel_alley_oop"
					beats.append(setup)
			EventKind.SETUP_RESOLVED:
				_append_setup(beats, event, owner, destinations_for)
				holder = owner
			EventKind.PASS:
				var passer := player_id(event.side, event.passer)
				var receiver := player_id(event.side, event.receiver)
				var pass_beat := _beat(event, Action.PASS, passer, destinations_for)
				pass_beat.receiver = receiver
				pass_beat.pass_variant = event.special_variant
				beats.append(pass_beat)
			EventKind.CATCH:
				beats.append(_beat(event, Action.CATCH,
					player_id(event.side, event.receiver), destinations_for))
				holder = player_id(event.side, event.receiver)
			EventKind.SHOT_MADE, EventKind.SHOT_MISSED, EventKind.FREE_THROW_MADE, EventKind.FREE_THROW_MISSED:
				if event.special_variant != &"alley_oop":
					_append_pass(beats, event, destinations_for)
				var shooter := event.shooter if event.shooter != null else event.actor
				if event.kind in [EventKind.FREE_THROW_MADE, EventKind.FREE_THROW_MISSED]:
					beats.append(_beat(event, Action.REFEREE_HANDOFF,
						player_id(event.side, shooter), destinations_for))
				var shot := _beat(event, Action.SHOT, player_id(event.side, shooter), destinations_for)
				shot.landing = shot_landing_for.call(event)
				shot.shot_variant = event.special_variant
				shot.finish_style = event.play.special_effect if event.play != null else &""
				shot.free_throw = event.kind in [EventKind.FREE_THROW_MADE, EventKind.FREE_THROW_MISSED]
				shot.free_throw_rebound = event.kind == EventKind.FREE_THROW_MISSED \
					and event.attempt_number == event.attempt_count
				if event.kind in [EventKind.SHOT_MADE, EventKind.FREE_THROW_MADE]:
					shot.shot_result = Timeline.ShotResult.MAKE
					shot.points = event.points
				beats.append(shot)
				holder = &""
			EventKind.FOUL:
				beats.append(_beat(event, Action.FOUL, player_id(event.side, event.actor), destinations_for))
			EventKind.REBOUND:
				beats.append(_beat(event, Action.REBOUND, owner, destinations_for))
				if event.reason == GameState.EndReason.NONE and not owner.is_empty():
					beats.append(_beat(event, Action.RESET, owner, destinations_for))
				holder = owner
			EventKind.TURNOVER:
				beats.append(_beat(event, Action.TURNOVER, owner, destinations_for))
				holder = owner
			EventKind.POSSESSION_STARTED:
				# The new side may need to form up even when its rebounder already has the ball.
				var handoff := _beat(event, Action.HANDOFF, owner, destinations_for)
				handoff.retains_holder = holder == owner
				handoff.transition_available = event.transition_available
				beats.append(handoff)
				holder = owner
			EventKind.BUZZER:
				var buzzer := _beat(event, Action.BUZZER, &"", Callable())
				buzzer.keep_rebounder_in_front = event.reason == GameState.EndReason.DEFENSIVE_REBOUND
				beats.append(buzzer)
				break
	return beats


func _bind_roster(
	roster: Array[Player], team: Timeline.Team, prefix: String,
) -> Dictionary[Player, StringName]:
	var ids: Dictionary[Player, StringName] = {}
	for player in roster:
		if player == null or ids.has(player):
			continue
		var id := StringName("%s_%d" % [prefix, ids.size()])
		ids[player] = id
		_teams[id] = team
	return ids


func _append_setup(
	beats: Array[Timeline.Beat], event: GameState.PossessionEvent,
	owner: StringName, destinations_for: Callable,
) -> void:
	var is_pass := event.passer != null or event.receiver != null
	if event.play.motion == Play.Motion.HANDOFF:
		var passer := player_id(event.side, event.passer)
		var exchange := _beat(event, Action.EXCHANGE, passer, destinations_for)
		exchange.receiver = player_id(event.side, event.receiver)
		beats.append(exchange)
	elif is_pass:
		_append_pass(beats, event, destinations_for)
	if event.play.setup_phase == PossessionContext.Phase.SET:
		beats.append(_beat(event, Action.RESET, owner, destinations_for))
		return
	if is_pass:
		return
	var screener := player_id(event.side, event.screener)
	if not owner.is_empty():
		beats.append(_beat(event, Action.DRIBBLE, owner, destinations_for))
	if not screener.is_empty():
		beats.append(_beat(event, Action.SCREEN, screener, destinations_for))
		beats.append(_beat(event, Action.ROLL, screener, destinations_for))


func _append_pass(
	beats: Array[Timeline.Beat], event: GameState.PossessionEvent, destinations_for: Callable,
) -> void:
	if event.passer == null and event.receiver == null:
		return
	var passer := player_id(event.side, event.passer)
	var receiver := player_id(event.side, event.receiver)
	if not passer.is_empty() and not receiver.is_empty():
		var pass_beat := _beat(event, Action.PASS, passer, destinations_for)
		pass_beat.receiver = receiver
		pass_beat.pass_variant = event.special_variant
		beats.append(pass_beat)
	beats.append(_beat(event, Action.CATCH, receiver, destinations_for))


func _beat(
	event: GameState.PossessionEvent, action: Timeline.Action,
	actor: StringName, destinations_for: Callable,
) -> Timeline.Beat:
	var moves: Dictionary[StringName, Vector2] = {}
	if destinations_for.is_valid():
		moves.assign(destinations_for.call(event, action))
	var beat := Timeline.Beat.new(action, actor, DURATIONS[action], moves)
	beat.team = Timeline.Team.HOME if event.side == GameState.Side.PLAYER else Timeline.Team.AWAY
	return beat
