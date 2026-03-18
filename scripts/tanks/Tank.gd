class_name Tank
extends CharacterBody3D

# --- Signals ---
signal died(tank: Tank)
signal damaged(tank: Tank, amount: float)
signal fired(tank: Tank, projectile: Node3D)

# --- Exported ---
@export var tank_data: TankData
@export var default_projectile: ProjectileData
@export var player_color: Color = Color.WHITE

# --- Runtime config ---
var device_id: int = -1
var player_id: int = -1

# --- Projectile scene override (pickups can swap this) ---
var current_projectile_scene: PackedScene = null
var _default_projectile_scene: PackedScene = preload("res://scenes/projectiles/Projectile.tscn")

# --- State ---
var hp: float
var fire_cooldown: float = 0.0
var invincible: bool = false
var emp_frozen: bool = false
var drone_controlling: bool = false
var _emp_timer: float = 0.0
var active_effects: Array[Dictionary] = [] # [{pickup: PickupData, remaining: float}]

# --- Boost flags ---
var shield_hits_remaining: int = 0
var next_shot_charged: bool = false
var antigrav_active: bool = false
var patins_active: bool = false
var _patins_velocity: Vector3 = Vector3.ZERO
var _nitro_noclip_timer: float = 0.0
var _antigrav_base_y: float = 0.0
var _antigrav_time: float = 0.0
var visible_on_minimap: bool = true
var wall_charges: int = 0
var _on_ice_floor: bool = false
var last_attacker_id: int = -1
var _is_dead: bool = false
var _respawn_indicator: RespawnIndicator = null

# --- Cached nodes ---
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var turret: MeshInstance3D = $Turret
@onready var fire_point: Node3D = $Turret/FirePoint
@onready var collision_shape: CollisionShape3D = $CollisionShape
@onready var hitbox: Area3D = $Hitbox
@onready var exhaust_particles: GPUParticles3D = $ExhaustParticles
@onready var shield_visual: Node3D = $ShieldVisual
@onready var engine_audio: AudioStreamPlayer3D = $EngineAudio

# --- Constants (non-balance) ---
const INVINCIBILITY_DURATION: float = 2.0
const BLINK_SPEED: float = 12.0
const EMP_FREEZE_DURATION: float = 2.0
const NITRO_NOCLIP_TIME: float = 0.2
const PATINS_SPEED_MULT: float = 2.0
const ANTIGRAV_HOVER_HEIGHT: float = 0.8
const ANTIGRAV_BOB_SPEED: float = 3.0
const ANTIGRAV_BOB_AMP: float = 0.15
const REFLECT_SPEED_THRESHOLD: float = 14.0
const OVERCHARGE_SCALE: float = 2.0
const OVERCHARGE_DAMAGE: float = 3.0
const OVERCHARGE_SPEED: float = 0.7
const MAGNET_RADIUS: float = 8.0
const MAGNET_FORCE: float = 24.0
const WALL_OBSTACLE_PATH := "res://scenes/effects/WallObstacle.tscn"

# --- Balance-driven values (read from BalanceConfig) ---
var _nitro_impulse: float = 20.0
var _earthquake_slow: float = 0.4
var _earthquake_duration: float = 3.0
var _earthquake_radius: float = 10.0


func _ready() -> void:
	add_to_group(&"tanks")
	_apply_balance()
	if tank_data:
		hp = tank_data.max_hp
	shield_visual.visible = false
	EventBus.emp_hit.connect(_on_emp_hit)
	EventBus.respawn_requested.connect(_on_respawn_requested)
	_start_spawn_invincibility()
	_start_engine_audio()


func _apply_balance() -> void:
	var bal: BalanceConfig = GameManager.balance
	if not bal:
		return
	# Apply tank stats from balance config
	if tank_data:
		bal.apply_to_tank_data(tank_data)
	# Apply balance-driven boost values
	_nitro_impulse = bal.nitro_impulse
	_earthquake_slow = bal.earthquake_slow
	_earthquake_duration = bal.earthquake_duration


