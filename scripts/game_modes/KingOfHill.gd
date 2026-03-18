class_name KingOfHill
extends GameModeBase

## Central zone (Area3D). Each tick: if exactly one tank in the zone,
## that player's score accumulates. Display as progress bar. Win at score_limit.

var zone_position: Vector3 = Vector3.ZERO
var zone_radius: float = 4.0
var current_holder_id: int = -1  # player currently capturing


func _on_round_start() -> void:
	current_holder_id = -1
	for pid: int in PlayerManager.get_all_player_ids():
		scores[pid] = 0


func _on_round_tick(delta: float) -> void:
	var tanks_in_zone: Array[int] = []

	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.global_position.distance_to(zone_position) <= zone_radius:
			tanks_in_zone.append(tank.player_id)

	if tanks_in_zone.size() == 1:
		var holder := tanks_in_zone[0]
		scores[holder] = scores.get(holder, 0.0) + delta
		if current_holder_id != holder:
			current_holder_id = holder
	elif tanks_in_zone.size() == 0:
		current_holder_id = -1
	else:
		# Contested — no one scores
		current_holder_id = -1


func _on_tank_killed(_killer_id: int, victim_id: int) -> void:
	_request_respawn(victim_id)


func _check_win_condition() -> bool:
	for pid: int in scores:
		if scores[pid] >= config.score_limit:
			return true
	return false


func _get_scores() -> Dictionary:
	var result := {}
	for pid: int in scores:
		var progress := clampf(float(scores[pid]) / config.score_limit, 0.0, 1.0)
		result[pid] = {score = scores[pid], progress = progress}
	result[&"holder"] = current_holder_id
	return result


## Called by the map to set the zone position and radius.
func set_zone(pos: Vector3, radius: float) -> void:
	zone_position = pos
	zone_radius = radius
