class_name TankAI
extends Tank

## AI-controlled tank that replaces human input with state-machine behavior.
## Uses NavigationAgent3D for pathfinding.
## Difficulty (EASY / MEDIUM / HARD) controls reaction_time, aim_accuracy,
## and fire_rate_multiplier.

# =========================================================================
# Difficulty
# =========================================================================

enum Difficulty { EASY, MEDIUM, HARD }

## Difficulty presets: {reaction_time, aim_spread_deg, fire_rate_mult}
const DIFFICULTY_PRESETS := {
	Difficulty.EASY:   {reaction_time = 1.2, aim_spread = 15.0, fire_rate_mult = 0.5},
	Difficulty.MEDIUM: {reaction_time = 0.6, aim_spread = 7.0,  fire_rate_mult = 0.85},
	Difficulty.HARD:   {reaction_time = 0.2, aim_spread = 2.0,  fire_rate_mult = 1.2},
}

@export var difficulty: Difficulty = Difficulty.MEDIUM

var reaction_time: float = 0.6
var aim_spread_deg: float = 7.0
var fire_rate_mult: float = 0.85

# =========================================================================
# State machine
# =========================================================================

enum State { PATROL, CHASE, ATTACK, FLEE }

var state: State = State.PATROL

# =========================================================================
# Detection / combat ranges
# =========================================================================

@export var detection_range: float = 18.0
@export var fire_range: float = 12.0
@export var flee_hp_ratio: float = 0.2

# =========================================================================
# AI internals
# =========================================================================

var _target_tank: Tank = null
var _target_position: Vector3 = Vector3.ZERO  ## For Defense mode convergence
var _has_target_position: bool = false

var _reaction_timer: float = 0.0
var _patrol_timer: float = 0.0
var _patrol_point: Vector3 = Vector3.ZERO
var _ai_move_input: Vector2 = Vector2.ZERO
var _ai_aim_input: Vector2 = Vector2.ZERO
var _ai_wants_fire: bool = false
var _stat_scale: float = 1.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D


# =========================================================================
# Initialization
# =========================================================================

func _ready() -> void:
	super._ready()
	add_to_group(&"ai_tanks")
	_apply_difficulty(difficulty)

	# AI tanks don't use PlayerManager input — override device to invalid
	device_id = -999

	if nav_agent:
		nav_agent.path_desired_distance = 1.0
		nav_agent.target_desired_distance = 1.5
		nav_agent.max_speed = tank_data.move_speed if tank_data else 200.0


## Called by game modes (Horde, Defense) to set up the AI tank.
func init_ai(ai_id: int, stat_scale: float) -> void:
	player_id = ai_id
	_stat_scale = stat_scale

	# Scale stats
	if tank_data:
		tank_data = tank_data.duplicate()
		tank_data.max_hp *= stat_scale
		tank_data.damage_multiplier *= stat_scale
		hp = tank_data.max_hp


## Called by DefenseMode to give the AI a base target.
func set_target_position(pos: Vector3) -> void:
	_target_position = pos
	_has_target_position = true


func set_difficulty(diff: Difficulty) -> void:
	difficulty = diff
	_apply_difficulty(diff)


func _apply_difficulty(diff: Difficulty) -> void:
	var preset: Dictionary = DIFFICULTY_PRESETS[diff]
	reaction_time = preset.reaction_time
	aim_spread_deg = preset.aim_spread
	fire_rate_mult = preset.fire_rate_mult


# =========================================================================
# Override _process — AI decision-making replaces human input
# =========================================================================

func _process(delta: float) -> void:
	# Tick reaction timer
	_reaction_timer -= delta
	if _reaction_timer <= 0.0:
		_reaction_timer = reaction_time
		_evaluate_state()
		_decide_actions()

	# Call parent _process (turret rotation, effects, cooldowns, etc.)
	# But we override turret and fire via our own input vectors.
	_tick_emp(delta)
	_ai_rotate_turret(delta)
	_tick_effects(delta)
	_tick_antigrav(delta)
	_tick_nitro_noclip(delta)

	if fire_cooldown > 0.0:
		fire_cooldown -= delta


# =========================================================================
# Override _physics_process — AI movement replaces human input
# =========================================================================

