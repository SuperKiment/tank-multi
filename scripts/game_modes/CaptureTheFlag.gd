class_name CaptureTheFlag
extends GameModeBase

## 2 teams. Each has a FlagBase.tscn in the scene.
## Enemy enters flag zone → carries it (visible on tank).
## Reach own base → score. Kill carrier → flag drops. Score limit wins.

const FLAG_PICKUP_RADIUS: float = 1.5
const FLAG_CAPTURE_RADIUS: float = 2.0
const FLAG_RETURN_RADIUS: float = 2.0

## Set by the map via set_flag_base()
var flag_bases: Dictionary = {}    # team_id -> Vector3 (home position)
var flag_states: Dictionary = {}   # team_id -> {state, position, carrier_id}

enum FlagState { AT_BASE, CARRIED, DROPPED }

var team_scores: Dictionary = {} # team_id -> int


func _setup() -> void:
	team_scores.clear()
	for i in config.team_count:
		team_scores[i] = 0


func _on_round_start() -> void:
	team_scores.clear()
	for tid: int in flag_bases:
		team_scores[tid] = 0
		flag_states[tid] = {
			state = FlagState.AT_BASE,
			position = flag_bases[tid],
			carrier_id = -1,
		}


func _on_round_tick(_delta: float) -> void:
	for tid: int in flag_states:
		var fs: Dictionary = flag_states[tid]
		match fs.state:
			FlagState.AT_BASE:
				_check_flag_steal(tid)
			FlagState.CARRIED:
				_update_carried_flag(tid)
				_check_flag_capture(tid)
			FlagState.DROPPED:
				_check_flag_pickup(tid)
				_check_flag_return(tid)


## Enemy tank enters flag base → steal
func _check_flag_steal(flag_team: int) -> void:
	var fs: Dictionary = flag_states[flag_team]
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		var pd := PlayerManager.get_player(tank.player_id)
		if not pd or pd.team == flag_team:
			continue
		if tank.global_position.distance_to(fs.position) <= FLAG_PICKUP_RADIUS:
			_pick_up_flag(flag_team, tank.player_id)
			return


## Dropped flag can be picked up by enemies or returned by friendlies
func _check_flag_pickup(flag_team: int) -> void:
	var fs: Dictionary = flag_states[flag_team]
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		var pd := PlayerManager.get_player(tank.player_id)
		if not pd:
			continue
		if tank.global_position.distance_to(fs.position) > FLAG_PICKUP_RADIUS:
			continue
		if pd.team == flag_team:
			# Friendly returns the flag
			_return_flag(flag_team)
			return
		else:
			# Enemy picks it up again
			_pick_up_flag(flag_team, tank.player_id)
			return


## Friendly touches dropped flag → return to base
func _check_flag_return(flag_team: int) -> void:
	pass # Handled in _check_flag_pickup


## Carrier reaches their own base → capture
func _check_flag_capture(flag_team: int) -> void:
	var fs: Dictionary = flag_states[flag_team]
	var carrier_id: int = fs.carrier_id
	var pd := PlayerManager.get_player(carrier_id)
	if not pd:
		return

	var carrier_team: int = pd.team
	if not flag_bases.has(carrier_team):
		return

	# Carrier's own flag must be at base to capture
	if flag_states.has(carrier_team) and flag_states[carrier_team].state != FlagState.AT_BASE:
		return

	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id != carrier_id:
			continue
		if tank.global_position.distance_to(flag_bases[carrier_team]) <= FLAG_CAPTURE_RADIUS:
			team_scores[carrier_team] = team_scores.get(carrier_team, 0) + 1
			_return_flag(flag_team)
			EventBus.flag_captured.emit(carrier_team, carrier_id)
			return


## Track flag position with carrier
func _update_carried_flag(flag_team: int) -> void:
	var fs: Dictionary = flag_states[flag_team]
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == fs.carrier_id:
			fs.position = tank.global_position
			return
	# Carrier not found (disconnected?) → drop
	_drop_flag(flag_team, fs.position)


func _pick_up_flag(flag_team: int, carrier_id: int) -> void:
	flag_states[flag_team].state = FlagState.CARRIED
	flag_states[flag_team].carrier_id = carrier_id
	EventBus.flag_picked_up.emit(carrier_id, flag_team)


func _drop_flag(flag_team: int, pos: Vector3) -> void:
	flag_states[flag_team].state = FlagState.DROPPED
	flag_states[flag_team].position = pos
	flag_states[flag_team].carrier_id = -1
	EventBus.flag_dropped.emit(flag_team, pos)


func _return_flag(flag_team: int) -> void:
	flag_states[flag_team].state = FlagState.AT_BASE
	flag_states[flag_team].position = flag_bases[flag_team]
	flag_states[flag_team].carrier_id = -1
	EventBus.flag_returned.emit(flag_team)


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	# Drop flag at the carrier's actual death position
	for tid: int in flag_states:
		if flag_states[tid].carrier_id == victim_id:
			var drop_pos: Vector3 = flag_states[tid].position
			# Try to get the tank's real position (more accurate than tracked position)
			for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
				if tank.player_id == victim_id:
					drop_pos = tank.global_position
					break
			# Also check dead tanks (removed from group in _die())
			if drop_pos == flag_states[tid].position:
				for node in get_tree().root.get_children():
					if node is Tank and (node as Tank).player_id == victim_id:
						drop_pos = node.global_position
						break
			_drop_flag(tid, drop_pos)

	if killer_id >= 0:
		scores[killer_id] = scores.get(killer_id, 0) + 1

	_request_respawn(victim_id)


func _check_win_condition() -> bool:
	for tid: int in team_scores:
		if team_scores[tid] >= config.score_limit:
			return true
	return false


func _get_round_winner() -> int:
	var best_team := -1
	var best_score := -1
	for tid: int in team_scores:
		if team_scores[tid] > best_score:
			best_score = team_scores[tid]
			best_team = tid
	return best_team


func _get_scores() -> Dictionary:
	var result := {}
	result[&"teams"] = team_scores.duplicate()
	result[&"kills"] = scores.duplicate()
	result[&"flags"] = {}
	for tid: int in flag_states:
		result[&"flags"][tid] = flag_states[tid].state
	return result


func _on_round_end() -> void:
	flag_states.clear()


## Called by the map to register flag bases.
func set_flag_base(team_id: int, position: Vector3) -> void:
	flag_bases[team_id] = position
