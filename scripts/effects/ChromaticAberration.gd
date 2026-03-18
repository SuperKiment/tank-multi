extends CanvasLayer

## Chromatic aberration post-process effect.
## Triggers on large explosions via EventBus.explosion_triggered.

@onready var color_rect: ColorRect = $ColorRect
var _tween: Tween


func _ready() -> void:
	EventBus.explosion_triggered.connect(_on_explosion)


func _on_explosion(position: Vector3, radius: float) -> void:
	if radius <= 3.0:
		return

	# Scale intensity by explosion size
	var strength := clampf(radius / 5.0, 0.5, 1.2)

	if _tween and _tween.is_running():
		_tween.kill()

	var mat := color_rect.material as ShaderMaterial
	_tween = create_tween()
	_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"intensity", v), 0.0, strength, 0.1)
	_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"intensity", v), strength, 0.0, 0.2)
