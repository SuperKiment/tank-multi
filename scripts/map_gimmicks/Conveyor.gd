class_name Conveyor
extends Area3D

## Area3D that pushes tanks and projectiles along a constant direction.
## Place as child of a map. Set direction via the exported vector or
## by rotating the node (default pushes along local -Z).

@export var force_strength: float = 6.0
@export var force_direction: Vector3 = Vector3.ZERO  ## World-space; if zero, uses local -Z

var _active_bodies: Array[CharacterBody3D] = []
var _world_direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if force_direction.length() > 0.01:
		_world_direction = force_direction.normalized()
	else:
		_world_direction = (-global_transform.basis.z).normalized()

	# Visual: animate conveyor arrows if a MeshInstance3D child exists
	_setup_visual()


func _physics_process(delta: float) -> void:
	var push := _world_direction * force_strength
	for body in _active_bodies:
		if not is_instance_valid(body):
			continue
		body.velocity += push * delta


func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		_active_bodies.append(body as CharacterBody3D)


func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		_active_bodies.erase(body as CharacterBody3D)


func _setup_visual() -> void:
	var mesh_node := get_node_or_null("Mesh") as MeshInstance3D
	if not mesh_node:
		return
	# Scroll UV to show conveyor motion
	var mat := mesh_node.get_surface_override_material(0)
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).uv1_offset = Vector3.ZERO
		var tw := create_tween().set_loops()
		tw.tween_property(mat, "uv1_offset:y", -1.0, 1.0 / maxf(force_strength, 0.1))
		tw.tween_property(mat, "uv1_offset:y", 0.0, 0.0)
