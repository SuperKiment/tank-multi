class_name GuidedMissile
extends Projectile

## Steered by the shooter's right stick in real-time.
## Maintains constant speed, turns progressively toward input direction.

const TURN_SPEED: float = 4.0

var _owner_device_id: int = -1


func init(p_data: ProjectileData, p_owner_id: int, p_damage_mult: float = 1.0, p_color: Color = Color.WHITE) -> void:
	super(p_data, p_owner_id, p_damage_mult, p_color)


func set_owner_device(device_id: int) -> void:
	_owner_device_id = device_id


func _physics_process(delta: float) -> void:
	if not data:
		queue_free()
		return

	_lifetime_remaining -= delta
	if _lifetime_remaining <= 0.0:
		_expire()
		return

	_steer(delta)
	_move_straight(delta)


func _steer(delta: float) -> void:
	var aim := PlayerManager.get_turret_vector(_owner_device_id)
	if aim.length() <= 0.0:
		return

	# Convert 2D stick input to 3D target direction (XZ plane)
	var target_dir := Vector3(aim.x, 0.0, aim.y).normalized()
	_direction = _direction.lerp(target_dir, TURN_SPEED * delta).normalized()

	# Rotate mesh to face direction
	if _direction.length() > 0.01:
		look_at(global_position + _direction, Vector3.UP)


func _apply_visuals() -> void:
	super()
	# Thicker trail for guided missile
	if trail:
		trail.amount = 40
		trail.lifetime = 0.6
		if trail.process_material is ParticleProcessMaterial:
			var mat := trail.process_material as ParticleProcessMaterial
			mat.scale_min = 0.1
			mat.scale_max = 0.3
	if light:
		light.omni_range = 4.5
		light.light_energy = 2.5
