extends Node

## Object pool for frequently instantiated nodes (projectiles, explosions).
## Pre-instantiates scenes and recycles them to avoid GC pressure.

var _pools: Dictionary = {}  # pool_name -> Array[Node]
var _active: Dictionary = {}  # pool_name -> Array[Node]
var _scenes: Dictionary = {}  # pool_name -> PackedScene

const POOL_CONFIG: Dictionary = {
	"standard_bullet": { "scene": "res://scenes/projectiles/Projectile.tscn", "count": 20 },
	"rimshot": { "scene": "res://scenes/projectiles/RimshotBullet.tscn", "count": 15 },
	"explosion_effect": { "scene": "res://scenes/effects/Explosion.tscn", "count": 10 },
}


func _ready() -> void:
	for pool_name: String in POOL_CONFIG:
		var cfg: Dictionary = POOL_CONFIG[pool_name]
		var scene_path: String = cfg["scene"]
		var count: int = cfg["count"]

		if not ResourceLoader.exists(scene_path):
			push_warning("ObjectPool: scene not found: %s" % scene_path)
			continue

		var scene: PackedScene = load(scene_path)
		_scenes[pool_name] = scene
		_pools[pool_name] = []
		_active[pool_name] = []

		for i in count:
			var node := scene.instantiate()
			# Set pool name BEFORE add_child so _release_or_free never calls queue_free
			if node is Projectile:
				(node as Projectile)._pool_name = pool_name
			add_child(node)
			# Deactivate AFTER add_child — _ready() auto-enables physics processing
			_deactivate_node(node)
			(_pools[pool_name] as Array).append(node)


# =========================================================================
# Public API
# =========================================================================

## Get an inactive node from the pool. Returns null if pool_name unknown.
func get_pooled_node(pool_name: String) -> Node:
	if not _pools.has(pool_name):
		return null

	var pool: Array = _pools[pool_name]
	var node: Node

	# Pop nodes until we find a valid one (skip any that were freed)
	while not pool.is_empty():
		node = pool.pop_back()
		if is_instance_valid(node):
			break
		node = null

	if node == null:
		# Pool exhausted — instantiate dynamically
		if not _scenes.has(pool_name):
			return null
		node = (_scenes[pool_name] as PackedScene).instantiate()
		if node is Projectile:
			(node as Projectile)._pool_name = pool_name
		add_child(node)
		_deactivate_node(node)

	_activate_node(node)
	(_active[pool_name] as Array).append(node)
	return node


## Return a node to its pool. Resets it for reuse.
func release(node: Node) -> void:
	for pool_name: String in _active:
		var active_list: Array = _active[pool_name]
		var idx := active_list.find(node)
		if idx >= 0:
			active_list.remove_at(idx)
			_reset_node(node)
			_deactivate_node(node)
			(_pools[pool_name] as Array).append(node)
			return

	# Not from a pool — fall back to queue_free
	node.queue_free()


## Check if a node belongs to a specific pool.
func is_pooled(node: Node) -> bool:
	for pool_name: String in _active:
		if node in _active[pool_name]:
			return true
	for pool_name: String in _pools:
		if node in _pools[pool_name]:
			return true
	return false


# =========================================================================
# Internal helpers
# =========================================================================

func _deactivate_node(node: Node) -> void:
	node.visible = false
	node.set_process(false)
	node.set_physics_process(false)

	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity = Vector3.ZERO

	# Disable collision shapes
	for child in node.get_children():
		if child is CollisionShape3D:
			child.set_deferred(&"disabled", true)
		if child is Area3D:
			child.set_deferred(&"monitoring", false)
			child.set_deferred(&"monitorable", false)
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = false


func _activate_node(node: Node) -> void:
	node.visible = true
	node.set_process(true)
	node.set_physics_process(true)

	for child in node.get_children():
		if child is CollisionShape3D:
			child.set_deferred(&"disabled", false)
		if child is Area3D:
			child.set_deferred(&"monitoring", true)
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = true


func _reset_node(node: Node) -> void:
	node.global_position = Vector3(0.0, -100.0, 0.0)
	node.global_rotation = Vector3.ZERO

	if node is CharacterBody3D:
		(node as CharacterBody3D).velocity = Vector3.ZERO

	# Reset Projectile-specific state
	if node is Projectile:
		var proj := node as Projectile
		proj.data = null
		proj.owner_player_id = -1
		proj.damage_multiplier = 1.0
		proj.player_color = Color.WHITE
		proj._direction = Vector3.ZERO
		proj._bounces_remaining = 0
		proj._lifetime_remaining = 3.0
		proj._arc_elapsed = 0.0
		proj._arc_origin_y = 0.0
		proj._arc_total_time = 1.0

		if proj.mesh:
			proj.mesh.visible = true
		if proj.trail:
			proj.trail.emitting = false

	# Reset Explosion-specific state
	if node is Explosion:
		var expl := node as Explosion
		expl.radius = 2.0
		if expl.light:
			expl.light.light_energy = 4.0
