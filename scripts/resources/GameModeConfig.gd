class_name GameModeConfig
extends Resource

enum Mode {
	DEATHMATCH,
	LTS,
	CTF,
	KING_OF_HILL,
	COIN_COLLECT,
	REGICIDE,
	HORDE,
	DEFENSE,
	BOSS_RUSH,
	TRAITOR,
}

@export var mode: Mode = Mode.DEATHMATCH
@export var score_limit: int = 10
@export var time_limit: float = 300.0
@export var team_count: int = 0
@export var respawn_allowed: bool = true
@export var respawn_delay: float = 3.0
@export var initial_lives: int = 3
@export var coins_on_death: int = 5

# --- Co-op settings ---
@export var wave_respite_time: float = 10.0
@export var boss_count: int = 3
@export var base_hp: float = 500.0
