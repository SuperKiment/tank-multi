class_name Projectile
extends CharacterBody3D

signal hit(target: Node3D, data: ProjectileData)

# --- Injected at init ---
var data: ProjectileData
var owner_player_id: int = -1
var damage_multiplier: float = 1.0
var player_color: Color = Color.WHITE

# --- State ---
var _direction: Vector3
var _bounces_remaining: int = 0
var _lifetime_remaining: float = 3.0
var _arc_elapsed: float = 0.0
var _arc_origin_y: float = 0.0
var _arc_total_time: float = 1.0

# --- Nodes ---
@onready var mesh: MeshInstance3D = $Mesh
@onready var collision: CollisionShape3D = $CollisionShape
@onready var detection: Area3D = $Detection
@onready var trail: GPUParticles3D = $Trail
@onready var light: OmniLight3D = $Light


var _pool_name: String = ""  # Set by spawner if from pool


func _ready() -> void:
	detection.body_entered.connect(_on_body_entered)
	_setup_from_data()


## Called on first spawn and on pool reactivation.
func _setup_from_data() -> void:
	# _direction is initialized on first physics frame after spawn rotation is applied
	_direction = Vector3.ZERO

	if data:
		_lifetime_remaining = data.lifetime
		_bounces_remaining = data.bounce_count
		if data.has_gravity:
			_arc_origin_y = global_position.y
			_arc_total_time = data.lifetime

	if trail:
		trail.emitting = true
	_apply_visuals()


func init(p_data: ProjectileData, p_owner_id: int, p_damage_mult: float = 1.0, p_color: Color = Color.WHITE) -> void:
	data = p_data
	owner_player_id = p_owner_id
	damage_multiplier = p_damage_mult
	player_color = p_color


# =========================================================================
# Physics
# =========================================================================

func _physics_process(delta: float) -> void:
	if not data:
		_release_or_free()
		return

	# Lazy init: direction must be read after spawn rotation is applied
	if _direction == Vector3.ZERO:
		_direction = -global_transform.basis.z.normalized()

	_lifetime_remaining -= delta
	if _lifetime_remaining <= 0.0:
		_expire()
		return

	if data.has_gravity:
		_move_arc(delta)
	else:
		_move_straight(delta)


func _move_straight(delta: float) -> void:
	velocity = _direction * data.speed
	var collision_info := move_and_collide(velocity * delta)
	if collision_info:
		_handle_collision(collision_info)


func _move_arc(delta: float) -> void:
	_arc_elapsed += delta
	var t := _arc_elapsed / _arc_total_time
	# Parabolic Y offset: rises then falls
	var arc_y := 4.0 * data.arc_height * t * (1.0 - t)
	var flat_velocity := _direction * data.speed

	velocity = flat_velocity
	velocity.y = 0.0

	var collision_info := move_and_collide(velocity * delta)
	if collision_info:
		_handle_collision(collision_info)
		return

	# Apply arc offset directly on position
	global_position.y = _arc_origin_y + arc_y

	# Descending past origin = ground impact
	if t > 0.5 and global_position.y <= _arc_origin_y and _arc_elapsed > 0.1:
		global_position.y = _arc_origin_y
		_impact(null)


# =========================================================================
# Collision handling
# =========================================================================

func _handle_collision(collision_info: KinematicCollision3D) -> void:
	var collider := collision_info.get_collider()

	# Don't hit the tank that fired us
	if collider is Tank and (collider as Tank).player_id == owner_player_id:
		return

	# ReflectorDisk — always reflect, free bounce
	if collider.is_in_group(&"reflectors"):
		var reflect_normal: Vector3 = collider.get_meta(&"reflect_normal", collision_info.get_normal())
		_direction = _direction.bounce(reflect_normal).normalized()
		global_position += reflect_normal * 0.05
		return

	if _bounces_remaining > 0 and not (collider is Tank):
		_bounces_remaining -= 1
		_direction = _direction.bounce(collision_info.get_normal()).normalized()
		return

	_impact(collider)


func _on_body_entered(body: Node3D) -> void:
	if not data:
		return
	# Ignore self-owner
	if body is Tank and (body as Tank).player_id == owner_player_id:
		return
	# Area3D overlap — treat as impact
	_impact(body)


