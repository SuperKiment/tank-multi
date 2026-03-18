class_name DroneBullet
extends Projectile

## Flies straight for 0.5s, then the shooter takes over direction via right
## stick. Tank turret is locked during drone control. Max 4s then explodes.

const FREE_FLY_TIME: float = 0.5
const DRONE_LIFETIME: float = 4.0
const TURN_SPEED: float = 5.0

var _owner_device_id: int = -1
var _owner_tank: Tank = null
var _elapsed: float = 0.0
var _controlled: bool = false


func init(p_data: ProjectileData, p_owner_id: int, p_damage_mult: float = 1.0, p_color: Color = Color.WHITE) -> void:
	super(p_data, p_owner_id, p_damage_mult, p_color)


func set_owner_device(device_id: int) -> void:
	_owner_device_id = device_id


func set_owner_tank(tank: Tank) -> void:
	_owner_tank = tank
	if _owner_tank:
		_owner_tank.died.connect(_on_owner_died)


func _ready() -> void:
	super()
	_lifetime_remaining = FREE_FLY_TIME + DRONE_LIFETIME


func _physics_process(delta: float) -> void:
	if not data:
		queue_free()
		return

	_elapsed += delta
	_lifetime_remaining -= delta

	if _lifetime_remaining <= 0.0:
		_explode_drone()
		return

	# Phase 1: free flight
	if _elapsed < FREE_FLY_TIME:
		_move_straight(delta)
		return

	# Phase 2: controlled
	if not _controlled:
		_controlled = true
		if _owner_tank and is_instance_valid(_owner_tank):
			_owner_tank.drone_controlling = true

	_steer(delta)
	_move_straight(delta)


func _steer(delta: float) -> void:
	var aim := PlayerManager.get_turret_vector(_owner_device_id)
	if aim.length() <= 0.0:
		return

	var target_dir := Vector3(aim.x, 0.0, aim.y).normalized()
	_direction = _direction.lerp(target_dir, TURN_SPEED * delta).normalized()

	if _direction.length() > 0.01:
		look_at(global_position + _direction, Vector3.UP)


func _explode_drone() -> void:
	_release_tank()
	if data and data.explodes_on_impact:
		_spawn_explosion()
		if data.explosion_radius > 0.0:
			_apply_area_damage(data.damage * damage_multiplier)
	_destroy()


func _impact(target: Node3D) -> void:
	_release_tank()
	var final_damage := data.damage * damage_multiplier
	if target is Tank:
		(target as Tank).take_damage(final_damage)
		hit.emit(target, data)
	if data and data.explodes_on_impact:
		_spawn_explosion()
		if data.explosion_radius > 0.0:
			_apply_area_damage(final_damage)
	_destroy()


func _on_owner_died(_tank: Tank) -> void:
	_explode_drone()


func _release_tank() -> void:
	if _owner_tank and is_instance_valid(_owner_tank):
		_owner_tank.drone_controlling = false
		if _owner_tank.died.is_connected(_on_owner_died):
			_owner_tank.died.disconnect(_on_owner_died)
	_owner_tank = null


func _destroy() -> void:
	_release_tank()
	super()


func _apply_visuals() -> void:
	super()
	if trail:
		trail.amount = 30
		trail.lifetime = 0.5
	if light:
		light.omni_range = 3.5
		light.light_energy = 2.0
