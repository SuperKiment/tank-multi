class_name BalanceConfig
extends Resource

## Central balance configuration resource.
## All tweakable gameplay parameters live here.

# =========================================================================
# Projectiles — keyed by name
# =========================================================================

@export var projectiles: Dictionary = {
	"standard": { "speed": 22.0, "damage": 25.0, "bounce": 0, "lifetime": 3.0 },
	"heavy":    { "speed": 14.0, "damage": 50.0, "bounce": 0, "lifetime": 4.0 },
	"rimshot":  { "speed": 20.0, "damage": 15.0, "bounce": 3, "lifetime": 5.0 },
	"grenade":  { "speed": 16.0, "damage": 50.0, "radius": 3.5, "timer": 2.5 },
	"emp":      { "speed": 18.0, "damage": 5.0,  "stun_duration": 2.5 },
	"guided":   { "speed": 16.0, "damage": 35.0, "lifetime": 4.0 },
	"homing":   { "speed": 18.0, "damage": 40.0, "turn_speed": 2.5 },
	"napalm":   { "speed": 20.0, "damage": 12.0, "zone_duration": 4.0, "zone_tick": 6.0 },
}

# =========================================================================
# Tanks — keyed by type
# =========================================================================

@export var tanks: Dictionary = {
	"standard":  { "hp": 100.0, "speed": 5.0, "rot_speed": 2.5, "fire_rate": 1.5 },
	"heavy":     { "hp": 160.0, "speed": 3.5, "rot_speed": 1.8, "fire_rate": 0.8 },
	"fast":      { "hp": 60.0,  "speed": 8.0, "rot_speed": 4.0, "fire_rate": 2.5 },
	"stealth":   { "hp": 75.0,  "speed": 6.0, "rot_speed": 3.0, "fire_rate": 1.5 },
	"artillery": { "hp": 90.0,  "speed": 3.0, "rot_speed": 1.5, "fire_rate": 0.6 },
}

# =========================================================================
# Boosts
# =========================================================================

@export var nitro_impulse: float = 20.0
@export var stealth_duration: float = 5.0
@export var double_cannon_duration: float = 10.0
@export var rapid_fire_duration: float = 10.0
@export var earthquake_slow: float = 0.4
@export var earthquake_duration: float = 3.0

# =========================================================================
# Pickups
# =========================================================================

@export var pickup_spawn_interval: float = 8.0
@export var pickup_max_simultaneous: int = 5

# =========================================================================
# Horde
# =========================================================================

@export var horde_base_enemy_hp: float = 60.0
@export var horde_base_enemy_damage: float = 8.0
@export var horde_scale_per_wave: float = 0.15


# =========================================================================
# Accessors
# =========================================================================

func get_tank(type: String) -> Dictionary:
	return tanks.get(type, tanks.get("standard", {}))


func get_projectile(type: String) -> Dictionary:
	return projectiles.get(type, projectiles.get("standard", {}))


## Apply tank balance values onto a TankData resource (mutates in-place).
func apply_to_tank_data(data: TankData) -> void:
	var type_name := _tank_type_to_string(data.tank_type)
	var cfg := get_tank(type_name)
	data.max_hp = cfg.get("hp", data.max_hp)
	data.move_speed = cfg.get("speed", data.move_speed)
	data.rotation_speed = cfg.get("rot_speed", data.rotation_speed)
	data.fire_rate = cfg.get("fire_rate", data.fire_rate)


## Apply projectile balance values onto a ProjectileData resource (mutates in-place).
func apply_to_projectile_data(data: ProjectileData, type: String) -> void:
	var cfg := get_projectile(type)
	data.speed = cfg.get("speed", data.speed)
	data.damage = cfg.get("damage", data.damage)
	data.bounce_count = int(cfg.get("bounce", data.bounce_count))
	data.lifetime = cfg.get("lifetime", data.lifetime)
	if cfg.has("radius"):
		data.explosion_radius = cfg.get("radius", data.explosion_radius)


func _tank_type_to_string(type: TankData.TankType) -> String:
	match type:
		TankData.TankType.STANDARD: return "standard"
		TankData.TankType.HEAVY: return "heavy"
		TankData.TankType.FAST: return "fast"
		TankData.TankType.STEALTH: return "stealth"
		TankData.TankType.ARTILLERY: return "artillery"
	return "standard"
