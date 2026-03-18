class_name GameModeBase
extends Node

## Abstract base class for all game modes. Subclasses override the virtual
## methods to define win conditions, scoring, and round flow.
##
## Lifecycle:
##   1. GameManager creates the mode via GameModeFactory
##   2. GameManager calls setup(config) once
##   3. Each round: start_round() → _on_round_tick(delta) each frame → round
##      ends when _check_win_condition() returns true or time runs out
##   4. _on_round_end() for cleanup

var config: GameModeConfig
var round_time_remaining: float = 0.0
var round_active: bool = false
var scores: Dictionary = {} # player_id -> int


func _ready() -> void:
	EventBus.tank_killed.connect(_on_tank_killed_signal)
	EventBus.pickup_collected.connect(_on_pickup_collected_signal)
	set_process(false)


# =========================================================================
# Public API (called by GameManager)
# =========================================================================

func setup(p_config: GameModeConfig) -> void:
	config = p_config
	scores.clear()
	_setup()


func start_round() -> void:
	round_time_remaining = config.time_limit
	round_active = true
	scores.clear()
	set_process(true)
	_on_round_start()


func stop_round() -> void:
	round_active = false
	set_process(false)
	_on_round_end()


func get_scores() -> Dictionary:
	return _get_scores()


# =========================================================================
# Frame tick
# =========================================================================

func _process(delta: float) -> void:
	if not round_active:
		return

	round_time_remaining -= delta
	_on_round_tick(delta)

	if round_time_remaining <= 0.0:
		_time_expired()
		return

	if _check_win_condition():
		var winner_id := _get_round_winner()
		stop_round()
		EventBus.round_ended.emit(winner_id)


# =========================================================================
# Signal handlers
# =========================================================================

func _on_tank_killed_signal(victim_id: int, killer_id: int) -> void:
	if not round_active:
		return
	_on_tank_killed(killer_id, victim_id)


func _on_pickup_collected_signal(player_id: int, pickup_type: StringName) -> void:
	if not round_active:
		return
	_on_pickup_collected(player_id, pickup_type)


# =========================================================================
# Virtual methods — override in subclasses
# =========================================================================

## Called once after config is set. Initialize mode-specific state.
func _setup() -> void:
	pass


## Called at the start of each round.
func _on_round_start() -> void:
	pass


## Called every frame while the round is active.
func _on_round_tick(_delta: float) -> void:
	pass


## Called when a tank is killed. Update scores, track eliminations, etc.
func _on_tank_killed(_killer_id: int, _victim_id: int) -> void:
	pass


## Called when a pickup is collected. For modes like COIN_COLLECT.
func _on_pickup_collected(_player_id: int, _pickup_type: StringName) -> void:
	pass


## Return true when a winner has been determined.
func _check_win_condition() -> bool:
	return false


## Return the player_id of the round winner, or -1 for draw.
func _get_round_winner() -> int:
	if scores.is_empty():
		return -1
	var best_id := -1
	var best_score := -1
	for pid: int in scores:
		if scores[pid] > best_score:
			best_score = scores[pid]
			best_id = pid
	return best_id


## Return the current score dictionary.
func _get_scores() -> Dictionary:
	return scores


## Called when the round time runs out. Default: end with highest scorer.
func _time_expired() -> void:
	var winner_id := _get_round_winner()
	stop_round()
	EventBus.round_ended.emit(winner_id)


## Called at the end of a round for cleanup.
func _on_round_end() -> void:
	pass


# =========================================================================
# Respawn helper
# =========================================================================

## Requests a respawn after config.respawn_delay seconds.
func _request_respawn(player_id: int) -> void:
	if not config.respawn_allowed:
		return
	var tw := create_tween()
	tw.tween_interval(config.respawn_delay)
	tw.tween_callback(func() -> void:
		if round_active:
			EventBus.respawn_requested.emit(player_id)
	)
