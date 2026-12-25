extends RefCounted
## One policy per team in the isolated match. Queue paid orders during play.
## Start both policies once per trip, offense first. Never call observe on replay.

const Floor := preload("res://scripts/possession_floor.gd")
const Stat := PlayerStats.Stat
const Kind := GameState.EventKind
const DEFENSE := [Stat.PERIMETER_DEFENSE, Stat.INTERIOR_DEFENSE]
const POS := Player.Position


class Order:
	var id: String
	var players: Array[Player]
	var quarter: int
	var defensive_trips := 0


var _game: GameState
var _side: int
var _catalog: Dictionary
var _coach: String
var _tendencies: Array
var _waiting: Array[Order] = []
var _active: Array[Order] = []
var _trip := -1
var _offense := false
var _tags: Array = []
var _bringer: Player
var _guards: Dictionary[Player, Player] = {}
var _rebound_streak := 0
var _missed_three := false


func _init(
	game: GameState, side: int, catalog: Dictionary, coach_id := "", tendencies: Array = [],
) -> void:
	_game = game
	_side = side
	_catalog = catalog
	_coach = coach_id
	_tendencies = tendencies.duplicate()


func _lineup(ally: bool) -> Array[Player]:
	return _game.roster if ally == (_side == GameState.Side.PLAYER) else _game.opponent_roster


func _eligible(player: Player, ally: bool) -> bool:
	return player != null and player in _lineup(ally) and _game.can_player_enter(player)


func _find(id: String, ally: bool) -> Player:
	var found: Player
	for player in _lineup(ally):
		if player != null and player.id == id and _game.can_player_enter(player):
			if found != null:
				return null
			found = player
	return found


func _parse(card_id: String, targets: Array) -> Order:
	if _game.is_final or _side not in GameState.Side.values():
		return null
	var card: Dictionary = _catalog.cards.get(card_id, {})
	if card.get("kind") not in ["assignment", "adjustment"]:
		return null
	var roles: Array = card.targets
	if targets.size() != roles.size():
		return null
	var order := Order.new()
	order.id = card_id
	order.quarter = _game.quarter
	for i in roles.size():
		if typeof(targets[i]) not in [TYPE_STRING, TYPE_STRING_NAME] or String(targets[i]).is_empty():
			return null
		var player := _find(String(targets[i]), roles[i] == "ally")
		if player == null or player in order.players:
			return null
		order.players.append(player)
	return order


func can_queue(card_id: String, targets: Array) -> bool:
	return _parse(card_id, targets) != null


func queue_order(card_id: String, targets: Array) -> bool:
	var order := _parse(card_id, targets)
	if order == null:
		return false
	_waiting.append(order)
	return true


func _valid(order: Order) -> bool:
	if order.id == "interim_point_guard" and order.quarter != _game.quarter:
		return false
	var roles: Array = _catalog.cards[order.id].targets
	for i in roles.size():
		if not _eligible(order.players[i], roles[i] == "ally"):
			return false
	return true


func _activate(order: Order) -> void:
	if not _valid(order):
		return
	if order.id == "reset":
		for previous in _active.duplicate():
			if _catalog.cards[previous.id].kind == "assignment":
				_active.erase(previous)
		return
	# Switches compose in play order. Two exchanges can undo one another.
	if order.id != "switch_on":
		for previous in _active.duplicate():
			if previous.id != order.id:
				continue
			if order.id in ["weak_link", "three_and_d"] and previous.players[0] != order.players[0]:
				continue
			_active.erase(previous)
	_active.append(order)


## possession_number counts a pair of trips. Include the side for a unique key.
func begin_trip(defense_scheme := "", bringer: Player = null) -> bool:
	var trip := 2 * _game.possession_number + _game.active_side
	if _game.is_final or trip <= _trip or _side not in GameState.Side.values():
		return false
	if bringer != null and not _eligible(bringer, _game.active_side == _side):
		return false
	_trip = trip
	_guards.clear()
	_offense = _game.active_side == _side
	_bringer = _game.ball_handler if bringer == null else bringer
	_tags = _catalog.cards.get(defense_scheme, {}).get("tags", [])
	for previous in _active.duplicate():
		if not _valid(previous):
			_active.erase(previous)
	for order in _waiting:
		_activate(order)
	_waiting.clear()
	if not _offense:
		for order in _active:
			order.defensive_trips += 1
	return true


func _order(id: String) -> Order:
	for order in _active:
		if order.id == id and _valid(order):
			return order
	return null


