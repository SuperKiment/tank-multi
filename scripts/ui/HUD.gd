class_name HUD
extends CanvasLayer

## Main game HUD. Contains 4 PlayerPanels, timer, objective, boss HP,
## kill feed, minimap, and announcement overlay.

const PLAYER_COLORS: Array[Color] = [
	Color(0.2, 0.6, 1.0),   # P1 Blue
	Color(1.0, 0.3, 0.2),   # P2 Red
	Color(0.2, 0.9, 0.3),   # P3 Green
	Color(1.0, 0.85, 0.1),  # P4 Yellow
]

@onready var panels: Array[PlayerPanel] = [
	$PanelBL as PlayerPanel,
	$PanelBR as PlayerPanel,
	$PanelTL as PlayerPanel,
	$PanelTR as PlayerPanel,
]

@onready var timer_label: Label = $TimerLabel
@onready var objective_label: Label = $ObjectiveLabel
@onready var boss_hp_bar: ProgressBar = $BossHPBar
@onready var boss_hp_label: Label = $BossHPBar/BossHPLabel
@onready var kill_feed: KillFeed = $KillFeedContainer
@onready var announcement_label: Label = $AnnouncementLabel
@onready var minimap_camera: Camera3D = $MinimapContainer/MinimapViewport/MinimapCamera

var _announcement_tween: Tween


func _ready() -> void:
	add_to_group(&"hud")

	# Setup panels
	for i in 4:
		panels[i].player_id = i
		panels[i].set_player_name("Player %d" % (i + 1))
		panels[i].set_panel_color(PLAYER_COLORS[i])
		panels[i].bind_signals()

	# Boss HP
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)

	# Round
	EventBus.round_started.connect(_on_round_started)
	EventBus.round_ended.connect(_on_round_ended)

	# Game mode
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.king_changed.connect(_on_king_changed)
	EventBus.flag_captured.connect(_on_flag_captured)

	boss_hp_bar.visible = false
	announcement_label.modulate.a = 0.0


# =========================================================================
# Timer & objective
# =========================================================================

func update_timer(time_remaining: float) -> void:
	if time_remaining <= 0.0:
		timer_label.text = ""
		return
	var minutes := int(time_remaining) / 60
	var seconds := int(time_remaining) % 60
	timer_label.text = "%d:%02d" % [minutes, seconds]


func update_objective(text: String) -> void:
	objective_label.text = text


# =========================================================================
# Boss HP
# =========================================================================

func show_boss_hp(current: int, max_hp: int) -> void:
	boss_hp_bar.visible = true
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = maxi(current, 0)
	boss_hp_label.text = "%d / %d" % [maxi(current, 0), max_hp]


func _on_boss_spawned(_index: int, boss_name: String, max_hp: float) -> void:
	show_boss_hp(int(max_hp), int(max_hp))
	show_announcement(boss_name, 2.0)


func _on_boss_hp_changed(current_hp: float, max_hp: float) -> void:
	show_boss_hp(int(current_hp), int(max_hp))

	# Color: green → yellow → red
	var ratio := clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var bar_style := boss_hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if bar_style:
		if ratio > 0.5:
			bar_style.bg_color = Color(0.1, 0.85, 0.1).lerp(Color(1, 1, 0), 1.0 - (ratio - 0.5) * 2.0)
		else:
			bar_style.bg_color = Color(1, 1, 0).lerp(Color(0.9, 0.1, 0.1), 1.0 - ratio * 2.0)


func _on_boss_defeated(_index: int) -> void:
	var tw := create_tween()
	tw.tween_property(boss_hp_bar, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		boss_hp_bar.visible = false
		boss_hp_bar.modulate.a = 1.0
	)


# =========================================================================
# Announcement
# =========================================================================

func show_announcement(text: String, duration: float = 2.0) -> void:
	if _announcement_tween and _announcement_tween.is_running():
		_announcement_tween.kill()

	announcement_label.text = text
	_announcement_tween = create_tween()
	_announcement_tween.tween_property(announcement_label, "modulate:a", 1.0, 0.2)
	_announcement_tween.tween_interval(duration)
	_announcement_tween.tween_property(announcement_label, "modulate:a", 0.0, 0.3)


# =========================================================================
# Event handlers
# =========================================================================

func _on_round_started(round_number: int) -> void:
	show_announcement("Round %d" % round_number, 1.5)


func _on_round_ended(winner_id: int) -> void:
	if winner_id >= 0:
		show_announcement("Player %d wins!" % (winner_id + 1), 2.0)
	else:
		show_announcement("Draw!", 2.0)


func _on_wave_started(wave_number: int, enemy_count: int) -> void:
	show_announcement("Wave %d — %d enemies" % [wave_number, enemy_count], 2.0)


func _on_wave_cleared(wave_number: int) -> void:
	show_announcement("Wave %d cleared!" % wave_number, 1.5)


func _on_king_changed(new_king_id: int) -> void:
	if new_king_id >= 0:
		show_announcement("Player %d is King!" % (new_king_id + 1), 1.5)


func _on_flag_captured(team_id: int, _carrier_id: int) -> void:
	show_announcement("Team %d captured the flag!" % (team_id + 1), 2.0)