func _physics_process(delta: float) -> void:
	if not tank_data:
		return

	if emp_frozen:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	# Navigation-driven movement
	_update_navigation()

	var move_input := _ai_move_input
	var speed_multiplier := _get_effect_multiplier(&"speed")
	var move_speed: float = tank_data.move_speed * speed_multiplier

	# Body rotation towards movement direction
	if move_input.length() > 0.0:
		var target_angle := atan2(move_input.x, move_input.y)
		rotation.y = lerp_angle(rotation.y, target_angle, tank_data.rotation_speed * delta)

	var input_strength := clampf(move_input.length(), 0.0, 1.0)
	var forward := -global_transform.basis.z

	if patins_active:
		if input_strength > 0.0:
			_patins_velocity += forward * input_strength * move_speed * PATINS_SPEED_MULT * delta
			var max_speed := move_speed * PATINS_SPEED_MULT
			if _patins_velocity.length() > max_speed:
				_patins_velocity = _patins_velocity.normalized() * max_speed
		velocity = _patins_velocity
	else:
		velocity = forward * input_strength * move_speed

	if exhaust_particles:
		exhaust_particles.emitting = input_strength > 0.0

	if _nitro_noclip_timer > 0.0:
		global_position += velocity * delta
	else:
		move_and_slide()

	# Fire decision
	if _ai_wants_fire and fire_cooldown <= 0.0:
		fire()


# =========================================================================
# Override fire() to apply AI fire_rate_mult
# =========================================================================

func fire() -> void:
	if not tank_data or not default_projectile:
		return
	if drone_controlling:
		return

	var rate_multiplier := _get_effect_multiplier(&"fire_rate") * fire_rate_mult
	var cooldown := 1.0 / (tank_data.fire_rate * rate_multiplier)
	fire_cooldown = cooldown

	var is_double := _has_effect(&"double_cannon")
	var is_charged := next_shot_charged
	if is_charged:
		next_shot_charged = false

	var offsets: Array[float] = [0.0]
	if is_double:
		offsets = [-0.08, 0.08]

	for offset in offsets:
		var scene: PackedScene = current_projectile_scene if current_projectile_scene else _default_projectile_scene
		var proj: Node3D = scene.instantiate()

		proj.global_position = fire_point.global_position
		proj.global_rotation = fire_point.global_rotation

		# Apply aim spread (inaccuracy)
		var spread_rad := deg_to_rad(aim_spread_deg)
		proj.rotate_y(randf_range(-spread_rad, spread_rad))

		if offset != 0.0:
			proj.rotate_y(offset)
			proj.global_position += fire_point.global_transform.basis.x * offset * 3.0

		var dmg_mult := tank_data.damage_multiplier
		if is_charged:
			dmg_mult *= OVERCHARGE_DAMAGE

		if proj.has_method(&"init"):
			proj.init(default_projectile, player_id, dmg_mult, player_color)

		if is_charged:
			proj.scale *= OVERCHARGE_SCALE
			if proj.get(&"data"):
				var charged_data: ProjectileData = proj.data.duplicate()
				charged_data.speed *= OVERCHARGE_SPEED
				proj.data = charged_data

		if proj.has_method(&"set_owner_tank"):
			proj.set_owner_tank(self)

		get_tree().root.add_child(proj)
		fired.emit(self, proj)


# =========================================================================
# AI turret — aims at target with spread
# =========================================================================

func _ai_rotate_turret(delta: float) -> void:
	if not turret or not tank_data or emp_frozen or drone_controlling:
		return

	var aim := _ai_aim_input
	if aim.length() <= 0.0:
		return

	var target_angle := atan2(aim.x, aim.y)
	var local_target := target_angle - rotation.y
	turret.rotation.y = lerp_angle(turret.rotation.y, local_target, tank_data.rotation_speed * 2.0 * delta)


# =========================================================================
# State evaluation — runs every reaction_time seconds
# =========================================================================

func _evaluate_state() -> void:
	# Check HP for flee
	if tank_data and hp < tank_data.max_hp * flee_hp_ratio:
		state = State.FLEE
		return

	# Find nearest player tank
	_target_tank = _find_nearest_player_tank()

	if _target_tank:
		var dist := global_position.distance_to(_target_tank.global_position)
		if dist <= fire_range:
			state = State.ATTACK
		elif dist <= detection_range:
			state = State.CHASE
		else:
			state = State.PATROL
	else:
		state = State.PATROL


func _decide_actions() -> void:
	_ai_wants_fire = false

	match state:
		State.PATROL:
			_do_patrol()
		State.CHASE:
			_do_chase()
		State.ATTACK:
			_do_attack()
		State.FLEE:
			_do_flee()


