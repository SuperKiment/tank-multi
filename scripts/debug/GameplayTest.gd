extends CanvasLayer

## Debug panel toggled with F2. Provides spawn/pickup/projectile/mode testing,
## live stats, and EventBus signal log.

@onready var panel: Panel = $Panel
@onready var tabs: TabContainer = $Panel/TabContainer
@onready var stats_label: Label = $Panel/TabContainer/Stats/StatsLabel
@onready var event_log: RichTextLabel = $Panel/TabContainer/EventLog/EventLogText

var _log_lines: int = 0
const MAX_LOG_LINES: int = 500


func _ready() -> void:
	layer = 99
	visible = false
	_connect_event_bus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_F2:
			if not OS.is_debug_build():
				return
			visible = not visible
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	_update_stats()


# =========================================================================
# Stats
# =========================================================================

func _update_stats() -> void:
	if not stats_label:
		return
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var draw_calls := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)

	stats_label.text = (
		"FPS: %.0f\n" % fps +
		"Nodes: %.0f\n" % nodes +
		"Objects: %.0f\n" % objects +
		"Static Mem: %.1f MB\n" % mem +
		"Draw Calls: %.0f\n" % draw_calls +
		"Tanks alive: %d\n" % get_tree().get_nodes_in_group(&"tanks").size() +
		"Phase: %s\n" % GameManager._phase_to_string(GameManager.current_phase) +
		"Round: %d / %d" % [GameManager.current_round, GameManager.max_rounds]
	)


# =========================================================================
# EventBus log
# =========================================================================

func _connect_event_bus() -> void:
	EventBus.tank_killed.connect(func(v: int, k: int) -> void: _log("tank_killed victim=%d killer=%d" % [v, k]))
	EventBus.damage_dealt.connect(func(t: int, s: int, a: float) -> void: _log("damage_dealt target=%d source=%d amount=%.1f" % [t, s, a]))
	EventBus.round_started.connect(func(r: int) -> void: _log("round_started round=%d" % r))
	EventBus.round_ended.connect(func(w: int) -> void: _log("round_ended winner=%d" % w))
	EventBus.pickup_collected.connect(func(p: int, t: StringName) -> void: _log("pickup_collected player=%d type=%s" % [p, t]))
	EventBus.pickup_spawned.connect(func(pos: Vector2, t: StringName) -> void: _log("pickup_spawned pos=%s type=%s" % [pos, t]))
	EventBus.phase_changed.connect(func(p: StringName) -> void: _log("phase_changed phase=%s" % p))
	EventBus.game_mode_changed.connect(func(m: StringName) -> void: _log("game_mode_changed mode=%s" % m))
	EventBus.player_joined.connect(func(p: int) -> void: _log("player_joined id=%d" % p))
	EventBus.player_left.connect(func(p: int) -> void: _log("player_left id=%d" % p))
	EventBus.emp_hit.connect(func(t: int, s: int) -> void: _log("emp_hit target=%d source=%d" % [t, s]))
	EventBus.respawn_requested.connect(func(p: int) -> void: _log("respawn_requested player=%d" % p))
	EventBus.respawn_completed.connect(func(p: int) -> void: _log("respawn_completed player=%d" % p))
	EventBus.flag_picked_up.connect(func(c: int, f: int) -> void: _log("flag_picked_up carrier=%d flag=%d" % [c, f]))
	EventBus.flag_dropped.connect(func(f: int, pos: Vector3) -> void: _log("flag_dropped flag=%d pos=%s" % [f, pos]))
	EventBus.flag_captured.connect(func(t: int, c: int) -> void: _log("flag_captured team=%d carrier=%d" % [t, c]))
	EventBus.flag_returned.connect(func(f: int) -> void: _log("flag_returned flag=%d" % f))
	EventBus.king_changed.connect(func(k: int) -> void: _log("king_changed king=%d" % k))
	EventBus.wave_started.connect(func(w: int, c: int) -> void: _log("wave_started wave=%d enemies=%d" % [w, c]))
	EventBus.wave_cleared.connect(func(w: int) -> void: _log("wave_cleared wave=%d" % w))
	EventBus.explosion_triggered.connect(func(pos: Vector3, r: float) -> void: _log("explosion pos=%s r=%.1f" % [pos, r]))
	EventBus.wall_destroyed.connect(func(pos: Vector3) -> void: _log("wall_destroyed pos=%s" % pos))
	EventBus.traitor_assigned.connect(func(t: int) -> void: _log("traitor_assigned id=%d" % t))
	EventBus.all_players_dead.connect(func() -> void: _log("all_players_dead"))
	EventBus.base_damaged.connect(func(hp: float, max_hp: float) -> void: _log("base_damaged hp=%.0f/%.0f" % [hp, max_hp]))
	EventBus.base_destroyed.connect(func() -> void: _log("base_destroyed"))
	EventBus.boss_spawned.connect(func(i: int, n: String, hp: float) -> void: _log("boss_spawned idx=%d name=%s hp=%.0f" % [i, n, hp]))
	EventBus.boss_defeated.connect(func(i: int) -> void: _log("boss_defeated idx=%d" % i))


