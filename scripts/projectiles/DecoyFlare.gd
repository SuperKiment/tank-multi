class_name DecoyFlare
extends Projectile

## Moves slowly in a straight line. Emits decoy_spawned on EventBus so that
## HomingMissile instances can redirect toward it instead of real tanks.

const DECOY_SPEED_FACTOR: float = 0.25


func _ready() -> void:
	super()
	# Override speed to slow crawl
	if data:
		data = data.duplicate()
		data.speed *= DECOY_SPEED_FACTOR

	add_to_group(&"decoys")
	EventBus.decoy_spawned.emit(self)


func _apply_visuals() -> void:
	super()
	# Bright flare — attract attention
	if light:
		light.light_color = Color(1, 0.9, 0.3, 1)
		light.light_energy = 4.0
		light.omni_range = 6.0
	if trail:
		trail.amount = 35
		trail.lifetime = 0.8
		if trail.process_material is ParticleProcessMaterial:
			var mat := trail.process_material as ParticleProcessMaterial
			mat.color = Color(1, 0.85, 0.2, 0.9)
			mat.scale_min = 0.15
			mat.scale_max = 0.4


func _destroy() -> void:
	remove_from_group(&"decoys")
	EventBus.decoy_destroyed.emit(self)
	super()


## Decoys don't deal damage.
func _impact(_target: Node3D) -> void:
	_destroy()
