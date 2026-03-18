class_name NapalmBullet
extends Projectile

## On impact, spawns a NapalmZone (persistent fire area) instead of a
## standard explosion.

const NAPALM_ZONE_PATH := "res://scenes/effects/NapalmZone.tscn"


func _impact(target: Node3D) -> void:
	var final_damage := data.damage * damage_multiplier

	# Direct hit damage
	if target is Tank:
		(target as Tank).take_damage(final_damage)
		hit.emit(target, data)

	_spawn_napalm_zone()
	_destroy()


func _spawn_napalm_zone() -> void:
	if not ResourceLoader.exists(NAPALM_ZONE_PATH):
		push_warning("NapalmBullet: NapalmZone.tscn not found")
		return

	var scene: PackedScene = load(NAPALM_ZONE_PATH)
	var zone := scene.instantiate()
	zone.global_position = global_position
	zone.global_position.y = 0.05 # Flat on ground
	if zone.has_method(&"init"):
		zone.init(
			data.explosion_radius if data else 3.0,
			data.damage * damage_multiplier * 0.15, # DPS = 15% of base per tick
			owner_player_id,
		)
	get_tree().root.add_child(zone)


## No standard explosion — napalm zone replaces it.
func _spawn_explosion() -> void:
	pass
