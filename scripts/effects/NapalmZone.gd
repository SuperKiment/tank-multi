class_name NapalmZone
extends Area3D

## Persistent fire zone. Deals tick damage to any tank inside over its duration.

const DURATION: float = 4.0
const TICK_INTERVAL: float = 0.3

var radius: float = 3.0
var damage_per_tick: float = 5.0
var owner_player_id: int = -1

var _elapsed: float = 0.0
var _tick_timer: float = 0.0

@onready var collision_shape: CollisionShape3D = $CollisionShape
@onready var fire_mesh: MeshInstance3D = $FireMesh


func init(p_radius: float, p_dps: float, p_owner_id: int) -> void:
	radius = p_radius
	damage_per_tick = p_dps * TICK_INTERVAL
	owner_player_id = p_owner_id


func _ready() -> void:
	# Scale collision and visual to radius
	if collision_shape and collision_shape.shape is CylinderShape3D:
		(collision_shape.shape as CylinderShape3D).radius = radius
	if fire_mesh:
		fire_mesh.scale = Vector3(radius, 1.0, radius)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		_fade_and_destroy()
		return

	_tick_timer += delta
	if _tick_timer >= TICK_INTERVAL:
		_tick_timer -= TICK_INTERVAL
		_deal_tick_damage()

	# Fade intensity over time
	var remaining_ratio := 1.0 - (_elapsed / DURATION)
	if fire_mesh and fire_mesh.get_surface_override_material(0):
		fire_mesh.get_surface_override_material(0).set_shader_parameter(&"intensity", remaining_ratio)


func _deal_tick_damage() -> void:
	for body in get_overlapping_bodies():
		if body is Tank:
			var tank := body as Tank
			if tank.player_id == owner_player_id:
				continue
			tank.take_damage(damage_per_tick)


func _on_body_entered(_body: Node3D) -> void:
	pass


func _on_body_exited(_body: Node3D) -> void:
	pass


func _fade_and_destroy() -> void:
	set_process(false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5) if has_method("modulate") else null
	tw.tween_interval(0.5)
	tw.tween_callback(queue_free)
