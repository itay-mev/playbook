class_name GameState
extends RefCounted

enum Side { PLAYER, OPPONENT }
enum PlayResult { ILLEGAL, MISS, MAKE, REBOUND, TURNOVER, SETUP }
enum EventKind {
	CALL_ACCEPTED, SETUP_RESOLVED, SHOT_MADE, SHOT_MISSED, REBOUND, TURNOVER,
	FOUL, FREE_THROW_MADE, FREE_THROW_MISSED,
	POSSESSION_ENDED, POSSESSION_STARTED, BUZZER,
	## A special play opens with its own setup beat before it resolves (#114).
	## Appended last so existing event values keep their meaning.
	SPECIAL_SETUP,
	## An explicit pass and catch sequence used by Highlight Reel's lob.
	PASS, CATCH,
	## Only the opt-in possession driver emits these between committed reads.
	COACHING_OPPORTUNITY, INSTRUCTION_APPLIED,
	SCREEN_RESPONSE, PLAYER_CHOICE,
}
enum EndReason {
	NONE, MADE_SHOT, DEFENSIVE_REBOUND, FORCED_TURNOVER, NO_LEGAL_CALL, COACH_ENDED, AI_CALL_LIMIT,
}

const MatchSituation := preload("res://scripts/match_context.gd")

const HAND_SIZE: int = 5
const CoachCatalog := preload("res://scripts/coach_catalog.gd")
const CALLS_PER_POSSESSION: int = 3
const DEFAULT_POSSESSIONS_PER_SIDE: int = 8
## Overtime quarters are shortened: 3 possessions per side, repeated until
## someone leads (issue #134).
const OVERTIME_POSSESSIONS_PER_SIDE: int = 3
const MAX_OPPONENT_PLAYS: int = 2
const STAT_NEUTRAL: int = PlayerStats.NEUTRAL
const STAMINA_RECOVERY_PER_POINT: float = 0.0005
const STAMINA_GAIN_REDUCTION_PER_POINT: float = 0.001
const STAMINA_AVOIDANCE_MAX: float = 0.70
## Attribute tuning. Every term is centered on 50, so a neutral sheet is a no-op.
const SHOT_STAT_WEIGHT: float = 0.006
const PAINT_CONTEST_WEIGHT: float = 0.0035
const JUMPER_CONTEST_WEIGHT: float = 0.0035
const BLOCK_CONTEST_WEIGHT: float = 0.0015
const VERTICAL_CONTEST_WEIGHT: float = 0.002
const STRENGTH_FINISH_WEIGHT: float = 0.0015
const SPEED_WITH_BALL_FINISH_WEIGHT: float = 0.001
const SPEED_TRANSITION_WEIGHT: float = 0.001
const STEAL_PRESSURE_WEIGHT: float = 0.004
const TURNOVER_PROTECTION_WEIGHT: float = 0.006
const OFFENSIVE_REBOUND_WEIGHT: float = 0.004
const DEFENSIVE_REBOUND_WEIGHT: float = 0.005
const DEFENSIVE_VERTICAL_REBOUND_WEIGHT: float = 0.002
const PG_HANDOFF_ID := &"handoff_to_pg"
const ALWAYS_AVAILABLE_SCORING_IDS: Array[StringName] = [&"isolation_drive", &"mid_range_pullup"]
const SITUATIONAL_PLAY_PATHS: PackedStringArray = [
	"res://resources/plays/isolation_drive.tres",
	"res://resources/plays/mid_range_pullup.tres",
	"res://resources/plays/post_up.tres",
	"res://resources/plays/finish_drive.tres",
	"res://resources/plays/kick_out_pass.tres",
	"res://resources/plays/return_pass.tres",
	"res://resources/situational/outlet_jumper.tres",
	"res://resources/plays/baseline_reverse.tres",
	"res://resources/plays/reset_offense.tres",
	"res://resources/plays/fast_break.tres",
	"res://resources/plays/trail_three.tres",
]

class PossessionEvent extends RefCounted:
	var kind: EventKind
	var side: int
	var possession_number: int
	var quarter: int
	var quarter_possession_number: int
	var play_id: StringName
	var play: Play
	## Which special variant this event resolves (e.g. "three" for Instant
	## Offense, "alley_oop"/"no_look" for Highlight Reel). Empty otherwise.
	var special_variant: StringName = &""
	var previous_handler: Player
	var actor: Player
	var partner: Player
	var defender: Player
	var handler: Player
	var screener: Player
	var passer: Player
	var receiver: Player
	var shooter: Player
	var ball_handler: Player
	var transition_available: bool
	var points: int = 0
	var call_cost: int = 0
	var blocked: bool = false
	var attempt_number: int = 0
	var attempt_count: int = 0
	var personal_fouls: int = 0
	var reason: EndReason = EndReason.NONE
	var decision_id: int = 0
	var instruction: StringName
	var release_feet := Vector2.INF
	var catch_feet := Vector2.INF
	var coverage := -1
	var action := -1


## An executable assignment for a hand copy or a situational play (hand_index == -1).
## A make_percentage of -1 denotes a setup with no shot.
class CallOffer extends RefCounted:
	var play: Play
	var hand_index: int
	var participant: Player
	var partner: Player
	var preview: PlayContext
	var description: String
	var role_labels: PackedStringArray = []
	var cost: int
	var make_percentage: int = -1
	var chain_make_bonus_applied := false
	var special_variant: StringName = &""
	var _owner_id: int
	var _revision: int


class CallOutcome extends RefCounted:
	var result: PlayResult = PlayResult.ILLEGAL
	var events: Array[PossessionEvent] = []

class PlayerCondition extends RefCounted:
	var heat: int = 0
	var heat_fraction: float = 0.0
	var exhaustion: int = 0
	var exhaustion_fraction: float = 0.0
	var spark_plug_bonus_pending: bool = false
	var heat_cap: int
	var exhaustion_per_play: int
	var exhaustion_make_penalty: float

	func _init(player: Player) -> void:
		heat_cap = player.heat_cap
		exhaustion_per_play = player.exhaustion_per_play
		exhaustion_make_penalty = player.exhaustion_make_penalty


var roster: Array[Player]
var deck: Array[Play]
## Match scoring ledger for the results screen (#165): points per player id
## and per play id, recorded on every made shot and made free throw.
var points_by_player: Dictionary = {}
var points_by_play: Dictionary = {}
var _play_score_order: Array[StringName] = []
var opponent_roster: Array[Player]:
	get:
		return _opponent_roster.duplicate()
var player_score: int = 0:
	set(value):
		if not is_final:
			player_score = value
var opponent_score: int = 0:
	set(value):
		if not is_final:
			opponent_score = value
var hand: Array[Play]:
	get:
		return _hand.duplicate()
var active_side: int:
	get:
		return _active_side
var ball_handler: Player:
	get:
		return _possession.ball_handler
var possession_context: PossessionContext:
	get:
		return _possession
## Also changes for a stoppage or a changed defensive read between calls.
var read_revision: int:
	get:
		return _call_revision + _possession.revision
var play_calls: int:
	get:
		return _play_calls
## Calls the active side started this possession with (base 3 plus any
## pending bonus, e.g. +1 next possession). The play-call indicator shows
## play_calls / play_calls_total.
var play_calls_total: int:
	get:
		return _play_calls_total
var possessions_per_side: int:
	get:
		return _quarter_count * possessions_per_side_per_quarter + _overtime_count * OVERTIME_POSSESSIONS_PER_SIDE
var quarter_count: int:
	get:
		return _quarter_count
var possessions_per_side_per_quarter: int:
	get:
		return _possessions_per_side_per_quarter
var possession_number: int:
	get:
		var rounds_left := ceili(_remaining_possessions / 2.0)
		return mini(possessions_per_side - rounds_left + 1, possessions_per_side)
var quarter: int:
	get:
		var regulation_possessions := _quarter_count * possessions_per_side_per_quarter
		if possession_number <= regulation_possessions:
			return ceili(float(possession_number) / possessions_per_side_per_quarter)
		return _quarter_count + ceili(float(possession_number - regulation_possessions) / OVERTIME_POSSESSIONS_PER_SIDE)
var quarter_possession_number: int:
	get:
		var regulation_possessions := _quarter_count * possessions_per_side_per_quarter
		if possession_number <= regulation_possessions:
			return (possession_number - 1) % possessions_per_side_per_quarter + 1
		return (possession_number - regulation_possessions - 1) % OVERTIME_POSSESSIONS_PER_SIDE + 1
## Overtime quarters are numbered past regulation (Q5 = OT1, Q6 = OT2, ...).
var is_overtime: bool:
	get:
		return quarter > _quarter_count
var overtime_number: int:
	get:
		return maxi(quarter - _quarter_count, 0)
## "Q1".."Q4" in regulation, "OT1", "OT2", ... once overtime starts.
var period_label: String:
	get:
		return period_label_for(quarter)
## Possessions per side in the current period: 3 in overtime, the scheduled
## count in regulation.
var possessions_in_current_period: int:
	get:
		return possessions_in_period(quarter)


func period_label_for(quarter_number: int) -> String:
	if quarter_number > _quarter_count:
		return "OT%d" % (quarter_number - _quarter_count)
	return "Q%d" % quarter_number


func possessions_in_period(quarter_number: int) -> int:
	if quarter_number > _quarter_count:
		return OVERTIME_POSSESSIONS_PER_SIDE
	return _possessions_per_side_per_quarter
var is_final: bool:
	get:
		return _is_final

var _hand: Array[Play] = []
var _active_side := Side.PLAYER
var _possession := PossessionContext.new()
var _play_calls: int = 0
var _play_calls_total: int = 0
var _extra_call_pending: Array[int] = [0, 0]
var _is_final: bool = false
var _draw_piles: Array[Array] = []
var _discard_piles: Array[Array] = [[], []]
var _previous_play: Play
var _possession_last_passer: Player
var _possession_last_pass_receiver: Player
var _quarter_count: int
var _overtime_count: int = 0
var _possessions_per_side_per_quarter: int
var _remaining_possessions: int
var _rng := RandomNumberGenerator.new()
var _exhaustion_rng := RandomNumberGenerator.new()
var _player_conditions: Dictionary[Player, PlayerCondition] = {}
var _bench_conditions: Dictionary[Player, PlayerCondition] = {}
var _opponent_conditions: Dictionary[Player, PlayerCondition] = {}
var _personal_fouls: Dictionary[Player, int] = {}
var _team_fouls: Array[int] = [0, 0]
var _foul_trouble_until_quarter: Dictionary[Player, int] = {}
var _disqualified_players: Dictionary[Player, bool] = {}
var _team_heat: Array[TeamHeat] = [TeamHeat.new(), TeamHeat.new()]
var _captains_huddle_used_by_leader: Dictionary[Player, bool] = {}
var _bench_roster: Array[Player] = []
var _lineup_slots: Dictionary[Player, Player.Position] = {}
var coach_id: StringName = &""
var _quarter_played_players: Dictionary[Player, bool] = {}
var _quarter_break_roster_window := false
var _bench_roster_configured: bool = false
var _possession_participants: Array[Player] = []
var _opponent_roster: Array[Player] = []
var _next_opponent_shooter: int = 0
var _opponent_calls: int = 0
var _auto_run_opponent: bool
var campaign_rules_enabled: bool = false
var _forced_foul_used: bool = false
## Quarter in which the player team last called a timeout. Quarters are
## 1-based, so 0 means no timeout has been called yet this match.
var _timeout_used_quarter: int = 0
## Timeouts already called in `_timeout_used_quarter` (Old-School Grinder gets 2).
var _timeouts_used_this_quarter: int = 0
const TIMEOUT_RECOVERY_CHANCE := 0.8
var _last_timeout_recovery: Dictionary[Player, int] = {}
## Every made basket, in order: {"quarter": int, "side": int,
## "shooter": Player, "points": int}. The "End of Qn" card (#162) reads the
## quarter's top scorer and biggest run from this log; it never affects
## resolution, so it is append-only.
var _scoring_log: Array[Dictionary] = []
## Score of each side when the current possession started, for the
## Defensive Mastermind's stop refund (a stop is a scoreless possession).
var _score_at_possession_start: Array[int] = [0, 0]
var _pg_handoff: Play
var _situational_plays: Array[Play] = []
## Active only while the isolated match driver resolves a trip.
var _trip_stat_bonus: Callable
var _trip_execution: PlayContext
var _call_revision: int = 0
var _called_play_ids: Dictionary[StringName, bool] = {}
var _captains_huddle_used: Dictionary[Player, bool] = {}
var _instant_offense_available: Dictionary[Player, bool] = {}
var _armed_hard_foul: Player
var _highlight_reel_pending := false


func _init(
	starting_roster: Array[Player],
	starting_deck: Deck,
	possession_limit: int = DEFAULT_POSSESSIONS_PER_SIDE,
	seed: int = 0,
	opponent_deck: Deck = null,
	starting_opponent_roster: Array[Player] = [],
	auto_run_opponent: bool = true,
	scheduled_quarters: int = 1,
	starting_bench: Array[Player] = [],
	campaign_rules_enabled: bool = false,
	starting_coach_id: StringName = &"",
	starting_lineup_slots: Array[Player.Position] = [],
) -> void:
	_auto_run_opponent = auto_run_opponent
	self.campaign_rules_enabled = campaign_rules_enabled
	coach_id = starting_coach_id
	_pg_handoff = load("res://resources/situational/handoff_to_pg.tres") as Play
	for path in SITUATIONAL_PLAY_PATHS:
		_situational_plays.append(load(path) as Play)
	roster = starting_roster.duplicate()
	for player_index: int in roster.size():
		var player := roster[player_index]
		if player != null:
			_player_conditions[player] = PlayerCondition.new(player)
			var slot: Player.Position = player.position
			if player_index < starting_lineup_slots.size():
				slot = starting_lineup_slots[player_index]
			_lineup_slots[player] = slot
	set_bench_roster(starting_bench)
	for player in starting_opponent_roster:
		if player != null and not _opponent_conditions.has(player):
			_opponent_roster.append(player)
			_opponent_conditions[player] = PlayerCondition.new(player)
	deck = starting_deck.plays.duplicate()
	if String(coach_id) == CoachCatalog.MATH_GUY:
		var diet_deck: Array[Play] = []
		for play: Play in deck:
			if not _is_mid_range_play(play):
				diet_deck.append(play)
		deck = diet_deck
	var player_team := roster.duplicate()
	player_team.append_array(_bench_roster)
	for special: Play in SpecialPlayCatalog.plays_unlocked_by(player_team, deck):
		deck.append(special)
	_draw_piles.append(deck.duplicate())
	if opponent_deck == null:
		opponent_deck = starting_deck
	var opponent_plays := opponent_deck.plays.duplicate()
	for special: Play in SpecialPlayCatalog.plays_unlocked_by(_opponent_roster, opponent_plays):
		opponent_plays.append(special)
	_draw_piles.append(opponent_plays)
	_quarter_count = maxi(scheduled_quarters, 1)
	_possessions_per_side_per_quarter = maxi(possession_limit, 1)
	_remaining_possessions = possessions_per_side * 2
	_rng.seed = seed
	_exhaustion_rng.seed = seed ^ 0x4F1BBCDC
	_start_possession()