func _log(msg: String) -> void:
	if not event_log:
		return
	var timestamp := "%.2f" % (Time.get_ticks_msec() / 1000.0)
	event_log.append_text("[color=gray][%s][/color] %s\n" % [timestamp, msg])
	_log_lines += 1
	if _log_lines > MAX_LOG_LINES:
		# Trim oldest lines
		event_log.clear()
		_log_lines = 0
		event_log.append_text("[color=yellow]--- Log trimmed ---[/color]\n")


# =========================================================================
# Spawn tab
# =========================================================================

func _on_spawn_standard_pressed() -> void:
	_spawn_tank(&"default")

func _on_spawn_heavy_pressed() -> void:
	_spawn_tank(&"heavy")

func _on_spawn_fast_pressed() -> void:
	_spawn_tank(&"fast")

func _on_spawn_stealth_pressed() -> void:
	_spawn_tank(&"stealth")

func _on_spawn_artillery_pressed() -> void:
	_spawn_tank(&"artillery")

func _on_spawn_ai_pressed() -> void:
	var ai_path := "res://scenes/tanks/TankAI.tscn"
	if not ResourceLoader.exists(ai_path):
		_log("[WARN] AI tank scene not found")
		return
	var scene: PackedScene = load(ai_path)
	var tank := scene.instantiate()
	get_tree().root.add_child(tank)
	tank.global_position = Vector3(0, 0, 0)
	_log("Spawned AI tank at origin")


func _spawn_tank(type: StringName) -> void:
	var scene_path: String = GameManager.TANK_SCENES.get(type, GameManager.TANK_SCENES[&"default"])
	if not ResourceLoader.exists(scene_path):
		_log("[WARN] Tank scene not found: %s" % scene_path)
		return
	var scene: PackedScene = load(scene_path)
	var tank: Tank = scene.instantiate() as Tank
	if tank:
		tank.init(-1, 99)  # Debug player
		get_tree().root.add_child(tank)
		tank.global_position = Vector3(0, 0, 0)
		_log("Spawned %s tank at origin" % type)


# =========================================================================
# Pickup tab
# =========================================================================

func _apply_pickup_to_tank0(type_name: String) -> void:
	var tanks := get_tree().get_nodes_in_group(&"tanks")
	if tanks.is_empty():
		_log("[WARN] No tanks in scene")
		return
	var tank: Tank = tanks[0] as Tank
	var pickup := PickupData.new()
	pickup.type = _pickup_name_to_enum(type_name)
	pickup.duration = 10.0
	tank.apply_pickup(pickup)
	_log("Applied %s to tank[0] (player=%d)" % [type_name, tank.player_id])


func _pickup_name_to_enum(n: String) -> PickupData.Type:
	match n:
		"nitro": return PickupData.Type.NITRO
		"shield": return PickupData.Type.SHIELD
		"double_cannon": return PickupData.Type.DOUBLE_CANNON
		"stealth": return PickupData.Type.STEALTH
		"speed": return PickupData.Type.SPEED
		"repair": return PickupData.Type.REPAIR
		"rapid_fire": return PickupData.Type.RAPID_FIRE
		"reflect": return PickupData.Type.REFLECT
		"overcharge": return PickupData.Type.OVERCHARGE
		"wall_placer": return PickupData.Type.WALL_PLACER
		"earthquake": return PickupData.Type.EARTHQUAKE
		"magnet": return PickupData.Type.MAGNET_REPULSE
		"antigrav": return PickupData.Type.ANTIGRAV
		"patins": return PickupData.Type.PATINS
		"teleport": return PickupData.Type.TELEPORT
	return PickupData.Type.NITRO


