class_name SmokeBomb
extends Projectile

## On impact, spawns a SmokeZone — dense opaque particle cloud lasting 6s.
## Tanks inside the smoke are hidden from other players via visibility layers.

const SMOKE_ZONE_PATH := "res://scenes/effects/SmokeZone.tscn"


func _impact(target: Node3D) -> void:
	# No direct damage
	_spawn_smoke_zone()
	_destroy()


func _spawn_smoke_zone() -> void:
	if not ResourceLoader.exists(SMOKE_ZONE_PATH):
		push_warning("SmokeBomb: SmokeZone.tscn not found")
		return

	var scene: PackedScene = load(SMOKE_ZONE_PATH)
	var zone := scene.instantiate()
	zone.global_position = global_position
	zone.global_position.y = 0.0
	if zone.has_method(&"init"):
		var radius := data.explosion_radius if data and data.explosion_radius > 0.0 else 4.0
		zone.init(radius, owner_player_id)
	get_tree().root.add_child(zone)


func _spawn_explosion() -> void:
	pass