func init(p_device_id: int, p_player_id: int, data: TankData = null, projectile: ProjectileData = null) -> void:
	device_id = p_device_id
	player_id = p_player_id
	if data:
		tank_data = data
	if projectile:
		default_projectile = projectile
	if tank_data:
		hp = tank_data.max_hp


# =========================================================================
# Frame loops
# =========================================================================

func _process(delta: float) -> void:
	if _is_dead:
		return
	_tick_emp(delta)
	_rotate_turret(delta)
	_tick_effects(delta)
	_tick_antigrav(delta)
	_tick_nitro_noclip(delta)

	if fire_cooldown > 0.0:
		fire_cooldown -= delta

	# Wall placer action
	if wall_charges > 0 and PlayerManager.is_action_pressed(device_id, "mine"):
		_place_wall()


func _physics_process(delta: float) -> void:
	if not tank_data or _is_dead:
		return

	if emp_frozen:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	var move_input := PlayerManager.get_movement_vector(device_id)
	var speed_multiplier := _get_effect_multiplier(&"speed")
	var move_speed: float = tank_data.move_speed * speed_multiplier

	# Body rotation towards movement direction
	if move_input.length() > 0.0:
		var target_angle := atan2(-move_input.x, -move_input.y)
		rotation.y = lerp_angle(rotation.y, target_angle, tank_data.rotation_speed * delta)

	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	var forward := -global_transform.basis.z

	if patins_active:
		# Ice physics: accelerate toward input, no friction
		if input_strength > 0.0:
			_patins_velocity += forward * input_strength * move_speed * PATINS_SPEED_MULT * delta
			var max_speed := move_speed * PATINS_SPEED_MULT
			if _patins_velocity.length() > max_speed:
				_patins_velocity = _patins_velocity.normalized() * max_speed
		velocity = _patins_velocity
	else:
		velocity = forward * input_strength * move_speed

	if exhaust_particles:
		exhaust_particles.emitting = input_strength > 0.0

	if _nitro_noclip_timer > 0.0:
		# Noclip: move without collision
		global_position += velocity * delta
	else:
		move_and_slide()

	_detect_floor_surface()
	_update_engine_pitch()

	# Fire
	if PlayerManager.is_fire_pressed(device_id) and fire_cooldown <= 0.0:
		fire()


# =========================================================================
# Turret
# =========================================================================

func _rotate_turret(delta: float) -> void:
	if not turret or not tank_data or emp_frozen or drone_controlling:
		return

	var aim := PlayerManager.get_turret_vector(device_id)
	if aim.length() <= 0.0:
		return

	var target_angle := atan2(-aim.x, -aim.y)
	var local_target := target_angle - rotation.y
	turret.rotation.y = lerp_angle(turret.rotation.y, local_target, tank_data.rotation_speed * 2.0 * delta)


# =========================================================================
# Combat
# =========================================================================

