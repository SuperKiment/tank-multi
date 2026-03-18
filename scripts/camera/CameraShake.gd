class_name CameraShake
extends Node3D

## Camera shake effect node. Sits as child of DynamicCamera.
## Applies random offset with exponential decay.

var _intensity: float = 0.0
var _remaining: float = 0.0
var _decay_rate: float = 5.0


func _ready() -> void:
	EventBus.explosion_triggered.connect(_on_explosion)


func _process(delta: float) -> void:
	if _intensity < 0.01:
		position = Vector3.ZERO
		return

	# Exponential decay
	_intensity *= exp(-_decay_rate * delta)
	_remaining -= delta

	if _remaining <= 0.0 or _intensity < 0.01:
		_intensity = 0.0
		position = Vector3.ZERO
		return

	# Random offset on X and Z
	position = Vector3(
		randf_range(-_intensity, _intensity),
		0.0,
		randf_range(-_intensity, _intensity)
	)


func shake(intensity: float, duration: float) -> void:
	# Take the stronger of current or new intensity
	_intensity = maxf(_intensity, intensity)
	_remaining = maxf(_remaining, duration)


func _on_explosion(p_position: Vector3, radius: float) -> void:
	if radius > 0.0:
		shake(radius * 0.1, 0.3)
