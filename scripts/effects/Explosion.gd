class_name Explosion
extends Node3D

## Visual/audio explosion effect. Auto-frees after particles finish.

@onready var particles: GPUParticles3D = $Particles
@onready var light: OmniLight3D = $Light

var radius: float = 2.0


func init(p_radius: float) -> void:
	radius = p_radius


func _ready() -> void:
	_play()


## Called on first spawn and on pool reactivation.
func _play() -> void:
	if particles:
		var mat := particles.process_material as ParticleProcessMaterial
		if mat:
			mat.emission_sphere_radius = radius * 0.5
		particles.emitting = true

	if light:
		light.omni_range = radius * 1.5
		light.light_energy = 4.0

	# Fade light then release to pool or free
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.0)
	tw.tween_callback(_release_or_free)


func _release_or_free() -> void:
	if ObjectPool.is_pooled(self):
		ObjectPool.release(self)
	else:
		queue_free()