func fire() -> void:
	if not tank_data or not default_projectile:
		return
	if drone_controlling:
		return

	var rate_multiplier := _get_effect_multiplier(&"fire_rate")
	var cooldown := 1.0 / (tank_data.fire_rate * rate_multiplier)
	fire_cooldown = cooldown

	var is_double := _has_effect(&"double_cannon")
	var is_charged := next_shot_charged

	if is_charged:
		next_shot_charged = false

	var offsets: Array[float] = [0.0]
	if is_double:
		offsets = [-0.08, 0.08]  # Two barrels with angular spread

	for offset in offsets:
		var pool_name := ""
		var proj: Node3D = null

		# Try pool first for standard projectile types
		if not current_projectile_scene:
			pool_name = "standard_bullet"
			proj = ObjectPool.get_pooled_node(pool_name)

		if not proj:
			# Fallback: instantiate from scene
			var scene: PackedScene = current_projectile_scene if current_projectile_scene else _default_projectile_scene
			proj = scene.instantiate()
			pool_name = ""

		# Cache spawn transform before adding to tree
		var spawn_pos := fire_point.global_position
		var spawn_rot := fire_point.global_rotation

		var dmg_mult := tank_data.damage_multiplier
		if is_charged:
			dmg_mult *= OVERCHARGE_DAMAGE

		if proj.has_method(&"init"):
			proj.init(default_projectile, player_id, dmg_mult, player_color)

		# Overcharge modifiers
		if is_charged:
			proj.scale *= OVERCHARGE_SCALE
			if proj.get(&"data"):
				var charged_data: ProjectileData = proj.data.duplicate()
				charged_data.speed *= OVERCHARGE_SPEED
				proj.data = charged_data

		if proj.has_method(&"set_owner_device"):
			proj.set_owner_device(device_id)
		if proj.has_method(&"set_owner_tank"):
			proj.set_owner_tank(self)

		# Pool nodes are already in tree; non-pool need add_child
		if pool_name.is_empty():
			get_tree().root.add_child(proj)

		# Set position/rotation AFTER being in tree
		proj.global_position = spawn_pos
		proj.global_rotation = spawn_rot

		# Track pool origin for release
		if proj is Projectile and not pool_name.is_empty():
			(proj as Projectile)._pool_name = pool_name
			(proj as Projectile)._setup_from_data()
		# Apply angular offset for double cannon
		if offset != 0.0:
			proj.rotate_y(offset)
			proj.global_position += proj.global_transform.basis.x * offset * 3.0

		fired.emit(self, proj)


func set_projectile_scene(scene: PackedScene) -> void:
	current_projectile_scene = scene


func reset_projectile_scene() -> void:
	current_projectile_scene = null


func take_damage(amount: float, from_projectile: Node3D = null) -> void:
	if _is_dead or invincible:
		return

	# Shield: absorb 1 hit
	if shield_hits_remaining > 0:
		shield_hits_remaining -= 1
		if shield_hits_remaining <= 0:
			shield_visual.visible = false
		# Flash effect on absorb
		_flash_shield()
		return

	# Reflect: if projectile is slow enough, reflect it back
	if _has_effect(&"reflect") and from_projectile and from_projectile is Projectile:
		var proj := from_projectile as Projectile
		if proj.data and proj.data.speed <= REFLECT_SPEED_THRESHOLD:
			_reflect_projectile(proj)
			return

	# Track attacker
	if from_projectile and from_projectile is Projectile:
		last_attacker_id = (from_projectile as Projectile).owner_player_id

	hp -= amount
	damaged.emit(self, amount)
	EventBus.damage_dealt.emit(player_id, last_attacker_id, amount)
	_damage_flash()

	if hp <= 0.0:
		hp = 0.0
		_die()


func _die() -> void:
	_is_dead = true
	remove_from_group(&"tanks")
	died.emit(self)
	EventBus.tank_killed.emit(player_id, last_attacker_id)

	# Spawn death explosion
	var explosion_path := "res://scenes/effects/TankExplosion.tscn"
	if ResourceLoader.exists(explosion_path):
		var explosion_scene: PackedScene = load(explosion_path)
		var explosion := explosion_scene.instantiate()
		explosion.global_position = global_position
		get_tree().root.add_child(explosion)

	# Disable tank visually and physically
	visible = false
	collision_shape.set_deferred(&"disabled", true)
	if hitbox:
		hitbox.set_deferred(&"monitoring", false)
		hitbox.set_deferred(&"monitorable", false)
	velocity = Vector3.ZERO

	# Respawn or stay dead
	var config := _get_game_mode_config()
	if config and config.respawn_allowed:
		_show_respawn_indicator(config.respawn_delay)
	# Otherwise: stays dead until round end (GameMode handles _request_respawn)


func _on_respawn_requested(pid: int) -> void:
	if pid != player_id or not _is_dead:
		return
	_respawn()


