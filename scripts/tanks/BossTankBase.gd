class_name BossTankBase
extends TankAI

## Base class for all boss tanks. Extends TankAI with:
## - init_boss() for BossRush integration
## - HP change broadcasts for HUD boss health bar
## - Enlarged visual scale
## - HARD difficulty by default, no flee behavior

var boss_name: String = "Boss"


func _ready() -> void:
	super._ready()
	add_to_group(&"boss")
	difficulty = Difficulty.HARD
	_apply_difficulty(Difficulty.HARD)
	flee_hp_ratio = 0.0  # Bosses don't flee
	detection_range = 30.0
	fire_range = 20.0


## Called by BossRush._spawn_boss().
func init_boss(boss_id: int, hp_mult: float, damage_mult: float, speed_mult: float) -> void:
	player_id = boss_id
	device_id = -999

	if tank_data:
		tank_data = tank_data.duplicate()
		tank_data.max_hp *= hp_mult
		tank_data.damage_multiplier *= damage_mult
		tank_data.move_speed *= speed_mult
		hp = tank_data.max_hp

	_broadcast_hp()


## Override take_damage to broadcast HP changes.
func take_damage(amount: float, from_projectile: Node3D = null) -> void:
	super.take_damage(amount, from_projectile)
	_broadcast_hp()


func _broadcast_hp() -> void:
	if tank_data:
		EventBus.boss_hp_changed.emit(hp, tank_data.max_hp)