## A mid-range play shoots a mid-range shot. Math Guy's diet removes these
## from the run deck; setup plays never read `shot_stat`, so they stay.
func _is_mid_range_play(play: Play) -> bool:
	return play != null and play.resolution == Play.Resolution.SHOT \
		and play.shot_stat == PlayerStats.Stat.MID_RANGE_SHOT


## Register bench players once so heat and exhaustion remain attached to the
## same player when they move between the bench and the active lineup.
func set_bench_roster(players: Array[Player]) -> void:
	if _bench_roster_configured:
		return
	_bench_roster_configured = true
	_bench_roster.clear()
	for player: Player in players:
		if player == null or player in roster or player in _bench_roster or _bench_roster.size() >= 5:
			continue
		_bench_roster.append(player)
		var condition: PlayerCondition = _player_conditions.get(player)
		if condition == null:
			condition = PlayerCondition.new(player)
		_player_conditions.erase(player)
		_bench_conditions[player] = condition


func get_bench_roster() -> Array[Player]:
	return _bench_roster.duplicate()


func get_player_lineup_slot(player: Player) -> Player.Position:
	return _lineup_slots.get(player, player.position) if player != null else Player.Position.PG


## Exchange a player in the active array with one bench player. The array is
## mutated in place because replay and coaching systems already consume it.
func exchange_roster_players(starter_index: int, bench_index: int) -> bool:
	if starter_index < 0 or starter_index >= roster.size():
		return false
	if bench_index < 0 or bench_index >= _bench_roster.size():
		return false
	var outgoing := roster[starter_index]
	var incoming := _bench_roster[bench_index]
	if not _can_enter_game(incoming):
		return false
	var slot: Player.Position = _lineup_slots.get(outgoing, outgoing.position)
	if not _quarter_break_roster_window:
		_quarter_played_players[incoming] = true
	roster[starter_index] = incoming
	_bench_roster[bench_index] = outgoing
	_lineup_slots.erase(outgoing)
	_lineup_slots[incoming] = slot
	var outgoing_condition: PlayerCondition = _player_conditions.get(outgoing)
	var incoming_condition: PlayerCondition = _bench_conditions.get(incoming)
	_player_conditions.erase(outgoing)
	_bench_conditions.erase(incoming)
	if incoming_condition == null:
		incoming_condition = PlayerCondition.new(incoming)
	if outgoing_condition == null:
		outgoing_condition = PlayerCondition.new(outgoing)
	outgoing_condition.spark_plug_bonus_pending = false
	incoming_condition.spark_plug_bonus_pending = incoming.has_trait(&"spark_plug")
	_instant_offense_available[incoming] = incoming.has_trait(&"spark_plug")
	_instant_offense_available.erase(outgoing)
	_player_conditions[incoming] = incoming_condition
	_bench_conditions[outgoing] = outgoing_condition
	_possession._invalidate_read()
	return true


func set_quarter_break_roster_window(is_open: bool) -> void:
	_quarter_break_roster_window = is_open


func recover_bench_exhaustion(amount: int = 1, recovered: Dictionary[Player, int] = {}) -> void:
	var recovery := maxi(amount, 0)
	if String(coach_id) == CoachCatalog.NEXT_MAN_UP:
		recovery *= 2
	for player: Player in _bench_roster:
		var condition: PlayerCondition = _bench_conditions.get(player)
		if condition != null:
			var restored := mini(condition.exhaustion, recovery)
			condition.exhaustion -= restored
			if restored > 0:
				recovered[player] = restored


## Active players regain one point at quarter breaks and two at halftime.
func recover_active_exhaustion(amount: int = 1) -> void:
	var recovery := maxi(amount, 0)
	for player: Player in roster:
		var condition: PlayerCondition = _player_conditions.get(player)
		if condition != null:
			condition.exhaustion = maxi(condition.exhaustion - recovery, 0)


func intermission_recovery_amount() -> int:
	@warning_ignore("integer_division")
	var halftime_quarter := quarter_count / 2 + 1
	return 2 if quarter_count % 2 == 0 and quarter == halftime_quarter else 1


## One timeout per quarter, use it or lose it. Usage is keyed to the current
## quarter, so an unused timeout never carries over to the next quarter.
## Overtime quarters are numbered past regulation (Q5, Q6, ...), so each OT
## quarter grants a fresh timeout exactly like a regulation quarter (#134).
const STANDARD_TIMEOUTS := 1


func _timeout_limit() -> int:
	return 2 if String(coach_id) == CoachCatalog.GRINDER else STANDARD_TIMEOUTS


func opponent_timeouts_remaining() -> int:
	# The opponent has no coach modifier or timeout action in the alpha.
	return STANDARD_TIMEOUTS


func timeouts_remaining() -> int:
	var used := _timeouts_used_this_quarter if _timeout_used_quarter == quarter else 0
	return maxi(_timeout_limit() - used, 0)


func can_call_timeout() -> bool:
	return not is_final and timeouts_remaining() > 0


## Mark the timeout used, roll recovery for each starter, and rest the bench.
func call_timeout() -> bool:
	if not can_call_timeout():
		return false
	if _timeout_used_quarter != quarter:
		_timeout_used_quarter = quarter
		_timeouts_used_this_quarter = 0
	_timeouts_used_this_quarter += 1
	_possession._invalidate_read()
	_last_timeout_recovery.clear()
	for player: Player in roster:
		var recovered := _rng.randf() < TIMEOUT_RECOVERY_CHANCE
		var condition: PlayerCondition = _player_conditions.get(player)
		if recovered and condition != null and condition.exhaustion > 0:
			condition.exhaustion -= 1
			_last_timeout_recovery[player] = 1
	recover_bench_exhaustion(1, _last_timeout_recovery)
	return true


func get_last_timeout_recovery() -> Dictionary[Player, int]:
	return _last_timeout_recovery.duplicate()


## Append-only scoring record for the quarter-summary card (#162).
func _record_scoring_event(shooter: Player, points: int) -> void:
	if points <= 0:
		return
	_scoring_log.append({
		"quarter": quarter,
		"side": _active_side,
		"shooter": shooter,
		"points": points,
	})


## Scoring events for one quarter, in order. The entries are shared
## dictionaries from the log; callers must not mutate them.
func get_quarter_scoring(quarter_number: int) -> Array:
	var events: Array = []
	for entry: Dictionary in _scoring_log:
		if int(entry.get("quarter", 0)) == quarter_number:
			events.append(entry)
	return events


## Refresh the newly-started player possession after a quarter-break substitution.
func refresh_player_possession_after_substitution() -> void:
	if is_final or _active_side != Side.PLAYER:
		return
	_start_possession(_first_player(Side.PLAYER))


## Convenience wrapper for callers that only need the primary result.
func call_play(
	hand_index: int,
	participant: Player = null,
	partner: Player = null,
	defender: Player = null,
) -> PlayResult:
	return resolve_call(hand_index, participant, partner, defender).result


## The hand index identifies one copy even if several cards share a Play resource.
## The participant handles a setup or takes a shot. A play may also name a partner and defender.
func resolve_call(
	hand_index: int,
	participant: Player = null,
	partner: Player = null,
	defender: Player = null,
) -> CallOutcome:
	var outcome := CallOutcome.new()
	outcome.result = _resolve_play(hand_index, participant, partner, defender, outcome.events)
	if outcome.result != PlayResult.ILLEGAL:
		_run_opponent_if_started(outcome.events)
	return outcome


## Narrow reaction seam for Hard Foul. Call only after an accepted shooting call is selected.
func resolve_forced_shooting_foul(
	hand_index: int, participant: Player = null, partner: Player = null,
	defender: Player = null,
) -> CallOutcome:
	var outcome := CallOutcome.new()
	var preview := preview_call(hand_index, participant, partner, defender)
	if _forced_foul_used or preview.reason != PlayContext.IllegalReason.NONE \
		or preview.play.resolution != Play.Resolution.SHOT or not FoulRules.is_enforcer(defender):
		return outcome
	outcome.result = _resolve_play(hand_index, participant, partner, defender, outcome.events, true)
	if outcome.result != PlayResult.ILLEGAL:
		if not _events_end_possession(outcome.events):
			_forced_foul_used = true
		_run_opponent_if_started(outcome.events)
	return outcome


func _events_end_possession(events: Array[PossessionEvent]) -> bool:
	for event: PossessionEvent in events:
		if event.kind == EventKind.POSSESSION_ENDED:
			return true
	return false


## Enumerate the coach's affordable calls and explicit player assignments without changing state.
func get_legal_call_offers() -> Array[CallOffer]:
	var offers: Array[CallOffer] = []
	if is_final or _active_side != Side.PLAYER:
		return offers

	var available: Array[Player] = []
	for player in _player_conditions:
		if _available_offensive_player(player):
			available.append(player)

	for hand_index in range(_hand.size()):
		var play := _hand[hand_index]
		if play != null:
			if play.special_effect == &"audible" and not can_use_audible(hand_index):
				continue
			_append_play_offers(offers, play, hand_index, available)
	for play in _situational_plays:
		if _can_use_situational_play(play):
			_append_play_offers(offers, play, -1, available)
	var handoff := preview_pg_handoff()
	_append_offer(offers, -1, handoff.receiver, null, handoff)
	return offers


## Recheck the selected assignment before spending its hand copy or situational use.
func resolve_offer(offer: CallOffer) -> CallOutcome:
	var outcome := CallOutcome.new()
	if offer == null or offer._owner_id != get_instance_id() or offer._revision != _call_revision:
		return outcome
	if is_final or _active_side != Side.PLAYER or offer.hand_index < -1:
		return outcome
	if not _available_offensive_player(offer.participant) or (
		offer.partner != null and not _available_offensive_player(offer.partner)
	):
		return outcome

	var context: PlayContext
	if offer.hand_index >= 0:
		if offer.hand_index >= _hand.size() or _hand[offer.hand_index] != offer.play:
			return outcome
		context = _preview_play_matchup(
			offer.play, offer.participant, offer.partner, offer.special_variant,
		)
	elif offer.play == _pg_handoff:
		context = preview_pg_handoff()
		if context.receiver != offer.participant:
			return outcome
	elif offer.play in _situational_plays and _can_use_situational_play(offer.play):
		context = _preview_play_matchup(offer.play, offer.participant, offer.partner)
	else:
		return outcome
	if context.reason != PlayContext.IllegalReason.NONE:
		return outcome
	var original := offer.preview
	if original == null or context.handler != original.handler or context.receiver != original.receiver \
		or context.screener != original.screener or context.shooter != original.shooter:
		return outcome

	outcome.result = _resolve_context(context, offer.hand_index, outcome.events)
	_run_opponent_if_started(outcome.events)
	return outcome


func _can_use_situational_play(play: Play) -> bool:
	if _called_play_ids.has(play.id) and play.id not in ALWAYS_AVAILABLE_SCORING_IDS:
		return false
	for in_hand in _hand:
		if in_hand != null and in_hand.id == play.id:
			return false
	return true


func _append_play_offers(
	offers: Array[CallOffer], play: Play, hand_index: int, available: Array[Player],
) -> void:
	var participants := available
	if play.court_roles in [Play.CourtRoles.HANDLER, Play.CourtRoles.SCREEN,
		Play.CourtRoles.SCREEN_TO_SHOOTER] or (
			play.court_roles == Play.CourtRoles.LEGACY
			and _possession.phase == PossessionContext.Phase.OUTLET
	):
		if ball_handler not in available:
			return
		participants = [ball_handler]
	if play.special_effect == &"highlight_reel":
		# Show the lob first when it is legal so the card's default selection is
		# the alley-oop. Both variants require a distinct receiver; do not create
		# a receiver-less automatic no-look offer for the current handler.
		for receiver in available:
			if receiver == ball_handler:
				continue
			var lob_preview := _preview_play_matchup(play, receiver, null, &"alley_oop")
			_append_offer(offers, hand_index, receiver, null, lob_preview)
		for receiver in available:
			if receiver == ball_handler:
				continue
			var pass_preview := _preview_play_matchup(play, receiver, null, &"no_look")
			_append_offer(offers, hand_index, receiver, null, pass_preview)
		return
	for participant in participants:
		if play.court_roles not in [Play.CourtRoles.SCREEN, Play.CourtRoles.SCREEN_TO_SHOOTER]:
			var preview := _preview_play_matchup(play, participant, null)
			_append_offer(offers, hand_index, participant, null, preview)
			if play.special_effect == &"instant_offense":
				var three_preview := _preview_play_matchup(play, participant, null, &"three")
				_append_offer(offers, hand_index, participant, null, three_preview)
		elif play.special_effect == &"bully_ball":
			var unassisted := _preview_play_matchup(play, participant, null)
			_append_offer(offers, hand_index, participant, null, unassisted)
		if play.supports_partner():
			for partner in available:
				var preview := _preview_play_matchup(play, participant, partner)
				_append_offer(offers, hand_index, participant, partner, preview)


func _append_offer(
	offers: Array[CallOffer], hand_index: int, participant: Player, partner: Player,
	context: PlayContext,
) -> void:
	if context.reason != PlayContext.IllegalReason.NONE:
		return
	var offer := CallOffer.new()
	offer.play = context.play
	offer.hand_index = hand_index
	offer.participant = participant
	offer.partner = partner
	offer.preview = context
	offer.chain_make_bonus_applied = context.chain_make_bonus_applied
	offer.description = context.play.description
	offer.special_variant = context.special_variant
	if offer.description.is_empty():
		offer.description = "Run this play with the selected players."
	if hand_index < 0 and context.play.id not in ALWAYS_AVAILABLE_SCORING_IDS:
		offer.description += " Available once this possession."
	if context.special_variant == &"alley_oop":
		offer.description += " Mode: alley-oop."
	elif context.special_variant == &"no_look":
		offer.description += " Mode: no-look pass."
	offer.cost = context.effective_cost
	if context.shooter != null:
		offer.make_percentage = roundi(clampf(context.make_chance, 0.0, 1.0) * 100.0)
	if context.passer != null:
		offer.role_labels.append(_role_label(context.passer, "Passer"))
		offer.role_labels.append(_role_label(context.receiver, "Receiver"))
	elif context.handler != null and context.handler != context.shooter:
		offer.role_labels.append(_role_label(context.handler, "Handler"))
	if context.screener != null:
		offer.role_labels.append(_role_label(context.screener, "Screener"))
	elif context.partner != null:
		offer.role_labels.append(_role_label(context.partner, "Partner"))
	if context.shooter != null:
		offer.role_labels.append(_role_label(context.shooter, "Shooter"))
	offer._owner_id = get_instance_id()
	offer._revision = _call_revision
	offers.append(offer)


func _role_label(player: Player, role: String) -> String:
	var label := player.display_name
	if label.is_empty():
		label = Player.Position.keys()[player.position]
	return "%s: %s" % [role, label]


