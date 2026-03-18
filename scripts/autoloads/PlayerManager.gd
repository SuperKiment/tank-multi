extends Node

const MAX_PLAYERS: int = 4
const DEADZONE: float = 0.15

## device_id special values:
## -1 = keyboard+mouse (player 1 fallback)
## 0..3 = gamepad device index

var players: Dictionary = {} # player_id -> PlayerData
var _connected_devices: Array[int] = [] # ordered list of known gamepad device_ids


class PlayerData:
	var device_id: int = -1
	var team: int = 0
	var tank_type: StringName = &"default"
	var score: int = 0
	var lives: int = 3

	func _init(p_device_id: int = -1) -> void:
		device_id = p_device_id


func _ready() -> void:
	EventBus.tank_killed.connect(_on_tank_killed)
	EventBus.round_started.connect(_on_round_started)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	# Register gamepads already connected at launch
	for device_id in Input.get_connected_joypads():
		if device_id not in _connected_devices:
			_connected_devices.append(device_id)
	_connected_devices.sort()


# =========================================================================
# Gamepad connection
# =========================================================================

func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		if device_id not in _connected_devices:
			_connected_devices.append(device_id)
			_connected_devices.sort()
	else:
		_connected_devices.erase(device_id)
		# Remove the player tied to this device
		var pid := get_player_id_by_device(device_id)
		if pid >= 0:
			unregister_player(pid)


func get_connected_device_ids() -> Array[int]:
	return _connected_devices


func is_device_assigned(device_id: int) -> bool:
	for data: PlayerData in players.values():
		if data.device_id == device_id:
			return true
	return false


func get_player_id_by_device(device_id: int) -> int:
	for pid: int in players:
		if players[pid].device_id == device_id:
			return pid
	return -1


# =========================================================================
# Input queries — called by Tank each frame
# =========================================================================

## Movement vector (stick gauche / ZQSD). Deadzone already applied.
func get_movement_vector(device_id: int) -> Vector2:
	if device_id < 0:
		return _kb_movement()

	var raw := Vector2(
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y),
	)
	return _apply_deadzone(raw)


## Turret aim vector (stick droit / souris direction from center, or arrow keys).
func get_turret_vector(device_id: int) -> Vector2:
	if device_id < 0:
		return _kb_aim()

	var raw := Vector2(
		Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(device_id, JOY_AXIS_RIGHT_Y),
	)
	return _apply_deadzone(raw)


## Fire (R1 / RB / Space).
func is_fire_pressed(device_id: int) -> bool:
	if device_id < 0:
		return Input.is_physical_key_pressed(KEY_SPACE)

	# R1 / RB on Xbox, PS and generic pads
	return (
		Input.is_joy_button_pressed(device_id, JOY_BUTTON_RIGHT_SHOULDER)
		or Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	)


## Generic action query — maps action names to buttons per device.
## Supported actions: "dash", "mine", "special", "pause"
func is_action_pressed(device_id: int, action: String) -> bool:
	if device_id < 0:
		return _kb_action(action)

	match action:
		"dash":
			# L1 / LB
			return Input.is_joy_button_pressed(device_id, JOY_BUTTON_LEFT_SHOULDER)
		"mine":
			# B / Circle
			return Input.is_joy_button_pressed(device_id, JOY_BUTTON_B)
		"special":
			# Y / Triangle
			return Input.is_joy_button_pressed(device_id, JOY_BUTTON_Y)
		"pause":
			# Start
			return Input.is_joy_button_pressed(device_id, JOY_BUTTON_START)
	return false


# =========================================================================
# Keyboard + mouse helpers (device_id == -1, player 1)
# =========================================================================

func _kb_movement() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1.0  # Z on AZERTY = physical W
	if Input.is_physical_key_pressed(KEY_S): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1.0  # Q on AZERTY = physical A
	if Input.is_physical_key_pressed(KEY_D): v.x += 1.0
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _kb_aim() -> Vector2:
	# Arrow keys for turret aiming on keyboard
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT): v.x += 1.0
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _kb_action(action: String) -> bool:
	match action:
		"dash":
			return Input.is_physical_key_pressed(KEY_SHIFT)
		"mine":
			return Input.is_physical_key_pressed(KEY_E)
		"special":
			return Input.is_physical_key_pressed(KEY_Q)
		"pause":
			return Input.is_physical_key_pressed(KEY_ESCAPE)
	return false


# =========================================================================
# Deadzone
# =========================================================================

func _apply_deadzone(raw: Vector2) -> Vector2:
	var length := raw.length()
	if length < DEADZONE:
		return Vector2.ZERO
	# Rescale so that just past deadzone starts near 0
	var normalized := raw / length
	var rescaled := (length - DEADZONE) / (1.0 - DEADZONE)
	return normalized * clampf(rescaled, 0.0, 1.0)


# =========================================================================
# Player registration
# =========================================================================

func register_player(device_id: int) -> int:
	if players.size() >= MAX_PLAYERS:
		return -1
	if is_device_assigned(device_id):
		return get_player_id_by_device(device_id)
	var player_id := _next_player_id()
	players[player_id] = PlayerData.new(device_id)
	EventBus.player_joined.emit(player_id)
	return player_id


func unregister_player(player_id: int) -> void:
	if players.erase(player_id):
		EventBus.player_left.emit(player_id)


func get_player(player_id: int) -> PlayerData:
	return players.get(player_id)


func get_all_player_ids() -> Array:
	return players.keys()


func set_team(player_id: int, team: int) -> void:
	var data := get_player(player_id)
	if data:
		data.team = team


func set_tank_type(player_id: int, tank_type: StringName) -> void:
	var data := get_player(player_id)
	if data:
		data.tank_type = tank_type


func reset_scores() -> void:
	for data: PlayerData in players.values():
		data.score = 0


func reset_lives(amount: int = 3) -> void:
	for data: PlayerData in players.values():
		data.lives = amount


func _on_tank_killed(victim_id: int, _killer_id: int) -> void:
	var data := get_player(victim_id)
	if data:
		data.lives = maxi(data.lives - 1, 0)


func _on_round_started(_round_number: int) -> void:
	reset_lives()


func _next_player_id() -> int:
	for i in MAX_PLAYERS:
		if not players.has(i):
			return i
	return -1
