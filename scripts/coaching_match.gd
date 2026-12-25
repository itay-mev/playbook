extends RefCounted
## Isolated coaching preview. Begin a trip before showing live playback.
## Orders paid after that boundary wait for the following trip.

const Driver := preload("res://scripts/autonomous_match.gd")
const DeckState := preload("res://scripts/coaching_deck.gd")
const Effects := preload("res://scripts/coaching_effects.gd")
const Tactics := preload("res://scripts/coaching_tactics.gd")
const Run := preload("res://scripts/coaching_run.gd")
const Side := GameState.Side
const Kind := GameState.EventKind

enum Phase { SETUP, LIVE, BASKET, TIMEOUT, INTERMISSION, FINAL }

var game: GameState
var driver: Driver
var phase := Phase.SETUP
var revision := 0
var trips := 0
var last_events: Array[GameState.PossessionEvent] = []
var _hands: Array[DeckState] = []
var _teams: Array[Effects] = []
var _catalog: Dictionary
var _stops := 0
var _tactics: Tactics
var _timeout_requested := false


## Give both starting fives campaign abilities, skills and traits. Keep the
## existing campaign and its opponent tuning independent of this exhibition.
static func exhibition(home: CampaignRun, seed: int) -> GameState:
	var draft_seed := seed ^ 0x4a7327
	var away := CampaignRun.new(null, draft_seed if draft_seed != 0 else -1)
	away.begin_draft()
	for i in away.draft_candidates.size():
		if away.choose_draft_candidate(i % 2) != OK:
			return null
	for player in away.roster:
		player.id = StringName("away_" + String(player.id))
	return GameState.new(home.roster.duplicate(), Deck.new(), AlphaMatch.POSSESSIONS_PER_SIDE_PER_QUARTER,
		seed, Deck.new(), away.roster, false, AlphaMatch.QUARTER_COUNT, home.bench.duplicate(), true)


## Both sides use the same rules. An uncoached opponent keeps its basic plan.
func _init(
	state: GameState, catalog: Dictionary, home: Run, seed: int, away: Run = null,
) -> void:
	game = state
	driver = Driver.new(game, seed)
	_catalog = catalog
	for side in [Side.PLAYER, Side.OPPONENT]:
		var run := home if side == Side.PLAYER else away
		var deck := run.start_match() if run != null else null
		_hands.append(deck)
		var setup := deck.snapshot() if deck != null else {"coach": "", "tendencies": []}
		_teams.append(Effects.new(game, side, catalog, setup.coach, setup.tendencies))


func _valid(side: int) -> bool:
	return side in [Side.PLAYER, Side.OPPONENT] and _hands[side] != null


func hand(side := Side.PLAYER) -> Dictionary:
	if not _valid(side):
		return {}
	var view := _hands[side].snapshot()
	view.revision = revision
	return view


func eligible(side: int) -> Array[String]:
	var ids: Array[String] = []
	for player in game.roster if side == Side.PLAYER else game.opponent_roster:
		if player != null and game.can_player_enter(player):
			ids.append(String(player.id))
	return ids


func preview(index: int, targets: Array, side := Side.PLAYER) -> Dictionary:
	if phase == Phase.FINAL or not _valid(side):
		return {"ok": false, "reason": "inactive"}
	var result := _hands[side].preview(index, targets, eligible(side), eligible(1 - side))
	if result.ok and result.kind in ["adjustment", "assignment"] \
			and not _teams[side].can_queue(result.id, targets):
		return {"ok": false, "reason": "targets"}
	return result


func play(index: int, targets: Array, token: int, side := Side.PLAYER) -> Dictionary:
	if token != revision:
		return {"ok": false, "reason": "stale"}
	var choice := preview(index, targets, side)
	if not choice.ok:
		return choice
	var deck := _hands[side]
	var order := deck.play(index, targets, eligible(side), eligible(1 - side), deck.snapshot().revision)
	if order.ok:
		if order.kind in ["assignment", "adjustment"]:
			_teams[side].queue_order(order.id, order.targets)
		revision += 1
	return order