## Offer the coach a fixed-price pass before the lead handler runs a play.
func preview_pg_handoff() -> PlayContext:
	var context := PlayContext.new(_pg_handoff)
	if is_final:
		context.reason = PlayContext.IllegalReason.GAME_OVER
	elif not _available_offensive_player(ball_handler):
		context.reason = PlayContext.IllegalReason.NO_HANDLER
	elif ball_handler.position == Player.Position.PG:
		context.reason = PlayContext.IllegalReason.PG_ALREADY_HAS_BALL
	else:
		var point_guard := _available_point_guard()
		if point_guard == null:
			context.reason = PlayContext.IllegalReason.NO_AVAILABLE_PG
		elif context.call_cost > _play_calls:
			context.reason = PlayContext.IllegalReason.INSUFFICIENT_CALLS
		elif _previous_play != null:
			context.reason = PlayContext.IllegalReason.HANDOFF_TOO_LATE
		else:
			context.reason = _resolve_roles(context, point_guard, null, null)
	return context


func resolve_pg_handoff() -> CallOutcome:
	var outcome := CallOutcome.new()
	var context := preview_pg_handoff()
	if context.reason != PlayContext.IllegalReason.NONE:
		return outcome

	outcome.result = _resolve_context(context, -1, outcome.events)
	return outcome


func _available_point_guard() -> Player:
	for player in _offense_conditions():
		if player.position == Player.Position.PG and _available_offensive_player(player):
			return player
	return null


## Evaluate a call without using RNG, spending calls, or recording participation.
## For a pass, participant selects the receiver and the current ball handler is the passer.
func preview_call(
	hand_index: int, participant: Player = null, partner: Player = null, defender: Player = null,
) -> PlayContext:
	if is_final or hand_index < 0 or hand_index >= _hand.size() or _hand[hand_index] == null:
		var context := PlayContext.new()
		context.reason = PlayContext.IllegalReason.GAME_OVER if is_final else PlayContext.IllegalReason.NO_CARD
		return context
	return _preview_play(_hand[hand_index], participant, partner, defender)


func _preview_play(
	play: Play, participant: Player, partner: Player, defender: Player,
	special_variant: StringName = &"",
) -> PlayContext:
	var context := PlayContext.new(play)
	if play.special_effect == &"highlight_reel" and special_variant == &"":
		special_variant = &"alley_oop"
	context.special_variant = special_variant
	context.reason = _resolve_roles(context, participant, partner, defender)
	if context.reason != PlayContext.IllegalReason.NONE:
		context.call_cost = -1
		return context
	if special_variant == &"no_look":
		var receiver := participant
		if receiver == null or receiver == ball_handler:
			context.reason = PlayContext.IllegalReason.SELF_PASS
			context.call_cost = -1
			return context
		var pass_reason := _pass_illegal_reason(Play.PassLane.NONE, receiver)
		if pass_reason != PlayContext.IllegalReason.NONE:
			context.reason = pass_reason
			context.call_cost = -1
			return context
		context.handler = ball_handler
		context.passer = ball_handler
		context.receiver = receiver
		context.actor = receiver
		context.shooter = null
	elif special_variant == &"alley_oop":
		if participant == null or participant == ball_handler:
			context.reason = PlayContext.IllegalReason.SELF_PASS
			context.call_cost = -1
			return context
		context.handler = ball_handler
		context.passer = ball_handler
		context.receiver = participant
		context.actor = participant
		context.shooter = participant
	if special_variant == &"three":
		context.set_release(CourtGeometry.TOP)
	var unlock_context_player := context.passer if special_variant == &"no_look" else null
	var trait_eligible := TraitRules.is_play_eligible_for_context(context)
	if play.special_effect == &"highlight_reel":
		if special_variant == &"alley_oop":
			trait_eligible = TraitRules.is_play_eligible_for_player(context.shooter, play) \
				or TraitRules.is_play_eligible_for_player(context.passer, play)
		elif unlock_context_player != null:
			trait_eligible = TraitRules.is_play_eligible_for_player(unlock_context_player, play)
	if not trait_eligible:
		context.reason = PlayContext.IllegalReason.TRAIT_REQUIRED
		context.call_cost = -1
		return context
	var special_reason := _validate_special_play(context)
	if special_reason != PlayContext.IllegalReason.NONE:
		context.reason = special_reason
		context.call_cost = -1
		return context

	var shooter_condition: PlayerCondition = _offense_conditions().get(context.shooter)
	var clutch_heat_unlock := _has_plus_skill(context.shooter, PlayerSkill.SkillId.CLUTCH) \
		and shooter_condition != null and shooter_condition.heat >= shooter_condition.heat_cap - 1
	if play.resolution == Play.Resolution.SHOT and play.is_heat_check and (
		shooter_condition == null or (shooter_condition.heat < shooter_condition.heat_cap
		and not clutch_heat_unlock)
	):
		context.reason = PlayContext.IllegalReason.INSUFFICIENT_HEAT
		context.call_cost = -1
		return context
	if campaign_rules_enabled and play.is_deep_range and play.requires_gunner_for_deep_range \
		and not MatchSituation.deep_shot_is_eligible(play, _has_trait(context.shooter, &"gunner")):
		context.reason = PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT
		context.call_cost = -1
		return context
	return _price_execution(context)


## The preview supplies live roles and a contest before these modifiers run.
func _price_execution(context: PlayContext, continuation := false) -> PlayContext:
	_trip_execution = context
	var play := context.play
	var shooter_condition: PlayerCondition = _offense_conditions().get(context.shooter)
	if previous_play_has_tag(play.previous_play_tag):
		context.make_chance += play.chain_make_bonus
		context.chain_make_bonus_applied = play.chain_make_bonus > 0.0
	if play.id in ALWAYS_AVAILABLE_SCORING_IDS and _is_unprepared_set_look():
		context.make_chance -= 0.15
	if shooter_condition != null:
		context.make_chance -= (
			shooter_condition.exhaustion * shooter_condition.exhaustion_make_penalty
		)
	var stats_applied := _apply_shooting_stats(context)

	if context.shooter != null:
		_apply_ability(context.shooter, PlayContext.Role.SHOOTER, context)
	elif context.receiver != null and play.court_roles != Play.CourtRoles.RESET:
		_apply_ability(context.receiver, PlayContext.Role.RECEIVER, context)
	elif context.actor != null:
		var actor_role := PlayContext.Role.HANDLER
		if play.court_roles == Play.CourtRoles.LEGACY:
			actor_role = PlayContext.Role.SHOOTER
		_apply_ability(context.actor, actor_role, context)
	if context.passer != context.actor:
		_apply_ability(context.passer, PlayContext.Role.PASSER, context)
	var partner_role := PlayContext.Role.PARTNER
	if context.screener != null:
		partner_role = PlayContext.Role.SCREENER
	if context.partner != context.actor:
		_apply_ability(context.partner, partner_role, context)
	stats_applied = _apply_player_skills(context) or stats_applied
	stats_applied = _apply_player_traits(context) or stats_applied
	var roller := _possession.screener
	if play.resolution == Play.Resolution.SHOT and _possession.phase == PossessionContext.Phase.SCREEN \
		and _possession.location_of(roller) == PossessionContext.Location.PAINT \
		and roller not in [context.actor, context.passer, context.partner]:
		_apply_ability(roller, PlayContext.Role.REBOUNDER, context)
	_apply_ability(context.defender, PlayContext.Role.DEFENDER, context)

	stats_applied = _apply_contest_stats(context) or stats_applied
	stats_applied = _apply_turnover_stats(context) or stats_applied
	stats_applied = _apply_rebound_stats(context) or stats_applied
	stats_applied = _apply_rebounder_skills(context) or stats_applied
	stats_applied = _apply_special_play_preview(context) or stats_applied
	if context.prevent_interception:
		context.turnover_chance = 0.0
	if context.skill_rebound_bonus > 0.0:
		context.rebound_chance += context.skill_rebound_bonus
		stats_applied = true
	if context.skill_block_bonus > 0.0:
		context.block_chance += context.skill_block_bonus
		stats_applied = true
	if context.skill_turnover_on_contested_miss > 0.0:
		stats_applied = true
	if campaign_rules_enabled and context.play.resolution == Play.Resolution.SHOT \
		and context.play.shot_stat != PlayerStats.Stat.FREE_THROW \
		and context.shooter != null:
		var ignore_negative_state := TraitRules.has_effect(
			context.shooter.traits, &"ignore_negative_state", &"play_effectiveness",
		)
		var pressure := get_pressure_penalty(
			context.shooter, _active_side, ignore_negative_state, false,
	)
		if pressure > 0.0:
			context.make_chance -= pressure
			stats_applied = true
	if not is_equal_approx(context.turnover_multiplier, 1.0):
		context.turnover_chance *= context.turnover_multiplier
		stats_applied = true
	if stats_applied:
		context.make_chance = clampf(context.make_chance, 0.0, 1.0)
		context.turnover_chance = clampf(context.turnover_chance, 0.0, 1.0)
		context.rebound_chance = clampf(context.rebound_chance, 0.0, 1.0)
		context.block_chance = clampf(context.block_chance, 0.0, 1.0)
	if play.special_effect == &"workhorse":
		context.make_chance = 1.0

	if _active_side == Side.PLAYER and String(coach_id) == CoachCatalog.MATH_GUY \
		and play.resolution == Play.Resolution.SHOT and context.shooter != null \
		and context.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT:
		context.call_cost -= 1
	if _active_side == Side.PLAYER and String(coach_id) == CoachCatalog.TEMPO_PUSHER \
		and _possession.transition_available:
		context.call_cost = 0
	context.call_cost = 0 if continuation else maxi(context.call_cost, 0)
	if context.call_cost > _play_calls:
		context.reason = PlayContext.IllegalReason.INSUFFICIENT_CALLS
	_trip_execution = null
	return context


func _is_unprepared_set_look() -> bool:
	return _possession.phase == PossessionContext.Phase.SET \
		and not _possession.transition_available and _possession.helping_defender == null


func _validate_special_play(context: PlayContext) -> PlayContext.IllegalReason:
	match context.play.special_effect:
		&"audible":
			if not _called_play_ids.is_empty():
				return PlayContext.IllegalReason.TRAIT_REQUIRED
		&"captains_huddle":
			if _captains_huddle_used.get(context.handler, false):
				return PlayContext.IllegalReason.TRAIT_REQUIRED
		&"hero_ball":
			if context.handler != ball_handler or context.actor != ball_handler or context.partner != null:
				return PlayContext.IllegalReason.WRONG_HANDLER
		&"second_chance":
			if _possession.last_offensive_rebounder == null:
				return PlayContext.IllegalReason.WRONG_PHASE
			if context.shooter != _possession.last_offensive_rebounder \
				and _possession.location_of(context.shooter) != PossessionContext.Location.PAINT:
				return PlayContext.IllegalReason.WRONG_HANDLER
		&"ice_in_his_veins", &"dagger":
			if not _is_late_close_game():
				return PlayContext.IllegalReason.WRONG_PHASE
		&"instant_offense":
			var condition: PlayerCondition = _offense_conditions().get(context.shooter)
			if condition == null or not _instant_offense_available.get(context.shooter, false):
				return PlayContext.IllegalReason.TRAIT_REQUIRED
		&"bully_ball":
			if context.shooter != ball_handler:
				return PlayContext.IllegalReason.WRONG_HANDLER
	return PlayContext.IllegalReason.NONE


func _apply_special_play_preview(context: PlayContext) -> bool:
	var applied := false
	match context.play.special_effect:
		&"bully_ball":
			context.make_chance += 0.15
			context.shooting_foul_chance_bonus = 0.05
			applied = true
		&"poster_attempt":
			context.make_chance += 0.10
			context.shooting_foul_chance_bonus = 0.10
			applied = true
		&"hero_ball":
			context.make_chance += 0.20
			context.special_exhaustion_after_attempt = 10
			applied = true
		&"second_chance":
			context.make_chance += 0.15
			applied = true
		&"highlight_reel":
			context.turnover_chance *= 2.0
			if context.special_variant == &"alley_oop":
				context.special_heat_on_make += 1
				context.special_team_heat_on_make = 1
			applied = true
		&"dagger":
			context.special_drain_hottest_opponent = true
			applied = true
		&"instant_offense":
			context.make_chance += 0.20
			applied = true
		&"workhorse":
			context.make_chance = 1.0
			applied = true
	if _highlight_reel_pending and context.play.resolution == Play.Resolution.SHOT \
		and context.special_variant != &"no_look":
		context.special_heat_on_make += 1
		context.special_team_heat_on_make = 1
		applied = true
	if applied:
		context.trait_effect_notes.append(context.play.display_name + " special effect")
	return applied


func _stat(player: Player, stat: PlayerStats.Stat) -> int:
	if player == null:
		return STAT_NEUTRAL
	var value := player.stat_value(stat)
	if _trip_stat_bonus.is_valid():
		value = clampi(value + int(_trip_stat_bonus.call(player, stat, _trip_execution)), 0, 99)
	if campaign_rules_enabled and _player_conditions.has(player):
		return _team_heat[Side.PLAYER].scale_attribute(value)
	if campaign_rules_enabled and _opponent_conditions.has(player):
		return _team_heat[Side.OPPONENT].scale_attribute(value)
	return value


func _is_paint_shot(shot_stat: PlayerStats.Stat) -> bool:
	return shot_stat in [PlayerStats.Stat.CLOSE_SHOT, PlayerStats.Stat.DRIVING_LAYUP]


func _is_drive_play(play: Play) -> bool:
	return &"drive" in play.tags or play.shot_stat == PlayerStats.Stat.DRIVING_LAYUP \
		or play.motion == Play.Motion.DRIVE


func _has_plus_skill(player: Player, skill_id: PlayerSkill.SkillId) -> bool:
	if player == null:
		return false
	for skill: PlayerSkill in player.skills:
		if skill != null and skill.skill_id == skill_id and skill.is_plus:
			return true
	return false


