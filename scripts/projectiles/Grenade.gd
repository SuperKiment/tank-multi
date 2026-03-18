class_name Grenade
extends Projectile

## Parabolic arc trajectory with a fixed fuse timer. Always explodes in AOE.

const FUSE_TIME: float = 2.5

var _fuse_elapsed: float = 0.0


func _ready() -> void:
	super()
	# Override lifetime to fuse
	_lifetime_remaining = FUSE_TIME
	_arc_origin_y = global_position.y
	if data:
		_arc_total_time = FUSE_TIME


func _physics_process(delta: float) -> void:
	if not data:
		queue_free()
		return

	_fuse_elapsed += delta
	if _fuse_elapsed >= FUSE_TIME:
		_explode()
		return

	_move_grenade_arc(delta)


func _move_grenade_arc(delta: float) -> void:
	var t := _fuse_elapsed / FUSE_TIME
	var arc_height_val := data.arc_height if data.arc_height > 0.0 else 4.0
	var arc_y := 4.0 * arc_height_val * t * (1.0 - t)

	velocity = _direction * data.speed
	velocity.y = 0.0

	var collision_info := move_and_collide(velocity * delta)
	if collision_info:
		# Bounce off walls but keep going until fuse expires
		var collider := collision_info.get_collider()
		if collider is Tank and (collider as Tank).player_id != owner_player_id:
			_explode()
			return
		_direction = _direction.bounce(collision_info.get_normal()).normalized()

	global_position.y = _arc_origin_y + arc_y


func _explode() -> void:
	var final_damage := data.damage * damage_multiplier
	_spawn_explosion()
	if data.explosion_radius > 0.0:
		_apply_area_damage(final_damage)
	_destroy()


## Disable default _impact — grenade only explodes via fuse or direct tank hit.
func _on_body_entered(body: Node3D) -> void:
	pass
