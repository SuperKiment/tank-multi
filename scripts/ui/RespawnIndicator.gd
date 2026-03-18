class_name RespawnIndicator
extends CanvasLayer

## Per-player respawn UI. Shows countdown label and directional arrows
## pointing toward living enemy tanks while the player is dead.

@onready var countdown_label: Label = $CountdownLabel
@onready var arrow_up: Control = $ArrowUp
@onready var arrow_down: Control = $ArrowDown
@onready var arrow_left: Control = $ArrowLeft
@onready var arrow_right: Control = $ArrowRight

var player_id: int = -1
var _remaining: float = 0.0
var _active: bool = false
var _dead_position: Vector3 = Vector3.ZERO


func init(p_player_id: int) -> void:
	player_id = p_player_id


func _ready() -> void:
	layer = 90
	visible = false
	EventBus.respawn_completed.connect(_on_respawn_completed)


func show_countdown(duration: float, dead_pos: Vector3) -> void:
	_remaining = duration
	_dead_position = dead_pos
	_active = true
	visible = true
	_hide_arrows()


func _process(delta: float) -> void:
	if not _active:
		return

	_remaining -= delta
	if _remaining <= 0.0:
		_remaining = 0.0

	countdown_label.text = "Respawn dans %ds" % ceili(_remaining)
	_update_arrows()


func _on_respawn_completed(pid: int) -> void:
	if pid != player_id:
		return
	_active = false
	visible = false


func _update_arrows() -> void:
	_hide_arrows()

	var camera := get_viewport().get_camera_3d()
	if not camera:
		return

	var viewport_size := get_viewport().get_visible_rect().size
	var center := viewport_size * 0.5

	var enemies: Array[Node3D] = []
	for t in get_tree().get_nodes_in_group(&"tanks"):
		if t is Tank and (t as Tank).player_id != player_id:
			enemies.append(t as Node3D)

	if enemies.is_empty():
		return

	# Aggregate direction toward all enemies
	var avg_dir := Vector2.ZERO
	for enemy in enemies:
		var screen_pos := camera.unproject_position(enemy.global_position)
		avg_dir += (screen_pos - center).normalized()

	if avg_dir.length() < 0.01:
		return

	avg_dir = avg_dir.normalized()

	# Show the arrow closest to the dominant direction
	var abs_x := absf(avg_dir.x)
	var abs_y := absf(avg_dir.y)

	if abs_x > abs_y:
		if avg_dir.x > 0.0:
			arrow_right.visible = true
		else:
			arrow_left.visible = true
	else:
		if avg_dir.y > 0.0:
			arrow_down.visible = true
		else:
			arrow_up.visible = true


func _hide_arrows() -> void:
	arrow_up.visible = false
	arrow_down.visible = false
	arrow_left.visible = false
	arrow_right.visible = false