func _apply_player_skills(context: PlayContext) -> bool:
	var play := context.play
	var shooter := context.shooter
	var shot := play.resolution == Play.Resolution.SHOT
	var catch_shoot := &"catch_and_shoot" in play.tags
	var drive := _is_drive_play(play)
	var post := &"post" in play.tags
	var isolation := &"isolation" in play.tags
	var pick_roll := &"pick_and_roll" in play.tags \
		or (_possession.phase == PossessionContext.Phase.SCREEN and _possession.screener != null)
	var contested_jumper := shot and not _is_paint_shot(context.shot_stat) \
		and context.shot_stat != PlayerStats.Stat.FREE_THROW
	var clutch: bool = _remaining_possessions <= 2 and abs(player_score - opponent_score) <= 5
	var applied := false
	var players: Array[Player] = [context.actor, context.partner, context.screener,
		context.passer, context.receiver, shooter, context.defender, _possession.screener,
		_possession_last_passer]
	var seen: Dictionary[Player, bool] = {}
	for player: Player in players:
		if player == null or seen.has(player):
			continue
		seen[player] = true
		var first_through := player not in _possession_participants
		for skill: PlayerSkill in player.skills:
			if skill == null:
				continue
			var bonus := 0.20 if skill.is_plus else 0.10
			match skill.skill_id:
				PlayerSkill.SkillId.SNIPER:
					if player == shooter and catch_shoot \
						and context.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT:
						context.make_chance += bonus
						applied = true
						if skill.is_plus:
							context.skill_heat_on_make += 1
				PlayerSkill.SkillId.SLASHER:
					if player == shooter and shot and drive \
					and context.shot_stat == PlayerStats.Stat.DRIVING_LAYUP:
						context.make_chance += bonus
						applied = true
						if skill.is_plus:
							context.contest_multiplier = 0.0
				PlayerSkill.SkillId.POST_TECHNICIAN:
					if player == shooter and shot and post:
						context.make_chance += bonus
						applied = true
						if skill.is_plus:
							context.skill_half_exhaustion[player] = true
				PlayerSkill.SkillId.BRICK_WALL:
					if player in [context.screener, _possession.screener] and pick_roll and shot \
						and context.shooter in [context.handler, player]:
						if context.shooter == context.handler:
							context.make_chance += 0.15 if skill.is_plus else 0.10
							applied = true
						elif skill.is_plus and context.shooter == player:
							context.make_chance += 0.15
							applied = true
						if skill.is_plus:
							context.skill_refund_on_make += 1
				PlayerSkill.SkillId.DIMER:
					var shooting_pass := context.receiver != null and (
						(shot and context.receiver == shooter)
						or play.pass_lane in [Play.PassLane.HELP_OUTLET, Play.PassLane.PERIMETER]
					)
					var assisted_shot := shot and (
						(player == context.passer and shooting_pass)
						or (context.passer == null and player == _possession_last_passer
							and shooter == _possession_last_pass_receiver)
					)
					if assisted_shot and shooter != player:
						context.make_chance += bonus
						applied = true
					if skill.is_plus and player == context.passer and shooting_pass:
						context.prevent_interception = true
						applied = true
				PlayerSkill.SkillId.ANKLE_BREAKER:
					if player == context.actor and isolation:
						context.make_chance += bonus
						applied = true
						context.turnover_multiplier *= 0.5
						if skill.is_plus:
							context.skill_refund_on_make += 1
				PlayerSkill.SkillId.CLUTCH:
					if player == shooter and shot and clutch:
						context.make_chance += bonus
						applied = true
				PlayerSkill.SkillId.CLAMPS:
					if player == context.defender and contested_jumper:
						context.make_chance -= bonus
						applied = true
						if skill.is_plus:
							context.skill_turnover_on_contested_miss = 0.20
				PlayerSkill.SkillId.ERASER:
					if player == context.defender and shot and _is_paint_shot(context.shot_stat):
						context.skill_block_bonus += bonus
						applied = true
						if skill.is_plus:
							context.skill_refund_on_block += 1
				PlayerSkill.SkillId.DEADEYE:
					if player == shooter and contested_jumper:
						context.contest_multiplier = 0.0 if skill.is_plus else minf(
							context.contest_multiplier, 0.5)
						applied = true
				PlayerSkill.SkillId.RELOCATOR:
					if player == shooter and shot and (&"cut" in play.tags or &"spot_up" in play.tags):
						context.make_chance += bonus
						applied = true
						if skill.is_plus and first_through:
							context.skill_open_shot = true
							context.contest_multiplier = 0.0
	return applied


## Traits modify only authored match outcomes and campaign state hooks.
func _apply_player_traits(context: PlayContext) -> bool:
	var play := context.play
	var shooter := context.shooter
	var applied := false
	var gunner := context.handler if context.handler != null else context.actor
	if gunner == null:
		gunner = context.shooter
	var doubled := context.defender != null and _possession.helping_defender != null \
		and _possession.helping_defender != context.defender \
		and _possession.open_teammate != context.actor
	if gunner != null and play.resolution != Play.Resolution.SHOT \
		and context.defender != null and TraitRules.has_effect(
		gunner.traits, &"make_penalty", &"non_shooting_play",
	):
		context.turnover_chance -= TraitRules.total_effect_value(
			gunner.traits, &"make_penalty", &"non_shooting_play",
		)
		context.trait_effect_notes.append("Gunner: −10 percentage points on non-shooting plays")
		applied = true
	if gunner != null and doubled and TraitRules.has_effect(
		gunner.traits, &"turnover_bonus", &"doubled",
	):
		context.turnover_chance += TraitRules.total_effect_value(
			gunner.traits, &"turnover_bonus", &"doubled",
		)
		context.trait_effect_notes.append("Gunner: +10 percentage points turnover risk when doubled")
		applied = true
	if shooter != null and play.resolution == Play.Resolution.SHOT:
		var shooter_traits := shooter.traits
		var aggressive_finish := &"aggressive_finish" in play.tags \
			or &"drive" in play.tags or &"post" in play.tags
		if aggressive_finish and TraitRules.has_effect(
			shooter_traits, &"make_bonus", &"aggressive_finish",
		):
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_bonus", &"aggressive_finish",
			)
			context.trait_effect_notes.append("Hot Headed: +15 percentage points on aggressive finishes")
			applied = true
		if (play.id == &"isolation_drive" or &"iso" in play.tags) and TraitRules.has_effect(
			shooter_traits, &"make_bonus", &"iso_through_player",
		):
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_bonus", &"iso_through_player",
			)
			context.trait_effect_notes.append("Ball Hog: +15 percentage points on isolation")
			applied = true
		if context.shot_stat == PlayerStats.Stat.THREE_POINT_SHOT and TraitRules.has_effect(
			shooter_traits, &"make_bonus", &"three_point_shot",
		):
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_bonus", &"three_point_shot",
			)
			context.trait_effect_notes.append("Gunner: +10 percentage points on threes")
			applied = true
		if TraitRules.has_effect(shooter_traits, &"make_penalty", &"own_scoring"):
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_penalty", &"own_scoring",
			)
			context.trait_effect_notes.append("Coach on the Floor: −10 percentage points to own scoring chance")
			applied = true
		var leader := _trait_in_offense(&"leader", shooter)
		if leader != null:
			context.make_chance += TraitRules.total_effect_value(
				leader.traits, &"make_bonus", &"teammate_play",
			)
			context.trait_effect_notes.append("Leader: +5 percentage points for teammates")
			applied = true
		var shooter_condition: PlayerCondition = _offense_conditions().get(shooter)
		if shooter_condition != null and shooter_condition.spark_plug_bonus_pending:
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_bonus", &"first_possession_after_substitution",
			)
			context.trait_effect_notes.append("Spark Plug: +15 percentage points this possession")
			applied = true
		if TraitRules.has_effect(shooter_traits, &"make_penalty", &"first_quarter") and quarter == 1:
			context.make_chance += TraitRules.total_effect_value(
				shooter_traits, &"make_penalty", &"first_quarter",
			)
			context.trait_effect_notes.append("Silent Assassin: −10 percentage points in Q1")
			applied = true
		if _is_late_close_game():
			var late_bonus := TraitRules.total_effect_value(
				shooter_traits, &"make_bonus", &"late_close_game_shot",
			)
			if not is_zero_approx(late_bonus):
				context.make_chance += late_bonus
				context.trait_effect_notes.append("Silent Assassin: +15 percentage points in a late close game")
				applied = true
		if &"flashy" in play.tags and TraitRules.has_effect(
			shooter_traits, &"heat_gain_multiplier", &"flashy_play",
		):
			context.turnover_chance *= TraitRules.effect_multiplier(
				shooter_traits, &"turnover_chance_multiplier", &"flashy_play",
			)
			context.trait_effect_notes.append("Showman: double existing flashy turnover risk")
			applied = true

	var enforcer := context.defender
	if enforcer != null and play.resolution == Play.Resolution.SHOT \
		and TraitRules.has_effect(
			enforcer.traits, &"make_penalty", &"matched_scoring_play",
		):
		context.make_chance += TraitRules.total_effect_value(
			enforcer.traits, &"make_penalty", &"matched_scoring_play",
		)
		context.trait_effect_notes.append("Enforcer: −15 percentage points to matched scoring")
		applied = true

	var pass_chain_player := context.passer if context.passer != null else context.actor
	if pass_chain_player != null and previous_play_has_tag(play.previous_play_tag) \
		and TraitRules.has_effect(
			pass_chain_player.traits, &"chain_bonus_multiplier", &"pass_chain_through_player",
		):
		context.make_chance -= play.chain_make_bonus
		context.turnover_chance += TraitRules.total_effect_value(
			pass_chain_player.traits, &"turnover_bonus", &"pass_chain_through_player",
		)
		context.trait_effect_notes.append("Ball Hog: removes chain bonus, +10 percentage points turnover risk")
		applied = true

	var rebounder := context.offensive_rebounder
	if rebounder == null:
		for candidate: Player in _offense_conditions():
			if candidate != null and TraitRules.has_effect(
				candidate.traits, &"rebound_bonus", &"rebound_chance",
			):
				rebounder = candidate
				context.offensive_rebounder = candidate
				break
	if rebounder != null and TraitRules.has_effect(
		rebounder.traits, &"rebound_bonus", &"rebound_chance",
	):
		context.rebound_chance += TraitRules.total_effect_value(
			rebounder.traits, &"rebound_bonus", &"rebound_chance",
		)
		context.trait_effect_notes.append("Hustler: +15 percentage points offensive rebound chance")
		applied = true
	return applied


func _trait_in_offense(trait_id: StringName, except_player: Player = null) -> Player:
	for player: Player in _offense_conditions():
		if player != except_player and player.has_trait(trait_id):
			return player
	return null


func _is_late_close_game() -> bool:
	return MatchSituation.is_close_and_late(
		_score_for_side(_active_side), _score_for_side(_other_side()), _remaining_possessions,
	)


func _record_heat_gain(
	player: Player, condition: PlayerCondition, play: Play, base_gain: int,
	half_rate: bool = false,
) -> void:
	if player == null or condition == null or base_gain <= 0:
		return
	var multiplier := TraitRules.effect_multiplier(player.traits, &"heat_gain_multiplier", &"heat_gain")
	var personal_slowdown_count := int(player.has_trait(&"stoic")) \
		+ int(player.has_trait(&"iron_man"))
	if personal_slowdown_count > 1:
		multiplier *= pow(2.0, float(personal_slowdown_count - 1))
	if quarter == 1:
		multiplier *= TraitRules.effect_multiplier(
			player.traits, &"heat_gain_multiplier", &"early_heat_gain",
		)
	if &"flashy" in play.tags:
		multiplier *= TraitRules.effect_multiplier(
			player.traits, &"heat_gain_multiplier", &"flashy_play",
		)
	if campaign_rules_enabled and half_rate:
		multiplier *= 0.5
	var extra_gain := TraitRules.total_effect_value(player.traits, &"heat_gain_bonus", &"score")
	var accumulated := condition.heat_fraction + float(base_gain) * multiplier + extra_gain
	var whole_heat := floori(accumulated)
	condition.heat_fraction = accumulated - float(whole_heat)
	condition.heat = mini(condition.heat + whole_heat, condition.heat_cap)
	if condition.heat >= condition.heat_cap:
		condition.heat_fraction = 0.0


func _roster_for_side(side: int) -> Array[Player]:
	return roster if side == Side.PLAYER else _opponent_roster


func _drain_hottest_opponent_heat() -> void:
	var side := _other_side()
	var target: Player
	var highest_heat := 0
	for player: Player in _roster_for_side(side):
		var candidate: PlayerCondition = _conditions_for(side).get(player)
		if candidate != null and candidate.heat > highest_heat:
			highest_heat = candidate.heat
			target = player
	if target != null:
		var condition: PlayerCondition = _conditions_for(side)[target]
		condition.heat -= 1
		if condition.heat == 0:
			condition.heat_fraction = 0.0


func _trait_exhaustion_multiplier(player: Player) -> float:
	var multiplier := TraitRules.effect_multiplier(
		player.traits, &"exhaustion_multiplier", &"exhaustion_gain",
	)
	if player.has_trait(&"spark_plug") and (player in roster or player in _opponent_roster):
		multiplier *= TraitRules.effect_multiplier(
			player.traits, &"exhaustion_multiplier", &"starter_exhaustion_gain",
		)
	return multiplier


func _apply_rebounder_skills(context: PlayContext) -> bool:
	var rebounder := context.offensive_rebounder
	if rebounder == null:
		return false
	var applied := false
	for skill: PlayerSkill in rebounder.skills:
		if skill != null and skill.skill_id == PlayerSkill.SkillId.BOARD_CRASHER:
			context.skill_rebound_bonus += 0.20 if skill.is_plus else 0.10
			applied = true
			if skill.is_plus:
				context.skill_refund_on_offensive_rebound += 1
	return applied


## The shooting attribute prices the shot on a multiplier centered on 50. The
## multiplier keeps authored zero-chance fixtures at zero and never leaves the
## authored 0-1 band.
func _apply_shooting_stats(context: PlayContext) -> bool:
	if context.play.resolution != Play.Resolution.SHOT or context.shooter == null:
		return false

	var shooter := context.shooter
	var shot_stat := context.shot_stat
	var applied := false
	var shooting_delta := _stat(shooter, shot_stat) - STAT_NEUTRAL
	if shooting_delta != 0:
		context.make_chance *= clampf(1.0 + float(shooting_delta) * SHOT_STAT_WEIGHT, 0.5, 1.5)
		applied = true

	if _is_paint_shot(shot_stat) or &"post" in context.play.tags:
		var strength_delta := _stat(shooter, PlayerStats.Stat.STRENGTH) - STAT_NEUTRAL
		var defender_strength := maxi(
			_stat(context.defender, PlayerStats.Stat.STRENGTH) - STAT_NEUTRAL, 0,
		)
		var contact := float(strength_delta - defender_strength) * STRENGTH_FINISH_WEIGHT
		if not is_zero_approx(contact):
			context.make_chance += contact
			applied = true
		if shot_stat == PlayerStats.Stat.DRIVING_LAYUP:
			var handle_delta := _stat(shooter, PlayerStats.Stat.SPEED_WITH_BALL) - STAT_NEUTRAL
			if handle_delta != 0:
				context.make_chance += float(handle_delta) * SPEED_WITH_BALL_FINISH_WEIGHT
				applied = true
	var screener := context.screener if context.screener != null else context.partner
	if &"screen" in context.play.tags and screener != null:
		var screen_strength := _stat(screener, PlayerStats.Stat.STRENGTH) \
			- _stat(context.defender, PlayerStats.Stat.STRENGTH)
		if screen_strength != 0:
			context.make_chance += float(screen_strength) * STRENGTH_FINISH_WEIGHT
			applied = true

	if context.play.requires_transition:
		var speed_delta := _stat(shooter, PlayerStats.Stat.SPEED) - STAT_NEUTRAL
		if speed_delta != 0:
			context.make_chance += float(speed_delta) * SPEED_TRANSITION_WEIGHT
			applied = true
	return applied


