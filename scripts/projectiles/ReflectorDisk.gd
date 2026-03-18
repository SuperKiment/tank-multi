class_name ReflectorDisk
extends Projectile

## On impact, stops and becomes a temporary StaticBody3D reflector surface.
## Projectiles that collide with it get their direction reflected.
## Lasts for data.lifetime seconds after placement.

const REFLECTOR_LIFETIME: float = 8.0

var _placed: bool = false
var _reflector_body: StaticBody3D = null
var _reflector_timer: float = 0.0
var _reflect_normal: Vector3 = Vector3.UP


func _handle_collision(collision_info: KinematicCollision3D) -> void:
	var collider := collision_info.get_collider()

	if collider is Tank and (collider as Tank).player_id == owner_player_id:
		return

	if collider is Tank:
		_impact(collider)
		return

	# Place reflector at wall impact point
	_reflect_normal = collision_info.get_normal()
	_place_reflector(collision_info.get_position())


func _place_reflector(pos: Vector3) -> void:
	_placed = true
	set_physics_process(false)
	velocity = Vector3.ZERO

	# Disable projectile collision, keep the node alive
	if collision:
		collision.set_deferred(&"disabled", true)
	if detection:
		detection.set_deferred(&"monitoring", false)
	if trail:
		trail.emitting = false

	# Create a StaticBody3D child as the reflector surface
	_reflector_body = StaticBody3D.new()
	_reflector_body.collision_layer = 8  # Reflector layer
	_reflector_body.collision_mask = 0
	_reflector_body.add_to_group(&"reflectors")
	_reflector_body.set_meta(&"reflect_normal", _reflect_normal)
	_reflector_body.set_meta(&"owner_player_id", owner_player_id)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.6, 0.1)
	shape.shape = box
	_reflector_body.add_child(shape)

	add_child(_reflector_body)
	_reflector_body.global_position = pos
	# Orient the reflector to face along the normal
	if _reflect_normal.length() > 0.01:
		_reflector_body.look_at(pos + _reflect_normal, Vector3.UP)

	# Visual: flatten mesh into disk shape
	if mesh:
		mesh.visible = true
		mesh.scale = Vector3(1.0, 0.6, 0.1)
		mesh.global_position = pos

	# Start decay timer
	_reflector_timer = REFLECTOR_LIFETIME
	set_process(true)


func _process(delta: float) -> void:
	if not _placed:
		return

	_reflector_timer -= delta

	# Blink when about to expire
	if _reflector_timer < 2.0 and mesh:
		mesh.visible = fmod(_reflector_timer, 0.3) > 0.15

	if _reflector_timer <= 0.0:
		_destroy()


## Reflectors don't take damage and don't deal it on placement.
func _on_body_entered(_body: Node3D) -> void:
	pass
