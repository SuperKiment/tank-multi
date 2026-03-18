class_name CityRuins
extends BaseMap

## Dense urban ruins with destructible walls and hidden portals.
## Walls are disabled (not freed) on destruction so they can reset each round.
## NavMesh rebakes asynchronously after each wall destruction and on round start.

var _destructible_walls: Array[StaticBody3D] = []
var _original_colors: Dictionary = {}  # wall RID -> Color


func _setup() -> void:
	for child in _get_all_descendants(self):
		if child.is_in_group(&"destructible_wall") and child is StaticBody3D:
			_destructible_walls.append(child as StaticBody3D)
			# Make material unique per wall so darkening one doesn't affect others
			for c in child.get_children():
				if c is MeshInstance3D and c.material_override is StandardMaterial3D:
					c.material_override = c.material_override.duplicate()
					_original_colors[child.get_rid()] = (c.material_override as StandardMaterial3D).albedo_color

	EventBus.wall_destroyed.connect(_on_wall_destroyed)


func _on_round_start() -> void:
	for wall in _destructible_walls:
		if not is_instance_valid(wall):
			continue
		if wall is DestructibleWall:
			(wall as DestructibleWall).reset()
		else:
			# Legacy fallback for non-DestructibleWall StaticBody3D
			wall.set_meta(&"hp", 3)
			wall.visible = true
			wall.collision_layer = 1
			wall.scale = Vector3.ONE

	# Rebake navmesh with all walls restored (bake_navigation_mesh is async in Godot 4)
	if navmesh_source:
		navmesh_source.bake_navigation_mesh()


func damage_wall(wall: StaticBody3D, _amount: float = 1.0) -> void:
	if not wall.has_meta(&"hp"):
		return

	var hp: int = wall.get_meta(&"hp") - 1
	wall.set_meta(&"hp", hp)

	if hp <= 0:
		_destroy_wall(wall)
	else:
		_crack_wall(wall, hp)


func _crack_wall(wall: StaticBody3D, remaining_hp: int) -> void:
	var max_hp: int = 3
	if wall is DestructibleWall:
		max_hp = (wall as DestructibleWall).wall_hp
	var ratio := float(remaining_hp) / float(max_hp)

	for child in wall.get_children():
		if child is MeshInstance3D:
			var mat := (child as MeshInstance3D).material_override
			if mat is StandardMaterial3D:
				(mat as StandardMaterial3D).albedo_color = (mat as StandardMaterial3D).albedo_color.darkened(0.15)

	var tw := wall.create_tween()
	tw.tween_property(wall, "scale", Vector3(1, ratio, 1), 0.15)


func _destroy_wall(wall: StaticBody3D) -> void:
	# Disable instead of freeing — allows round reset
	wall.visible = false
	wall.collision_layer = 0
	var hitbox := wall.get_node_or_null("Hitbox")
	if hitbox is Area3D:
		(hitbox as Area3D).monitoring = false


func _on_wall_destroyed(_position: Vector3) -> void:
	# Rebake navmesh to open the path (async in Godot 4)
	if navmesh_source:
		navmesh_source.bake_navigation_mesh()