# =========================================================================
# State behaviors
# =========================================================================

func _do_patrol() -> void:
	_patrol_timer -= reaction_time
	if _patrol_timer <= 0.0 or global_position.distance_to(_patrol_point) < 2.0:
		_pick_new_patrol_point()
		_patrol_timer = 5.0

	# If in DefenseMode, converge toward base when patrolling
	if _has_target_position:
		_set_nav_target(_target_position + _random_offset(5.0))
	else:
		_set_nav_target(_patrol_point)

	# No aim/fire while patrolling — look forward
	_ai_aim_input = Vector2.ZERO


func _do_chase() -> void:
	if not _target_tank or not is_instance_valid(_target_tank):
		state = State.PATROL
		return

	_set_nav_target(_target_tank.global_position)

	# Aim toward target while chasing
	_aim_at(_target_tank.global_position)


func _do_attack() -> void:
	if not _target_tank or not is_instance_valid(_target_tank):
		state = State.PATROL
		return

	var dist := global_position.distance_to(_target_tank.global_position)

	# Stay at a comfortable firing distance — back off if too close
	if dist < fire_range * 0.4:
		var away := (global_position - _target_tank.global_position).normalized()
		_set_nav_target(global_position + away * 3.0)
	else:
		# Strafe around target
		var to_target := (_target_tank.global_position - global_position).normalized()
		var strafe := Vector3(-to_target.z, 0, to_target.x)  # perpendicular
		if randf() > 0.5:
			strafe = -strafe
		_set_nav_target(global_position + strafe * 3.0)

	_aim_at(_target_tank.global_position)
	_ai_wants_fire = true


func _do_flee() -> void:
	# Look for a REPAIR pickup
	var repair_target := _find_nearest_repair_pickup()
	if repair_target:
		_set_nav_target(repair_target.global_position)
	else:
		# Flee away from nearest threat
		if _target_tank and is_instance_valid(_target_tank):
			var away := (global_position - _target_tank.global_position).normalized()
			_set_nav_target(global_position + away * 10.0)
		else:
			_pick_new_patrol_point()
			_set_nav_target(_patrol_point)

	# Still aim at target while fleeing (shoot if cornered)
	if _target_tank and is_instance_valid(_target_tank):
		var dist := global_position.distance_to(_target_tank.global_position)
		if dist <= fire_range:
			_aim_at(_target_tank.global_position)
			_ai_wants_fire = true


# =========================================================================
# Navigation
# =========================================================================

func _set_nav_target(pos: Vector3) -> void:
	if nav_agent:
		nav_agent.target_position = pos


func _update_navigation() -> void:
	if not nav_agent or nav_agent.is_navigation_finished():
		_ai_move_input = Vector2.ZERO
		return

	var next_pos := nav_agent.get_next_path_position()
	var dir := (next_pos - global_position).normalized()
	_ai_move_input = Vector2(dir.x, dir.z).normalized()


# =========================================================================
# Targeting helpers
# =========================================================================

func _find_nearest_player_tank() -> Tank:
	var best: Tank = null
	var best_dist := INF

	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		# Skip self and other AI tanks
		if tank == self or tank.player_id < 0:
			continue
		var dist := global_position.distance_to(tank.global_position)
		if dist < best_dist:
			best_dist = dist
			best = tank
	return best


func _find_nearest_repair_pickup() -> Node3D:
	var best: Node3D = null
	var best_dist := INF

	for pickup in get_tree().get_nodes_in_group(&"pickups"):
		if not pickup is Node3D:
			continue
		# Check if it's a repair type
		if pickup.has_method(&"get_pickup_type"):
			var ptype = pickup.get_pickup_type()
			if ptype != PickupData.Type.REPAIR:
				continue
		var dist := global_position.distance_to((pickup as Node3D).global_position)
		if dist < best_dist:
			best_dist = dist
			best = pickup as Node3D
	return best


func _aim_at(world_pos: Vector3) -> void:
	var dir := world_pos - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	_ai_aim_input = Vector2(dir.x, dir.z).normalized()


func _pick_new_patrol_point() -> void:
	var range_val := 12.0
	_patrol_point = Vector3(
		global_position.x + randf_range(-range_val, range_val),
		0.0,
		global_position.z + randf_range(-range_val, range_val),
	)


func _random_offset(radius: float) -> Vector3:
	var angle := randf() * TAU
	return Vector3(cos(angle) * radius * randf(), 0.0, sin(angle) * radius * randf())
