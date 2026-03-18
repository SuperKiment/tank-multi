extends Node

## Autoload that instantiates the correct GameModeBase subclass from a
## GameModeConfig resource. Holds a reference to the active mode.

var active_mode: GameModeBase = null


func create_mode(config: GameModeConfig) -> GameModeBase:
	_destroy_active()

	var mode: GameModeBase = null
	match config.mode:
		GameModeConfig.Mode.DEATHMATCH:
			mode = Deathmatch.new()
		GameModeConfig.Mode.LTS:
			mode = LastTankStanding.new()
		GameModeConfig.Mode.CTF:
			mode = CaptureTheFlag.new()
		GameModeConfig.Mode.KING_OF_HILL:
			mode = KingOfHill.new()
		GameModeConfig.Mode.COIN_COLLECT:
			mode = CoinCollect.new()
		GameModeConfig.Mode.REGICIDE:
			mode = Regicide.new()
		GameModeConfig.Mode.HORDE:
			mode = Horde.new()
		GameModeConfig.Mode.DEFENSE:
			mode = DefenseMode.new()
		GameModeConfig.Mode.BOSS_RUSH:
			mode = BossRush.new()
		GameModeConfig.Mode.TRAITOR:
			mode = TraitorMode.new()

	if not mode:
		push_error("GameModeFactory: unknown mode %s" % config.mode)
		return null

	mode.name = "ActiveGameMode"
	add_child(mode)
	mode.setup(config)
	active_mode = mode
	return mode


func get_active_mode() -> GameModeBase:
	return active_mode


func _destroy_active() -> void:
	if active_mode and is_instance_valid(active_mode):
		active_mode.stop_round()
		active_mode.queue_free()
		active_mode = null
