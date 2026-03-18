class_name CoinPickup
extends Area3D

## A coin dropped on tank death in CoinCollect mode.
## Collected on contact with a tank. Awards 1 point via EventBus.

func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	monitoring = true
	monitorable = false
	add_to_group(&"coins")
	body_entered.connect(_on_body_entered)

	# Brief spawn animation: scale up
	scale = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_body_entered(body: Node3D) -> void:
	if not body is Tank:
		return
	var tank: Tank = body as Tank
	EventBus.pickup_collected.emit(tank.player_id, &"coin")

	# Collect animation then free
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ZERO, 0.15).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

	# Disable further collection
	set_deferred(&"monitoring", false)
