class_name ProceduralObstacles
extends Node3D

## Generates static obstacles using Perlin noise at _ready().
## Seed injectable from MapManager or the map scene.
## Creates StaticBody3D boxes wherever noise exceeds threshold.

@export var grid_size: Vector2i = Vector2i(20, 20)
@export var cell_size: float = 3.0
@export var noise_threshold: float = 0.35
@export var obstacle_height: float = 1.5
@export var seed_value: int = 0  ## 0 = random
@export var exclusion_radius: float = 5.0  ## Clear area around center (spawn safe)
@export var exclusion_points: Array[Vector3] = []  ## Additional points to keep clear
@export var exclusion_point_radius: float = 2.5  ## Clear radius around each exclusion point

## Offset so the grid is centered on this node's position
var _origin: Vector3 = Vector3.ZERO
var _noise: FastNoiseLite = null
var _obstacles: Array[StaticBody3D] = []

## Materials
var _obstacle_mat: StandardMaterial3D = null


func _ready() -> void:
	_origin = global_position - Vector3(grid_size.x * cell_size * 0.5, 0, grid_size.y * cell_size * 0.5)

	_obstacle_mat = StandardMaterial3D.new()
	_obstacle_mat.albedo_color = Color(0.35, 0.35, 0.4, 1)
	_obstacle_mat.metallic = 0.3
	_obstacle_mat.roughness = 0.7

	_setup_noise()
	_generate()


func set_seed(s: int) -> void:
	seed_value = s


func _setup_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.frequency = 0.12

	if seed_value == 0:
		_noise.seed = randi()
	else:
		_noise.seed = seed_value


func _generate() -> void:
	_clear()

	for x in grid_size.x:
		for z in grid_size.y:
			var world_x := _origin.x + x * cell_size + cell_size * 0.5
			var world_z := _origin.z + z * cell_size + cell_size * 0.5

			# Skip exclusion zone around center
			var world_pos := Vector3(world_x, 0, world_z)
			var to_center := world_pos - global_position
			if to_center.length() < exclusion_radius:
				continue

			# Skip exclusion zones around spawn points
			var in_exclusion := false
			for ep in exclusion_points:
				if world_pos.distance_to(ep) < exclusion_point_radius:
					in_exclusion = true
					break
			if in_exclusion:
				continue

			var noise_val := _noise.get_noise_2d(float(x), float(z))
			# Normalize from [-1,1] to [0,1]
			noise_val = (noise_val + 1.0) * 0.5

			if noise_val > noise_threshold:
				_spawn_obstacle(world_x, world_z, noise_val)


func _spawn_obstacle(world_x: float, world_z: float, intensity: float) -> void:
	var obstacle := StaticBody3D.new()
	obstacle.collision_layer = 1
	obstacle.collision_mask = 0

	# Scale height by noise intensity
	var height := obstacle_height * lerpf(0.5, 1.5, intensity)
	var width := cell_size * lerpf(0.5, 0.9, intensity)

	# Collision shape
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, width)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = height * 0.5
	obstacle.add_child(col)

	# Mesh
	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width, height, width)
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = _obstacle_mat
	mesh_inst.position.y = height * 0.5
	obstacle.add_child(mesh_inst)

	add_child(obstacle)
	obstacle.global_position = Vector3(world_x, 0, world_z)
	_obstacles.append(obstacle)


func _clear() -> void:
	for obs in _obstacles:
		if is_instance_valid(obs):
			obs.queue_free()
	_obstacles.clear()


## Regenerate with a new seed.
func regenerate(new_seed: int = 0) -> void:
	seed_value = new_seed
	_setup_noise()
	_generate()
