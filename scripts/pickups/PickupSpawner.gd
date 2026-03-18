class_name PickupSpawner
extends Node3D

## Periodically spawns random pickups on free spawn points.

const PICKUP_SCENE_PATH := "res://scenes/pickups/Pickup.tscn"

@export var spawn_points: Array[NodePath] = []
@export var spawn_interval: float = 8.0
@export var max_active_pickups: int = 3
@export var pickup_pool: Array[PickupData] = []

var _active_pickups: Array[Pickup] = []
var _spawn_timer: float = 0.0
var _spawn_point_nodes: Array[Node3D] = []
var _pickup_scene: PackedScene = null


func _ready() -> void:
	# Apply balance config
	if GameManager.balance:
		spawn_interval = GameManager.balance.pickup_spawn_interval
		max_active_pickups = GameManager.balance.pickup_max_simultaneous

	# Resolve spawn point paths
	for path in spawn_points:
		var node := get_node_or_null(path)
		if node is Node3D:
			_spawn_point_nodes.append(node as Node3D)

	# Fallback: use pickup_spawn group if no explicit spawn points
	if _spawn_point_nodes.is_empty():
		for node in get_tree().get_nodes_in_group(&"pickup_spawn"):
			if node is Node3D:
				_spawn_point_nodes.append(node as Node3D)

	# Auto-populate pickup pool if empty
	if pickup_pool.is_empty():
		_auto_populate_pool()

	if ResourceLoader.exists(PICKUP_SCENE_PATH):
		_pickup_scene = load(PICKUP_SCENE_PATH)

	# First spawn after a short delay
	_spawn_timer = spawn_interval * 0.5


## Create one PickupData per type so all pickups can spawn.
func _auto_populate_pool() -> void:
	var types_and_durations: Array[Array] = [
		[PickupData.Type.NITRO, 0.1],
		[PickupData.Type.SHIELD, 15.0],
		[PickupData.Type.DOUBLE_CANNON, 10.0],
		[PickupData.Type.STEALTH, 5.0],
		[PickupData.Type.SPEED, 8.0],
		[PickupData.Type.REPAIR, 0.1],
		[PickupData.Type.AMMO_RIMSHOT, 12.0],
		[PickupData.Type.AMMO_HOMING, 10.0],
		[PickupData.Type.AMMO_EXPLOSIVE, 10.0],
		[PickupData.Type.RAPID_FIRE, 8.0],
		[PickupData.Type.REFLECT, 8.0],
		[PickupData.Type.OVERCHARGE, 0.1],
		[PickupData.Type.WALL_PLACER, 0.1],
		[PickupData.Type.EARTHQUAKE, 0.1],
		[PickupData.Type.MAGNET_REPULSE, 0.1],
		[PickupData.Type.TELEPORT, 0.1],
		[PickupData.Type.ANTIGRAV, 8.0],
		[PickupData.Type.PATINS, 8.0],
	]
	for entry in types_and_durations:
		var data := PickupData.new()
		data.type = entry[0] as PickupData.Type
		data.duration = entry[1] as float
		pickup_pool.append(data)


func _process(delta: float) -> void:
	# Clean up freed pickups
	_active_pickups = _active_pickups.filter(func(p: Pickup) -> bool: return is_instance_valid(p))

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		_try_spawn()


func _try_spawn() -> void:
	if not _pickup_scene:
		return
	if _active_pickups.size() >= max_active_pickups:
		return
	if pickup_pool.is_empty():
		return

	var free_point := _get_free_spawn_point()
	if not free_point:
		return

	var data: PickupData = pickup_pool.pick_random()

	var pickup: Pickup = _pickup_scene.instantiate()
	pickup.global_position = free_point.global_position
	pickup.init(data)
	pickup.collected.connect(_on_pickup_collected.bind(pickup))

	get_tree().root.add_child(pickup)
	_active_pickups.append(pickup)

	EventBus.pickup_spawned.emit(
		Vector2(free_point.global_position.x, free_point.global_position.z),
		pickup._type_name(),
	)


func _get_free_spawn_point() -> Node3D:
	var occupied_positions: Array[Vector3] = []
	for p in _active_pickups:
		if is_instance_valid(p):
			occupied_positions.append(p.global_position)

	# Shuffle to randomize
	var candidates := _spawn_point_nodes.duplicate()
	candidates.shuffle()

	const MIN_DIST := 1.0
	for point: Node3D in candidates:
		var is_free := true
		for occ in occupied_positions:
			if point.global_position.distance_to(occ) < MIN_DIST:
				is_free = false
				break
		if is_free:
			return point

	return null


func _on_pickup_collected(pickup: Pickup) -> void:
	_active_pickups.erase(pickup)