func handler() -> Player:
	var point := _order("interim_point_guard")
	return point.players[0] if _offense and point != null else null


func wings() -> Array[Player]:
	var players: Array[Player] = []
	for order in _active:
		if _offense and order.id == "three_and_d" and _valid(order):
			players.append(order.players[0])
	return players


func crashers() -> Array[Player]:
	var players: Array[Player] = []
	if _order("paint_bullies") != null:
		for player in _lineup(true):
			if _eligible(player, true) and _game.get_player_lineup_slot(player) in [POS.PF, POS.C]:
				players.append(player)
	return players


func double_team(holder: Player) -> bool:
	var trap := _order("shut_down")
	return not _offense and trap != null and holder == trap.players[0]


## Requests only. Weak Link's bonus depends on the actual defender at execution.
func weak_links() -> Dictionary[Player, Player]:
	var requested: Dictionary[Player, Player] = {}
	for order in _active:
		if _offense and order.id == "weak_link" and _valid(order):
			requested[order.players[0]] = order.players[1]
	return requested


## Record actual matchups for the next read. Coverage can switch the defender
## away from the one initially requested. The closest helper is a separate role.
func track_floor(floor_state: Floor) -> void:
	_guards.clear()
	if not _offense or floor_state == null or floor_state.side != _side:
		return
	for player in floor_state.attackers():
		_guards[player] = floor_state.defender_for(player)


func _top_scorer() -> Player:
	var scores: Dictionary[Player, int] = {}
	for period in range(1, _game.quarter + 1):
		for event: Dictionary in _game.get_quarter_scoring(period):
			if event.side != _side and event.shooter != null:
				scores[event.shooter] = scores.get(event.shooter, 0) + int(event.points)
	var best: Player
	for opponent in _lineup(false):
		if _eligible(opponent, false) and (best == null or scores.get(opponent, 0) > scores.get(best, 0)):
			best = opponent
	return best


func _swap(marks: Dictionary[Player, Player], a: Player, b: Player) -> void:
	if a == null or b == null:
		return
	var original := marks[a]
	marks[a] = marks[b]
	marks[b] = original


## Return a fresh one-to-one assignment map in attacking player order.
## A later request displaces the conflicting defender via an exchange.
func matchups() -> Dictionary[Player, Player]:
	var marks: Dictionary[Player, Player] = {}
	if _offense:
		return marks
	var available: Array[Player] = []
	for defender in _lineup(true):
		if _eligible(defender, true):
			available.append(defender)
	for attacker in _lineup(false):
		if not _eligible(attacker, false) or available.is_empty():
			continue
		var choice := available[0]
		for defender in available:
			if _game.get_player_lineup_slot(defender) == _game.get_player_lineup_slot(attacker):
				choice = defender
				break
		marks[attacker] = choice
		available.erase(choice)
	for order in _active:
		if not _valid(order):
			continue
		var target: Player
		match order.id:
			"the_box":
				target = _top_scorer()
			"chauffeur":
				target = _bringer
			"three_and_d":
				target = order.players[1]
			"switch_on":
				_swap(marks, marks.find_key(order.players[0]), marks.find_key(order.players[1]))
		if target != null and marks.has(target):
			_swap(marks, target, marks.find_key(order.players[0]))
	return marks


## Feed the committed events once, in order, including misses and offensive boards.
func observe(events: Array) -> void:
	for event: GameState.PossessionEvent in events:
		if event.kind == Kind.REBOUND:
			_rebound_streak = _rebound_streak + 1 if event.side == _side else 0
		elif event.side == _side and event.kind in [Kind.SHOT_MADE, Kind.SHOT_MISSED]:
			var points := event.points
			if event.release_feet.is_finite():
				points = CourtGeometry.points(event.release_feet)
			elif event.play != null and points == 0:
				points = event.play.points
			if points == 3:
				_missed_three = event.kind == Kind.SHOT_MISSED


## The caller asks only for the current holder when ranking legal reads.
func prefers_shot(player: Player) -> bool:
	return _offense and _eligible(player, true) and "off_the_dribble" in _tendencies


