class_name Base
extends StaticBody3D

## Destructible base for DefenseMode.
## Displays a health bar above the structure.

var max_hp: float = 500.0
var current_hp: float = 500.0

@onready var mesh: MeshInstance3D = $Mesh
@onready var health_bar: MeshInstance3D = $HealthBar
@onready var health_bar_fill: MeshInstance3D = $HealthBar/Fill


func _ready() -> void:
	add_to_group(&"base")


func init_base(hp: float) -> void:
	max_hp = hp
	current_hp = hp
	_update_health_bar()


func set_hp(hp: float, p_max_hp: float) -> void:
	current_hp = hp
	max_hp = p_max_hp
	_update_health_bar()


func take_damage(amount: float) -> void:
	current_hp = maxf(current_hp - amount, 0.0)
	_update_health_bar()
	EventBus.base_damaged.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		EventBus.base_destroyed.emit()


func _update_health_bar() -> void:
	if not health_bar_fill:
		return
	var ratio := clampf(current_hp / max_hp, 0.0, 1.0)
	health_bar_fill.scale.x = ratio

	# Color: green → yellow → red
	var mat := health_bar_fill.get_surface_override_material(0) as StandardMaterial3D
	if mat:
		if ratio > 0.5:
			mat.albedo_color = Color(0, 1, 0, 1).lerp(Color(1, 1, 0, 1), 1.0 - (ratio - 0.5) * 2.0)
		else:
			mat.albedo_color = Color(1, 1, 0, 1).lerp(Color(1, 0, 0, 1), 1.0 - ratio * 2.0)
		mat.emission = mat.albedo_color
