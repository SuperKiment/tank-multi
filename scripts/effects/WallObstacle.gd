class_name WallObstacle
extends StaticBody3D

## Temporary wall placed by WALL_PLACER pickup. Lasts 8 seconds then fades.

const LIFETIME: float = 8.0
const BLINK_START: float = 2.0

var owner_player_id: int = -1
var _elapsed: float = 0.0

@onready var mesh: MeshInstance3D = $Mesh


func init(p_owner_id: int) -> void:
	owner_player_id = p_owner_id


func _process(delta: float) -> void:
	_elapsed += delta

	# Blink when about to expire
	if _elapsed > LIFETIME - BLINK_START and mesh:
		mesh.visible = fmod(_elapsed, 0.25) > 0.12

	if _elapsed >= LIFETIME:
		queue_free()
