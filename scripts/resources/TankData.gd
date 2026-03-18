class_name TankData
extends Resource

enum TankType {
	STANDARD,
	HEAVY,
	FAST,
	ARTILLERY,
	STEALTH,
}

@export var tank_type: TankType = TankType.STANDARD
@export var max_hp: float = 100.0
@export var move_speed: float = 5.0
@export var rotation_speed: float = 2.5
@export var fire_rate: float = 1.5
@export var damage_multiplier: float = 1.0