## Interior defense and rim protection contest paint shots; perimeter defense
## contests jumpers. A missed contest roll stays a normal SHOT_MISSED + REBOUND.
func _apply_contest_stats(context: PlayContext) -> bool:
	if context.play.resolution != Play.Resolution.SHOT or context.defender == null \
		or context.shooter == null:
		return false
	var shot_stat := context.shot_stat
	if shot_stat == PlayerStats.Stat.FREE_THROW:
		return false

	var penalty := 0.0
	if _is_paint_shot(shot_stat):
		penalty += maxf(
			float(_stat(context.defender, PlayerStats.Stat.INTERIOR_DEFENSE) - STAT_NEUTRAL),
			0.0,
		) * PAINT_CONTEST_WEIGHT
		var block_penalty := maxf(
			float(_stat(context.defender, PlayerStats.Stat.BLOCK) - STAT_NEUTRAL), 0.0,
		) * BLOCK_CONTEST_WEIGHT
		var vertical_penalty := maxf(
			float(_stat(context.defender, PlayerStats.Stat.VERTICAL) - STAT_NEUTRAL), 0.0,
		) * VERTICAL_CONTEST_WEIGHT
		context.block_chance += block_penalty + vertical_penalty
		penalty += block_penalty + vertical_penalty
	else:
		penalty += maxf(
			float(_stat(context.defender, PlayerStats.Stat.PERIMETER_DEFENSE) - STAT_NEUTRAL),
			0.0,
		) * JUMPER_CONTEST_WEIGHT
	if penalty <= 0.0:
		return false
	context.make_chance -= penalty * context.contest_multiplier
	context.block_chance *= context.contest_multiplier
	return true


## A defender's steal creates pressure; the handler's pass accuracy or ball
## handle protects the ball. Neutral players add no roll and change no chance.
func _apply_turnover_stats(context: PlayContext) -> bool:
	var applied := false
	var steal_delta := maxi(_stat(context.defender, PlayerStats.Stat.STEAL) - STAT_NEUTRAL, 0)
	if steal_delta > 0:
		context.turnover_chance += float(steal_delta) * STEAL_PRESSURE_WEIGHT
		applied = true
	if context.turnover_chance > 0.0:
		var protection := _turnover_protection(context)
		if not is_equal_approx(protection, 1.0):
			context.turnover_chance *= protection
			applied = true
	return applied


func _turnover_protection(context: PlayContext) -> float:
	var delta := 0.0
	if context.passer != null:
		delta = float(_stat(context.passer, PlayerStats.Stat.PASS_ACCURACY) - STAT_NEUTRAL)
	elif _is_drive_play(context.play):
		delta = float(_stat(context.actor, PlayerStats.Stat.BALL_HANDLE) - STAT_NEUTRAL) \
			+ float(_stat(context.actor, PlayerStats.Stat.SPEED_WITH_BALL) - STAT_NEUTRAL) * 0.5
	else:
		return 1.0
	return clampf(1.0 - delta * TURNOVER_PROTECTION_WEIGHT, 0.6, 1.4)


## The best offensive rebounder against the defense's defensive rebound and
## vertical. GlassCleaner already named a rebounder, so its chance stacks.
func _apply_rebound_stats(context: PlayContext) -> bool:
	if context.play.resolution != Play.Resolution.SHOT:
		return false
	if context.offensive_rebounder != null:
		var delta := _offensive_rebound_delta(context.offensive_rebounder, context.defender)
		if is_zero_approx(delta):
			return false
		context.rebound_chance = clampf(context.rebound_chance + delta, 0.0, 0.95)
		return true

	var best: Player
	var best_chance := 0.0
	for candidate in [context.shooter, context.partner, context.screener]:
		if candidate == null:
			continue
		var chance := maxf(_offensive_rebound_delta(candidate, context.defender), 0.0)
		if chance > best_chance:
			best = candidate
			best_chance = chance
	if best == null:
		return false
	context.offensive_rebounder = best
	context.rebound_chance = best_chance
	return true


func _offensive_rebound_delta(player: Player, defender: Player) -> float:
	var offense := float(_stat(player, PlayerStats.Stat.OFFENSIVE_REBOUND) - STAT_NEUTRAL)
	var defense := float(maxi(
		_stat(defender, PlayerStats.Stat.DEFENSIVE_REBOUND) - STAT_NEUTRAL, 0,
	))
	var vertical := float(maxi(_stat(defender, PlayerStats.Stat.VERTICAL) - STAT_NEUTRAL, 0))
	return offense * OFFENSIVE_REBOUND_WEIGHT - defense * DEFENSIVE_REBOUND_WEIGHT \
		- vertical * DEFENSIVE_VERTICAL_REBOUND_WEIGHT


## Preview the default positional matchup of the resolved actor for either side.
func preview_matchup(hand_index: int, participant: Player = null, partner: Player = null) -> PlayContext:
	if is_final or hand_index < 0 or hand_index >= _hand.size() or _hand[hand_index] == null:
		return preview_call(hand_index, participant, partner)
	return _preview_play_matchup(_hand[hand_index], participant, partner)


func _preview_play_matchup(
	play: Play, participant: Player, partner: Player, special_variant: StringName = &"",
) -> PlayContext:
	var preview := _preview_play(play, participant, partner, null, special_variant)
	if preview.reason != PlayContext.IllegalReason.NONE or play.court_roles == Play.CourtRoles.RESET:
		return preview
	var defender := _matchup_defender(preview.actor)
	return _preview_play(play, participant, partner, defender, special_variant) \
		if defender != null else preview


func _resolve_roles(
	context: PlayContext, participant: Player, partner: Player, defender: Player,
) -> PlayContext.IllegalReason:
	var play := context.play
	var offense := _offense_conditions()
	if defender != null and not _conditions_for(_other_side()).has(defender):
		return PlayContext.IllegalReason.INELIGIBLE_DEFENDER
	if participant != null and (not offense.has(participant) or not _can_enter_game(participant)):
		return PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT
	if defender != null and not _can_enter_game(defender):
		return PlayContext.IllegalReason.INELIGIBLE_DEFENDER
	if partner != null and (not offense.has(partner) or not _can_enter_game(partner)
		or not play.supports_partner()):
		return PlayContext.IllegalReason.INELIGIBLE_PARTNER
	if not play.required_phases.is_empty() and _possession.phase not in play.required_phases:
		return PlayContext.IllegalReason.WRONG_PHASE

	if play.requires_transition and not _possession.transition_available:
		return PlayContext.IllegalReason.NO_TRANSITION

	# Once an outlet receiver has the ball, even an unmigrated call must respect that transfer.
	var requires_handler := (
		play.court_roles != Play.CourtRoles.LEGACY or _possession.phase == PossessionContext.Phase.OUTLET
	)
	if requires_handler and not _available_offensive_player(ball_handler):
		return PlayContext.IllegalReason.NO_HANDLER
	if play.court_roles == Play.CourtRoles.RESET:
		if participant == null:
			participant = _default_reset_handler()
		if not _available_offensive_player(participant):
			return PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT
		# The current holder runs the setup even when a teammate receives the ball.
		context.handler = ball_handler
		context.actor = ball_handler
		if participant != ball_handler:
			context.passer = ball_handler
			context.receiver = participant
		return PlayContext.IllegalReason.NONE
	if requires_handler and play.court_roles != Play.CourtRoles.PASS:
		if participant != null and participant != ball_handler:
			return PlayContext.IllegalReason.WRONG_HANDLER
		participant = ball_handler

	context.defender = defender
	if play.court_roles == Play.CourtRoles.LEGACY:
		if partner != null and (participant == null or partner == participant):
			return PlayContext.IllegalReason.INELIGIBLE_PARTNER
		context.actor = participant
		context.partner = partner
		if play.special_effect == &"bully_ball":
			context.screener = partner
		context.handler = participant if participant != null else ball_handler
	else:
		context.handler = ball_handler
		if play.court_roles == Play.CourtRoles.PASS:
			var pass_reason := _pass_illegal_reason(play.pass_lane, participant)
			if pass_reason != PlayContext.IllegalReason.NONE:
				return pass_reason
			context.passer = ball_handler
			context.receiver = participant
			context.actor = participant
		else:
			context.actor = participant
			if play.court_roles in [Play.CourtRoles.SCREEN, Play.CourtRoles.SCREEN_TO_SHOOTER]:
				if partner == null and play.special_effect != &"bully_ball":
					partner = _default_screener(ball_handler)
				if partner == null and play.special_effect != &"bully_ball":
					return PlayContext.IllegalReason.NO_SCREENER
				if partner != null and (partner == ball_handler or not _available_offensive_player(partner)):
					return PlayContext.IllegalReason.INELIGIBLE_PARTNER
				context.screener = partner
				context.partner = partner
				if play.court_roles == Play.CourtRoles.SCREEN_TO_SHOOTER:
					if _possession.passing_lane_is_blocked(partner):
						return PlayContext.IllegalReason.PASSING_LANE_CLOSED
					context.passer = ball_handler
					context.receiver = partner
					context.actor = partner

	if play.resolution == Play.Resolution.SHOT:
		context.shooter = context.actor
	return PlayContext.IllegalReason.NONE


func _pass_illegal_reason(lane: Play.PassLane, receiver: Player) -> PlayContext.IllegalReason:
	if receiver == null:
		return PlayContext.IllegalReason.RECEIVER_REQUIRED
	if receiver == ball_handler:
		return PlayContext.IllegalReason.SELF_PASS
	if not _available_offensive_player(receiver):
		return PlayContext.IllegalReason.INELIGIBLE_PARTICIPANT
	if lane in [Play.PassLane.HELP_OUTLET, Play.PassLane.PERIMETER] \
		and _possession.location_of(receiver) != PossessionContext.Location.PERIMETER:
		return PlayContext.IllegalReason.RECEIVER_NOT_SPACED
	if lane == Play.PassLane.POST_ENTRY \
		and _possession.location_of(receiver) != PossessionContext.Location.PAINT:
		return PlayContext.IllegalReason.RECEIVER_NOT_IN_POST
	if lane == Play.PassLane.HELP_OUTLET:
		if _possession.helping_defender == null:
			return PlayContext.IllegalReason.NO_HELP_READ
		if receiver != _possession.open_teammate:
			return PlayContext.IllegalReason.PASSING_LANE_CLOSED
	if lane == Play.PassLane.RETURN_TO_DRIVER and receiver != _possession.driver:
		return PlayContext.IllegalReason.WRONG_RETURN_TARGET
	if _possession.passing_lane_is_blocked(receiver):
		return PlayContext.IllegalReason.PASSING_LANE_CLOSED
	return PlayContext.IllegalReason.NONE


func _available_offensive_player(player: Player) -> bool:
	return _can_enter_game(player) and _possession.location_of(player) != PossessionContext.Location.UNAVAILABLE


func _default_reset_handler() -> Player:
	for player in _offense_conditions():
		if player.position == Player.Position.PG and _available_offensive_player(player):
			return player
	return ball_handler


func _default_screener(handler: Player) -> Player:
	var teammate: Player
	for player in _offense_conditions():
		if player == handler or not _available_offensive_player(player):
			continue
		if _possession.location_of(player) == PossessionContext.Location.PAINT:
			return player
		if teammate == null:
			teammate = player
	return teammate


func _resolve_play(
	hand_index: int, participant: Player, partner: Player, defender: Player,
	events: Array[PossessionEvent], force_shooting_foul: bool = false,
) -> PlayResult:
	var context := preview_call(hand_index, participant, partner, defender)
	if context.reason != PlayContext.IllegalReason.NONE:
		return PlayResult.ILLEGAL

	return _resolve_context(context, hand_index, events, force_shooting_foul)


func _resolve_context(
	context: PlayContext, hand_index: int, events: Array[PossessionEvent],
	force_shooting_foul: bool = false,
) -> PlayResult:
	var first_event := events.size()
	var result := _resolve_context_inner(context, hand_index, events, force_shooting_foul)
	if result != PlayResult.ILLEGAL:
		var resolved_events: Array[PossessionEvent] = []
		for index in range(first_event, events.size()):
			resolved_events.append(events[index])
		_apply_play_exhaustion(context, resolved_events)
	return result


func _resolve_context_inner(
	context: PlayContext, hand_index: int, events: Array[PossessionEvent],
	force_shooting_foul: bool = false, continuation: bool = false,
) -> PlayResult:
	var play := context.play
	if hand_index >= 0:
		_hand.remove_at(hand_index)
		_discard_piles[_active_side].append(play)
	elif play == _pg_handoff:
		_accept_call(context, events)
		_possession._formation_lead = _possession.lineup_slot_for(context.receiver)
		_resolve_setup(context, events)
		return PlayResult.SETUP

	var offense_conditions := _offense_conditions()
	var shooter_condition: PlayerCondition = offense_conditions.get(context.shooter)
	_record_participation(context.actor, context, offense_conditions.get(context.actor))
	if context.partner != null and context.partner != context.actor:
		_record_participation(context.partner, context, offense_conditions[context.partner])
	if context.shooter != null and context.shooter not in [context.actor, context.partner] \
		and context.skill_half_exhaustion.get(context.shooter, false):
		_record_participation(context.shooter, context, offense_conditions.get(context.shooter))
	if context.passer != null and context.passer != context.actor:
		_record_participation(context.passer, context, offense_conditions[context.passer])
	var defender := context.defender
	if defender != null:
		_record_participation(defender, context, _conditions_for(_other_side())[defender])
	if continuation:
		_call_revision += 1
	else:
		_accept_call(context, events)
		_emit_special_setup(events, context, force_shooting_foul)
	if play.special_effect == &"captains_huddle":
		_captains_huddle_used[context.handler] = true
	if play.special_effect == &"instant_offense":
		_instant_offense_available[context.shooter] = false

	if defender != null and context.turnover_chance > 0.0 and _roll_succeeds(context.turnover_chance):
		_record_turnover(events, EndReason.FORCED_TURNOVER, defender, play.id)
		return PlayResult.TURNOVER
	if play.resolution == Play.Resolution.SETUP or context.special_variant == &"no_look":
		if play.grants_next_possession_call:
			_bank_next_possession_call(_active_side, 1)
		_resolve_setup(context, events, continuation)
		return PlayResult.SETUP
	if context.receiver != null:
		_possession._ball_handler = context.receiver
	if context.special_variant == &"alley_oop":
		var pass_event := _add_play_event(events, EventKind.PASS, context)
		pass_event.ball_handler = context.passer
		var catch_event := _add_play_event(events, EventKind.CATCH, context)
		catch_event.ball_handler = context.receiver
	var shot_roll := 0.0
	if play.resolution == Play.Resolution.SHOT:
		var aggressive_finish := &"aggressive_finish" in play.tags
		var offensive_chance := FoulRules.offensive_foul_chance(context.shooter, aggressive_finish) \
			if campaign_rules_enabled and not force_shooting_foul else 0.0
		if offensive_chance > 0.0 and _roll_succeeds(offensive_chance):
			return _resolve_foul_trip(events, context, true)
		if campaign_rules_enabled and not force_shooting_foul and _is_drive_play(play) and defender != null \
			and _roll_succeeds(FoulRules.drive_foul_chance(defender)):
			_charge_team_foul(_other_side())
			var drive_foul := _add_play_event(events, EventKind.FOUL, context)
			drive_foul.side = _other_side()
			drive_foul.actor = defender
			drive_foul.personal_fouls = _charge_personal_foul(defender)
			if get_team_fouls(_other_side()) >= FoulRules.TEAM_BONUS_FOUL_LIMIT:
				return _resolve_free_throws(events, context, 2)
			if not continuation and _active_side == Side.PLAYER and not _has_legal_call():
				_record_turnover(events, EndReason.NO_LEGAL_CALL, null, play.id)
				return PlayResult.TURNOVER
			return PlayResult.SETUP
		if context.special_exhaustion_after_attempt > 0 and shooter_condition != null \
			and _stamina_allows_exhaustion(context.shooter):
			_record_exhaustion_gain(shooter_condition, float(context.special_exhaustion_after_attempt))
		if play.grants_next_possession_call:
			_bank_next_possession_call(_active_side, 1)
		if play.is_heat_check:
			shooter_condition.heat = 0
			shooter_condition.heat_fraction = 0.0
		if force_shooting_foul:
			return _resolve_foul_trip(events, context, false, false)
		if play.special_effect != &"workhorse":
			shot_roll = _rng.randf()
		context.attempted_field_goal = true
		var shot_made := context.make_chance >= 1.0 or shot_roll < context.make_chance
		var defensive_chance := FoulRules.shooting_foul_chance(
			defender, context.shooting_foul_chance_bonus,
		) if campaign_rules_enabled else 0.0
		if defensive_chance > 0.0 and _roll_succeeds(defensive_chance):
			return _resolve_foul_trip(events, context, false, shot_made)
	if context.make_chance < 1.0 and shot_roll >= context.make_chance:
		var blocked := shot_roll < minf(context.make_chance + context.block_chance, 1.0)
		return _resolve_miss(events, context, defender, blocked)

	var points := maxi(context.points, 0)
	_apply_made_shot(events, context, shooter_condition, points)
	_finish_possession(events, EndReason.MADE_SHOT)
	return PlayResult.MAKE


