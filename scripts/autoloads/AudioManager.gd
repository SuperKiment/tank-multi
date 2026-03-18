extends Node

## Global audio manager with pooled AudioStreamPlayer3D for SFX,
## a dedicated player for music, and EventBus-driven automatic playback.

const MAX_SFX_PLAYERS := 16
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"

## Sound name → resource path mapping.
## Replace paths with actual .wav/.ogg files when available.
const SOUND_PATHS: Dictionary = {
	"shoot_standard": "res://assets/audio/shoot_standard.ogg",
	"shoot_heavy": "res://assets/audio/shoot_heavy.ogg",
	"shoot_missile": "res://assets/audio/shoot_missile.ogg",
	"explosion_small": "res://assets/audio/explosion_small.ogg",
	"explosion_large": "res://assets/audio/explosion_large.ogg",
	"tank_hit": "res://assets/audio/tank_hit.ogg",
	"tank_destroyed": "res://assets/audio/tank_destroyed.ogg",
	"pickup_collect": "res://assets/audio/pickup_collect.ogg",
	"emp_hit": "res://assets/audio/emp_hit.ogg",
	"engine_loop": "res://assets/audio/engine_loop.ogg",
}

var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _sfx_index: int = 0
var _sound_cache: Dictionary = {} # path -> AudioStream (or null if missing)
var _music_player: AudioStreamPlayer = null
var _music_tween: Tween = null


func _ready() -> void:
	# Create SFX pool
	for i in MAX_SFX_PLAYERS:
		var player := AudioStreamPlayer3D.new()
		player.bus = SFX_BUS
		player.max_distance = 60.0
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		_sfx_pool.append(player)

	# Create music player
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS
	_music_player.volume_db = 0.0
	add_child(_music_player)

	# Connect EventBus
	EventBus.explosion_triggered.connect(_on_explosion)
	EventBus.tank_killed.connect(_on_tank_killed)
	EventBus.pickup_collected.connect(_on_pickup_collected)
	EventBus.emp_hit.connect(_on_emp_hit)


# =========================================================================
# Public API
# =========================================================================

func play_sfx(sound_name: String, pos: Vector3) -> void:
	var stream := _get_stream(sound_name)
	if not stream:
		return

	var player := _get_next_player()
	player.stream = stream
	player.global_position = pos
	player.pitch_scale = 1.0
	player.play()


func play_sfx_pitched(sound_name: String, pos: Vector3, pitch: float) -> void:
	var stream := _get_stream(sound_name)
	if not stream:
		return

	var player := _get_next_player()
	player.stream = stream
	player.global_position = pos
	player.pitch_scale = pitch
	player.play()


func play_music(stream: AudioStream, fade_in: float = 1.0) -> void:
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()

	# Fade out current music if playing
	if _music_player.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -40.0, 0.5)
		_music_tween.tween_callback(func() -> void:
			_music_player.stop()
			_start_music(stream, fade_in)
		)
	else:
		_start_music(stream, fade_in)


func stop_music(fade_out: float = 1.0) -> void:
	if not _music_player.playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_out)
	_music_tween.tween_callback(_music_player.stop)


# =========================================================================
# Internal
# =========================================================================

func _start_music(stream: AudioStream, fade_in: float) -> void:
	_music_player.stream = stream
	_music_player.volume_db = -40.0
	_music_player.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", 0.0, fade_in)


func _get_next_player() -> AudioStreamPlayer3D:
	# Round-robin, prefer stopped players
	for i in MAX_SFX_PLAYERS:
		var idx := (_sfx_index + i) % MAX_SFX_PLAYERS
		if not _sfx_pool[idx].playing:
			_sfx_index = (idx + 1) % MAX_SFX_PLAYERS
			return _sfx_pool[idx]
	# All busy — steal oldest
	var player := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % MAX_SFX_PLAYERS
	return player


func _get_stream(sound_name: String) -> AudioStream:
	if _sound_cache.has(sound_name):
		return _sound_cache[sound_name]

	var path: String = SOUND_PATHS.get(sound_name, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		_sound_cache[sound_name] = null
		return null

	var stream: AudioStream = load(path)
	_sound_cache[sound_name] = stream
	return stream


# =========================================================================
# EventBus handlers
# =========================================================================

func _on_explosion(pos: Vector3, radius: float) -> void:
	if radius > 3.0:
		play_sfx("explosion_large", pos)
	elif radius > 0.0:
		play_sfx("explosion_small", pos)


func _on_tank_killed(victim_id: int, _killer_id: int) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == victim_id:
			play_sfx("tank_destroyed", tank.global_position)
			return


func _on_pickup_collected(player_id: int, _pickup_type: StringName) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == player_id:
			play_sfx("pickup_collect", tank.global_position)
			return


func _on_emp_hit(target_id: int, _source_id: int) -> void:
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == target_id:
			play_sfx("emp_hit", tank.global_position)
			return
