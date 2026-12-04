class_name TeamRoster
extends RefCounted
## Substitution gate around GameState's single active roster array.

var game: GameState
var substitution_window_open: bool = false
var _lineup_changed: bool = false


func _init(match_state: GameState) -> void:
	game = match_state


func bench_players() -> Array[Player]:
	return game.get_bench_roster() if game != null else []


func open_between_quarters() -> void:
	if game == null or game.is_final or substitution_window_open:
		return
	game.set_quarter_break_roster_window(true)
	game.recover_bench_exhaustion(game.intermission_recovery_amount())
	substitution_window_open = true


## Open the substitution window for a called timeout. Exhaustion rest is
## already applied by GameState.call_timeout, so this only opens the window.
func open_for_timeout() -> void:
	if game == null or game.is_final or substitution_window_open:
		return
	game.set_quarter_break_roster_window(false)
	substitution_window_open = true


func close_window() -> void:
	if substitution_window_open and _lineup_changed and game != null:
		game.refresh_player_possession_after_substitution()
	if game != null:
		game.set_quarter_break_roster_window(false)
	_lineup_changed = false
	substitution_window_open = false


func substitute(starter_index: int, bench_index: int) -> bool:
	if not substitution_window_open or game == null:
		return false
	if not game.exchange_roster_players(starter_index, bench_index):
		return false
	_lineup_changed = true
	return true