func _respawn() -> void:
	# Find safest spawn point (farthest from all living enemies)
	var spawn_pos := _find_safest_spawn()
	global_position = spawn_pos

	# Restore state
	if tank_data:
		hp = tank_data.max_hp
	_is_dead = false
	last_attacker_id = -1
	visible = true
	collision_shape.set_deferred(&"disabled", false)
	if hitbox:
		hitbox.set_deferred(&"monitoring", true)
		hitbox.set_deferred(&"monitorable", true)

	# Re-add to tanks group
	add_to_group(&"tanks")

	# Clear effects and reset projectile
	active_effects.clear()
	reset_projectile_scene()
	shield_hits_remaining = 0
	shield_visual.visible = false
	next_shot_charged = false
	antigrav_active = false
	patins_active = false
	_patins_velocity = Vector3.ZERO
	emp_frozen = false
	_emp_timer = 0.0
	wall_charges = 0
	visible_on_minimap = true

	# Spawn invincibility
	_start_spawn_invincibility()

	# Hide respawn UI
	if _respawn_indicator:
		_respawn_indicator.queue_free()
		_respawn_indicator = null

	EventBus.respawn_completed.emit(player_id)


func _find_safest_spawn() -> Vector3:
	var spawn_points := get_tree().get_nodes_in_group(&"spawn_point")
	if spawn_points.is_empty():
		return Vector3.ZERO

	var enemies: Array[Node3D] = []
	for t in get_tree().get_nodes_in_group(&"tanks"):
		if t is Tank and (t as Tank).player_id != player_id:
			enemies.append(t as Node3D)

	if enemies.is_empty():
		return (spawn_points.pick_random() as Node3D).global_position

	var best_pos := Vector3.ZERO
	var best_min_dist := -1.0

	for sp: Node3D in spawn_points:
		var min_dist := INF
		for enemy in enemies:
			var dist := sp.global_position.distance_to(enemy.global_position)
			min_dist = minf(min_dist, dist)
		if min_dist > best_min_dist:
			best_min_dist = min_dist
			best_pos = sp.global_position

	return best_pos


func _show_respawn_indicator(delay: float) -> void:
	var indicator_scene := preload("res://scenes/ui/RespawnIndicator.tscn")
	_respawn_indicator = indicator_scene.instantiate() as RespawnIndicator
	_respawn_indicator.init(player_id)
	get_tree().root.add_child(_respawn_indicator)
	_respawn_indicator.show_countdown(delay, global_position)


func _get_game_mode_config() -> GameModeConfig:
	if GameManager.current_config:
		return GameManager.current_config
	return null


# =========================================================================
# Pickups / Effects
# =========================================================================

func apply_pickup(pickup: PickupData) -> void:
	match pickup.type:
		PickupData.Type.NITRO:
			_apply_nitro()
		PickupData.Type.SHIELD:
			_apply_shield()
		PickupData.Type.DOUBLE_CANNON:
			pass # handled via _has_effect + fire()
		PickupData.Type.STEALTH:
			_apply_stealth()
		PickupData.Type.SPEED:
			pass # handled via _get_effect_multiplier
		PickupData.Type.REPAIR:
			_apply_repair()
		PickupData.Type.AMMO_RIMSHOT:
			_apply_ammo(preload("res://scenes/projectiles/RimshotBullet.tscn"))
		PickupData.Type.AMMO_HOMING:
			_apply_ammo(preload("res://scenes/projectiles/HomingMissile.tscn"))
		PickupData.Type.AMMO_EXPLOSIVE:
			_apply_ammo(preload("res://scenes/projectiles/Grenade.tscn"))
		PickupData.Type.TELEPORT:
			_apply_teleport()
		PickupData.Type.ANTIGRAV:
			_apply_antigrav()
		PickupData.Type.PATINS:
			_apply_patins()
		PickupData.Type.RAPID_FIRE:
			pass # handled via _get_effect_multiplier
		PickupData.Type.REFLECT:
			pass # handled in take_damage
		PickupData.Type.OVERCHARGE:
			_apply_overcharge()
		PickupData.Type.WALL_PLACER:
			_apply_wall_placer()
		PickupData.Type.EARTHQUAKE:
			_apply_earthquake()
		PickupData.Type.MAGNET_REPULSE:
			_apply_magnet_repulse()

	active_effects.append({pickup = pickup, remaining = pickup.duration})


