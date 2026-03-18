extends Node

## Manages slow-motion effects by adjusting Engine.time_scale.

var _tween: Tween


func slow_motion(duration: float, time_scale: float = 0.2) -> void:
	if _tween and _tween.is_running():
		_tween.kill()

	Engine.time_scale = time_scale

	# Use a real-time tween (compensated speed) to restore after duration
	_tween = create_tween()
	_tween.set_speed_scale(1.0 / time_scale)  # Compensate for slowed time
	_tween.tween_interval(duration)
	_tween.tween_callback(_restore)


func _restore() -> void:
	Engine.time_scale = 1.0