func _apply_made_shot(
	events: Array[PossessionEvent], context: PlayContext, shooter_condition: PlayerCondition,
	points: int,
) -> void:
	if _active_side == Side.PLAYER:
		player_score += points
	else:
		opponent_score += points
	_record_scoring_event(context.shooter, points)
	if shooter_condition != null and points > 0:
		var half_heat_rate := context.half_heat_gain or (
			_has_opposing_intimidator(_active_side)
			and not context.shooter.has_trait(&"stoic")
			and not context.shooter.has_trait(&"iron_man")
		)
		_record_heat_gain(
			context.shooter, shooter_condition, context.play,
			1 + context.skill_heat_on_make + context.special_heat_on_make,
			half_heat_rate,
		)
	if campaign_rules_enabled:
		var trait_team_heat := 0
		if context.shooter != null and &"flashy" in context.play.tags:
			trait_team_heat = roundi(TraitRules.total_effect_value(
				context.shooter.traits, &"team_heat_gain", &"flashy_make",
			))
		var coach_team_heat := _active_side == Side.PLAYER \
			and String(coach_id) == CoachCatalog.MOTIVATOR
		var team_heat_gain := maxi(maxi(
			int(context.play.grants_team_heat_on_make or &"flashy" in context.play.tags or coach_team_heat),
			trait_team_heat), context.special_team_heat_on_make)
		if team_heat_gain > 0:
			add_team_heat(_active_side, team_heat_gain)
	if context.special_drain_hottest_opponent:
		_drain_hottest_opponent_heat()
	if context.skill_refund_on_make > 0:
		_bank_next_possession_call(_active_side, context.skill_refund_on_make)
	var made := _add_play_event(events, EventKind.SHOT_MADE, context)
	made.points = points
	_record_points(context.shooter, context.play, points)


func _record_points(shooter: Player, play: Play, points: int) -> void:
	if shooter == null or play == null or points <= 0:
		return
	var player_id := String(shooter.id)
	points_by_player[player_id] = int(points_by_player.get(player_id, 0)) + points
	if not points_by_play.has(play.id):
		points_by_play[play.id] = {"play": play, "points": 0}
		_play_score_order.append(play.id)
	var entry: Dictionary = points_by_play[play.id]
	entry["points"] = int(entry["points"]) + points


## Top scorer among the given players (starters + bench): {"player", "points"}.
func top_scorer(players: Array[Player]) -> Dictionary:
	var best: Player = null
	var best_points := 0
	for player: Player in players:
		if player == null:
			continue
		var scored := int(points_by_player.get(String(player.id), 0))
		if scored > best_points:
			best = player
			best_points = scored
	return {} if best == null else {"player": best, "points": best_points}


## Highest-scoring play of the match by total points: {"play", "points"}.
## Ties go to the play that scored first.
func best_play() -> Dictionary:
	var best_id := &""
	var best_points := 0
	for play_id: StringName in _play_score_order:
		var scored := int((points_by_play[play_id] as Dictionary).get("points", 0))
		if scored > best_points:
			best_id = play_id
			best_points = scored
	if best_id.is_empty():
		return {}
	return {"play": (points_by_play[best_id] as Dictionary).get("play"), "points": best_points}


func _resolve_foul_trip(
	events: Array[PossessionEvent], context: PlayContext, offensive_foul: bool,
	made_shot: bool = false,
) -> PlayResult:
	var fouled_player := context.shooter if offensive_foul else context.defender
	if not offensive_foul and made_shot:
		_apply_made_shot(events, context, _offense_conditions().get(context.shooter), maxi(context.points, 0))
	var foul := _add_play_event(events, EventKind.FOUL, context)
	foul.side = _active_side if offensive_foul else _other_side()
	foul.actor = fouled_player
	foul.personal_fouls = _charge_personal_foul(fouled_player)
	if not offensive_foul:
		_charge_team_foul(_other_side())
	if offensive_foul:
		_record_turnover(events, EndReason.FORCED_TURNOVER, null, context.play.id)
		return PlayResult.TURNOVER

	# Free throws use the original attempt value, before defender modifiers.
	var attempt_points := context.play.points
	if context.release_feet.is_finite():
		attempt_points = CourtGeometry.points(context.release_feet)
	return _resolve_free_throws(events, context, 1 if made_shot else FoulRules.free_throw_count(attempt_points))


func _resolve_free_throws(
	events: Array[PossessionEvent], context: PlayContext, attempts: int,
) -> PlayResult:
	var free_throw_stat := _stat(context.shooter, PlayerStats.Stat.FREE_THROW)
	var make_chance := clampf(
		float(free_throw_stat) / 100.0 - get_pressure_penalty(
			context.shooter, _active_side,
			TraitRules.has_effect(context.shooter.traits, &"ignore_pressure", &"free_throw"),
		),
		0.0,
		1.0,
	)
	for attempt in range(attempts):
		var made := _roll_succeeds(make_chance)
		var kind := EventKind.FREE_THROW_MADE if made else EventKind.FREE_THROW_MISSED
		var free_throw := _add_play_event(events, kind, context)
		free_throw.attempt_number = attempt + 1
		free_throw.attempt_count = attempts
		free_throw.points = 1 if made else 0
		if made:
			if _active_side == Side.PLAYER:
				player_score += 1
			else:
				opponent_score += 1
			_record_scoring_event(context.shooter, 1)
			_record_points(context.shooter, context.play, 1)
		if attempt < attempts - 1 or made:
			continue
		return _resolve_final_free_throw_miss(events, context)
	_finish_possession(events, EndReason.MADE_SHOT)
	return PlayResult.MAKE


func _resolve_final_free_throw_miss(
	events: Array[PossessionEvent], context: PlayContext,
) -> PlayResult:
	var rebounder := context.offensive_rebounder
	if rebounder != null and context.rebound_chance > 0.0 and _roll_succeeds(context.rebound_chance):
		if context.skill_refund_on_offensive_rebound > 0:
			_bank_next_possession_call(_active_side, context.skill_refund_on_offensive_rebound)
		_possession._take_offensive_rebound(rebounder)
		_record_rebound(events, context.play.id, _active_side, rebounder)
		return PlayResult.REBOUND
	var defense := _other_side()
	rebounder = context.defender if context.defender != null and _can_enter_game(context.defender) \
		else _first_player(defense)
	_record_rebound(events, context.play.id, defense, rebounder).reason = EndReason.DEFENSIVE_REBOUND
	_finish_possession(events, EndReason.DEFENSIVE_REBOUND, rebounder)
	return PlayResult.MISS


func get_player_personal_fouls(player: Player) -> int:
	return int(_personal_fouls.get(player, 0)) if player != null else 0


func get_team_fouls(side: int) -> int:
	return _team_fouls[side] if side >= Side.PLAYER and side <= Side.OPPONENT else 0


func _charge_team_foul(side: int) -> int:
	_team_fouls[side] += 1
	return _team_fouls[side]


func is_player_disqualified(player: Player) -> bool:
	return player != null and bool(_disqualified_players.get(player, false))


func can_player_enter(player: Player) -> bool:
	return _can_enter_game(player)


func _can_enter_game(player: Player) -> bool:
	return FoulRules.can_enter(
		player,
		get_player_personal_fouls(player),
		quarter,
		int(_foul_trouble_until_quarter.get(player, 0)),
		is_player_disqualified(player),
		_trait_foul_trouble_limit(player),
	)


func _trait_foul_trouble_limit(player: Player) -> int:
	if player == null:
		return FoulRules.FOUL_TROUBLE_LIMIT
	var authored_limit := TraitRules.total_effect_value(
		player.traits, &"foul_limit", &"foul_trouble",
	)
	return roundi(authored_limit) if authored_limit > 0.0 else FoulRules.FOUL_TROUBLE_LIMIT


func _charge_personal_foul(player: Player) -> int:
	if player == null:
		return 0
	var count: int = _personal_fouls.get(player, 0) + 1
	_personal_fouls[player] = count
	var trouble_limit := _trait_foul_trouble_limit(player)
	if count == trouble_limit:
		_foul_trouble_until_quarter[player] = quarter
	if count >= FoulRules.DISQUALIFICATION_LIMIT:
		_disqualified_players[player] = true
	if count >= trouble_limit:
		_replace_after_foul(player)
	return count


func _replace_after_foul(player: Player) -> void:
	var starter_index := roster.find(player)
	if starter_index < 0:
		return
	var bench_index := -1
	for index in _bench_roster.size():
		var candidate := _bench_roster[index]
		if candidate.position == player.position and _can_enter_game(candidate):
			bench_index = index
			break
	if bench_index < 0:
		for index in _bench_roster.size():
			if _can_enter_game(_bench_roster[index]):
				bench_index = index
				break
	if bench_index >= 0:
		exchange_roster_players(starter_index, bench_index)


## A special play opens with a short setup beat: the player who owns the
## special comes to the ball and takes it before the play resolves (#114).
## The setup is emitted right after CALL_ACCEPTED, so it precedes the play's
## setup, shot, or free-throw events. A forced shooting foul replaces the
## called shot with a free-throw trip, so its setup shows the fouling
## defender (the Hard Foul reaction) instead of the called play's owner.
## Audible has no on-court resolution and Intimidator is a passive, so
## neither gets a setup beat.
func _emit_special_setup(
	events: Array[PossessionEvent], context: PlayContext, force_shooting_foul: bool,
) -> void:
	var setup_play := context.play
	var owner: Player = null
	if force_shooting_foul:
		setup_play = SpecialPlayCatalog.find_play(&"hard_foul")
		owner = context.defender
	elif context.play.special_effect.is_empty() or context.play.special_mode != "card":
		return
	else:
		owner = _special_setup_owner(context, context.play)
	if setup_play == null or owner == null:
		return
	var setup := _add_play_event(events, EventKind.SPECIAL_SETUP, context)
	setup.play = setup_play
	setup.play_id = setup_play.id
	setup.actor = owner


## The player who owns a special is the trait holder named by the play's
## unlock ids. Logo Three has no trait unlock, so its shooter owns it.
func _special_setup_owner(context: PlayContext, play: Play) -> Player:
	if play.special_effect == &"highlight_reel" \
		and context.special_variant == &"alley_oop":
		return context.shooter
	for unlock_id: StringName in play.trait_unlock_ids:
		for player: Player in _conditions_for(_active_side):
			if player != null and player.has_trait(unlock_id):
				return player
	if context.shooter != null:
		return context.shooter
	if context.actor != null:
		return context.actor
	return context.handler


func _accept_call(context: PlayContext, events: Array[PossessionEvent]) -> void:
	var previous_handler := ball_handler
	var was_in_transition := _possession.transition_available
	_play_calls -= context.call_cost
	_call_revision += 1
	_called_play_ids[context.play.id] = true
	if _highlight_reel_pending:
		_highlight_reel_pending = false
	_possession._transition_available = false
	_possession._last_offensive_rebounder = null
	_previous_play = context.play
	if context.passer == null:
		_possession._ball_handler = context.handler
	var accepted := _add_play_event(events, EventKind.CALL_ACCEPTED, context)
	accepted.previous_handler = previous_handler
	accepted.transition_available = was_in_transition
	accepted.call_cost = context.call_cost


func _resolve_setup(
	context: PlayContext, events: Array[PossessionEvent], continuation := false,
) -> void:
	if context.play.special_effect == &"captains_huddle":
		_captains_huddle_used[context.handler] = true
		use_captains_huddle(context.handler, _active_side)
	if context.special_variant == &"no_look":
		_highlight_reel_pending = true
	if context.passer != null:
		_possession_last_passer = context.passer
		_possession_last_pass_receiver = context.receiver
	if context.receiver != null:
		_possession._ball_handler = context.receiver
	if context.special_variant == &"no_look":
		_possession._set_offense(context.receiver)
	match context.play.setup_phase:
		PossessionContext.Phase.SET:
			_possession._set_offense(ball_handler, context.play.court_roles == Play.CourtRoles.RESET)
		PossessionContext.Phase.SCREEN:
			_possession._start_screen(context.handler, context.screener)
		PossessionContext.Phase.OUTLET:
			_possession._receive_outlet(context.receiver)
		PossessionContext.Phase.POST:
			_possession._enter_post(context.receiver)
	if context.play.grants_transition_after_setup and context.receiver != null:
		_possession._transition_available = true
	var caught := continuation and context.receiver != null
	_add_play_event(events, EventKind.CATCH if caught else EventKind.SETUP_RESOLVED, context)


