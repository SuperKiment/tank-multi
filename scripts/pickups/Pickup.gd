class_name Pickup
extends Area3D

## World pickup item. Injected with PickupData, plays a bob+rotate animation,
## and applies its effect to the first tank that enters.

signal collected(pickup: Pickup)

@export var pickup_data: PickupData

# --- Category colors ---
const COLOR_MOBILITY := Color(0.2, 0.5, 1.0)   # blue
const COLOR_COMBAT   := Color(1.0, 0.2, 0.2)   # red
const COLOR_TERRAIN  := Color(0.2, 0.9, 0.3)   # green
const COLOR_AMMO     := Color(1.0, 0.85, 0.1)  # yellow
const COLOR_SPECIAL  := Color(0.8, 0.3, 1.0)   # purple

var _collected := false

@onready var mesh: MeshInstance3D = $Mesh
@onready var collision_shape: CollisionShape3D = $CollisionShape
@onready var light: OmniLight3D = $Light
@onready var anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_apply_visuals()
	if anim and anim.has_animation(&"idle"):
		anim.play(&"idle")


func init(data: PickupData) -> void:
	pickup_data = data


# =========================================================================
# Collection
# =========================================================================

func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if not (body is Tank):
		return

	_collected = true
	var tank := body as Tank
	tank.apply_pickup(pickup_data)

	collected.emit(self)
	EventBus.pickup_collected.emit(tank.player_id, _type_name())

	_play_collect_effect()


func _play_collect_effect() -> void:
	# Disable further collection
	collision_shape.set_deferred(&"disabled", true)
	set_deferred(&"monitoring", false)

	# Quick scale-down + fade
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ZERO, 0.2).set_ease(Tween.EASE_IN)
	if light:
		tw.tween_property(light, "light_energy", 5.0, 0.1)
	tw.chain().tween_callback(queue_free)


# =========================================================================
# Visuals
# =========================================================================

func _apply_visuals() -> void:
	var color := _get_category_color()

	if light:
		light.light_color = color

	if mesh:
		_apply_mesh_shape()
		# Tint the mesh emission
		var mat := mesh.get_surface_override_material(0)
		if mat is StandardMaterial3D:
			mat.emission = color
			mat.emission_enabled = true
			mat.emission_energy_multiplier = 2.0


func _apply_mesh_shape() -> void:
	if not pickup_data or not mesh:
		return

	match pickup_data.type:
		PickupData.Type.SHIELD:
			# Hexagonal shield shape → use a sphere
			var m := SphereMesh.new()
			m.radius = 0.3
			m.height = 0.6
			mesh.mesh = m
		PickupData.Type.REPAIR:
			# Cross shape → use a box
			var m := BoxMesh.new()
			m.size = Vector3(0.5, 0.15, 0.15)
			mesh.mesh = m
		PickupData.Type.AMMO_RIMSHOT, PickupData.Type.AMMO_HOMING, PickupData.Type.AMMO_EXPLOSIVE:
			# Ammo crate → box
			var m := BoxMesh.new()
			m.size = Vector3(0.3, 0.3, 0.3)
			mesh.mesh = m
		PickupData.Type.NITRO, PickupData.Type.SPEED:
			# Arrow/chevron → prism
			var m := PrismMesh.new()
			m.size = Vector3(0.3, 0.4, 0.3)
			mesh.mesh = m
		PickupData.Type.DOUBLE_CANNON:
			# Cylinder = barrel
			var m := CylinderMesh.new()
			m.top_radius = 0.12
			m.bottom_radius = 0.12
			m.height = 0.5
			mesh.mesh = m
		PickupData.Type.STEALTH:
			# Diamond → rotated box
			var m := BoxMesh.new()
			m.size = Vector3(0.25, 0.25, 0.25)
			mesh.mesh = m
			mesh.rotation_degrees.y = 45.0
		PickupData.Type.TELEPORT:
			# Swirl → torus-ish sphere
			var m := SphereMesh.new()
			m.radius = 0.2
			m.height = 0.4
			mesh.mesh = m
		PickupData.Type.ANTIGRAV:
			# Floating arrow up
			var m := PrismMesh.new()
			m.size = Vector3(0.3, 0.5, 0.3)
			mesh.mesh = m
			mesh.rotation_degrees.x = 180.0
		PickupData.Type.PATINS:
			# Flat wide → ice shard
			var m := BoxMesh.new()
			m.size = Vector3(0.5, 0.08, 0.3)
			mesh.mesh = m
		PickupData.Type.RAPID_FIRE:
			# Triple barrel
			var m := CylinderMesh.new()
			m.top_radius = 0.08
			m.bottom_radius = 0.08
			m.height = 0.4
			mesh.mesh = m
		PickupData.Type.REFLECT:
			# Mirror disk
			var m := CylinderMesh.new()
			m.top_radius = 0.3
			m.bottom_radius = 0.3
			m.height = 0.05
			mesh.mesh = m
		PickupData.Type.OVERCHARGE:
			# Glowing orb
			var m := SphereMesh.new()
			m.radius = 0.25
			m.height = 0.5
			mesh.mesh = m
		PickupData.Type.WALL_PLACER:
			# Brick
			var m := BoxMesh.new()
			m.size = Vector3(0.4, 0.2, 0.2)
			mesh.mesh = m
		PickupData.Type.EARTHQUAKE:
			# Cracked ground → flat disk
			var m := CylinderMesh.new()
			m.top_radius = 0.35
			m.bottom_radius = 0.35
			m.height = 0.06
			mesh.mesh = m
		PickupData.Type.MAGNET_REPULSE:
			# Magnet U-shape → box
			var m := BoxMesh.new()
			m.size = Vector3(0.3, 0.35, 0.15)
			mesh.mesh = m