func _impact(target: Node3D) -> void:
	var final_damage := data.damage * damage_multiplier

	# Deal damage to tanks
	if target is Tank:
		(target as Tank).take_damage(final_damage)
		hit.emit(target, data)

	# Deal damage to destructible walls
	if target is DestructibleWall:
		(target as DestructibleWall).take_damage(int(data.damage))

	# Explosion
	if data.explodes_on_impact:
		_spawn_explosion()
		# Area damage to nearby tanks
		if data.explosion_radius > 0.0:
			_apply_area_damage(final_damage)

	_destroy()


func _apply_area_damage(base_damage: float) -> void:
	var space := get_world_3d().direct_space_state
	# Simple sphere overlap using all tanks in tree
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == owner_player_id:
			continue
		var dist := global_position.distance_to(tank.global_position)
		if dist > data.explosion_radius:
			continue
		# Linear falloff
		var falloff := 1.0 - (dist / data.explosion_radius)
		var splash_damage := base_damage * falloff * 0.6
		tank.take_damage(splash_damage)


func _expire() -> void:
	if data and data.explodes_on_impact:
		_spawn_explosion()
		if data.explosion_radius > 0.0:
			_apply_area_damage(data.damage * damage_multiplier)
	_destroy()


# =========================================================================
# Effects
# =========================================================================

func _spawn_explosion() -> void:
	var explosion: Node = ObjectPool.get_pooled_node("explosion_effect")
	if explosion:
		explosion.global_position = global_position
		if explosion.has_method(&"init"):
			explosion.init(data.explosion_radius)
		if explosion.has_method(&"_play"):
			explosion._play()
	else:
		# Fallback: instantiate directly
		var explosion_path := "res://scenes/effects/Explosion.tscn"
		if ResourceLoader.exists(explosion_path):
			var explosion_scene: PackedScene = load(explosion_path)
			var expl := explosion_scene.instantiate()
			expl.global_position = global_position
			if expl.has_method(&"init"):
				expl.init(data.explosion_radius)
			get_tree().root.add_child(expl)

	# Spawn distortion shockwave quad
	_spawn_explosion_distortion()

	# Notify post-process effects
	var radius := data.explosion_radius if data else 2.0
	EventBus.explosion_triggered.emit(global_position, radius)


var _distortion_shader: Shader = preload("res://assets/shaders/explosion_distortion.gdshader")

func _spawn_explosion_distortion() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _distortion_shader
	mat.set_shader_parameter(&"distortion_strength", 0.08)
	mat.set_shader_parameter(&"lifetime_ratio", 0.0)
	mat.set_shader_parameter(&"radius", data.explosion_radius if data else 2.0)

	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	mesh_inst.global_position = global_position + Vector3(0, 0.5, 0)

	get_tree().root.add_child(mesh_inst)

	# Animate lifetime_ratio 0 → 1 over 0.4s, then free
	var tw := get_tree().create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"lifetime_ratio", v), 0.0, 1.0, 0.4)
	tw.tween_callback(mesh_inst.queue_free)


func _apply_visuals() -> void:
	var color := player_color
	if data:
		color = data.trail_color

	if light:
		light.light_color = color
		light.light_energy = 1.5

	if trail and trail.process_material is ShaderMaterial:
		var trail_mat := trail.process_material as ShaderMaterial
		trail_mat.set_shader_parameter(&"trail_color", Color(color.r, color.g, color.b, 0.8))
	elif trail and trail.process_material is ParticleProcessMaterial:
		(trail.process_material as ParticleProcessMaterial).color = color

	if mesh and mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.emission = color
		mat.emission_enabled = true


func _destroy() -> void:
	set_physics_process(false)
	# Let trail particles finish before removing
	if trail:
		trail.emitting = false
	if mesh:
		mesh.visible = false
	if collision:
		collision.set_deferred(&"disabled", true)
	if detection:
		detection.set_deferred(&"monitoring", false)
	# Short delay for trail fade, then release to pool or free
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(_release_or_free)


func _release_or_free() -> void:
	if not _pool_name.is_empty():
		ObjectPool.release(self)
	else:
		queue_free()