func exchange(index: int, token: int, side := Side.PLAYER) -> bool:
	if phase == Phase.FINAL or token != revision or not _valid(side):
		return false
	var deck := _hands[side]
	if not deck.exchange(index, deck.snapshot().revision):
		return false
	revision += 1
	return true


func substitute(starter: int, reserve: int, token: int) -> bool:
	if phase not in [Phase.INTERMISSION, Phase.TIMEOUT] or token != revision:
		return false
	if not game.exchange_roster_players(starter, reserve):
		return false
	revision += 1
	return true


## A live timeout takes effect after this committed trip. Do not let a
## lineup edit change the players in a possession that is already underway.
func timeout(token: int) -> bool:
	if token != revision or phase not in [Phase.BASKET, Phase.LIVE] or _timeout_requested:
		return false
	if not game.can_call_timeout():
		return false
	if phase == Phase.LIVE:
		_timeout_requested = true
	else:
		game.call_timeout()
		_stop(Phase.TIMEOUT)
	revision += 1
	return true


func _stop(reason: Phase) -> void:
	phase = reason
	_stops += 1
	for deck in _hands:
		if deck != null:
			deck.begin_stoppage(_stops)
	if reason == Phase.INTERMISSION:
		game.set_quarter_break_roster_window(true)
		var rest := game.intermission_recovery_amount()
		game.recover_active_exhaustion(rest)
		for condition in game._conditions_for(Side.OPPONENT).values():
			condition.exhaustion = maxi(condition.exhaustion - rest, 0)
		# The regular possession transition already rests reserves on entering OT.
		if not game.is_overtime:
			game.recover_bench_exhaustion()


## Both Continue and Enter consume the same token. No timer or automatic call.
func continue_play(token: int) -> bool:
	if token != revision or phase in [Phase.LIVE, Phase.FINAL] or game.is_final:
		return false
	game.set_quarter_break_roster_window(false)
	_begin_trip()
	return true


func _begin_trip() -> void:
	phase = Phase.LIVE
	revision += 1
	trips += 1
	for deck in _hands:
		if deck != null:
			deck.begin_possession(trips)
	var attack := game.active_side
	var defense := 1 - attack
	var offense_id: String = hand(attack).get("offense", "")
	var defense_id: String = hand(defense).get("defense", "")
	_teams[attack].begin_trip()
	var handler := _teams[attack].handler()
	if handler == null:
		for player in game.roster if attack == Side.PLAYER else game.opponent_roster:
			if game.can_player_enter(player) and game.get_player_lineup_slot(player) == Player.Position.PG:
				handler = player
				break
	# A timeout may have changed the lineup since the previous trip ended.
	var holder: Player = handler if handler != null else game.ball_handler
	if holder == null or not game.can_player_enter(holder) or holder not in game._eligible_players(attack):
		holder = game._first_player(attack)
	if holder not in game.possession_context.active_attackers():
		game.possession_context._start(attack, holder, game._eligible_players(attack),
			game._eligible_players(defense), game.possession_context.transition_available, game._lineup_slots)
	_teams[defense].begin_trip(defense_id, holder)
	_tactics = Tactics.new(_teams[attack], _teams[defense], holder, offense_id, defense_id)


## The renderer may call this once per trip. A miss enters the next trip
## without waiting for input. A made field goal stops at the score.
func resolve_trip(token: int) -> Array[GameState.PossessionEvent]:
	if phase != Phase.LIVE or token != revision:
		return []
	var quarter := game.quarter
	var events := _tactics.resolve(driver)
	if events.is_empty():
		return []
	last_events = events
	revision += 1
	var requested := _timeout_requested
	_timeout_requested = false
	if game.is_final:
		phase = Phase.FINAL
	elif game.quarter != quarter:
		_stop(Phase.INTERMISSION)
	elif requested and game.call_timeout():
		_stop(Phase.TIMEOUT)
	elif events.any(func(event): return event.kind == Kind.SHOT_MADE):
		phase = Phase.BASKET
	else:
		_begin_trip()
	return events
