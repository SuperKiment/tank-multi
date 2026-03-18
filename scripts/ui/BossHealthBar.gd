class_name BossHealthBar
extends CanvasLayer

## Global HUD boss health bar. Listens to EventBus signals.
## Shows/hides automatically on boss_spawned / boss_defeated.

@onready var panel: PanelContainer = $Panel
@onready var name_label: Label = $Panel/VBox/BossName
@onready var hp_bar: ProgressBar = $Panel/VBox/HPBar
@onready var hp_label: Label = $Panel/VBox/HPBar/HPLabel

var _boss_max_hp: float = 1.0
var _visible: bool = false


func _ready() -> void:
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	_hide_bar()


func _on_boss_spawned(_index: int, boss_name: String, max_hp: float) -> void:
	_boss_max_hp = maxf(max_hp, 1.0)
	name_label.text = boss_name
	hp_bar.max_value = _boss_max_hp
	hp_bar.value = _boss_max_hp
	hp_label.text = "%d / %d" % [int(_boss_max_hp), int(_boss_max_hp)]
	_show_bar()


func _on_boss_hp_changed(current_hp: float, max_hp: float) -> void:
	_boss_max_hp = maxf(max_hp, 1.0)
	hp_bar.max_value = _boss_max_hp
	hp_bar.value = maxf(current_hp, 0.0)
	hp_label.text = "%d / %d" % [maxi(int(current_hp), 0), int(_boss_max_hp)]

	# Color: green → yellow → red
	var ratio := clampf(current_hp / _boss_max_hp, 0.0, 1.0)
	var bar_style := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if bar_style:
		if ratio > 0.5:
			bar_style.bg_color = Color(0, 1, 0, 1).lerp(Color(1, 1, 0, 1), 1.0 - (ratio - 0.5) * 2.0)
		else:
			bar_style.bg_color = Color(1, 1, 0, 1).lerp(Color(1, 0, 0, 1), 1.0 - ratio * 2.0)


func _on_boss_defeated(_index: int) -> void:
	# Animate out
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_hide_bar)


func _show_bar() -> void:
	panel.visible = true
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	_visible = true


func _hide_bar() -> void:
	panel.visible = false
	_visible = false
