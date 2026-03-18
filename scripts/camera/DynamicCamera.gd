class_name DynamicCamera
extends Node3D

## Dynamic top-down camera that frames all living tanks.
## Smoothly tracks bounding box center and adjusts orthogonal size.
## Camera always looks straight down — rotation is set in the .tscn.

@export var base_size: float = 20.0
@export var min_size: float = 12.0
@export var max_size: float = 35.0
@export var position_smooth: float = 3.0
@export var zoom_smooth: float = 2.0

@onready var camera: Camera3D = $ShakeOffset/Camera3D
@onready var shake_offset: Node3D = $ShakeOffset

const LOW_FPS_THRESHOLD: float = 45.0
var _fps_check_timer: float = 0.0
var _effects_disabled: bool = false


func _ready() -> void:
	camera.make_current()
	# Force look straight down once global transform is valid
	call_deferred(&"_force_look_down")


func _force_look_down() -> void:
	var below := Vector3(camera.global_position.x, 0.0, camera.global_position.z)
	camera.look_at(below, Vector3.FORWARD)


func _process(delta: float) -> void:
	var tanks := get_tree().get_nodes_in_group(&"tanks")

	# Filter to alive tanks
	var alive: Array[Node3D] = []
	for t in tanks:
		if t is Node3D and t.is_inside_tree() and t.visible:
			alive.append(t as Node3D)

	var center := Vector3.ZERO
	var target_size := base_size

	if not alive.is_empty():
		# Compute bounding box of all alive tank positions
		var min_pos := Vector3(INF, 0.0, INF)
		var max_pos := Vector3(-INF, 0.0, -INF)
		for t in alive:
			var p := t.global_position
			min_pos.x = minf(min_pos.x, p.x)
			min_pos.z = minf(min_pos.z, p.z)
			max_pos.x = maxf(max_pos.x, p.x)
			max_pos.z = maxf(max_pos.z, p.z)

		center = Vector3(
			(min_pos.x + max_pos.x) * 0.5,
			0.0,
			(min_pos.z + max_pos.z) * 0.5
		)

		var bbox_width := max_pos.x - min_pos.x
		var bbox_depth := max_pos.z - min_pos.z
		target_size = clampf(maxf(bbox_width, bbox_depth) * 1.3, min_size, max_size)

	# Smooth position (fixed Y height of 25)
	var target_pos := Vector3(center.x, 25.0, center.z)
	global_position = global_position.lerp(target_pos, position_smooth * delta)

	# Smooth zoom
	camera.size = lerpf(camera.size, target_size, zoom_smooth * delta)

	# Always look straight down from current position (not at center)
	var below := Vector3(global_position.x, 0.0, global_position.z)
	if camera.global_position.distance_to(below) > 0.1:
		camera.look_at(below, Vector3.FORWARD)

	# Periodic FPS check — disable expensive effects when below threshold
	_fps_check_timer -= delta
	if _fps_check_timer <= 0.0:
		_fps_check_timer = 1.0
		_check_fps_quality()


func _check_fps_quality() -> void:
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	if fps < LOW_FPS_THRESHOLD and not _effects_disabled:
		_effects_disabled = true
		# Disable ChromaticAberration
		for node in get_tree().root.get_children():
			if node is CanvasLayer and node.has_node("ColorRect"):
				var rect := node.get_node("ColorRect")
				if rect is ColorRect and rect.material is ShaderMaterial:
					var mat := rect.material as ShaderMaterial
					if mat.shader and mat.has_method(&"set_shader_parameter"):
						mat.set_shader_parameter(&"intensity", 0.0)
				node.visible = false
		# Force CameraShake intensity to 0
		if shake_offset is CameraShake:
			(shake_offset as CameraShake)._intensity = 0.0
	elif fps >= LOW_FPS_THRESHOLD + 5.0 and _effects_disabled:
		# Re-enable with hysteresis (must reach 50 FPS to re-enable)
		_effects_disabled = false
		for node in get_tree().root.get_children():
			if node is CanvasLayer and node.has_node("ColorRect"):
				node.visible = true

