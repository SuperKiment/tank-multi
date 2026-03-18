class_name PickupData
extends Resource

enum Type {
	NITRO,
	SHIELD,
	DOUBLE_CANNON,
	STEALTH,
	SPEED,
	AMMO_RIMSHOT,
	AMMO_HOMING,
	AMMO_EXPLOSIVE,
	REPAIR,
	TELEPORT,
	ANTIGRAV,
	PATINS,
	RAPID_FIRE,
	REFLECT,
	OVERCHARGE,
	WALL_PLACER,
	EARTHQUAKE,
	MAGNET_REPULSE,
}

@export var type: Type = Type.NITRO
@export var duration: float = 5.0
@export var icon_texture: Texture2D
