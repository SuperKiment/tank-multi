class_name TankExplosion
extends Node3D

## Death explosion for tanks. Larger and longer than projectile explosions.
## GPUParticles3D one_shot + OmniLight3D fade. Auto-frees after 1.5s.

@onready var particles: GPUParticles3D = $Particles
@onready var light: OmniLight3D = $Light


func _ready() -> void:
	if particles:
		particles.emitting = true

	if light:
		light.light_energy = 6.0

	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_callback(queue_free)
