class_name Portal
extends Node3D

## Two linked Area3D portals. Any CharacterBody3D (tank or projectile)
## entering one teleports to the other, preserving velocity direction
## relative to the portal's facing.
##
## Structure:
##   Portal (this script)
##     ├── PortalA (Area3D)
##     └── PortalB (Area3D)

@export var cooldown_time: float = 0.5  ## Prevents instant re-teleport

@onready var portal_a: Area3D = $PortalA
@onready var portal_b: Area3D = $PortalB

## Bodies on cooldown: {body_rid -> remaining_time}
var _cooldowns: Dictionary = {}


func _ready() -> void:
	if portal_a:
		portal_a.body_entered.connect(_on_enter_a)
	if portal_b:
		portal_b.body_entered.connect(_on_enter_b)


func _process(delta: float) -> void:
	# Tick cooldowns
	var to_remove: Array = []
	for key in _cooldowns:
		_cooldowns[key] -= delta
		if _cooldowns[key] <= 0.0:
			to_remove.append(key)
	for key in to_remove:
		_cooldowns.erase(key)


func _on_enter_a(body: Node3D) -> void:
	_teleport(body, portal_a, portal_b)


func _on_enter_b(body: Node3D) -> void:
	_teleport(body, portal_b, portal_a)


func _teleport(body: Node3D, from: Area3D, to: Area3D) -> void:
	if not body is CharacterBody3D:
		return

	# Mines are stationary — teleport them to the twin portal
	if body is Mine:
		var rid: RID = body.get_rid()
		if _cooldowns.has(rid):
			return
		var to_forward := -to.global_transform.basis.z.normalized()
		body.global_position = to.global_position + to_forward * 1.0
		_cooldowns[rid] = cooldown_time
		_flash(to.global_position)
		return

	var rid: RID = body.get_rid()
	if _cooldowns.has(rid):
		return

	var cb := body as CharacterBody3D

	# Compute relative transform: remap velocity from source facing to dest facing
	var from_forward := -from.global_transform.basis.z.normalized()
	var to_forward := -to.global_transform.basis.z.normalized()

	# Position offset from portal center
	var local_offset := from.global_transform.affine_inverse() * cb.global_position
	var dest_pos := to.global_transform * local_offset
	# Push slightly forward out of destination portal to avoid re-trigger
	dest_pos += to_forward * 1.0

	cb.global_position = dest_pos

	# Remap velocity direction
	if cb.velocity.length() > 0.01:
		var speed := cb.velocity.length()
		# Reflect the velocity from source orientation to destination orientation
		var local_vel := from.global_transform.basis.inverse() * cb.velocity
		cb.velocity = to.global_transform.basis * local_vel

	# For projectiles: also remap _direction if present
	if cb.has_method(&"get") and cb.get(&"_direction") != null:
		var local_dir: Vector3 = from.global_transform.basis.inverse() * cb.get(&"_direction")
		cb.set(&"_direction", (to.global_transform.basis * local_dir).normalized())

	# For tanks: remap body rotation
	if cb is Tank:
		var angle_diff := to_forward.signed_angle_to(from_forward, Vector3.UP)
		cb.rotation.y -= angle_diff

	_cooldowns[rid] = cooldown_time

	# Visual flash
	_flash(to.global_position)


func _flash(pos: Vector3) -> void:
	# Brief light flash at destination
	var flash_light := OmniLight3D.new()
	flash_light.global_position = pos + Vector3(0, 1, 0)
	flash_light.light_energy = 5.0
	flash_light.omni_range = 4.0
	flash_light.light_color = Color(0.3, 0.8, 1, 1)
	get_tree().root.add_child(flash_light)

	var tw := flash_light.create_tween()
	tw.tween_property(flash_light, "light_energy", 0.0, 0.3)
	tw.tween_callback(flash_light.queue_free)
