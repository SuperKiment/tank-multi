class_name SpaceMap
extends BaseMap

## Space arena — reduced gravity, edge wrapping, destructible asteroids.

const GRAVITY_SCALE: float = 0.2
const ARENA_HALF: float = 20.0

var _asteroids: Array[Node3D] = []
var _low_gravity: bool = false


func _setup() -> void:
	EventBus.round_ended.connect(_on_round_end_signal)


func _on_round_start() -> void:
	_low_gravity = true


func _on_round_end_signal(_round_number: int) -> void:
	_low_gravity = false


func _physics_process(_delta: float) -> void:
	_wrap_positions()
	_apply_low_gravity()


## Override to no-op — all logic runs in _physics_process instead.
func _on_round_tick(_delta: float) -> void:
	pass


func _apply_low_gravity() -> void:
	if not _low_gravity:
		return
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.velocity.y < 0:
			tank.velocity.y *= GRAVITY_SCALE


func _wrap_positions() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		var pos := tank.global_position
		if pos.x > ARENA_HALF:
			tank.global_position.x = -ARENA_HALF
		elif pos.x < -ARENA_HALF:
			tank.global_position.x = ARENA_HALF
		if pos.z > ARENA_HALF:
			tank.global_position.z = -ARENA_HALF
		elif pos.z < -ARENA_HALF:
			tank.global_position.z = ARENA_HALF

	for proj in get_tree().get_nodes_in_group(&"projectiles"):
		if proj is Node3D:
			var p := proj as Node3D
			if p.global_position.x > ARENA_HALF:
				p.global_position.x = -ARENA_HALF
			elif p.global_position.x < -ARENA_HALF:
				p.global_position.x = ARENA_HALF
			if p.global_position.z > ARENA_HALF:
				p.global_position.z = -ARENA_HALF
			elif p.global_position.z < -ARENA_HALF:
				p.global_position.z = ARENA_HALF


# =========================================================================
# Asteroid management
# =========================================================================

func register_asteroid(asteroid: Node3D) -> void:
	_asteroids.append(asteroid)


func damage_asteroid(asteroid: Node3D) -> void:
	if not asteroid.has_meta(&"hp"):
		asteroid.set_meta(&"hp", 2)

	var hp: int = asteroid.get_meta(&"hp") - 1
	asteroid.set_meta(&"hp", hp)

	if hp <= 0:
		_destroy_asteroid(asteroid)
	else:
		_crack_asteroid(asteroid)


func _crack_asteroid(asteroid: Node3D) -> void:
	var tw := asteroid.create_tween()
	tw.tween_property(asteroid, "scale", asteroid.scale * 0.85, 0.1)
	for child in asteroid.get_children():
		if child is MeshInstance3D:
			var mat := (child as MeshInstance3D).material_override
			if mat is StandardMaterial3D:
				(mat as StandardMaterial3D).emission_energy_multiplier *= 0.5


func _destroy_asteroid(asteroid: Node3D) -> void:
	_asteroids.erase(asteroid)

	# GPUParticles3D debris burst
	var particles := GPUParticles3D.new()
	particles.global_position = asteroid.global_position
	particles.emitting = true
	particles.one_shot = true
	particles.amount = 16
	particles.lifetime = 0.6
	particles.explosiveness = 1.0

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 90.0
	mat.initial_velocity_min = 4.0
	mat.initial_velocity_max = 8.0
	mat.gravity = Vector3(0, -2, 0)
	mat.color = Color(0.8, 0.8, 0.9, 1)
	particles.process_material = mat

	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	particles.draw_pass_1 = mesh

	get_tree().root.add_child(particles)
	var tw := particles.create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(particles.queue_free)

	asteroid.queue_free()

	if navmesh_source:
		navmesh_source.bake_navigation_mesh()
