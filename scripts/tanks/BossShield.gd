class_name BossShield
extends BossTankBase

## Boss 1: Shield Guardian — 400 HP
## Phase 1: Front shield active — immune to damage except on flanks (side hitboxes).
## Phase 2 (< 50% HP): Shield drops, spams mines + rapid fire.
## Visual: red/orange pulsing aura.

enum Phase { SHIELDED, ENRAGED }

const MINE_SCENE_PATH := "res://scenes/projectiles/Mine.tscn"
const MINE_INTERVAL: float = 1.5
const PHASE2_FIRE_RATE_MULT: float = 2.5
const PHASE2_HP_RATIO: float = 0.5

var _phase: Phase = Phase.SHIELDED
var _mine_scene: PackedScene = null
var _mine_timer: float = 0.0

# --- Nodes set in _ready ---
var _shield_mesh: MeshInstance3D = null
var _aura_light: OmniLight3D = null
var _flank_hitbox_left: Area3D = null
var _flank_hitbox_right: Area3D = null


func _ready() -> void:
	super._ready()
	boss_name = "Shield Guardian"

	if ResourceLoader.exists(MINE_SCENE_PATH):
		_mine_scene = load(MINE_SCENE_PATH)

	_shield_mesh = get_node_or_null("ShieldMesh")
	_aura_light = get_node_or_null("AuraLight")
	_flank_hitbox_left = get_node_or_null("FlankHitboxLeft")
	_flank_hitbox_right = get_node_or_null("FlankHitboxRight")

	# Connect flank hitboxes — projectiles entering these deal damage
	if _flank_hitbox_left:
		_flank_hitbox_left.body_entered.connect(_on_flank_hit)
	if _flank_hitbox_right:
		_flank_hitbox_right.body_entered.connect(_on_flank_hit)


func _process(delta: float) -> void:
	super._process(delta)

	# Aura pulsing
	if _aura_light:
		var pulse := 2.0 + sin(Time.get_ticks_msec() * 0.005) * 1.5
		_aura_light.light_energy = pulse

	# Phase transition
	if _phase == Phase.SHIELDED and tank_data and hp < tank_data.max_hp * PHASE2_HP_RATIO:
		_enter_enraged()

	# Mine spam in phase 2
	if _phase == Phase.ENRAGED:
		_mine_timer -= delta
		if _mine_timer <= 0.0:
			_mine_timer = MINE_INTERVAL
			_spawn_mine_behind()


## In SHIELDED phase, override take_damage to block frontal hits.
## Only flank hitbox impacts bypass the shield.
func take_damage(amount: float, from_projectile: Node3D = null) -> void:
	if _phase == Phase.SHIELDED:
		# Check if damage comes from the flanks (called by _on_flank_hit)
		# Direct calls to take_damage from non-flank sources are blocked
		if not _is_flank_damage:
			# Flash shield to show it blocked
			_flash_shield_visual()
			return

	_is_flank_damage = false
	super.take_damage(amount, from_projectile)

## Internal flag set by flank hit handler before calling take_damage.
var _is_flank_damage: bool = false


func _on_flank_hit(body: Node3D) -> void:
	if not body is Projectile:
		return
	var proj := body as Projectile
	if proj.owner_player_id == player_id:
		return

	# Mark as flank damage so take_damage doesn't block it
	_is_flank_damage = true
	var dmg := proj.data.damage * proj.damage_multiplier if proj.data else 25.0
	take_damage(dmg, proj)
	proj._destroy()


func _enter_enraged() -> void:
	_phase = Phase.ENRAGED
	fire_rate_mult = PHASE2_FIRE_RATE_MULT
	aim_spread_deg = 5.0

	# Drop shield visual
	if _shield_mesh:
		var tw := create_tween()
		tw.tween_property(_shield_mesh, "scale", Vector3.ZERO, 0.5)
		tw.tween_callback(func() -> void: _shield_mesh.visible = false)

	# Aura intensifies
	if _aura_light:
		_aura_light.light_color = Color(1, 0.3, 0, 1)
		_aura_light.omni_range = 8.0


func _flash_shield_visual() -> void:
	if not _shield_mesh:
		return
	var tw := create_tween()
	tw.tween_property(_shield_mesh, "scale", Vector3(1.3, 1.3, 1.3), 0.05)
	tw.tween_property(_shield_mesh, "scale", Vector3.ONE, 0.15)


func _spawn_mine_behind() -> void:
	if not _mine_scene:
		return

	var mine: Node3D = _mine_scene.instantiate()
	var behind := global_transform.basis.z.normalized()  # +Z is behind
	mine.global_position = global_position + behind * 2.0
	mine.global_position.y = 0.0

	if mine.has_method(&"init"):
		var mine_data: ProjectileData = ProjectileData.new()
		mine_data.damage = 30.0
		mine_data.explosion_radius = 3.0
		mine_data.lifetime = 15.0
		mine_data.speed = 0.0
		mine.init(mine_data, player_id, tank_data.damage_multiplier, player_color)

	get_tree().root.call_deferred(&"add_child", mine)


## Override state evaluation — boss always attacks, never patrols.
func _evaluate_state() -> void:
	_target_tank = _find_nearest_player_tank()
	if _target_tank:
		var dist := global_position.distance_to(_target_tank.global_position)
		if dist <= fire_range:
			state = State.ATTACK
		else:
			state = State.CHASE
	else:
		state = State.PATROL
