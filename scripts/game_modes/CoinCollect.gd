class_name CoinCollect
extends GameModeBase

## On tank death, spawn N CoinPickup at its position.
## Each coin = 1 point. Dead tank respawns. Win at score_limit.

const COIN_SCENE_PATH := "res://scenes/pickups/CoinPickup.tscn"
const COIN_SCATTER_RADIUS: float = 2.0

var _coin_scene: PackedScene = null


func _setup() -> void:
	if ResourceLoader.exists(COIN_SCENE_PATH):
		_coin_scene = load(COIN_SCENE_PATH)


func _on_round_start() -> void:
	for pid: int in PlayerManager.get_all_player_ids():
		scores[pid] = 0


func _on_tank_killed(killer_id: int, victim_id: int) -> void:
	# Spawn coins at victim position
	var death_pos := Vector3.ZERO
	for tank: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if tank.player_id == victim_id:
			death_pos = tank.global_position
			break

	_spawn_coins(death_pos, config.coins_on_death)

	# Respawn victim
	_request_respawn(victim_id)


func _on_pickup_collected(player_id: int, pickup_type: StringName) -> void:
	if pickup_type == &"coin":
		scores[player_id] = scores.get(player_id, 0) + 1


func _check_win_condition() -> bool:
	for pid: int in scores:
		if scores[pid] >= config.score_limit:
			return true
	return false


func _spawn_coins(center: Vector3, count: int) -> void:
	if not _coin_scene:
		return

	var angle_step := TAU / count
	for i in count:
		var angle := angle_step * i + randf() * 0.3
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * COIN_SCATTER_RADIUS * randf_range(0.3, 1.0)
		var coin := _coin_scene.instantiate()
		coin.global_position = center + offset
		coin.global_position.y = 0.3
		get_tree().root.call_deferred(&"add_child", coin)
		EventBus.coin_spawned.emit(center + offset)