# --- NITRO ---

func _apply_nitro() -> void:
	var forward := -global_transform.basis.z
	velocity = forward * _nitro_impulse
	_nitro_noclip_timer = NITRO_NOCLIP_TIME
	if patins_active:
		_patins_velocity = velocity


func _tick_nitro_noclip(delta: float) -> void:
	if _nitro_noclip_timer > 0.0:
		_nitro_noclip_timer -= delta


# --- ICE FLOOR DETECTION ---

func _detect_floor_surface() -> void:
	var was_on_ice := _on_ice_floor
	_on_ice_floor = false
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.7:
			var collider := col.get_collider()
			if collider and "Ice" in collider.name:
				_on_ice_floor = true
				break
	if _on_ice_floor and not patins_active:
		patins_active = true
		_patins_velocity = velocity
	elif not _on_ice_floor and was_on_ice and not _has_effect(&"patins"):
		patins_active = false
		_patins_velocity = Vector3.ZERO


# --- SHIELD ---

func _apply_shield() -> void:
	shield_hits_remaining = 1
	shield_visual.visible = true


func _flash_shield() -> void:
	if not shield_visual:
		return
	var tw := create_tween()
	tw.tween_property(shield_visual, "scale", Vector3(1.3, 1.3, 1.3), 0.05)
	tw.tween_property(shield_visual, "scale", Vector3.ONE, 0.15)


# --- STEALTH ---

func _apply_stealth() -> void:
	visible_on_minimap = false
	# Swap to invisibility shader and animate cloak
	_swap_to_invisibility_shader()
	var tw := create_tween()
	tw.tween_method(_set_visibility_amount, 1.0, 0.0, 0.5)


# --- REPAIR ---

func _apply_repair() -> void:
	if tank_data:
		hp = minf(hp + tank_data.max_hp * 0.3, tank_data.max_hp)


# --- AMMO TYPES ---

func _apply_ammo(scene: PackedScene) -> void:
	set_projectile_scene(scene)


# --- TELEPORT ---

func _apply_teleport() -> void:
	var tanks := get_tree().get_nodes_in_group(&"tanks")
	var candidates: Array[Tank] = []
	for t in tanks:
		if t is Tank and (t as Tank).player_id != player_id:
			candidates.append(t as Tank)
	if candidates.is_empty():
		return

	var target: Tank = candidates.pick_random()
	var my_pos := global_position
	var target_pos := target.global_position

	global_position = target_pos
	target.global_position = my_pos

	# Flash effect on both
	_teleport_flash(self)
	_teleport_flash(target)


func _teleport_flash(tank: Tank) -> void:
	if not is_instance_valid(tank) or not tank.body_mesh:
		return
	var tw := tank.create_tween()
	var mat := tank.body_mesh.get_surface_override_material(0)
	if not mat:
		mat = tank.body_mesh.material_override
	if mat and mat.has_method(&"set_shader_parameter"):
		tw.tween_method(func(v: float) -> void:
			mat.set_shader_parameter(&"blink_intensity", v), 1.0, 0.0, 0.4)
	else:
		# Fallback: scale pulse
		tw.tween_property(tank, "scale", Vector3(1.2, 1.2, 1.2), 0.1)
		tw.tween_property(tank, "scale", Vector3.ONE, 0.3)


# --- ANTIGRAV ---

func _apply_antigrav() -> void:
	antigrav_active = true
	_antigrav_base_y = global_position.y + ANTIGRAV_HOVER_HEIGHT
	_antigrav_time = 0.0


