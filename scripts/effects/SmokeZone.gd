class_name SmokeZone
extends Area3D

## Dense smoke cloud. Tanks inside are hidden from other players by
## toggling their visibility layer. Lasts 6 seconds.

const DURATION: float = 6.0
const HIDDEN_LAYER_BIT: int = 9  # Layer 10 (0-indexed bit 9) = hidden in smoke

var radius: float = 4.0
var owner_player_id: int = -1
var _elapsed: float = 0.0
var _hidden_tanks: Array[Tank] = []

@onready var collision_shape: CollisionShape3D = $CollisionShape
@onready var smoke_particles: GPUParticles3D = $SmokeParticles


func init(p_radius: float, p_owner_id: int) -> void:
	radius = p_radius
	owner_player_id = p_owner_id


func _ready() -> void:
	if collision_shape and collision_shape.shape is CylinderShape3D:
		(collision_shape.shape as CylinderShape3D).radius = radius
	if smoke_particles:
		smoke_particles.scale = Vector3(radius, 1.0, radius)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_elapsed += delta

	# Fade particles near end
	if _elapsed > DURATION - 1.5 and smoke_particles:
		var fade := (DURATION - _elapsed) / 1.5
		if smoke_particles.process_material is ParticleProcessMaterial:
			(smoke_particles.process_material as ParticleProcessMaterial).color.a = fade

	if _elapsed >= DURATION:
		_cleanup()
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body is Tank:
		var tank := body as Tank
		# Hide tank from other players by clearing its main visibility layer
		tank.set_layer_mask_value(1, false)
		tank.set_layer_mask_value(HIDDEN_LAYER_BIT + 1, true)
		_hidden_tanks.append(tank)


func _on_body_exited(body: Node3D) -> void:
	if body is Tank:
		var tank := body as Tank
		_reveal_tank(tank)
		_hidden_tanks.erase(tank)


func _reveal_tank(tank: Tank) -> void:
	if is_instance_valid(tank):
		tank.set_layer_mask_value(1, true)
		tank.set_layer_mask_value(HIDDEN_LAYER_BIT + 1, false)


func _cleanup() -> void:
	for tank in _hidden_tanks:
		_reveal_tank(tank)
	_hidden_tanks.clear()
