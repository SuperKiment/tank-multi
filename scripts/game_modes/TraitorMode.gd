class_name TraitorMode
extends GameModeBase

## One player is secretly the traitor.
## Traitor wins by eliminating all other players.
## Team wins by eliminating the traitor.
## Scores are hidden during the round — only revealed at end.

var traitor_id: int = -1
var _alive_players: Array[int] = []
var _kills: Dictionary = {}  # player_id -> int (hidden during play)
var _traitor_won: bool = false
var _team_won: bool = false


func _on_round_start() -> void:
	traitor_id = -1
	_traitor_won = false
	_team_won = false
	_kills.clear()

	_alive_players.clear()
	for pid: int in PlayerManager.get_all_player_ids():
		_alive_players.append(pid)
		scores[pid] = 0
		_kills[pid] = 0

	# Assign traitor randomly (need at least 2 players)
	if _alive_players.size() >= 2:
		traitor_id = _alive_players.pick_random()
		# Notify only the traitor via signal — HUD listens per-player
		EventBus.traitor_assigned.emit(traitor_id)


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	_alive_players.erase(victim_id)

	if killer_id >= 0 and killer_id != victim_id:
		_kills[killer_id] = _kills.get(killer_id, 0) + 1

	# No respawn in Traitor mode


func _check_win_condition() -> bool:
	if traitor_id < 0:
		return false

	# Traitor dead? Team wins.
	if traitor_id not in _alive_players:
		_team_won = true
		return true

	# Traitor is the last one alive? Traitor wins.
	if _alive_players.size() <= 1 and traitor_id in _alive_players:
		_traitor_won = true
		return true

	return false


func _get_round_winner() -> int:
	if _traitor_won:
		return traitor_id
	if _team_won:
		# Return the player who killed the traitor (highest kills among non-traitors)
		var best_id := -1
		var best_kills := -1
		for pid: int in _kills:
			if pid == traitor_id:
				continue
			if _kills[pid] > best_kills:
				best_kills = _kills[pid]
				best_id = pid
		return best_id
	return -1


func _get_scores() -> Dictionary:
	## During play: return masked scores (all zeros).
	## After round ends: reveal everything.
	var result := {}

	if round_active:
		# Scores are hidden during play
		for pid: int in _alive_players:
			result[pid] = {score = 0, alive = true}
		# Also include dead players
		for pid: int in _kills:
			if pid not in _alive_players:
				result[pid] = {score = 0, alive = false}
		result[&"hidden"] = true
	else:
		# Round over — reveal all
		for pid: int in _kills:
			result[pid] = {
				score = _kills[pid],
				alive = pid in _alive_players,
				is_traitor = pid == traitor_id,
			}
		result[&"hidden"] = false
		result[&"traitor_id"] = traitor_id
		result[&"traitor_won"] = _traitor_won

	return result


func _on_round_end() -> void:
	# Reveal scores by copying kills into scores
	for pid: int in _kills:
		scores[pid] = _kills[pid]
