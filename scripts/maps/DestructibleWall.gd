class_name DestructibleWall
extends StaticBody3D

## A wall that can be destroyed by projectile impacts.
## Spawns rubble debris on destruction and emits EventBus.wall_destroyed.

@export var max_hp: int = 3
@export var rubble_count: int = 4

var _current_hp: int

@onready var wall_mesh: MeshInstance3D = $WallMesh
@onready var crack_overlay: MeshInstance3D = $CrackOverlay
@onready var collision_shape: CollisionShape3D = $CollisionShape


func _ready() -> void:
	_current_hp = max_hp
	add_to_group(&"destructible_wall")
	set_meta(&"hp", _current_hp)
	if crack_overlay:
		crack_overlay.visible = false


func take_damage(amount: int) -> void:
	_current_hp -= amount
	set_meta(&"hp", _current_hp)

	if _current_hp <= 0:
		_destroy()
	else:
		_show_cracks()


func _show_cracks() -> void:
	# Show crack overlay at half HP
	if crack_overlay and _current_hp <= max_hp / 2:
		crack_overlay.visible = true

	# Darken wall per hit
	if wall_mesh and wall_mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := wall_mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.albedo_color = mat.albedo_color.darkened(0.15)

	# Shrink slightly
	var ratio := float(_current_hp) / float(max_hp)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1, ratio, 1), 0.15)


func _destroy() -> void:
	_spawn_rubble()

	# Disable instead of freeing — allows round reset
	visible = false
	collision_layer = 0
	if collision_shape:
		collision_shape.set_deferred(&"disabled", true)

	EventBus.wall_destroyed.emit(global_position)


func _spawn_rubble() -> void:
	var wall_size := Vector3(1.0, 1.0, 1.0)
	if collision_shape and collision_shape.shape is BoxShape3D:
		wall_size = (collision_shape.shape as BoxShape3D).size

	var rubble_size := wall_size / 3.0

	for i in rubble_count:
		var rb := RigidBody3D.new()
		rb.mass = 2.0
		rb.gravity_scale = 1.5

		var rb_col := CollisionShape3D.new()
		var rb_shape := BoxShape3D.new()
		rb_shape.size = rubble_size
		rb_col.shape = rb_shape
		rb.add_child(rb_col)

		var rb_mesh := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = rubble_size
		rb_mesh.mesh = box_mesh

		# Copy wall color if available
		if wall_mesh and wall_mesh.get_surface_override_material(0) is StandardMaterial3D:
			var src_mat := wall_mesh.get_surface_override_material(0) as StandardMaterial3D
			var rub_mat := StandardMaterial3D.new()
			rub_mat.albedo_color = src_mat.albedo_color.darkened(0.2)
			rb_mesh.material_override = rub_mat

		rb.add_child(rb_mesh)

		# Place at wall center with slight random offset
		get_tree().root.add_child(rb)
		rb.global_position = global_position + Vector3(
			randf_range(-wall_size.x * 0.3, wall_size.x * 0.3),
			randf_range(0.0, wall_size.y * 0.5),
			randf_range(-wall_size.z * 0.3, wall_size.z * 0.3)
		)

		# Random impulse outward + upward
		var impulse := Vector3(
			randf_range(-3.0, 3.0),
			randf_range(2.0, 5.0),
			randf_range(-3.0, 3.0)
		)
		rb.apply_impulse(impulse)

		# Auto-free after 4 seconds
		var timer := Timer.new()
		timer.wait_time = 4.0
		timer.one_shot = true
		timer.autostart = true
		timer.timeout.connect(rb.queue_free)
		rb.add_child(timer)


func reset() -> void:
	_current_hp = max_hp
	set_meta(&"hp", _current_hp)
	visible = true
	collision_layer = 1
	scale = Vector3.ONE
	if collision_shape:
		collision_shape.set_deferred(&"disabled", false)
	if crack_overlay:
		crack_overlay.visible = false
	# Restore wall color
	if wall_mesh and wall_mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := wall_mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.albedo_color = Color(0.6, 0.55, 0.45, 1.0)
