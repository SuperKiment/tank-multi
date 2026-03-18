extends Node

enum Phase { LOBBY, ROUND_INTRO, PLAYING, ROUND_END, SESSION_END }

var current_phase: Phase = Phase.LOBBY
var current_config: GameModeConfig = null
var current_round: int = 0
var max_rounds: int = 3
var active_mode: GameModeBase = null
var cumulative_scores: Dictionary = {} # player_id -> { kills, deaths, score, damage_dealt }

# --- Balance ---
var balance: BalanceConfig = preload("res://scripts/resources/instances/balance_config.tres")

# --- Transition layer ---
var _transition_layer: CanvasLayer
var _transition_rect: ColorRect
var _transition_tween: Tween

# --- Tank scene mapping ---
const TANK_SCENES: Dictionary = {
	&"default": "res://scenes/tanks/Tank.tscn",
	&"heavy": "res://scenes/tanks/HeavyTank.tscn",
	&"fast": "res://scenes/tanks/FastTank.tscn",
	&"stealth": "res://scenes/tanks/StealthTank.tscn",
	&"artillery": "res://scenes/tanks/ArtilleryTank.tscn",
}

var _map_path: String = ""


func _ready() -> void:
	EventBus.round_ended.connect(_on_round_ended)
	_create_transition_layer()


# =========================================================================
# Transition overlay
# =========================================================================

func _create_transition_layer() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 100
	add_child(_transition_layer)

	_transition_rect = ColorRect.new()
	_transition_rect.color = Color(0, 0, 0, 1)
	_transition_rect.anchors_preset = Control.PRESET_FULL_RECT
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.modulate.a = 0.0
	_transition_layer.add_child(_transition_rect)


