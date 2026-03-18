class_name LastTankStanding
extends GameModeBase

## Elimination mode. Each player starts with initial_lives.
## No respawn at 0 lives. Last player (or team) with lives wins.

var lives: Dictionary = {} # player_id -> int
var _last_kill_time: Dictionary = {} # player_id -> float (msec of last kill dealt)
var _last_killer_id: int = -1  # tracks who dealt the most recent kill


func _on_round_start() -> void:
	lives.clear()
	_last_kill_time.clear()
	_last_killer_id = -1
	for pid: int in PlayerManager.get_all_player_ids():
		lives[pid] = config.initial_lives
		scores[pid] = 0


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if lives.has(victim_id):
		lives[victim_id] = maxi(lives[victim_id] - 1, 0)

	if killer_id >= 0 and killer_id != victim_id:
		scores[killer_id] = scores.get(killer_id, 0) + 1
		_last_kill_time[killer_id] = Time.get_ticks_msec()
		_last_killer_id = killer_id

	# Respawn only if lives remain
	if lives.get(victim_id, 0) > 0:
		_request_respawn(victim_id)


func _check_win_condition() -> bool:
	if config.team_count > 0:
		return _check_team_win()
	return _alive_count() <= 1


func _get_round_winner() -> int:
	if config.team_count > 0:
		return _get_surviving_team()

	# Check for a single survivor
	var survivors: Array[int] = []
	for pid: int in lives:
		if lives[pid] > 0:
			survivors.append(pid)

	if survivors.size() == 1:
		return survivors[0]

	# All dead simultaneously: the player who dealt the last kill wins
	if survivors.is_empty() and _last_killer_id >= 0:
		return _last_killer_id

	return -1


func _get_scores() -> Dictionary:
	# Include lives in the score report
	var result := {}
	for pid: int in lives:
		result[pid] = {score = scores.get(pid, 0), lives = lives[pid]}
	return result


func _alive_count() -> int:
	var count := 0
	for pid: int in lives:
		if lives[pid] > 0:
			count += 1
	return count


func _check_team_win() -> bool:
	var teams_alive: Dictionary = {} # team_id -> bool
	for pid: int in lives:
		if lives[pid] <= 0:
			continue
		var data := PlayerManager.get_player(pid)
		if data:
			teams_alive[data.team] = true
	return teams_alive.size() <= 1


func _get_surviving_team() -> int:
	for pid: int in lives:
		if lives[pid] > 0:
			var data := PlayerManager.get_player(pid)
			if data:
				return data.team
	return -1
