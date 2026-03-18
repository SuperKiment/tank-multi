class_name RimshotBullet
extends Projectile

## Overrides wall collision: reflect direction via surface normal, decrement
## bounce_count. Destroys on 0 bounces remaining or on tank hit.
## Also reflects off ReflectorDisk nodes (infinite bounces on reflectors).


func _handle_collision(collision_info: KinematicCollision3D) -> void:
	var collider := collision_info.get_collider()

	# Skip owner
	if collider is Tank and (collider as Tank).player_id == owner_player_id:
		return

	# Always impact tanks directly
	if collider is Tank:
		_impact(collider)
		return

	# ReflectorDisk — always reflect, no bounce cost
	if collider.is_in_group(&"reflectors"):
		var reflect_normal: Vector3 = collider.get_meta(&"reflect_normal", collision_info.get_normal())
		_direction = _direction.bounce(reflect_normal).normalized()
		global_position += reflect_normal * 0.05
		return

	# Wall bounce
	if _bounces_remaining > 0:
		_bounces_remaining -= 1
		var normal := collision_info.get_normal()
		_direction = _direction.bounce(normal).normalized()
		global_position += normal * 0.05
	else:
		_impact(collider)
