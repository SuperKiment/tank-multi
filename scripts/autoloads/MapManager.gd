extends Node

const MAPS_DIR := "res://scenes/maps/"

var current_map: Node = null
var current_map_name: String = ""


func _ready() -> void:
	pass


func load_map(map_name: String) -> void:
	var path := MAPS_DIR + map_name + ".tscn"
	if not ResourceLoader.exists(path):
		push_error("MapManager: map not found: %s" % path)
		return

	EventBus.map_load_started.emit(map_name)
	_unload_current_map()

	var scene: PackedScene = load(path)
	current_map = scene.instantiate()
	current_map_name = map_name
	get_tree().root.add_child(current_map)

	EventBus.map_load_finished.emit(map_name)


func reload_current_map() -> void:
	if current_map_name.is_empty():
		push_warning("MapManager: no map to reload")
		return
	load_map(current_map_name)


func _unload_current_map() -> void:
	if current_map and is_instance_valid(current_map):
		current_map.queue_free()
		current_map = null


# =========================================================================
# BaseMap accessors — safe to call even if current_map is not a BaseMap
# =========================================================================

## Returns the current map as BaseMap, or null.
func get_base_map() -> BaseMap:
	if current_map and current_map is BaseMap:
		return current_map as BaseMap
	return null


## Returns spawn position for the given player index.
func get_spawn_position(index: int) -> Vector3:
	var bm := get_base_map()
	if bm:
		return bm.get_spawn_position(index)
	# Fallback: spread players in a line
	return Vector3(index * 4.0 - 6.0, 0.0, 0.0)


## Returns all pickup spawn positions.
func get_pickup_positions() -> Array[Vector3]:
	var bm := get_base_map()
	if bm:
		return bm.get_pickup_positions()
	return []


## Returns the NavigationRegion3D for AI pathfinding.
func get_navmesh() -> NavigationRegion3D:
	var bm := get_base_map()
	if bm:
		return bm.navmesh_source
	return null
