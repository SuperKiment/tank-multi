class_name ShrinkingZone
extends Node3D

## Battle-royale style zone. Starts at initial_radius, shrinks over time.
## Tanks outside the zone take damage_per_second continuously.
## A visible ring shows the safe zone boundary.

@export var initial_radius: float = 30.0
@export var minimum_radius: float = 3.0
@export var shrink_speed: float = 0.5  ## Units per second
@export var shrink_interval: float = 30.0  ## Seconds between shrink phases
@export var shrink_duration: float = 10.0  ## Seconds each shrink lasts
@export var damage_per_second: float = 10.0
@export var zone_center: Vector3 = Vector3.ZERO

var current_radius: float = 30.0
var _target_radius: float = 30.0
var _shrinking: bool = false
var _phase_timer: float = 0.0

## Visual ring
var _ring_mesh: MeshInstance3D = null
var _ring_material: StandardMaterial3D = null


func _ready() -> void:
	current_radius = initial_radius
	_target_radius = initial_radius
	_phase_timer = shrink_interval
	_create_visual_ring()


func _process(delta: float) -> void:
	_phase_timer -= delta

	if _shrinking:
		# Shrink toward target
		current_radius = move_toward(current_radius, _target_radius, shrink_speed * delta)
		if current_radius <= _target_radius:
			_shrinking = false
			_phase_timer = shrink_interval
	else:
		if _phase_timer <= 0.0 and current_radius > minimum_radius:
			_start_shrink_phase()

	# Update visual
	_update_ring()

	# Damage tanks outside
	_damage_outside_tanks(delta)


func _start_shrink_phase() -> void:
	_target_radius = maxf(current_radius - shrink_speed * shrink_duration, minimum_radius)
	_shrinking = true


func _damage_outside_tanks(delta: float) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		var dist := Vector3(tank.global_position.x - zone_center.x, 0, tank.global_position.z - zone_center.z).length()
		if dist > current_radius:
			var dmg := damage_per_second * delta
			# Scale damage by how far outside
			var overflow := (dist - current_radius) / maxf(current_radius, 1.0)
			dmg *= 1.0 + overflow
			tank.take_damage(dmg)


func _create_visual_ring() -> void:
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "ZoneRing"

	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.0
	torus.rings = 64
	torus.ring_segments = 8
	_ring_mesh.mesh = torus

	_ring_material = StandardMaterial3D.new()
	_ring_material.albedo_color = Color(1, 0.2, 0.1, 0.5)
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.emission_enabled = true
	_ring_material.emission = Color(1, 0.3, 0, 1)
	_ring_material.emission_energy_multiplier = 2.0
	_ring_material.no_depth_test = true
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mesh.material_override = _ring_material

	_ring_mesh.global_position = zone_center + Vector3(0, 0.1, 0)
	# Rotate to lie flat (torus is vertical by default)
	_ring_mesh.rotation.x = PI * 0.5
	add_child(_ring_mesh)


func _update_ring() -> void:
	if not _ring_mesh:
		return
	_ring_mesh.scale = Vector3(current_radius, current_radius, current_radius)
	_ring_mesh.global_position = zone_center + Vector3(0, 0.1, 0)

	# Pulse warning when shrinking
	if _shrinking and _ring_material:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		_ring_material.albedo_color.a = 0.3 + pulse * 0.5
		_ring_material.emission_energy_multiplier = 2.0 + pulse * 3.0
	elif _ring_material:
		_ring_material.albedo_color.a = 0.3
		_ring_material.emission_energy_multiplier = 1.5
