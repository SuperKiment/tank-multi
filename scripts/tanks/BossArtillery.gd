class_name BossArtillery
extends BossTankBase

## Boss 2: Artillery Overlord — 300 HP
## Fires FragBombs in arc targeting ALL players simultaneously.
## Barely moves. Fan-fire pattern at 100% cadence.
## Summons 2 TankAI minions at 50% HP.

const FRAG_SCENE_PATH := "res://scenes/projectiles/FragBomb.tscn"
const MINION_SCENE_PATH := "res://scenes/tanks/TankAI.tscn"
const FRAG_DATA_PATH := "res://scripts/resources/instances/projectile_explosive.tres"

const FAN_FIRE_COUNT: int = 5
const FAN_SPREAD_DEG: float = 60.0
const BARRAGE_INTERVAL: float = 2.5
const MINION_HP_RATIO: float = 0.5
const MINION_COUNT: int = 2
const AI_MINION_ID_BASE: int = -350

var _frag_scene: PackedScene = null
var _frag_data: ProjectileData = null
var _minion_scene: PackedScene = null
var _barrage_timer: float = 0.0
var _minions_spawned: bool = false
var _minion_id_counter: int = AI_MINION_ID_BASE


func _ready() -> void:
	super._ready()
	boss_name = "Artillery Overlord"

	if ResourceLoader.exists(FRAG_SCENE_PATH):
		_frag_scene = load(FRAG_SCENE_PATH)
	if ResourceLoader.exists(FRAG_DATA_PATH):
		_frag_data = load(FRAG_DATA_PATH)
	if ResourceLoader.exists(MINION_SCENE_PATH):
		_minion_scene = load(MINION_SCENE_PATH)

	# Artillery boss barely moves
	if tank_data:
		tank_data = tank_data.duplicate() if not tank_data.resource_path.is_empty() else tank_data
		tank_data.move_speed *= 0.3


func _process(delta: float) -> void:
	super._process(delta)

	_barrage_timer -= delta
	if _barrage_timer <= 0.0:
		_barrage_timer = BARRAGE_INTERVAL
		_fire_barrage_at_all_players()
		_fire_fan_pattern()

	# Spawn minions at 50% HP
	if not _minions_spawned and tank_data and hp < tank_data.max_hp * MINION_HP_RATIO:
		_minions_spawned = true
		_spawn_minions()


## Fires a FragBomb arc toward each player's position.
func _fire_barrage_at_all_players() -> void:
	if not _frag_scene:
		return

	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id < 0 or tank == self:
			continue
		_fire_frag_at(tank.global_position)


## Fire a fan of standard projectiles in front.
func _fire_fan_pattern() -> void:
	var base_dir := -global_transform.basis.z.normalized()
	var half_spread := deg_to_rad(FAN_SPREAD_DEG * 0.5)
	var step := deg_to_rad(FAN_SPREAD_DEG) / float(FAN_FI_COUNT_SAFE() - 1) if FAN_FI_COUNT_SAFE() > 1 else 0.0

	for i in FAN_FI_COUNT_SAFE():
		var angle_offset := -half_spread + step * float(i)
		var dir := base_dir.rotated(Vector3.UP, angle_offset)

		var scene: PackedScene = _default_projectile_scene
		var proj: Node3D = scene.instantiate()
		proj.global_position = fire_point.global_position
		proj.look_at_from_position(proj.global_position, proj.global_position + dir, Vector3.UP)

		if proj.has_method(&"init"):
			proj.init(default_projectile, player_id, tank_data.damage_multiplier if tank_data else 1.0, player_color)

		get_tree().root.call_deferred(&"add_child", proj)


func FAN_FI_COUNT_SAFE() -> int:
	return maxi(FAN_FIRE_COUNT, 1)


func _fire_frag_at(target_pos: Vector3) -> void:
	if not _frag_scene:
		return

	var proj: Node3D = _frag_scene.instantiate()
	proj.global_position = fire_point.global_position

	var dir := (target_pos - fire_point.global_position)
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = -global_transform.basis.z
	dir = dir.normalized()

	proj.look_at_from_position(proj.global_position, proj.global_position + dir, Vector3.UP)

	var data := _frag_data if _frag_data else default_projectile
	if proj.has_method(&"init"):
		proj.init(data, player_id, tank_data.damage_multiplier if tank_data else 1.5, player_color)

	get_tree().root.call_deferred(&"add_child", proj)


func _spawn_minions() -> void:
	if not _minion_scene:
		return

	for i in MINION_COUNT:
		var minion: Node3D = _minion_scene.instantiate()
		_minion_id_counter -= 1

		if minion.has_method(&"init_ai"):
			minion.init_ai(_minion_id_counter, 1.0)
		if minion.has_method(&"set_difficulty"):
			minion.set_difficulty(TankAI.Difficulty.MEDIUM)

		var angle := TAU * float(i) / float(MINION_COUNT) + randf() * 0.5
		minion.global_position = global_position + Vector3(cos(angle) * 4.0, 0.0, sin(angle) * 4.0)

		get_tree().root.call_deferred(&"add_child", minion)
		EventBus.ai_tank_spawned.emit(minion)


## Override — artillery boss stays relatively still, always attacks.
func _evaluate_state() -> void:
	_target_tank = _find_nearest_player_tank()
	if _target_tank:
		state = State.ATTACK
	else:
		state = State.PATROL


## Override — minimal movement, just slow rotation toward target.
func _do_attack() -> void:
	if not _target_tank or not is_instance_valid(_target_tank):
		state = State.PATROL
		return
	# Barely move — stay in place
	_ai_move_input = Vector2.ZERO
	_aim_at(_target_tank.global_position)
	# Standard fire is handled by _fire_barrage and _fire_fan, not _ai_wants_fire
	_ai_wants_fire = false
