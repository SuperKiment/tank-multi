class_name VolcanoMap
extends BaseMap

## Volcanic arena with permanent lava zones and periodic eruptions.
## Random timer (30-60s) between eruptions, 3 max per round.
## Each eruption: 2 new rock obstacles, destroy 1 existing, GPUParticles3D burst.

const ERUPTION_MAX: int = 3
const LAVA_DPS: float = 5.0
const LAVA_TICK_INTERVAL: float = 0.25

var _eruption_obstacles: Array[StaticBody3D] = []
var _eruption_timer: float = 0.0
var _eruptions_done: int = 0
var _lava_tick_timer: float = 0.0
var _lava_zones: Array[Area3D] = []


func _setup() -> void:
	for child in $LavaZones.get_children():
		if child is Area3D:
			_lava_zones.append(child)


func _on_round_start() -> void:
	_eruptions_done = 0
	_eruption_timer = randf_range(30.0, 60.0)
	_lava_tick_timer = 0.0
	for obs in _eruption_obstacles:
		if is_instance_valid(obs):
			obs.queue_free()
	_eruption_obstacles.clear()


func _on_round_tick(delta: float) -> void:
	# Lava damage tick
	_lava_tick_timer += delta
	if _lava_tick_timer >= LAVA_TICK_INTERVAL:
		_lava_tick_timer -= LAVA_TICK_INTERVAL
		_tick_lava_damage()

	# Eruption timer
	if _eruptions_done < ERUPTION_MAX:
		_eruption_timer -= delta
		if _eruption_timer <= 0.0:
			_trigger_eruption()
			_eruptions_done += 1
			_eruption_timer = randf_range(30.0, 60.0)


func _tick_lava_damage() -> void:
	for zone in _lava_zones:
		if not is_instance_valid(zone):
			continue
		for body in zone.get_overlapping_bodies():
			if body is Tank:
				(body as Tank).take_damage(LAVA_DPS * LAVA_TICK_INTERVAL)


func _trigger_eruption() -> void:
	emit_map_event(&"eruption", {index = _eruptions_done})

	# Destroy 1 existing obstacle
	if not _eruption_obstacles.is_empty():
		var idx := randi() % _eruption_obstacles.size()
		var obs := _eruption_obstacles[idx]
		_eruption_obstacles.remove_at(idx)
		if is_instance_valid(obs):
			_spawn_explosion_particles(obs.global_position)
			obs.queue_free()

	# Spawn 2 new rock obstacles
	for i in 2:
		_spawn_eruption_rock(_random_arena_pos())

	_eruption_flash()


func _spawn_eruption_rock(pos: Vector3) -> void:
	var rock := StaticBody3D.new()
	rock.collision_layer = 1

	var height := randf_range(1.5, 3.0)
	var width := randf_range(1.5, 2.5)

	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, width)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = height * 0.5
	rock.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	mesh_inst.mesh = box
	mesh_inst.position.y = height * 0.5

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.15, 0.1, 1)
	mat.roughness = 0.9
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.2, 0.0, 1)
	mat.emission_energy_multiplier = 0.5
	mesh_inst.material_override = mat
	rock.add_child(mesh_inst)

	rock.global_position = pos
	get_tree().root.call_deferred(&"add_child", rock)
	_eruption_obstacles.append(rock)


func _spawn_explosion_particles(pos: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.global_position = pos + Vector3(0, 1, 0)
	particles.emitting = true
	particles.one_shot = true
	particles.amount = 24
	particles.lifetime = 0.8
	particles.explosiveness = 1.0

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 60.0
	mat.initial_velocity_min = 6.0
	mat.initial_velocity_max = 12.0
	mat.gravity = Vector3(0, -10, 0)
	mat.color = Color(1, 0.4, 0, 1)
	particles.process_material = mat

	var mesh := SphereMesh.new()
	mesh.radius = 0.15
	mesh.height = 0.3
	particles.draw_pass_1 = mesh

	get_tree().root.add_child(particles)
	var tw := particles.create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(particles.queue_free)


func _eruption_flash() -> void:
	var flash := OmniLight3D.new()
	flash.global_position = Vector3(0, 10, 0)
	flash.light_color = Color(1, 0.4, 0, 1)
	flash.light_energy = 8.0
	flash.omni_range = 40.0
	get_tree().root.add_child(flash)

	var tw := flash.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 1.5).set_ease(Tween.EASE_OUT)
	tw.tween_callback(flash.queue_free)


func _random_arena_pos() -> Vector3:
	return Vector3(randf_range(-15, 15), 0.0, randf_range(-15, 15))