func _tick_antigrav(delta: float) -> void:
	if not antigrav_active:
		return
	_antigrav_time += delta
	var bob := sin(_antigrav_time * ANTIGRAV_BOB_SPEED) * ANTIGRAV_BOB_AMP
	global_position.y = _antigrav_base_y + bob


# --- PATINS (ice) ---

func _apply_patins() -> void:
	patins_active = true
	_patins_velocity = velocity


# --- OVERCHARGE ---

func _apply_overcharge() -> void:
	next_shot_charged = true


# --- REFLECT ---

func _reflect_projectile(proj: Projectile) -> void:
	# Clone projectile going in reverse direction
	var scene := _default_projectile_scene
	var reflected: Node3D = scene.instantiate()
	reflected.global_position = global_position
	reflected.look_at(proj.global_position, Vector3.UP)
	# Flip 180°
	reflected.rotate_y(PI)
	if reflected.has_method(&"init"):
		reflected.init(proj.data, player_id, proj.damage_multiplier, player_color)
	get_tree().root.add_child(reflected)


# --- WALL PLACER ---

func _apply_wall_placer() -> void:
	wall_charges += 3


func _place_wall() -> void:
	if wall_charges <= 0:
		return
	wall_charges -= 1

	if not ResourceLoader.exists(WALL_OBSTACLE_PATH):
		push_warning("Tank: WallObstacle.tscn not found")
		return

	var scene: PackedScene = load(WALL_OBSTACLE_PATH)
	var wall := scene.instantiate()
	var forward := -global_transform.basis.z
	wall.global_position = global_position + forward * 2.5
	wall.global_position.y = 0.0
	wall.rotation.y = rotation.y
	if wall.has_method(&"init"):
		wall.init(player_id)
	get_tree().root.add_child(wall)


# --- EARTHQUAKE ---

func _apply_earthquake() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == player_id:
			continue
		var dist := global_position.distance_to(tank.global_position)
		if dist > _earthquake_radius:
			continue
		# Apply slow debuff via a synthetic effect
		var slow_data := PickupData.new()
		slow_data.type = PickupData.Type.EARTHQUAKE
		slow_data.duration = _earthquake_duration
		tank.active_effects.append({pickup = slow_data, remaining = _earthquake_duration})


# --- MAGNET REPULSE ---

func _apply_magnet_repulse() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == player_id:
			continue
		var diff := tank.global_position - global_position
		var dist := diff.length()
		if dist > MAGNET_RADIUS or dist < 0.01:
			continue
		var falloff := 1.0 - (dist / MAGNET_RADIUS)
		var impulse := diff.normalized() * MAGNET_FORCE * falloff
		tank.velocity = impulse
		tank.move_and_slide()


# =========================================================================
# Effect tick & removal
# =========================================================================

func _tick_effects(delta: float) -> void:
	var i := active_effects.size() - 1
	while i >= 0:
		active_effects[i].remaining -= delta
		if active_effects[i].remaining <= 0.0:
			_remove_effect(active_effects[i].pickup)
			active_effects.remove_at(i)
		i -= 1


func _remove_effect(pickup: PickupData) -> void:
	match pickup.type:
		PickupData.Type.SHIELD:
			if not _has_effect(&"shield"):
				shield_visual.visible = false
				shield_hits_remaining = 0
		PickupData.Type.STEALTH:
			if not _has_effect(&"stealth"):
				var tw := create_tween()
				tw.tween_method(_set_visibility_amount, 0.0, 1.0, 0.5)
				tw.tween_callback(_restore_cel_shader)
				visible_on_minimap = true
		PickupData.Type.AMMO_RIMSHOT, PickupData.Type.AMMO_HOMING, PickupData.Type.AMMO_EXPLOSIVE:
			var has_other_ammo := false
			for fx in active_effects:
				if fx.pickup == pickup or fx.remaining <= 0.0:
					continue
				if fx.pickup.type in [PickupData.Type.AMMO_RIMSHOT, PickupData.Type.AMMO_HOMING, PickupData.Type.AMMO_EXPLOSIVE]:
					has_other_ammo = true
					break
			if not has_other_ammo:
				reset_projectile_scene()
		PickupData.Type.ANTIGRAV:
			if not _has_effect(&"antigrav"):
				antigrav_active = false
				global_position.y = _antigrav_base_y - ANTIGRAV_HOVER_HEIGHT
		PickupData.Type.PATINS:
			if not _has_effect(&"patins"):
				patins_active = false
				_patins_velocity = Vector3.ZERO
		PickupData.Type.REFLECT:
			pass # no cleanup needed
		PickupData.Type.OVERCHARGE:
			next_shot_charged = false


