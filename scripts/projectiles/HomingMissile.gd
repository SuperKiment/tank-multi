class_name HomingMissile
extends Projectile

## Locks onto the nearest enemy tank at spawn and tracks it each frame
## with a limited turn rate. Can be redirected by DecoyFlare.

const TURN_SPEED: float = 3.5

var _target: Node3D = null  # Can be Tank or DecoyFlare
var _tracking_decoy: bool = false


func _ready() -> void:
	super()
	EventBus.decoy_spawned.connect(_on_decoy_spawned)
	EventBus.decoy_destroyed.connect(_on_decoy_destroyed)
	_acquire_target()


func _physics_process(delta: float) -> void:
	if not data:
		queue_free()
		return

	_lifetime_remaining -= delta
	if _lifetime_remaining <= 0.0:
		_expire()
		return

	_track_target(delta)
	_move_straight(delta)


func _acquire_target() -> void:
	# Prefer decoys over tanks
	var decoys := get_tree().get_nodes_in_group(&"decoys")
	if decoys.size() > 0:
		var closest_dist := INF
		for decoy in decoys:
			var dist := global_position.distance_to(decoy.global_position)
			if dist < closest_dist:
				closest_dist = dist
				_target = decoy
				_tracking_decoy = true
		return

	# Fall back to nearest enemy tank
	_tracking_decoy = false
	var closest_dist := INF
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == owner_player_id:
			continue
		var dist := global_position.distance_to(tank.global_position)
		if dist < closest_dist:
			closest_dist = dist
			_target = tank


func _track_target(delta: float) -> void:
	if not is_instance_valid(_target):
		_acquire_target()
		if not is_instance_valid(_target):
			return

	var to_target := (_target.global_position - global_position).normalized()
	_direction = _direction.lerp(to_target, TURN_SPEED * delta).normalized()

	if _direction.length() > 0.01:
		look_at(global_position + _direction, Vector3.UP)


func _on_decoy_spawned(decoy: Node3D) -> void:
	# Redirect to decoy if closer than current target
	if not is_instance_valid(_target):
		_target = decoy
		_tracking_decoy = true
		return
	var dist_decoy := global_position.distance_to(decoy.global_position)
	var dist_current := global_position.distance_to(_target.global_position)
	if dist_decoy < dist_current or not _tracking_decoy:
		_target = decoy
		_tracking_decoy = true


func _on_decoy_destroyed(decoy: Node3D) -> void:
	if _target == decoy:
		_target = null
		_tracking_decoy = false
		_acquire_target()


func _destroy() -> void:
	if EventBus.decoy_spawned.is_connected(_on_decoy_spawned):
		EventBus.decoy_spawned.disconnect(_on_decoy_spawned)
	if EventBus.decoy_destroyed.is_connected(_on_decoy_destroyed):
		EventBus.decoy_destroyed.disconnect(_on_decoy_destroyed)
	super()
