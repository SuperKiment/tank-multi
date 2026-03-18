class_name BossStealth
extends BossTankBase

## Boss 3: Shadow Phantom — 250 HP
## Loops: 5s visible / 3s invisible.
## Invisible: teleports behind a random player.
## Visible: burst of Rimshots (3-round burst).
## Drops mines while moving.

const RIMSHOT_SCENE_PATH := "res://scenes/projectiles/RimshotBullet.tscn"
const MINE_SCENE_PATH := "res://scenes/projectiles/Mine.tscn"

const VISIBLE_DURATION: float = 5.0
const INVISIBLE_DURATION: float = 3.0
const BURST_COUNT: int = 3
const BURST_INTERVAL: float = 0.15
const MINE_DROP_INTERVAL: float = 2.0

var _rimshot_scene: PackedScene = null
var _mine_scene: PackedScene = null

var _visibility_timer: float = 0.0
var _is_visible_phase: bool = true
var _has_teleported: bool = false
var _burst_remaining: int = 0
var _burst_timer: float = 0.0
var _mine_timer: float = 0.0

## Stealth shader alpha tracking
var _current_alpha: float = 1.0


func _ready() -> void:
	super._ready()
	boss_name = "Shadow Phantom"

	if ResourceLoader.exists(RIMSHOT_SCENE_PATH):
		_rimshot_scene = load(RIMSHOT_SCENE_PATH)
	if ResourceLoader.exists(MINE_SCENE_PATH):
		_mine_scene = load(MINE_SCENE_PATH)

	_visibility_timer = VISIBLE_DURATION
	_is_visible_phase = true


func _process(delta: float) -> void:
	super._process(delta)

	# Visibility cycle
	_visibility_timer -= delta
	if _visibility_timer <= 0.0:
		if _is_visible_phase:
			_enter_invisible()
		else:
			_enter_visible()

	# Burst fire during visible phase
	if _is_visible_phase and _burst_remaining > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = BURST_INTERVAL
			_burst_remaining -= 1
			_fire_rimshot()

	# Teleport during invisible phase (once per cycle)
	if not _is_visible_phase and not _has_teleported:
		_has_teleported = true
		_teleport_behind_player()

	# Drop mines while moving
	_mine_timer -= delta
	if _mine_timer <= 0.0:
		_mine_timer = MINE_DROP_INTERVAL
		_drop_mine()

	# Fade effect during transitions
	_update_stealth_visual(delta)


func _enter_invisible() -> void:
	_is_visible_phase = false
	_visibility_timer = INVISIBLE_DURATION
	_has_teleported = false
	_current_alpha = 0.0
	_set_boss_visibility(0.05)
	# Disable collision briefly to avoid cheese
	invincible = true


func _enter_visible() -> void:
	_is_visible_phase = true
	_visibility_timer = VISIBLE_DURATION
	_current_alpha = 1.0
	_set_boss_visibility(1.0)
	invincible = false

	# Start burst fire at nearest target
	_target_tank = _find_nearest_player_tank()
	if _target_tank:
		_aim_at(_target_tank.global_position)
		_burst_remaining = BURST_COUNT
		_burst_timer = 0.0


func _update_stealth_visual(_delta: float) -> void:
	# Blink warning 1s before becoming visible
	if not _is_visible_phase and _visibility_timer < 1.0:
		var blink := absf(sin(_visibility_timer * 15.0))
		_set_boss_visibility(blink * 0.3)


func _set_boss_visibility(alpha: float) -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0)
		if not mat:
			mat = m.material_override
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter(&"alpha", alpha)
		elif mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color.a = alpha


func _fire_rimshot() -> void:
	if not _rimshot_scene:
		return

	_target_tank = _find_nearest_player_tank()
	if _target_tank:
		_aim_at(_target_tank.global_position)

	var proj: Node3D = _rimshot_scene.instantiate()
	proj.global_position = fire_point.global_position
	proj.global_rotation = fire_point.global_rotation

	# Small spread
	proj.rotate_y(randf_range(-deg_to_rad(3.0), deg_to_rad(3.0)))

	if proj.has_method(&"init"):
		var rimshot_data: ProjectileData = ProjectileData.new()
		rimshot_data.speed = 500.0
		rimshot_data.damage = 20.0
		rimshot_data.bounce_count = 3
		rimshot_data.lifetime = 3.0
		proj.init(rimshot_data, player_id, tank_data.damage_multiplier if tank_data else 1.0, player_color)

	if proj.has_method(&"set_owner_tank"):
		proj.set_owner_tank(self)

	get_tree().root.call_deferred(&"add_child", proj)


func _teleport_behind_player() -> void:
	var players: Array[Tank] = []
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id >= 0:
			players.append(tank)

	if players.is_empty():
		return

	var target: Tank = players.pick_random()
	# Position behind the target (in the direction they're facing → behind = +Z)
	var behind_dir := target.global_transform.basis.z.normalized()
	var teleport_pos := target.global_position + behind_dir * 3.5
	teleport_pos.y = 0.0

	global_position = teleport_pos
	# Face the target
	var dir := (target.global_position - global_position)
	dir.y = 0.0
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)


func _drop_mine() -> void:
	if not _mine_scene:
		return

	var mine: Node3D = _mine_scene.instantiate()
	mine.global_position = global_position
	mine.global_position.y = 0.0

	if mine.has_method(&"init"):
		var mine_data := ProjectileData.new()
		mine_data.damage = 25.0
		mine_data.explosion_radius = 2.5
		mine_data.lifetime = 20.0
		mine_data.speed = 0.0
		mine.init(mine_data, player_id, tank_data.damage_multiplier if tank_data else 1.0, player_color)

	get_tree().root.call_deferred(&"add_child", mine)


## Override — stealth boss always chases and attacks.
func _evaluate_state() -> void:
	_target_tank = _find_nearest_player_tank()
	if _target_tank:
		var dist := global_position.distance_to(_target_tank.global_position)
		if dist <= fire_range:
			state = State.ATTACK
		else:
			state = State.CHASE
	else:
		state = State.PATROL
