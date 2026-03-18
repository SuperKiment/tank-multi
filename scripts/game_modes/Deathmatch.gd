class_name Deathmatch
extends GameModeBase

## Free-for-all deathmatch. Score = kills.
## Unlimited respawns with configurable delay.
## Win when a player reaches score_limit or time runs out.


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if killer_id >= 0 and killer_id != victim_id:
		scores[killer_id] = scores.get(killer_id, 0) + 1
	elif killer_id == victim_id:
		# Suicide penalty
		scores[killer_id] = scores.get(killer_id, 0) - 1

	# Respawn the victim after delay
	_request_respawn(victim_id)


func _check_win_condition() -> bool:
	for pid: int in scores:
		if scores[pid] >= config.score_limit:
			return true
	return false
