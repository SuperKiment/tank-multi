class_name EMPBullet
extends Projectile

## On impact with a tank, emits emp_hit via EventBus instead of dealing damage.
## The target Tank freezes controls for 2s with a pulsing shader effect.


func _impact(target: Node3D) -> void:
	if target is Tank:
		var victim := target as Tank
		if victim.player_id != owner_player_id:
			EventBus.emp_hit.emit(victim.player_id, owner_player_id)
			hit.emit(target, data)

	# Still spawn visual explosion if configured
	if data and data.explodes_on_impact:
		_spawn_explosion()

	_destroy()


## Disable direct damage — EMP only disrupts.
func _apply_area_damage(_base_damage: float) -> void:
	pass
