class_name Asteroid
extends StaticBody3D

## Destructible space asteroid. Takes 2 hits to destroy.
## Has Area3D hitbox that detects projectile impacts.

@export var asteroid_hp: int = 2

@onready var hitbox: Area3D = $Hitbox


func _ready() -> void:
	set_meta(&"hp", asteroid_hp)
	add_to_group(&"asteroids")

	if hitbox:
		hitbox.body_entered.connect(_on_hit)

	# Register with SpaceMap
	var map := _find_map()
	if map and map.has_method(&"register_asteroid"):
		map.register_asteroid(self)


func _on_hit(body: Node3D) -> void:
	if body is Projectile:
		var map := _find_map()
		if map and map.has_method(&"damage_asteroid"):
			map.damage_asteroid(self)


func _find_map() -> BaseMap:
	var node := get_parent()
	while node:
		if node is BaseMap:
			return node as BaseMap
		node = node.get_parent()
	return null
