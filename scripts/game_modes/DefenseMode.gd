class_name DefenseMode
extends GameModeBase

## Co-op base defense. Players protect a Base.tscn (StaticBody3D with HP).
## TankAI converge toward the base. Game over if Base HP <= 0.
## Score = survival time in seconds.

const AI_TANK_SCENE_PATH := "res://scenes/tanks/TankAI.tscn"
const BASE_SCENE_PATH := "res://scenes/structures/Base.tscn"
const AI_ID_BASE := -200

var base_node: Node3D = null
var base_hp: float = 500.0
var base_max_hp: float = 500.0
var base_position: Vector3 = Vector3.ZERO
var survival_time: float = 0.0

var _ai_scene: PackedScene = null
var _base_scene: PackedScene = null
var _ai_id_counter: int = AI_ID_BASE
var _spawn_timer: float = 0.0
var _spawn_interval: float = 8.0
var _wave: int = 0
var _alive_players: Array[int] = []


func _setup() -> void:
	if ResourceLoader.exists(AI_TANK_SCENE_PATH):
		_ai_scene = load(AI_TANK_SCENE_PATH)
	if ResourceLoader.exists(BASE_SCENE_PATH):
		_base_scene = load(BASE_SCENE_PATH)

	base_max_hp = config.base_hp
	base_hp = base_max_hp


func _on_round_start() -> void:
	survival_time = 0.0
	_spawn_timer = 0.0
	_wave = 0
	base_hp = base_max_hp

	_alive_players.clear()
	for pid: int in PlayerManager.get_all_player_ids():
		_alive_players.append(pid)
		scores[pid] = 0

	_spawn_base()
	# First wave comes after 5 seconds
	_spawn_timer = 5.0


func _on_round_tick(delta: float) -> void:
	survival_time += delta

	# Spawn waves on a timer, ramping up
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_wave += 1
		_spawn_ai_wave(_wave)
		# Decrease interval over time, minimum 3s
		_spawn_interval = maxf(8.0 - _wave * 0.3, 3.0)
		_spawn_timer = _spawn_interval

	# Check AI tanks damaging the base
	_check_base_damage(delta)


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	if victim_id in _alive_players:
		_alive_players.erase(victim_id)
		_request_respawn(victim_id)
	else:
		# AI killed
		if killer_id >= 0:
			scores[killer_id] = scores.get(killer_id, 0) + 1


func _check_win_condition() -> bool:
	return base_hp <= 0.0


func _get_round_winner() -> int:
	return -1  # Co-op


func _get_scores() -> Dictionary:
	var result := scores.duplicate()
	result[&"survival_time"] = survival_time
	result[&"base_hp"] = base_hp
	result[&"base_max_hp"] = base_max_hp
	result[&"wave"] = _wave
	return result


func _on_round_end() -> void:
	# Clean up AI tanks
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id <= AI_ID_BASE:
			tank.queue_free()
	if base_node and is_instance_valid(base_node):
		base_node.queue_free()
		base_node = null


## Called by the map to set base position.
func set_base_position(pos: Vector3) -> void:
	base_position = pos


# =========================================================================
# Base management
# =========================================================================

func _spawn_base() -> void:
	if _base_scene:
		base_node = _base_scene.instantiate()
		base_node.global_position = base_position
		if base_node.has_method(&"init_base"):
			base_node.init_base(base_max_hp)
		get_tree().root.call_deferred(&"add_child", base_node)
	else:
		push_warning("DefenseMode: Base scene not found at %s" % BASE_SCENE_PATH)


## AI tanks near the base deal damage over time.
func _check_base_damage(delta: float) -> void:
	var damage_radius := 3.0
	var damage_per_second := 10.0

	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id > AI_ID_BASE:
			continue  # Not an AI tank
		if tank.global_position.distance_to(base_position) <= damage_radius:
			var dmg := damage_per_second * delta
			base_hp -= dmg
			base_hp = maxf(base_hp, 0.0)
			EventBus.base_damaged.emit(base_hp, base_max_hp)

			if base_hp <= 0.0:
				EventBus.base_destroyed.emit()
				return

	# Also sync HP if the base node tracks it
	if base_node and base_node.has_method(&"set_hp"):
		base_node.set_hp(base_hp, base_max_hp)


# =========================================================================
# AI spawning
# =========================================================================

func _spawn_ai_wave(wave: int) -> void:
	if not _ai_scene:
		return

	var count := 2 + wave
	var stat_scale := 1.0 + (wave - 1) * 0.1

	EventBus.wave_started.emit(wave, count)

	for i in count:
		var ai_tank: Node3D = _ai_scene.instantiate()
		_ai_id_counter -= 1

		if ai_tank.has_method(&"init_ai"):
			ai_tank.init_ai(_ai_id_counter, stat_scale)

		# AI has a target: the base
		if ai_tank.has_method(&"set_target_position"):
			ai_tank.set_target_position(base_position)

		# Spawn from arena edges
		var angle := TAU * float(i) / float(count) + randf() * 0.5
		var spawn_radius := 18.0
		ai_tank.global_position = Vector3(cos(angle) * spawn_radius, 0.0, sin(angle) * spawn_radius)

		get_tree().root.call_deferred(&"add_child", ai_tank)
		EventBus.ai_tank_spawned.emit(ai_tank)