func _has_effect(type_name: StringName) -> bool:
	var type_enum := _pickup_name_to_type(type_name)
	for fx in active_effects:
		if fx.pickup.type == type_enum and fx.remaining > 0.0:
			return true
	return false


func _get_effect_multiplier(stat: StringName) -> float:
	var mult := 1.0
	for fx in active_effects:
		if fx.remaining <= 0.0:
			continue
		match stat:
			&"speed":
				match fx.pickup.type:
					PickupData.Type.NITRO, PickupData.Type.SPEED:
						mult *= 1.5
					PickupData.Type.EARTHQUAKE:
						mult *= _earthquake_slow
					PickupData.Type.PATINS:
						mult *= PATINS_SPEED_MULT
			&"fire_rate":
				match fx.pickup.type:
					PickupData.Type.DOUBLE_CANNON:
						mult *= 1.0  # Same rate, but 2 projectiles
					PickupData.Type.RAPID_FIRE:
						mult *= 3.0
	return mult


func _set_visibility(alpha: float) -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0)
		if not mat:
			mat = m.material_override
		if mat and mat.has_method(&"set_shader_parameter"):
			mat.set_shader_parameter(&"alpha", alpha)


func _start_engine_audio() -> void:
	if not engine_audio:
		return
	var path := "res://assets/audio/engine_loop.ogg"
	if ResourceLoader.exists(path):
		engine_audio.stream = load(path)
		engine_audio.pitch_scale = 0.8
		engine_audio.play()


func _update_engine_pitch() -> void:
	if not engine_audio or not engine_audio.playing:
		return
	var max_speed := tank_data.move_speed if tank_data else 200.0
	var speed_ratio := clampf(velocity.length() / max_speed, 0.0, 1.0)
	engine_audio.pitch_scale = lerpf(0.8, 1.4, speed_ratio)


func set_team_color(color: Color) -> void:
	player_color = color
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0) as ShaderMaterial
		if not mat:
			mat = m.material_override as ShaderMaterial
		if mat and mat.has_method(&"set_shader_parameter"):
			mat.set_shader_parameter(&"team_color_tint", color)


var _original_cel_shader: Shader = preload("res://assets/shaders/tank_cel_base.gdshader")
var _invisibility_shader: Shader = preload("res://assets/shaders/invisibility.gdshader")


func _swap_to_invisibility_shader() -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0) as ShaderMaterial
		if not mat:
			mat = m.material_override as ShaderMaterial
		if mat:
			mat.shader = _invisibility_shader


func _restore_cel_shader() -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0) as ShaderMaterial
		if not mat:
			mat = m.material_override as ShaderMaterial
		if mat:
			mat.shader = _original_cel_shader


func _set_visibility_amount(value: float) -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0) as ShaderMaterial
		if not mat:
			mat = m.material_override as ShaderMaterial
		if mat and mat.has_method(&"set_shader_parameter"):
			mat.set_shader_parameter(&"visibility_amount", value)


# =========================================================================
# Spawn invincibility
# =========================================================================