## Fade to black, call mid_callback, then fade from black.
func _transition(mid_callback: Callable, duration: float = 0.4) -> void:
	if _transition_tween and _transition_tween.is_running():
		_transition_tween.kill()

	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_transition_tween = create_tween()
	_transition_tween.tween_property(_transition_rect, "modulate:a", 1.0, duration * 0.5)
	_transition_tween.tween_callback(mid_callback)
	_transition_tween.tween_property(_transition_rect, "modulate:a", 0.0, duration * 0.5)
	_transition_tween.tween_callback(func() -> void:
		_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


# =========================================================================
# Public API
# =========================================================================

func start_game(config: GameModeConfig, rounds: int = 3, map_path: String = "") -> void:
	current_config = config
	max_rounds = rounds
	current_round = 0
	cumulative_scores.clear()
	_map_path = map_path

	EventBus.game_mode_changed.emit(_mode_to_string(config.mode))

	# Load the map then start first round
	if not _map_path.is_empty():
		# Extract map name from path for MapManager
		var map_name := _map_path.get_file().get_basename()
		MapManager.load_map(map_name)

	_start_round()


func restart_same_config() -> void:
	if current_config:
		start_game(current_config, max_rounds, _map_path)


func go_to_lobby() -> void:
	_transition(func() -> void:
		_cleanup_round()
		_set_phase(Phase.LOBBY)
		PlayerManager.reset_scores()
		cumulative_scores.clear()
		# Return to lobby scene
		get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")
	)


func get_scores() -> Dictionary:
	if active_mode:
		return active_mode.get_scores()
	return {}


# =========================================================================
# Round flow
# =========================================================================

func _start_round() -> void:
	_transition(func() -> void:
		current_round += 1
		_set_phase(Phase.ROUND_INTRO)

		# Spawn tanks
		_spawn_player_tanks()

		# Create game mode
		active_mode = GameModeFactory.create_mode(current_config)

		# Show announcement and wait before starting play
		var hud := _get_hud()
		if hud:
			hud.show_announcement("Round %d / %d" % [current_round, max_rounds], 2.0)

		# Timer: 2s intro then start playing
		var tw := create_tween()
		tw.tween_interval(2.0)
		tw.tween_callback(_begin_playing)
	)


func _begin_playing() -> void:
	_set_phase(Phase.PLAYING)

	if active_mode:
		active_mode.start_round()

	EventBus.round_started.emit(current_round)


func _on_round_ended(winner_id: int) -> void:
	if current_phase != Phase.PLAYING:
		return

	_set_phase(Phase.ROUND_END)

	# Slow motion on final kill
	SlowMoManager.slow_motion(1.5)

	# Accumulate scores
	_accumulate_scores()

	# Show round scores after slow-mo finishes
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(func() -> void:
		var score_screen := _get_score_screen()
		if score_screen:
			var round_scores: Dictionary = {}
			if active_mode:
				round_scores = active_mode.get_scores()
			score_screen.show_scores(round_scores, false)

		# Stop the mode
		if active_mode:
			active_mode.stop_round()

		if current_round < max_rounds:
			# Wait 5s on score screen then next round
			var tw2 := create_tween()
			tw2.tween_interval(5.0)
			tw2.tween_callback(func() -> void:
				var ss := _get_score_screen()
				if ss:
					ss.visible = false
				_cleanup_tanks()
				_start_round()
			)
		else:
			# Wait 3s then end session
			var tw2 := create_tween()
			tw2.tween_interval(3.0)
			tw2.tween_callback(func() -> void:
				var ss := _get_score_screen()
				if ss:
					ss.visible = false
				_end_session()
			)
	)


func _end_session() -> void:
	_set_phase(Phase.SESSION_END)

	_cleanup_tanks()

	var score_screen := _get_score_screen()
	if score_screen:
		score_screen.show_scores(cumulative_scores, true)


# =========================================================================
# Tank spawning
# =========================================================================

func _spawn_player_tanks() -> void:
	# Clean up old tanks first
	_cleanup_tanks()

	var player_ids := PlayerManager.get_all_player_ids()
	for i in player_ids.size():
		var pid: int = player_ids[i]
		var pdata: PlayerManager.PlayerData = PlayerManager.get_player(pid)
		if not pdata:
			continue

		var tank_type: StringName = pdata.tank_type
		var scene_path: String = TANK_SCENES.get(tank_type, TANK_SCENES[&"default"])

		if not ResourceLoader.exists(scene_path):
			scene_path = TANK_SCENES[&"default"]

		var scene: PackedScene = load(scene_path)
		var tank: Tank = scene.instantiate() as Tank
		if not tank:
			continue

		var spawn_pos := MapManager.get_spawn_position(i)
		tank.init(pdata.device_id, pid, tank.tank_data, tank.default_projectile)
		get_tree().root.add_child(tank)
		tank.global_position = spawn_pos

		# Set team color
		var color := _get_player_color(pid)
		if tank.has_method(&"set_team_color"):
			tank.set_team_color(color)


func _cleanup_tanks() -> void:
	# Clean both alive and dead tanks
	for node in get_tree().root.get_children():
		if node is Tank and is_instance_valid(node):
			# Also clean up any respawn indicator
			if node._respawn_indicator and is_instance_valid(node._respawn_indicator):
				node._respawn_indicator.queue_free()
			node.queue_free()


func _cleanup_round() -> void:
	if active_mode:
		active_mode.stop_round()
		active_mode = null
	_cleanup_tanks()


# =========================================================================
# Score accumulation
# =========================================================================

func _accumulate_scores() -> void:
	if not active_mode:
		return

	var round_scores := active_mode.get_scores()
	for pid: int in round_scores:
		var rs: Dictionary = round_scores[pid]
		if not cumulative_scores.has(pid):
			cumulative_scores[pid] = { "kills": 0, "deaths": 0, "score": 0, "damage_dealt": 0.0 }

		var cs: Dictionary = cumulative_scores[pid]
		cs["kills"] = cs.get("kills", 0) + rs.get("kills", 0)
		cs["deaths"] = cs.get("deaths", 0) + rs.get("deaths", 0)
		cs["score"] = cs.get("score", 0) + rs.get("score", 0)
		cs["damage_dealt"] = cs.get("damage_dealt", 0.0) + rs.get("damage_dealt", 0.0)


# =========================================================================
# Node finders
# =========================================================================

func _get_hud() -> HUD:
	var nodes := get_tree().get_nodes_in_group(&"hud")
	if not nodes.is_empty() and nodes[0] is HUD:
		return nodes[0] as HUD
	# Fallback: find by class
	for node in get_tree().root.get_children():
		if node is HUD:
			return node as HUD
	return null


func _get_score_screen() -> ScoreScreen:
	var nodes := get_tree().get_nodes_in_group(&"score_screen")
	if not nodes.is_empty() and nodes[0] is ScoreScreen:
		return nodes[0] as ScoreScreen
	for node in get_tree().root.get_children():
		if node is ScoreScreen:
			return node as ScoreScreen
	return null


func _get_player_color(pid: int) -> Color:
	const COLORS: Array[Color] = [
		Color(0.2, 0.6, 1.0),
		Color(1.0, 0.3, 0.2),
		Color(0.2, 0.9, 0.3),
		Color(1.0, 0.85, 0.1),
	]
	return COLORS[pid % COLORS.size()]


# =========================================================================
# Phase management
# =========================================================================

func _set_phase(phase: Phase) -> void:
	current_phase = phase
	EventBus.phase_changed.emit(_phase_to_string(phase))


func _phase_to_string(phase: Phase) -> StringName:
	match phase:
		Phase.LOBBY: return &"lobby"
		Phase.ROUND_INTRO: return &"round_intro"
		Phase.PLAYING: return &"playing"
		Phase.ROUND_END: return &"round_end"
		Phase.SESSION_END: return &"session_end"
	return &"unknown"


func _mode_to_string(mode: GameModeConfig.Mode) -> StringName:
	match mode:
		GameModeConfig.Mode.DEATHMATCH: return &"deathmatch"
		GameModeConfig.Mode.LTS: return &"lts"
		GameModeConfig.Mode.CTF: return &"ctf"
		GameModeConfig.Mode.KING_OF_HILL: return &"king_of_hill"
		GameModeConfig.Mode.COIN_COLLECT: return &"coin_collect"
		GameModeConfig.Mode.REGICIDE: return &"regicide"
		GameModeConfig.Mode.HORDE: return &"horde"
		GameModeConfig.Mode.DEFENSE: return &"defense"
		GameModeConfig.Mode.BOSS_RUSH: return &"boss_rush"
		GameModeConfig.Mode.TRAITOR: return &"traitor"
	return &"unknown"
