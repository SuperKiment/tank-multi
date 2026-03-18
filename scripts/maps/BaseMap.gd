class_name BaseMap
extends Node3D

## Base class for all maps. Exposes spawn points, pickup spawns,
## navigation for AI, and round lifecycle hooks.
## Subclass this for themed maps; add gimmick nodes as children.

signal map_event(event_type: StringName, data: Dictionary)

## Player spawn positions — at least 4.
@export var spawn_points: Array[Node3D] = []

## Positions where pickups can appear.
@export var pickup_spawn_points: Array[Node3D] = []

## Navigation region used by TankAI pathfinding.
@export var navmesh_source: NavigationRegion3D = null


func _ready() -> void:
	# Auto-collect exported arrays if not set in the inspector
	if spawn_points.is_empty():
		_auto_collect_group(&"spawn_point", spawn_points)
	if pickup_spawn_points.is_empty():
		_auto_collect_group(&"pickup_spawn", pickup_spawn_points)
	if not navmesh_source:
		navmesh_source = _find_child_of_type("NavigationRegion3D")

	EventBus.round_started.connect(_on_round_started_signal)
	_setup()
	_ensure_pickup_spawner()


func _process(delta: float) -> void:
	_on_round_tick(delta)


# =========================================================================
# Virtual methods — override in subclasses
# =========================================================================

## Called once after all children are ready.
func _setup() -> void:
	pass


## Called at the start of each round.
func _on_round_start() -> void:
	pass


## Called every frame.
func _on_round_tick(_delta: float) -> void:
	pass


# =========================================================================
# Public API
# =========================================================================

## Returns a spawn position for the given player index (wraps around).
func get_spawn_position(index: int) -> Vector3:
	if spawn_points.is_empty():
		return Vector3(index * 4.0, 0.0, 0.0)
	return spawn_points[index % spawn_points.size()].global_position


## Returns all pickup spawn positions as Vector3 array.
func get_pickup_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for sp in pickup_spawn_points:
		if sp:
			positions.append(sp.global_position)
	return positions


## Emit a gimmick event that game modes or other systems can listen to.
func emit_map_event(event_type: StringName, data: Dictionary = {}) -> void:
	map_event.emit(event_type, data)


# =========================================================================
# Internal
# =========================================================================

func _on_round_started_signal(_round_number: int) -> void:
	_on_round_start()


func _auto_collect_group(group_name: StringName, target: Array[Node3D]) -> void:
	for child in get_children():
		if child is Node3D and child.is_in_group(group_name):
			target.append(child)
	# Also search deeper
	for child in _get_all_descendants(self):
		if child is Node3D and child.is_in_group(group_name):
			if child not in target:
				target.append(child)


func _get_all_descendants(node: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child in node.get_children():
		result.append(child)
		result.append_array(_get_all_descendants(child))
	return result


func _find_child_of_type(type_name: String) -> NavigationRegion3D:
	for child in _get_all_descendants(self):
		if child.get_class() == type_name:
			return child as NavigationRegion3D
	return null


## Auto-creates a PickupSpawner if none is present as a child.
func _ensure_pickup_spawner() -> void:
	for child in get_children():
		if child is PickupSpawner:
			return
	var spawner := PickupSpawner.new()
	spawner.name = "PickupSpawner"
	add_child(spawner)