func _start_spawn_invincibility() -> void:
	invincible = true
	# Blink flash_intensity between 0 and 0.8 every 0.2s for INVINCIBILITY_DURATION
	var tween := create_tween()
	var cycles := int(INVINCIBILITY_DURATION / 0.2)
	for i in cycles:
		var target := 0.8 if i % 2 == 0 else 0.0
		tween.tween_method(_set_flash_intensity, 1.0 - target, target, 0.1)
	tween.tween_callback(_end_invincibility)


func _end_invincibility() -> void:
	invincible = false
	_set_flash_intensity(0.0)


func _damage_flash() -> void:
	var tw := create_tween()
	tw.tween_method(_set_flash_intensity, 0.0, 1.0, 0.075)
	tw.tween_method(_set_flash_intensity, 1.0, 0.0, 0.075)


func _set_flash_intensity(value: float) -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0)
		if not mat:
			mat = m.material_override
		if mat and mat.has_method(&"set_shader_parameter"):
			mat.set_shader_parameter(&"flash_intensity", value)


# =========================================================================
# EMP
# =========================================================================

func _on_emp_hit(target_id: int, _source_id: int) -> void:
	if target_id != player_id:
		return
	emp_frozen = true
	_emp_timer = EMP_FREEZE_DURATION
	_set_emp_shader(1.0)


func _tick_emp(delta: float) -> void:
	if not emp_frozen:
		return
	_emp_timer -= delta
	if _emp_timer <= 0.0:
		emp_frozen = false
		_emp_timer = 0.0
		_set_emp_shader(0.0)


func _set_emp_shader(value: float) -> void:
	for m: MeshInstance3D in [body_mesh, turret]:
		if not m:
			continue
		var mat := m.get_surface_override_material(0)
		if not mat:
			mat = m.material_override
		if mat and mat.has_method(&"set_shader_parameter"):
			mat.set_shader_parameter(&"emp_active", value)


# =========================================================================
# Helpers
# =========================================================================

func _pickup_type_name(type: PickupData.Type) -> StringName:
	match type:
		PickupData.Type.NITRO: return &"nitro"
		PickupData.Type.SHIELD: return &"shield"
		PickupData.Type.DOUBLE_CANNON: return &"double_cannon"
		PickupData.Type.STEALTH: return &"stealth"
		PickupData.Type.SPEED: return &"speed"
		PickupData.Type.AMMO_RIMSHOT: return &"ammo_rimshot"
		PickupData.Type.AMMO_HOMING: return &"ammo_homing"
		PickupData.Type.AMMO_EXPLOSIVE: return &"ammo_explosive"
		PickupData.Type.REPAIR: return &"repair"
		PickupData.Type.TELEPORT: return &"teleport"
		PickupData.Type.ANTIGRAV: return &"antigrav"
		PickupData.Type.PATINS: return &"patins"
		PickupData.Type.RAPID_FIRE: return &"rapid_fire"
		PickupData.Type.REFLECT: return &"reflect"
		PickupData.Type.OVERCHARGE: return &"overcharge"
		PickupData.Type.WALL_PLACER: return &"wall_placer"
		PickupData.Type.EARTHQUAKE: return &"earthquake"
		PickupData.Type.MAGNET_REPULSE: return &"magnet_repulse"
	return &"unknown"


func _pickup_name_to_type(n: StringName) -> PickupData.Type:
	match n:
		&"shield": return PickupData.Type.SHIELD
		&"stealth": return PickupData.Type.STEALTH
		&"nitro": return PickupData.Type.NITRO
		&"speed": return PickupData.Type.SPEED
		&"double_cannon": return PickupData.Type.DOUBLE_CANNON
		&"antigrav": return PickupData.Type.ANTIGRAV
		&"patins": return PickupData.Type.PATINS
		&"rapid_fire": return PickupData.Type.RAPID_FIRE
		&"reflect": return PickupData.Type.REFLECT
		&"overcharge": return PickupData.Type.OVERCHARGE
		&"earthquake": return PickupData.Type.EARTHQUAKE
	return PickupData.Type.NITRO
