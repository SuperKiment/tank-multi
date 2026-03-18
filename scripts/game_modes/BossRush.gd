class_name BossRush
extends GameModeBase

## Co-op: sequence of 3 BossTank encounters.
## Between each boss: full heal all players.
## Win = all 3 bosses defeated. Game over = all players dead.

const AI_ID_BASE := -300

var current_boss_index: int = 0  # 0, 1, 2
var boss_count: int = 3
var _alive_players: Array[int] = []
var _boss_node: Node3D = null
var _boss_alive: bool = false
var _intermission: bool = false
var _intermission_timer: float = 0.0
var _all_bosses_defeated: bool = false

## Each boss has its own scene, name, and stat multipliers.
const BOSS_DEFS := [
	{scene = "res://scenes/tanks/BossShield.tscn", name = "Shield Guardian", hp_mult = 1.0, damage_mult = 1.0, speed_mult = 1.0},
	{scene = "res://scenes/tanks/BossArtillery.tscn", name = "Artillery Overlord", hp_mult = 1.0, damage_mult = 1.5, speed_mult = 0.8},
	{scene = "res://scenes/tanks/BossStealth.tscn", name = "Shadow Phantom", hp_mult = 1.0, damage_mult = 1.2, speed_mult = 1.2},
]


func _setup() -> void:
	boss_count = mini(config.boss_count, BOSS_DEFS.size())


func _on_round_start() -> void:
	current_boss_index = 0
	_all_bosses_defeated = false
	_boss_alive = false
	_intermission = false

	_alive_players.clear()
	for pid: int in PlayerManager.get_all_player_ids():
		_alive_players.append(pid)
		scores[pid] = 0

	# Spawn first boss after a short delay
	_start_intermission(3.0)


func _on_round_tick(delta: float) -> void:
	if _all_bosses_defeated:
		return

	if _intermission:
		_intermission_timer -= delta
		if _intermission_timer <= 0.0:
			_intermission = false
			_spawn_boss(current_boss_index)
		return

	if _boss_alive:
		# Check if boss is still alive
		var boss_found := false
		for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
			if tank == _boss_node or (tank.player_id <= AI_ID_BASE and tank.player_id > AI_ID_BASE - 10):
				boss_found = true
				break
		if not boss_found:
			_on_boss_defeated()


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if victim_id in _alive_players:
		_alive_players.erase(victim_id)
		if _alive_players.is_empty():
			EventBus.all_players_dead.emit()
		return

	# Boss or minion killed
	if killer_id >= 0:
		scores[killer_id] = scores.get(killer_id, 0) + 1


func _check_win_condition() -> bool:
	if _alive_players.is_empty():
		return true  # Game over — all dead
	if _all_bosses_defeated:
		return true  # Victory
	return false


func _get_round_winner() -> int:
	if _all_bosses_defeated:
		# Co-op win — return player with highest score
		var best_id := -1
		var best_score := -1
		for pid: int in scores:
			if scores[pid] > best_score:
				best_score = scores[pid]
				best_id = pid
		return best_id
	return -1  # Loss


func _get_scores() -> Dictionary:
	var result := scores.duplicate()
	result[&"boss_index"] = current_boss_index
	result[&"boss_count"] = boss_count
	result[&"bosses_defeated"] = _all_bosses_defeated
	result[&"alive"] = _alive_players.duplicate()
	result[&"intermission"] = _intermission
	return result


func _on_round_end() -> void:
	if _boss_node and is_instance_valid(_boss_node):
		_boss_node.queue_free()
		_boss_node = null
	# Clean up any remaining AI
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id <= AI_ID_BASE:
			tank.queue_free()


# =========================================================================
# Boss management
# =========================================================================

func _start_intermission(duration: float) -> void:
	_intermission = true
	_intermission_timer = duration
	_boss_alive = false


func _spawn_boss(index: int) -> void:
	if index >= boss_count or index >= BOSS_DEFS.size():
		_all_bosses_defeated = true
		return

	var def: Dictionary = BOSS_DEFS[index]
	if not ResourceLoader.exists(def.scene):
		push_warning("BossRush: boss scene not found at %s" % def.scene)
		_all_bosses_defeated = true
		return

	var boss_scene: PackedScene = load(def.scene)
	_boss_node = boss_scene.instantiate()

	var boss_id := AI_ID_BASE - index

	if _boss_node.has_method(&"init_boss"):
		_boss_node.init_boss(boss_id, def.hp_mult, def.damage_mult, def.speed_mult)

	_boss_node.global_position = Vector3(0.0, 0.0, -10.0)

	get_tree().root.call_deferred(&"add_child", _boss_node)
	_boss_alive = true

	var boss_max_hp := 0.0
	if _boss_node.get(&"tank_data"):
		boss_max_hp = _boss_node.tank_data.max_hp
	EventBus.boss_spawned.emit(index, def.name, boss_max_hp)


func _on_boss_defeated() -> void:
	_boss_alive = false
	EventBus.boss_defeated.emit(current_boss_index)

	current_boss_index += 1

	if current_boss_index >= boss_count:
		_all_bosses_defeated = true
		return

	# Full heal all players before next boss
	_heal_players_full()
	_start_intermission(5.0)


func _heal_players_full() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id in _alive_players:
			if tank.tank_data:
				tank.hp = tank.tank_data.max_hp
