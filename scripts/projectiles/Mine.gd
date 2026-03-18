class_name Mine
extends Projectile

## Stationary explosive. Sits on the ground, detonates 0.3s after a tank
## enters the detection area. Visually distinct per owner team.

const ARM_DELAY: float = 0.5
const TRIGGER_DELAY: float = 0.3

var _armed: bool = false
var _triggered: bool = false
var owner_team: int = 0


func _ready() -> void:
	# Don't call super — we override everything
	_direction = Vector3.ZERO
	if data:
		_lifetime_remaining = data.lifetime
		_bounces_remaining = 0

	detection.body_entered.connect(_on_mine_body_entered)
	_apply_visuals()

	# Arm after a short delay so it doesn't blow up on the owner
	var tw := create_tween()
	tw.tween_interval(ARM_DELAY)
	tw.tween_callback(func() -> void: _armed = true)


func _physics_process(delta: float) -> void:
	if not data:
		queue_free()
		return

	_lifetime_remaining -= delta
	if _lifetime_remaining <= 0.0:
		_detonate()


## No movement — speed is 0.
func _move_straight(_delta: float) -> void:
	pass


func _on_mine_body_entered(body: Node3D) -> void:
	if not _armed or _triggered:
		return
	if not (body is Tank):
		return
	if (body as Tank).player_id == owner_player_id:
		return

	_triggered = true
	# Flash warning then detonate
	if light:
		var tw := create_tween()
		tw.tween_property(light, "light_energy", 4.0, TRIGGER_DELAY)
		tw.tween_callback(_detonate)
	else:
		var tw := create_tween()
		tw.tween_interval(TRIGGER_DELAY)
		tw.tween_callback(_detonate)


func _detonate() -> void:
	if not data:
		_destroy()
		return
	var final_damage := data.damage * damage_multiplier
	_spawn_explosion()
	if data.explosion_radius > 0.0:
		_apply_area_damage(final_damage)
	_destroy()


func init(p_data: ProjectileData, p_owner_id: int, p_damage_mult: float = 1.0, p_color: Color = Color.WHITE) -> void:
	super(p_data, p_owner_id, p_damage_mult, p_color)


func set_team(team: int) -> void:
	owner_team = team


func _apply_visuals() -> void:
	super()
	# Make mine visually flat / distinct
	if mesh:
		mesh.scale = Vector3(1.5, 0.3, 1.5)