func _get_category_color() -> Color:
	if not pickup_data:
		return Color.WHITE

	match pickup_data.type:
		PickupData.Type.NITRO, PickupData.Type.SPEED, PickupData.Type.PATINS, PickupData.Type.ANTIGRAV:
			return COLOR_MOBILITY
		PickupData.Type.SHIELD, PickupData.Type.DOUBLE_CANNON, PickupData.Type.STEALTH, \
		PickupData.Type.RAPID_FIRE, PickupData.Type.REFLECT, PickupData.Type.OVERCHARGE:
			return COLOR_COMBAT
		PickupData.Type.REPAIR, PickupData.Type.WALL_PLACER:
			return COLOR_TERRAIN
		PickupData.Type.AMMO_RIMSHOT, PickupData.Type.AMMO_HOMING, PickupData.Type.AMMO_EXPLOSIVE:
			return COLOR_AMMO
		PickupData.Type.TELEPORT, PickupData.Type.EARTHQUAKE, PickupData.Type.MAGNET_REPULSE:
			return COLOR_SPECIAL
	return Color.WHITE


func _type_name() -> StringName:
	if not pickup_data:
		return &"unknown"
	match pickup_data.type:
		PickupData.Type.NITRO: return &"nitro"
		PickupData.Type.SHIELD: return &"shield"
		PickupData.Type.DOUBLE_CANNON: return &"double_cannon"
		PickupData.Type.STEALTH: return &"stealth"
		PickupData.Type.SPEED: return &"speed"
		PickupData.Type.AMMO_RIMSHOT: return &"ammo_rimshot"
		PickupData.Type.AMMO_HOMING: return &"ammo_homing"
		PickupData.Type.AMMO_EXPLOSIVE: return &"ammo_explosive"
		PickupData.Type.REPAIR: return &"repair"
		PickupData.Type.TELEPORT: return &"teleport"
		PickupData.Type.ANTIGRAV: return &"antigrav"
		PickupData.Type.PATINS: return &"patins"
		PickupData.Type.RAPID_FIRE: return &"rapid_fire"
		PickupData.Type.REFLECT: return &"reflect"
		PickupData.Type.OVERCHARGE: return &"overcharge"
		PickupData.Type.WALL_PLACER: return &"wall_placer"
		PickupData.Type.EARTHQUAKE: return &"earthquake"
		PickupData.Type.MAGNET_REPULSE: return &"magnet_repulse"
	return &"unknown"
