class_name IceArena
extends BaseMap

## Ice arena — zero friction on all CharacterBody3D.
## Strong inertia. Semi-transparent ice block obstacles.
## ShrinkingZone activates at mid-round.

const SHRINK_ACTIVATE_TIME: float = 60.0  ## Seconds into round

@onready var shrinking_zone: ShrinkingZone = $ShrinkingZone

var _round_elapsed: float = 0.0
var _zone_activated: bool = false


func _setup() -> void:
	# ShrinkingZone starts inactive — activated at SHRINK_ACTIVATE_TIME
	if shrinking_zone:
		shrinking_zone.set_process(false)
		shrinking_zone.visible = false


func _on_round_start() -> void:
	_round_elapsed = 0.0
	_zone_activated = false

	# Apply ice friction to all tanks
	_apply_ice_physics()


func _on_round_tick(delta: float) -> void:
	_round_elapsed += delta

	# Activate shrinking zone mid-match
	if not _zone_activated and _round_elapsed >= SHRINK_ACTIVATE_TIME:
		_zone_activated = true
		if shrinking_zone:
			shrinking_zone.set_process(true)
			shrinking_zone.visible = true
		emit_map_event(&"zone_activated", {time = _round_elapsed})

	# Continuously enforce ice physics on new tanks
	_apply_ice_physics()


## Zero out floor friction — tanks slide with inertia.
## We set patins_active on all tanks to simulate ice.
func _apply_ice_physics() -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if not tank.patins_active:
			tank.patins_active = true
			tank._patins_velocity = tank.velocity