# Pickup button callbacks
func _on_pickup_nitro() -> void: _apply_pickup_to_tank0("nitro")
func _on_pickup_shield() -> void: _apply_pickup_to_tank0("shield")
func _on_pickup_double() -> void: _apply_pickup_to_tank0("double_cannon")
func _on_pickup_stealth() -> void: _apply_pickup_to_tank0("stealth")
func _on_pickup_speed() -> void: _apply_pickup_to_tank0("speed")
func _on_pickup_repair() -> void: _apply_pickup_to_tank0("repair")
func _on_pickup_rapid() -> void: _apply_pickup_to_tank0("rapid_fire")
func _on_pickup_reflect() -> void: _apply_pickup_to_tank0("reflect")
func _on_pickup_overcharge() -> void: _apply_pickup_to_tank0("overcharge")
func _on_pickup_wall() -> void: _apply_pickup_to_tank0("wall_placer")
func _on_pickup_earthquake() -> void: _apply_pickup_to_tank0("earthquake")
func _on_pickup_magnet() -> void: _apply_pickup_to_tank0("magnet")
func _on_pickup_antigrav() -> void: _apply_pickup_to_tank0("antigrav")
func _on_pickup_patins() -> void: _apply_pickup_to_tank0("patins")


# =========================================================================
# Projectile tab
# =========================================================================

const PROJ_SCENES: Dictionary = {
	"standard": "res://scenes/projectiles/Projectile.tscn",
	"rimshot": "res://scenes/projectiles/RimshotBullet.tscn",
	"grenade": "res://scenes/projectiles/Grenade.tscn",
	"homing": "res://scenes/projectiles/HomingMissile.tscn",
	"explosive": "res://scenes/projectiles/FragBomb.tscn",
	"emp": "res://scenes/projectiles/EMPBullet.tscn",
	"guided": "res://scenes/projectiles/GuidedMissile.tscn",
	"napalm": "res://scenes/projectiles/NapalmBullet.tscn",
	"mine": "res://scenes/projectiles/Mine.tscn",
	"drone": "res://scenes/projectiles/DroneBullet.tscn",
}

func _fire_projectile(type: String) -> void:
	var tanks := get_tree().get_nodes_in_group(&"tanks")
	if tanks.is_empty():
		_log("[WARN] No tanks to fire from")
		return
	var tank: Tank = tanks[0] as Tank
	var scene_path: String = PROJ_SCENES.get(type, PROJ_SCENES["standard"])
	if not ResourceLoader.exists(scene_path):
		_log("[WARN] Projectile scene not found: %s" % scene_path)
		return
	var scene: PackedScene = load(scene_path)
	var proj := scene.instantiate()
	if proj.has_method(&"init") and tank.default_projectile:
		proj.init(tank.default_projectile, tank.player_id, 1.0, tank.player_color)
	get_tree().root.add_child(proj)
	proj.global_position = tank.global_position + Vector3(0, 0.5, -2)
	proj.global_rotation = tank.global_rotation
	_log("Fired %s from tank[0]" % type)


func _on_proj_standard() -> void: _fire_projectile("standard")
func _on_proj_rimshot() -> void: _fire_projectile("rimshot")
func _on_proj_grenade() -> void: _fire_projectile("grenade")
func _on_proj_homing() -> void: _fire_projectile("homing")
func _on_proj_explosive() -> void: _fire_projectile("explosive")
func _on_proj_emp() -> void: _fire_projectile("emp")
func _on_proj_guided() -> void: _fire_projectile("guided")
func _on_proj_napalm() -> void: _fire_projectile("napalm")
func _on_proj_mine() -> void: _fire_projectile("mine")
func _on_proj_drone() -> void: _fire_projectile("drone")


# =========================================================================
# Mode tab
# =========================================================================

func _launch_mode(mode: GameModeConfig.Mode) -> void:
	var cfg := GameModeConfig.new()
	cfg.mode = mode
	cfg.score_limit = 5
	cfg.time_limit = 120.0
	cfg.respawn_allowed = true
	cfg.respawn_delay = 3.0
	GameManager.start_game(cfg, 1, "ArenaClassic")
	_log("Launched mode: %s" % GameManager._mode_to_string(mode))
	visible = false


func _on_mode_dm() -> void: _launch_mode(GameModeConfig.Mode.DEATHMATCH)
func _on_mode_lts() -> void: _launch_mode(GameModeConfig.Mode.LTS)
func _on_mode_ctf() -> void: _launch_mode(GameModeConfig.Mode.CTF)
func _on_mode_koth() -> void: _launch_mode(GameModeConfig.Mode.KING_OF_HILL)
func _on_mode_coin() -> void: _launch_mode(GameModeConfig.Mode.COIN_COLLECT)
func _on_mode_regicide() -> void: _launch_mode(GameModeConfig.Mode.REGICIDE)
func _on_mode_horde() -> void: _launch_mode(GameModeConfig.Mode.HORDE)
func _on_mode_defense() -> void: _launch_mode(GameModeConfig.Mode.DEFENSE)
func _on_mode_boss() -> void: _launch_mode(GameModeConfig.Mode.BOSS_RUSH)
func _on_mode_traitor() -> void: _launch_mode(GameModeConfig.Mode.TRAITOR)
