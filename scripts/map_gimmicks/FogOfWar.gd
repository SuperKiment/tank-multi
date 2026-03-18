class_name FogOfWar
extends Node

## Per-player visibility masking. Each player only sees within a radius
## around their tank. Implemented via per-camera light culling:
## - All map meshes are on visual layer 1
## - Each player camera sees layers 1 + their private layer (2-5)
## - A SpotLight3D follows each tank on their private layer, illuminating
##   the terrain and objects in range
##
## Alternatively, when using split-screen SubViewports, this attaches
## a fog shader to each viewport's environment.

@export var vision_radius: float = 15.0
@export var fog_color: Color = Color(0.05, 0.05, 0.1, 1)
@export var fog_density: float = 0.85

## Tracked per-player spotlights
var _player_lights: Dictionary = {}  # player_id -> OmniLight3D

## Fog overlay per viewport (split-screen)
var _fog_overlays: Dictionary = {}  # player_id -> ColorRect


func _ready() -> void:
	# Wait one frame for tanks to be ready
	await get_tree().process_frame
	_setup_fog()


func _process(_delta: float) -> void:
	_update_light_positions()


func _setup_fog() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id < 0:
			continue
		_create_player_light(tank)


func _create_player_light(tank: Tank) -> void:
	var light := OmniLight3D.new()
	light.name = "FogLight_%d" % tank.player_id
	light.omni_range = vision_radius
	light.omni_attenuation = 1.5
	light.light_energy = 1.2
	light.light_color = Color.WHITE
	light.shadow_enabled = true
	# Each player light on its own layer (layers 2-5 for players 0-3)
	light.light_cull_mask = 1 << (tank.player_id + 1)

	light.global_position = tank.global_position + Vector3(0, 8, 0)
	get_tree().root.add_child(light)
	_player_lights[tank.player_id] = light


func _update_light_positions() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id < 0:
			continue
		if _player_lights.has(tank.player_id):
			var light: OmniLight3D = _player_lights[tank.player_id]
			if is_instance_valid(light):
				light.global_position = tank.global_position + Vector3(0, 8, 0)
		else:
			_create_player_light(tank)


## Call to attach a fog overlay to a SubViewport (split-screen).
## The overlay darkens everything except near the player's tank.
func attach_to_viewport(viewport: SubViewport, player_id: int) -> void:
	var overlay := ColorRect.new()
	overlay.name = "FogOverlay_%d" % player_id
	overlay.color = fog_color
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.anchors_preset = Control.PRESET_FULL_RECT
	overlay.material = _create_fog_material()
	viewport.add_child(overlay)
	_fog_overlays[player_id] = overlay


func _create_fog_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

uniform vec2 player_screen_pos = vec2(0.5, 0.5);
uniform float radius = 0.3;
uniform float density = 0.85;
uniform vec4 fog_color : source_color = vec4(0.05, 0.05, 0.1, 1.0);

void fragment() {
	float dist = distance(UV, player_screen_pos);
	float fog = smoothstep(radius * 0.6, radius, dist) * density;
	COLOR = vec4(fog_color.rgb, fog);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("radius", 0.3)
	mat.set_shader_parameter("density", fog_density)
	mat.set_shader_parameter("fog_color", fog_color)
	return mat


## Update the screen-space position of the player for their fog overlay.
## Called externally by the camera/split-screen manager each frame.
func update_player_screen_pos(player_id: int, screen_pos: Vector2) -> void:
	if not _fog_overlays.has(player_id):
		return
	var overlay: ColorRect = _fog_overlays[player_id]
	if overlay and overlay.material is ShaderMaterial:
		(overlay.material as ShaderMaterial).set_shader_parameter("player_screen_pos", screen_pos)


func _exit_tree() -> void:
	for light in _player_lights.values():
		if is_instance_valid(light):
			light.queue_free()
	_player_lights.clear()
	for overlay in _fog_overlays.values():
		if is_instance_valid(overlay):
			overlay.queue_free()
	_fog_overlays.clear()
