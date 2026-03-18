class_name Horde
extends GameModeBase

## Co-op PvE. All players vs AI waves.
## Wave N spawns N+2 enemies with scaling stats.
## Between waves: 10s respite, players heal 50% HP.
## Score = waves survived. Game over when all players dead.

const AI_TANK_SCENE_PATH := "res://scenes/tanks/TankAI.tscn"
const AI_ID_BASE := -100  # AI tanks get IDs starting here

var current_wave: int = 0
var _alive_players: Array[int] = []
var _ai_scene: PackedScene = null
var _ai_alive_count: int = 0
var _ai_id_counter: int = AI_ID_BASE
var _in_respite: bool = false
var _respite_timer: float = 0.0
var _wave_started: bool = false


func _setup() -> void:
	if ResourceLoader.exists(AI_TANK_SCENE_PATH):
		_ai_scene = load(AI_TANK_SCENE_PATH)


func _on_round_start() -> void:
	current_wave = 0
	_ai_id_counter = AI_ID_BASE
	_ai_alive_count = 0
	_in_respite = false
	_wave_started = false

	_alive_players.clear()
	for pid: int in PlayerManager.get_all_player_ids():
		_alive_players.append(pid)
		scores[pid] = 0

	# Start first wave after a short delay
	_start_respite(3.0)


func _on_round_tick(delta: float) -> void:
	if _in_respite:
		_respite_timer -= delta
		if _respite_timer <= 0.0:
			_in_respite = false
			_spawn_next_wave()
		return

	if not _wave_started:
		return

	# Count remaining AI tanks
	_ai_alive_count = 0
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id <= AI_ID_BASE:
			_ai_alive_count += 1

	# Wave cleared?
	if _ai_alive_count == 0 and _alive_players.size() > 0:
		EventBus.wave_cleared.emit(current_wave)
		_heal_players(0.5)
		_start_respite(config.wave_respite_time)


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if victim_id in _alive_players:
		# Player died — no respawn in Horde
		_alive_players.erase(victim_id)
		if _alive_players.is_empty():
			EventBus.all_players_dead.emit()
	else:
		# AI killed — credit the killer
		if killer_id >= 0:
			scores[killer_id] = scores.get(killer_id, 0) + 1


func _check_win_condition() -> bool:
	# Game over when all players dead
	return _alive_players.is_empty()


func _get_round_winner() -> int:
	return -1  # Co-op — no single winner


func _get_scores() -> Dictionary:
	var result := scores.duplicate()
	result[&"wave"] = current_wave
	result[&"alive"] = _alive_players.duplicate()
	result[&"in_respite"] = _in_respite
	return result


func _on_round_end() -> void:
	# Clean up remaining AI tanks
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id <= AI_ID_BASE:
			tank.queue_free()


# =========================================================================
# Wave management
# =========================================================================

func _start_respite(duration: float) -> void:
	_in_respite = true
	_respite_timer = duration
	_wave_started = false


func _spawn_next_wave() -> void:
	current_wave += 1
	var enemy_count := current_wave + 2
	_wave_started = true

	EventBus.wave_started.emit(current_wave, enemy_count)

	if not _ai_scene:
		push_warning("Horde: TankAI scene not found at %s" % AI_TANK_SCENE_PATH)
		return

	for i in enemy_count:
		var ai_tank: Node3D = _ai_scene.instantiate()
		_ai_id_counter -= 1
		var ai_id := _ai_id_counter

		# Scale stats based on wave
		var stat_scale := _get_wave_scale(current_wave)

		if ai_tank.has_method(&"init_ai"):
			ai_tank.init_ai(ai_id, stat_scale)

		# Spawn at random position around the arena edges
		var angle := TAU * float(i) / float(enemy_count)
		var spawn_radius := 15.0 + current_wave * 0.5
		var spawn_pos := Vector3(cos(angle) * spawn_radius, 0.0, sin(angle) * spawn_radius)
		ai_tank.global_position = spawn_pos

		get_tree().root.call_deferred(&"add_child", ai_tank)
		EventBus.ai_tank_spawned.emit(ai_tank)


## Returns a stat multiplier for the given wave.
## Wave 1 = 1.0×, scales up gradually based on balance config.
func _get_wave_scale(wave: int) -> float:
	var scale_per_wave := 0.15
	if GameManager.balance:
		scale_per_wave = GameManager.balance.horde_scale_per_wave
	return 1.0 + (wave - 1) * scale_per_wave


## Heal all alive players by a fraction of their max HP.
func _heal_players(fraction: float) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id in _alive_players:
			if tank.tank_data:
				var heal_amount := tank.tank_data.max_hp * fraction
				tank.hp = minf(tank.hp + heal_amount, tank.tank_data.max_hp)