func _resolve_miss(
	events: Array[PossessionEvent], context: PlayContext, defender: Player,
	blocked: bool = false,
) -> PlayResult:
	_add_play_event(events, EventKind.SHOT_MISSED, context).blocked = blocked
	if blocked and context.skill_refund_on_block > 0:
		_bank_next_possession_call(_other_side(), context.skill_refund_on_block)
	if not blocked and context.skill_turnover_on_contested_miss > 0.0 \
		and defender != null and _roll_succeeds(context.skill_turnover_on_contested_miss):
		_record_turnover(events, EndReason.FORCED_TURNOVER, defender, context.play.id)
		return PlayResult.TURNOVER
	var rebounder := context.offensive_rebounder
	var eraser_fast_break := blocked and context.skill_refund_on_block > 0
	var showman_fast_break := &"flashy" in context.play.tags and context.shooter != null \
		and TraitRules.total_effect_value(
			context.shooter.traits, &"opponent_transition", &"flashy_miss",
		) > 0.0
	if not eraser_fast_break and not showman_fast_break and rebounder != null \
		and context.rebound_chance > 0.0 \
		and _roll_succeeds(context.rebound_chance):
		if context.skill_refund_on_offensive_rebound > 0:
			_bank_next_possession_call(_active_side, context.skill_refund_on_offensive_rebound)
		_possession._take_offensive_rebound(rebounder)
		_record_rebound(events, context.play.id, _active_side, rebounder)
		return PlayResult.REBOUND
	var defense := _other_side()
	rebounder = defender if defender != null else _first_player(defense)
	_record_rebound(events, context.play.id, defense, rebounder).reason = EndReason.DEFENSIVE_REBOUND
	_finish_possession(events, EndReason.DEFENSIVE_REBOUND, rebounder, showman_fast_break)
	return PlayResult.MISS


func _record_rebound(
	events: Array[PossessionEvent], play_id: StringName, side: int, rebounder: Player,
) -> PossessionEvent:
	var rebound := _add_event(events, EventKind.REBOUND, side)
	rebound.play_id = play_id
	rebound.actor = rebounder
	rebound.ball_handler = rebounder
	return rebound


func _apply_ability(player: Player, role: PlayContext.Role, context: PlayContext) -> void:
	if player == null or player.ability == null:
		return
	context.role = role
	context.first_play_through = player not in _possession_participants
	player.ability.on_play_through(player, context)


func _offense_conditions() -> Dictionary[Player, PlayerCondition]:
	return _conditions_for(_active_side)


func _conditions_for(side: int) -> Dictionary[Player, PlayerCondition]:
	return _player_conditions if side == Side.PLAYER else _opponent_conditions


func _other_side() -> int:
	return Side.OPPONENT if _active_side == Side.PLAYER else Side.PLAYER


func _first_player(side: int) -> Player:
	if side == Side.PLAYER:
		for player: Player in roster:
			if _can_enter_game(player):
				return player
		return null
	var players := _conditions_for(side)
	for player: Player in players:
		if _can_enter_game(player):
			return player
	return null


func _record_participation(
	player: Player, context: PlayContext, condition: PlayerCondition,
) -> void:
	if player == null:
		return
	if condition == null:
		return
	if player not in _possession_participants:
		_possession_participants.append(player)


func _apply_play_exhaustion(
	context: PlayContext, events: Array[PossessionEvent], participants: Array[Player] = [],
) -> void:
	for player: Player in [
		context.actor, context.partner, context.handler, context.shooter,
		context.passer, context.receiver, context.defender, context.screener,
		context.offensive_rebounder,
	]:
		if player != null and player not in participants:
			participants.append(player)
	var attempted_shooter: Player = context.shooter if context.attempted_field_goal else null
	for event: PossessionEvent in events:
		if event.kind in [EventKind.SHOT_MADE, EventKind.SHOT_MISSED]:
			attempted_shooter = event.shooter
			break
	for conditions: Dictionary[Player, PlayerCondition] in [_player_conditions, _opponent_conditions]:
		for player: Player in conditions:
			var condition: PlayerCondition = conditions[player]
			var is_shooter := player == attempted_shooter
			var participated := player in participants
			var recovery_chance := _play_recovery_chance(is_shooter, participated, player)
			if condition.exhaustion > 0 and _roll_exhaustion_succeeds(recovery_chance):
				condition.exhaustion -= 1
				if condition.exhaustion == 0:
					condition.exhaustion_fraction = 0.0
			var gain_chance := _play_exhaustion_chance(is_shooter, participated, player)
			if not _roll_exhaustion_succeeds(gain_chance):
				continue
			var play_exhaustion := condition.exhaustion_per_play + int(context.extra_exhaustion.get(player, 0))
			if context.skill_ignore_exhaustion.has(player):
				play_exhaustion = 0
			elif context.skill_half_exhaustion.get(player, false):
				play_exhaustion = floori(float(play_exhaustion) * 0.5)
			if play_exhaustion > 0:
				_record_exhaustion_gain(condition, float(play_exhaustion) * _trait_exhaustion_multiplier(player))


func _play_recovery_chance(is_shooter: bool, participated: bool, player: Player) -> float:
	var base := 0.0 if is_shooter else 0.15 if participated else 0.30
	var stamina_bonus := float(_stat(player, PlayerStats.Stat.STAMINA)) * STAMINA_RECOVERY_PER_POINT
	return clampf(base + stamina_bonus, 0.0, 1.0)


func _play_exhaustion_chance(is_shooter: bool, participated: bool, player: Player) -> float:
	var base := 1.0 if is_shooter else 0.50 if participated else 0.10
	var stamina_reduction := float(_stat(player, PlayerStats.Stat.STAMINA)) * STAMINA_GAIN_REDUCTION_PER_POINT
	return clampf(base - stamina_reduction, 0.0, 1.0)


func _roll_exhaustion_succeeds(chance: float) -> bool:
	return chance >= 1.0 or _exhaustion_rng.randf() < chance


func _record_exhaustion_gain(condition: PlayerCondition, earned_gain: float) -> void:
	if condition == null or earned_gain <= 0.0:
		return
	condition.exhaustion_fraction += earned_gain
	var whole_exhaustion := floori(condition.exhaustion_fraction)
	condition.exhaustion_fraction -= float(whole_exhaustion)
	condition.exhaustion += maxi(whole_exhaustion, 0)


func _roll_succeeds(chance: float) -> bool:
	# Even certain shots advance the seeded sequence.
	var roll := _rng.randf()
	return chance >= 1.0 or roll < chance


func _stamina_allows_exhaustion(player: Player) -> bool:
	var stamina := _stat(player, PlayerStats.Stat.STAMINA)
	var avoidance := clampf(float(stamina - STAT_NEUTRAL) / 49.0, 0.0, 1.0) \
		* STAMINA_AVOIDANCE_MAX
	if avoidance <= 0.0:
		return true
	return not _roll_succeeds(avoidance)


func get_player_heat(player: Player, side: int = Side.PLAYER) -> int:
	var conditions := _player_conditions if side == Side.PLAYER else _opponent_conditions
	var condition: PlayerCondition = conditions.get(player)
	if condition == null and side == Side.PLAYER:
		condition = _bench_conditions.get(player)
	return condition.heat if condition != null else 0


func _bank_next_possession_call(side: int, amount: int) -> void:
	_extra_call_pending[side] = mini(1, _extra_call_pending[side] + amount)


## The caller handles role eligibility and any positional discount before asking
## the match to exchange a card. Preview leaves both decks and RNG untouched.
func can_swap_opening_card(hand_index: int, cost: int) -> bool:
	if is_final or not _called_play_ids.is_empty() or cost < 0 or cost > _play_calls:
		return false
	if hand_index < 0 or hand_index >= _hand.size():
		return false
	return not (_draw_piles[_active_side].is_empty() and _discard_piles[_active_side].is_empty())


func swap_opening_card(hand_index: int, cost: int) -> bool:
	if not can_swap_opening_card(hand_index, cost):
		return false
	var draw_pile: Array = _draw_piles[_active_side]
	var discard_pile: Array = _discard_piles[_active_side]
	if draw_pile.is_empty():
		draw_pile.append_array(discard_pile)
		discard_pile.clear()
		for index: int in range(draw_pile.size() - 1, 0, -1):
			var other := _rng.randi_range(0, index)
			var card: Play = draw_pile[index]
			draw_pile[index] = draw_pile[other]
			draw_pile[other] = card
	var replaced := _hand[hand_index]
	_hand[hand_index] = draw_pile.pop_front()
	discard_pile.append(replaced)
	_play_calls -= cost
	_called_play_ids[&"audible"] = true
	_call_revision += 1
	return true


func get_team_heat(side: int = Side.PLAYER) -> int:
	return _team_heat[side].stage if side in [Side.PLAYER, Side.OPPONENT] else 0


## Shared hook for Captain's Huddle and made flashy plays. The meter is match-local.
func add_team_heat(side: int, amount: int = 1) -> int:
	if not campaign_rules_enabled or side not in [Side.PLAYER, Side.OPPONENT]:
		return 0
	return _team_heat[side].add(amount)


## Captain's Huddle can be used once by each active Leader per game.
func use_captains_huddle(leader: Player, side: int) -> bool:
	if not campaign_rules_enabled or leader == null \
		or side not in [Side.PLAYER, Side.OPPONENT] \
		or not _conditions_for(side).has(leader) or not leader.has_trait(&"leader") \
		or not _can_enter_game(leader) \
		or _captains_huddle_used_by_leader.has(leader):
		return false
	_captains_huddle_used_by_leader[leader] = true
	add_team_heat(side)
	return true


## Public heat hook for trait triggers. Half-rate gains preserve fractional progress.
func add_player_heat(
	player: Player, amount: int, side: int = Side.PLAYER, half_rate: bool = false,
) -> int:
	if side not in [Side.PLAYER, Side.OPPONENT]:
		return 0
	var condition: PlayerCondition = _conditions_for(side).get(player)
	_award_player_heat(condition, amount, half_rate)
	return condition.heat if condition != null else 0


func is_close_and_late() -> bool:
	return MatchSituation.is_close_and_late(
		_score_for_side(_active_side), _score_for_side(_other_side()), _remaining_possessions,
	)


## Shared named penalty query for field goals and free throws.
func get_pressure_penalty(
	shooter: Player, side: int = Side.PLAYER, stoic_exempt: bool = false,
	apply_free_throw_trait: bool = true,
) -> float:
	if not campaign_rules_enabled or side not in [Side.PLAYER, Side.OPPONENT]:
		return 0.0
	return MatchSituation.pressure_penalty(
		_score_for_side(side), _score_for_side(Side.OPPONENT if side == Side.PLAYER else Side.PLAYER),
		get_player_heat(shooter, side), stoic_exempt or (apply_free_throw_trait
			and TraitRules.has_effect(
				shooter.traits if shooter != null else [], &"ignore_pressure", &"free_throw",
			)),
	)


## Complete situational snapshot for trait and special-play consumers.
func get_match_context(
	player: Player, side: int = Side.PLAYER, stoic_exempt: bool = false,
) -> Dictionary:
	var own_score := _score_for_side(side)
	var opponent_score := _score_for_side(Side.OPPONENT if side == Side.PLAYER else Side.PLAYER)
	var heat := get_player_heat(player, side)
	return {
		"trailing": MatchSituation.is_trailing(own_score, opponent_score),
		"cold": MatchSituation.is_cold(heat),
		"close_and_late": MatchSituation.is_close_and_late(
			own_score, opponent_score, _remaining_possessions,
		),
		"pressure_penalty": get_pressure_penalty(player, side, stoic_exempt),
		"team_heat": get_team_heat(side),
	}


func _score_for_side(side: int) -> int:
	return player_score if side == Side.PLAYER else opponent_score


func _has_trait(player: Player, trait_id: StringName) -> bool:
	return player != null and player.has_trait(trait_id)


func _has_opposing_intimidator(side: int) -> bool:
	if not campaign_rules_enabled or side not in [Side.PLAYER, Side.OPPONENT]:
		return false
	var opponent_side := Side.OPPONENT if side == Side.PLAYER else Side.PLAYER
	for defender: Player in _conditions_for(opponent_side):
		if _can_enter_game(defender) \
			and (_has_trait(defender, &"intimidator") or _has_trait(defender, &"enforcer")):
			return true
	return false


func _award_player_heat(condition: PlayerCondition, amount: int, half_rate: bool) -> void:
	if condition == null or amount <= 0 or condition.heat >= condition.heat_cap:
		return
	condition.heat_fraction += float(amount) * (0.5 if half_rate else 1.0)
	var whole_points := floori(condition.heat_fraction)
	if whole_points > 0:
		condition.heat = mini(condition.heat_cap, condition.heat + whole_points)
		condition.heat_fraction -= float(whole_points)
	if condition.heat >= condition.heat_cap:
		condition.heat_fraction = 0.0


## Audible is an active Coach on the Floor special. Its card is discarded along
## with the chosen card, then one replacement is drawn for the next decision.
func use_audible(audible_hand_index: int, discard_hand_index: int) -> bool:
	if discard_hand_index < 0 or discard_hand_index >= _hand.size():
		return false
	if not can_use_audible(audible_hand_index, discard_hand_index):
		return false
	var preview := preview_call(audible_hand_index, ball_handler)
	var draw_pile: Array = _draw_piles[_active_side]
	var discard_pile: Array = _discard_piles[_active_side]
	if draw_pile.is_empty():
		_shuffle_discard_into_draw(draw_pile, discard_pile)
	var audible := _hand[audible_hand_index]
	var chosen := _hand[discard_hand_index]
	var replacement := draw_pile.pop_front() as Play
	var insert_index := discard_hand_index - (1 if audible_hand_index < discard_hand_index else 0)
	_hand.remove_at(maxi(audible_hand_index, discard_hand_index))
	_hand.remove_at(mini(audible_hand_index, discard_hand_index))
	_hand.insert(clampi(insert_index, 0, _hand.size()), replacement)
	discard_pile.append(audible)
	discard_pile.append(chosen)
	_play_calls -= preview.call_cost
	_called_play_ids[&"audible"] = true
	_call_revision += 1
	return true


## Audibles need a different card to discard and a replacement to draw.
## Offer enumeration and the commit path share this read-only check.
func can_use_audible(audible_hand_index: int, discard_hand_index: int = -1) -> bool:
	if is_final or _active_side != Side.PLAYER or not _called_play_ids.is_empty():
		return false
	if audible_hand_index < 0 or audible_hand_index >= _hand.size():
		return false
	var audible := _hand[audible_hand_index]
	if audible == null or audible.special_effect != &"audible":
		return false
	if preview_call(audible_hand_index, ball_handler).reason != PlayContext.IllegalReason.NONE:
		return false
	var has_discardable := false
	if discard_hand_index >= 0:
		if discard_hand_index == audible_hand_index or discard_hand_index >= _hand.size():
			return false
		var discarded := _hand[discard_hand_index]
		has_discardable = discarded != null and discarded.special_effect != &"audible"
	else:
		for hand_index in range(_hand.size()):
			var card := _hand[hand_index]
			if hand_index != audible_hand_index and card != null and card.special_effect != &"audible":
				has_discardable = true
				break
	if not has_discardable:
		return false
	return not _draw_piles[Side.PLAYER].is_empty() or not _discard_piles[Side.PLAYER].is_empty()


