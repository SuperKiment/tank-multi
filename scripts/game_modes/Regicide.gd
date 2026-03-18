class_name Regicide
extends GameModeBase

## One random tank is the King (visual crown).
## Killing the King: +3 points, killer becomes King.
## Killing a non-King: +1 point. Win at score_limit.

var king_id: int = -1


func _on_round_start() -> void:
	for pid: int in PlayerManager.get_all_player_ids():
		scores[pid] = 0

	_assign_random_king()


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if victim_id == king_id:
		# Regicide! Big score + crown transfer
		if killer_id >= 0 and killer_id != victim_id:
			scores[killer_id] = scores.get(killer_id, 0) + 3
			_set_king(killer_id)
		else:
			# Suicide or environment kill — crown goes to random survivor
			_assign_random_king()
	else:
		# Regular kill
		if killer_id >= 0 and killer_id != victim_id:
			scores[killer_id] = scores.get(killer_id, 0) + 1

	_request_respawn(victim_id)


func _check_win_condition() -> bool:
	for pid: int in scores:
		if scores[pid] >= config.score_limit:
			return true
	return false


func _get_scores() -> Dictionary:
	var result := scores.duplicate()
	result[&"king"] = king_id
	return result


func _on_round_end() -> void:
	_remove_crown(king_id)
	king_id = -1


# =========================================================================
# Crown management
# =========================================================================

func _set_king(pid: int) -> void:
	if king_id >= 0 and king_id != pid:
		_remove_crown(king_id)
	king_id = pid
	_add_crown(pid)
	EventBus.king_changed.emit(pid)


func _assign_random_king() -> void:
	var alive: Array[int] = []
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		alive.append(tank.player_id)
	if alive.is_empty():
		king_id = -1
		return
	_set_king(alive.pick_random())


func _add_crown(pid: int) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id != pid:
			continue
		if tank.has_node("Crown"):
			return
		var crown_path := "res://scenes/effects/CrownVisual.tscn"
		if not ResourceLoader.exists(crown_path):
			# Fallback: simple mesh
			var crown_mesh := MeshInstance3D.new()
			crown_mesh.name = "Crown"
			var m := CylinderMesh.new()
			m.top_radius = 0.25
			m.bottom_radius = 0.35
			m.height = 0.2
			crown_mesh.mesh = m
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1, 0.85, 0, 1)
			mat.emission_enabled = true
			mat.emission = Color(1, 0.85, 0, 1)
			mat.emission_energy_multiplier = 3.0
			crown_mesh.material_override = mat
			crown_mesh.position = Vector3(0, 1.3, 0)
			tank.add_child(crown_mesh)
			return

		var scene: PackedScene = load(crown_path)
		var crown := scene.instantiate()
		crown.name = "Crown"
		tank.add_child(crown)
		return


func _remove_crown(pid: int) -> void:
	if pid < 0:
		return
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id != pid:
			continue
		var crown := tank.get_node_or_null("Crown")
		if crown:
			crown.queue_free()
		return