func _coach_bonus(player: Player, stat: PlayerStats.Stat, context: Dictionary) -> int:
	if _coach.is_empty():
		return 0
	var values: Dictionary = _catalog.coaches[_coach].values
	match _coach:
		"jozef_seweryn":
			if not _offense and stat in [Stat.STAMINA, Stat.STRENGTH]:
				var base := int(values.stamina if stat == Stat.STAMINA else values.strength)
				return base + _rebound_streak * int(values.per_rebound)
		"ike_joel":
			if _offense and stat == Stat.THREE_POINT_SHOT and context.get("open", false):
				return int(values.three_point) * (int(values.multiplier) if _missed_three else 1)
		"terance_caelan":
			if not _offense and "zone" in _tags:
				var slot := _game.get_player_lineup_slot(player)
				if slot in [POS.PG, POS.SG] and stat == Stat.STEAL:
					return int(values.steal)
				if slot in [POS.SF, POS.PF] and stat in DEFENSE:
					return int(values.defense)
				if slot == POS.C and stat == Stat.BLOCK:
					return int(values.block)
		"harley_ramsey":
			if not _offense and "press" in _tags:
				if stat == Stat.STAMINA:
					return int(values.stamina)
				if stat in DEFENSE:
					return int(values.defense)
		"kyro_austin":
			if _offense and player == context.get("screen_handler"):
				if stat == Stat.SPEED_WITH_BALL:
					return int(values.speed_with_ball)
				if stat == Stat.THREE_POINT_SHOT:
					return int(values.three_point)
			if _offense and player == context.get("screener") and context.get("screening", false) \
					and stat == Stat.STRENGTH:
				return int(values.strength)
	return 0


func _tendency_bonus(stat: PlayerStats.Stat, context: Dictionary) -> int:
	var total := 0
	for id: String in _tendencies:
		var values: Dictionary = _catalog.tendencies[id].values
		match id:
			"locker_room_issues", "glue":
				if stat == Stat.PASS_ACCURACY:
					total += int(values.passing)
			"winning_culture":
				var lead := _game.player_score - _game.opponent_score
				if stat == Stat.STAMINA and (lead if _side == GameState.Side.PLAYER else -lead) < 0:
					total += int(values.stamina)
			"game_time":
				if _offense and stat == Stat.THREE_POINT_SHOT and _game.quarter == 4 \
						and _game.quarter_possession_number == _game.possessions_in_current_period:
					total += int(values.three_point)
			"off_the_dribble":
				if _offense and context.get("unassisted", false):
					if stat == Stat.THREE_POINT_SHOT:
						total += int(values.three_point)
					elif stat == Stat.MID_RANGE_SHOT:
						total += int(values.mid_range)
	return total


func _order_bonus(player: Player, stat: PlayerStats.Stat, context: Dictionary) -> int:
	if _offense:
		if stat == Stat.PASS_ACCURACY and player == handler():
			return int(_catalog.cards.interim_point_guard.values.passing)
		if stat in [Stat.DRIVING_LAYUP, Stat.STRENGTH]:
			var requested: Player = weak_links().get(player)
			if requested != null and requested == context.get("defender", _guards.get(player)):
				var values: Dictionary = _catalog.cards.weak_link.values
				return int(values.driving if stat == Stat.DRIVING_LAYUP else values.strength)
	elif stat in DEFENSE:
		var box := _order("the_box")
		if box != null and box.players[0] == player:
			var values: Dictionary = _catalog.cards.the_box.values
			if box.defensive_trips <= int(values.possessions):
				return int(values.defense)
	return 0


func _bonus(player: Player, stat: PlayerStats.Stat, context: Dictionary) -> int:
	if _trip < 0 or not _eligible(player, true):
		return 0
	return _coach_bonus(player, stat, context) + _tendency_bonus(stat, context) \
		+ _order_bonus(player, stat, context)


func effective_stat(player: Player, stat: PlayerStats.Stat, context: Dictionary = {}) -> int:
	if player == null:
		return PlayerStats.NEUTRAL
	return clampi(player.stat_value(stat) + _bonus(player, stat, context), 0, 99)


## Add this delta before clamping the combined match rating. Test assist
## eligibility at release, before the roll determines whether an assist exists.
func stat_bonus(player: Player, stat: PlayerStats.Stat, play: PlayContext = null) -> int:
	var context := {"defender": _guards.get(player)}
	if play != null:
		if not _guards.has(player):
			context.defender = play.defender
		if play.shooter == player:
			context.open = play.skill_open_shot or is_zero_approx(play.contest_multiplier)
			context.unassisted = play.passer == null and (_game._possession_last_passer == null \
				or _game._possession_last_pass_receiver != player)
	var floor_state := _game.possession_context
	if floor_state.phase == PossessionContext.Phase.SCREEN:
		context.screen_handler = floor_state.driver
		context.screener = floor_state.screener
		context.screening = true
	return _bonus(player, stat, context)
