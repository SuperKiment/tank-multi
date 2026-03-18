class_name FragBomb
extends Projectile

## On impact or lifetime expiry, spawns 5 standard projectiles in a radial
## pattern (72° apart) on the XZ plane.

const FRAG_COUNT: int = 5
const FRAG_SCENE_PATH := "res://scenes/projectiles/Projectile.tscn"
const FRAG_DATA_PATH := "res://scripts/resources/instances/projectile_standard.tres"

var _has_fragmented: bool = false


func _impact(target: Node3D) -> void:
	var final_damage := data.damage * damage_multiplier

	if target is Tank:
		(target as Tank).take_damage(final_damage)
		hit.emit(target, data)

	if data and data.explodes_on_impact:
		_spawn_explosion()

	_fragment()
	_destroy()


func _expire() -> void:
	if data and data.explodes_on_impact:
		_spawn_explosion()
		if data.explosion_radius > 0.0:
			_apply_area_damage(data.damage * damage_multiplier)
	_fragment()
	_destroy()


func _fragment() -> void:
	if _has_fragmented:
		return
	_has_fragmented = true

	if not ResourceLoader.exists(FRAG_SCENE_PATH):
		return

	var frag_scene: PackedScene = load(FRAG_SCENE_PATH)
	var frag_data: ProjectileData = null
	if ResourceLoader.exists(FRAG_DATA_PATH):
		frag_data = load(FRAG_DATA_PATH)

	var angle_step := TAU / FRAG_COUNT

	for i in FRAG_COUNT:
		var angle := angle_step * i
		var dir := Vector3(sin(angle), 0.0, cos(angle))

		var frag: Projectile = frag_scene.instantiate()
		frag.global_position = global_position + dir * 0.3
		# Orient frag to face outward
		frag.look_at_from_position(frag.global_position, frag.global_position + dir, Vector3.UP)

		if frag_data:
			frag.init(frag_data, owner_player_id, damage_multiplier * 0.5, player_color)
		else:
			frag.init(data, owner_player_id, damage_multiplier * 0.4, player_color)

		get_tree().root.call_deferred(&"add_child", frag)