func _shuffle_discard_into_draw(draw_pile: Array, discard_pile: Array) -> void:
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	for index: int in range(draw_pile.size() - 1, 0, -1):
		var other := _rng.randi_range(0, index)
		var card: Play = draw_pile[index]
		draw_pile[index] = draw_pile[other]
		draw_pile[other] = card


func get_pending_play_calls(side: int = Side.PLAYER) -> int:
	if side not in [Side.PLAYER, Side.OPPONENT]:
		return 0
	return _extra_call_pending[side]


func has_full_heat(player: Player, side: int = Side.PLAYER) -> bool:
	var condition: PlayerCondition = _conditions_for(side).get(player)
	return condition != null and condition.heat >= condition.heat_cap


func get_armed_hard_foul() -> Player:
	return _armed_hard_foul


func get_armable_hard_foul_player() -> Player:
	for player: Player in roster:
		if player.has_trait(&"enforcer") and _player_conditions.has(player) \
			and _can_enter_game(player):
			return player
	return null


func arm_hard_foul(defender: Player) -> bool:
	if defender == null:
		_armed_hard_foul = null
		return true
	if is_final or _active_side != Side.PLAYER or defender != get_armable_hard_foul_player():
		return false
	_armed_hard_foul = defender
	return true


func get_player_exhaustion(player: Player, side: int = Side.PLAYER) -> int:
	var conditions := _player_conditions if side == Side.PLAYER else _opponent_conditions
	var condition: PlayerCondition = conditions.get(player)
	if condition == null and side == Side.PLAYER:
		condition = _bench_conditions.get(player)
	return condition.exhaustion if condition != null else 0


## Exact pip value used by campaign persistence, including the fractional part.
func get_player_exhaustion_value(player: Player, side: int = Side.PLAYER) -> float:
	var conditions := _player_conditions if side == Side.PLAYER else _opponent_conditions
	var condition: PlayerCondition = conditions.get(player)
	if condition == null and side == Side.PLAYER:
		condition = _bench_conditions.get(player)
	return float(condition.exhaustion) + condition.exhaustion_fraction if condition != null else 0.0


## Restore a persisted condition by player object; the caller resolves stable ids.
func set_player_exhaustion_value(player: Player, value: float) -> void:
	if player == null or not is_finite(value) or value < 0.0:
		return
	var condition: PlayerCondition = _player_conditions.get(player)
	if condition == null:
		condition = _bench_conditions.get(player)
	if condition == null:
		return
	condition.exhaustion = floori(value)
	condition.exhaustion_fraction = value - float(condition.exhaustion)


func previous_play_has_tag(tag: StringName) -> bool:
	return tag != &"" and _previous_play != null and tag in _previous_play.tags


## Debug shortcuts skip unplayed possessions without inventing player stats.
## Close both sides through the normal period transition so the coach gets
## the next hand, including after a tie at the regulation buzzer.
func debug_skip_period(force_overtime: bool = false) -> void:
	if is_final or active_side != Side.PLAYER:
		return
	if force_overtime:
		player_score = maxi(player_score, opponent_score)
		opponent_score = player_score
		_remaining_possessions = 2
	else:
		_remaining_possessions -= 2 * (possessions_in_period(quarter) - quarter_possession_number)
	_finish_possession([], EndReason.COACH_ENDED)
	_finish_possession([], EndReason.COACH_ENDED)


func debug_finish_match(win: bool) -> void:
	if is_final:
		return
	if win:
		player_score = maxi(player_score, opponent_score + 1)
	else:
		opponent_score = maxi(opponent_score, player_score + 1)
	_remaining_possessions = 1
	_finish_possession([], EndReason.COACH_ENDED)


## Convenience wrapper for callers that do not need the ordered events.
func end_possession() -> void:
	resolve_end_possession()


## Relinquish the ball with no additional shot.
func resolve_end_possession() -> Array[PossessionEvent]:
	var events: Array[PossessionEvent] = []
	if is_final:
		return events
	var reason := EndReason.COACH_ENDED if _has_legal_call() else EndReason.NO_LEGAL_CALL
	_record_turnover(events, reason)
	_run_opponent_if_started(events)
	return events


func _has_legal_call() -> bool:
	if _active_side == Side.PLAYER:
		return not get_legal_call_offers().is_empty()
	var participants := _offense_conditions().keys()
	if participants.is_empty():
		participants.append(null)
	for hand_index in range(_hand.size()):
		for participant: Player in participants:
			if preview_call(hand_index, participant).reason == PlayContext.IllegalReason.NONE:
				return true
			if _hand[hand_index] != null and _hand[hand_index].supports_partner():
				for partner: Player in participants:
					if preview_call(hand_index, participant, partner).reason == PlayContext.IllegalReason.NONE:
						return true
	return false


func _record_turnover(
	events: Array[PossessionEvent], reason: EndReason, receiver: Player = null,
	play_id: StringName = &"",
) -> void:
	if receiver == null:
		receiver = _first_player(_other_side())
	var turnover := _add_event(events, EventKind.TURNOVER, _other_side())
	turnover.actor = receiver
	turnover.ball_handler = receiver
	turnover.play_id = play_id
	turnover.reason = reason
	_finish_possession(events, reason, receiver)


func _add_event(events: Array[PossessionEvent], kind: EventKind, side: int) -> PossessionEvent:
	var event := PossessionEvent.new()
	event.kind = kind
	event.side = side
	event.possession_number = possession_number
	event.quarter = quarter
	event.quarter_possession_number = quarter_possession_number
	event.ball_handler = ball_handler
	event.transition_available = _possession.transition_available
	events.append(event)
	return event


func _add_play_event(
	events: Array[PossessionEvent], kind: EventKind, context: PlayContext,
) -> PossessionEvent:
	var event := _add_event(events, kind, _active_side)
	event.play_id = context.play.id
	event.play = context.play
	event.special_variant = context.special_variant
	event.actor = context.actor
	event.partner = context.partner
	event.defender = context.defender
	event.handler = context.handler
	event.screener = context.screener
	event.passer = context.passer
	event.receiver = context.receiver
	event.shooter = context.shooter
	if kind in [EventKind.SHOT_MADE, EventKind.SHOT_MISSED]:
		event.release_feet = context.release_feet
	return event


## Begin a shortened overtime quarter (3 possessions per side) when regulation
## — or the previous overtime quarter — ends tied. Repeats until someone leads.
## Team fouls reset for the new period, as they do at any quarter change.
func _start_overtime() -> void:
	_overtime_count += 1
	_remaining_possessions = OVERTIME_POSSESSIONS_PER_SIDE * 2
	_team_fouls = [0, 0]


func _finish_possession(
	events: Array[PossessionEvent], reason: EndReason, next_handler: Player = null,
	grant_transition: bool = false,
) -> void:
	_highlight_reel_pending = false
	if _active_side == Side.OPPONENT:
		_armed_hard_foul = null
	_clear_spark_plug_bonus_for_side(_active_side)
	_add_event(events, EventKind.POSSESSION_ENDED, _active_side).reason = reason

	_discard_piles[_active_side].append_array(_hand)
	_hand.clear()
	_previous_play = null
	_possession_last_passer = null
	_possession_last_pass_receiver = null
	_call_revision += 1
	_called_play_ids.clear()
	_possession_participants.clear()
	_play_calls = 0
	_play_calls_total = 0
	_possession._clear()
	var previous_quarter := quarter
	for player: Player in roster:
		_quarter_played_players[player] = true
	_remaining_possessions -= 1
	var reached_buzzer := _remaining_possessions == 0
	if reached_buzzer and player_score == opponent_score:
		_start_overtime()
	if quarter != previous_quarter:
		_team_fouls = [0, 0]
		_apply_coach_period_rest()
		_quarter_played_players.clear()
	# The quarter-break roster window already grants its own recovery.
	var at_quarter_break := _remaining_possessions > 0 		and _remaining_possessions % (_possessions_per_side_per_quarter * 2) == 0
	if not at_quarter_break:
		recover_bench_exhaustion()
	if reached_buzzer and player_score != opponent_score:
		_is_final = true
		_add_event(events, EventKind.BUZZER, _active_side).reason = reason
		return

	# Defensive Mastermind: a stop is a scoreless opponent possession, and it
	# banks one Play Call for the player's next possession.
	if _active_side == Side.OPPONENT and String(coach_id) == CoachCatalog.DEFENSIVE_MASTERMIND \
			and opponent_score == _score_at_possession_start[Side.OPPONENT]:
		_bank_next_possession_call(Side.PLAYER, 1)

	_active_side = _other_side()
	var in_transition := grant_transition or reason in [
		EndReason.DEFENSIVE_REBOUND, EndReason.FORCED_TURNOVER,
	]
	_start_possession(next_handler, in_transition and next_handler != null)
	_add_event(events, EventKind.POSSESSION_STARTED, _active_side).reason = reason


func _apply_coach_period_rest() -> void:
	if String(coach_id) != CoachCatalog.NEXT_MAN_UP:
		return
	for player: Player in _bench_roster:
		if not _quarter_played_players.get(player, false):
			var condition: PlayerCondition = _bench_conditions.get(player)
			if condition != null:
				condition.exhaustion = 0


func _clear_spark_plug_bonus_for_side(side: int) -> void:
	for condition: PlayerCondition in _conditions_for(side).values():
		condition.spark_plug_bonus_pending = false


func _run_opponent_if_started(events: Array[PossessionEvent]) -> void:
	if not _auto_run_opponent or events.is_empty() or _opponent_roster.is_empty():
		return
	var last := events.back() as PossessionEvent
	if last.kind != EventKind.POSSESSION_STARTED or last.side != Side.OPPONENT:
		return
	while not is_final and _active_side == Side.OPPONENT:
		events.append_array(step_opponent())


## Legacy preview fallback for a single read. Keep the campaign's automatic
## reply outside this path. An empty batch means no supported action here.
func step_autonomous() -> Array[PossessionEvent]:
	var events: Array[PossessionEvent] = []
	if is_final:
		return events
	if _active_side == Side.OPPONENT:
		if _hand.is_empty():
			return events
		return step_opponent()
	for offer in get_legal_call_offers():
		if offer.play.special_effect != &"audible":
			_resolve_context(offer.preview, offer.hand_index, events)
			return events
	return events


## Resolve one accepted opponent call or end the possession with the usual turnover.
func step_opponent() -> Array[PossessionEvent]:
	var events: Array[PossessionEvent] = []
	if is_final or _active_side != Side.OPPONENT or _opponent_roster.is_empty():
		return events
	if _opponent_calls >= MAX_OPPONENT_PLAYS:
		_record_turnover(events, EndReason.AI_CALL_LIMIT)
	elif not _play_opponent_card(events):
		_record_turnover(events, EndReason.NO_LEGAL_CALL)
	return events


func _play_opponent_card(events: Array[PossessionEvent]) -> bool:
	if _possession.transition_available and _call_first_legal_opponent_play(events, true):
		return true
	if _possession.phase in [PossessionContext.Phase.SCREEN, PossessionContext.Phase.OUTLET,
		PossessionContext.Phase.POST] and _call_first_legal_opponent_play(events, true):
		return true
	return _call_first_legal_opponent_play(events, false)


func _call_first_legal_opponent_play(
	events: Array[PossessionEvent], prioritize_read: bool,
) -> bool:
	for hand_index in range(_hand.size()):
		var play := _hand[hand_index]
		if play == null or play.special_effect == &"audible":
			continue
		if prioritize_read:
			var matches_read := play.requires_transition if _possession.transition_available \
				else _possession.phase in play.required_phases
			if not matches_read:
				continue
		var roster_size := _opponent_roster.size()
		for offset in range(roster_size):
			var participant_index := (_next_opponent_shooter + offset) % roster_size
			var participant := _opponent_roster[participant_index]
			var preview := _preview_opponent_call(hand_index, play, participant)
			if preview.reason != PlayContext.IllegalReason.NONE:
				continue
			# An armed Hard Foul (#204) replaces the opponent's next shot with
			# the forced free-throw trip, whoever shoots it: the armed
			# Enforcer steps in as the fouler. It must not depend on the
			# positional matchup defender, or arming silently does nothing
			# whenever the shooter plays another position.
			var use_armed_foul := play.resolution == Play.Resolution.SHOT \
				and _armed_hard_foul != null and _can_enter_game(_armed_hard_foul)
			_opponent_calls += 1
			_next_opponent_shooter = (participant_index + 1) % roster_size
			if use_armed_foul:
				var outcome := resolve_forced_shooting_foul(
					hand_index, participant, preview.partner, _armed_hard_foul,
				)
				if outcome.result != PlayResult.ILLEGAL:
					_armed_hard_foul = null
					events.append_array(outcome.events)
			else:
				_resolve_play(hand_index, participant, preview.partner, preview.defender, events)
			return true
	return false


func _preview_opponent_call(
	hand_index: int, play: Play, participant: Player,
) -> PlayContext:
	var preview := preview_matchup(hand_index, participant)
	if preview.reason != PlayContext.IllegalReason.NONE and play.supports_partner():
		for partner in _opponent_roster:
			var alternative := preview_matchup(hand_index, participant, partner)
			if alternative.reason == PlayContext.IllegalReason.NONE:
				return alternative
	return preview


func _matchup_defender(participant: Player) -> Player:
	var defense := _other_side()
	if participant != null:
		for defender in _conditions_for(defense):
			if defender.position == participant.position and _can_enter_game(defender):
				return defender
	return _first_player(defense)


func _start_possession(handler: Player = null, in_transition: bool = false) -> void:
	_forced_foul_used = false
	_score_at_possession_start = [player_score, opponent_score]
	if _active_side == Side.OPPONENT:
		_opponent_calls = 0
	if handler == null:
		handler = _first_player(_active_side)
	var lineup_slots: Dictionary[Player, Player.Position] = {}
	if _active_side == Side.PLAYER:
		for player: Player in roster:
			if _lineup_slots.has(player):
				lineup_slots[player] = _lineup_slots[player]
	_possession._start(
		_active_side, handler, _eligible_players(_active_side), _eligible_players(_other_side()),
		in_transition, lineup_slots,
	)
	_play_calls = CALLS_PER_POSSESSION + _extra_call_pending[_active_side]
	_play_calls_total = _play_calls
	_extra_call_pending[_active_side] = 0
	var draw_pile: Array = _draw_piles[_active_side]
	var discard_pile: Array = _discard_piles[_active_side]
	var hand_size := HAND_SIZE
	if _active_side == Side.PLAYER and String(coach_id) == CoachCatalog.FILM_ROOM:
		hand_size += 1
	while _hand.size() < hand_size:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile.append_array(discard_pile)
			discard_pile.clear()
		_hand.append(draw_pile.pop_front())


func _eligible_players(side: int) -> Array[Player]:
	var eligible: Array[Player] = []
	for player: Player in _conditions_for(side):
		if _can_enter_game(player):
			eligible.append(player)
	return eligible
