class_name PlayerPanel
extends PanelContainer

## Individual player HUD panel. Displays HP, ammo, active boost, and score.
## Assign player_id after instantiation, then call bind_signals().

var player_id: int = -1
var _tank: Tank = null

@onready var player_name_label: Label = $VBox/Header/PlayerName
@onready var portrait_icon: TextureRect = $VBox/Header/PortraitIcon
@onready var hp_bar: ProgressBar = $VBox/HPBar
@onready var ammo_icon: TextureRect = $VBox/AmmoRow/AmmoIcon
@onready var ammo_label: Label = $VBox/AmmoRow/AmmoLabel
@onready var boost_icon: TextureRect = $VBox/BoostRow/BoostIcon
@onready var boost_timer_label: Label = $VBox/BoostRow/BoostTimerLabel
@onready var score_label: Label = $VBox/ScoreLabel


func _ready() -> void:
	update_ammo("Standard", null)
	update_boost("", 0.0)
	update_score(0)


func bind_signals() -> void:
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.tank_killed.connect(_on_tank_killed)
	EventBus.pickup_collected.connect(_on_pickup_collected)
	EventBus.round_started.connect(_on_round_started)


func set_player_name(p_name: String) -> void:
	player_name_label.text = p_name


func set_panel_color(color: Color) -> void:
	var style := get_theme_stylebox("panel") as StyleBoxFlat
	if style:
		style = style.duplicate() as StyleBoxFlat
		style.border_color = color
		style.border_width_top = 2
		style.border_width_bottom = 2
		style.border_width_left = 2
		style.border_width_right = 2
		add_theme_stylebox_override("panel", style)
	player_name_label.add_theme_color_override("font_color", color)


func update_hp(current: float, max_hp: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = maxf(current, 0.0)

	# Color: green → yellow → red
	var ratio := clampf(current / maxf(max_hp, 1.0), 0.0, 1.0)
	var bar_style := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if bar_style:
		if ratio > 0.5:
			bar_style.bg_color = Color(0.1, 0.85, 0.1, 1).lerp(Color(1, 1, 0, 1), 1.0 - (ratio - 0.5) * 2.0)
		else:
			bar_style.bg_color = Color(1, 1, 0, 1).lerp(Color(0.9, 0.1, 0.1, 1), 1.0 - ratio * 2.0)


func update_ammo(ammo_name: String, texture: Texture2D) -> void:
	ammo_label.text = ammo_name
	if texture:
		ammo_icon.texture = texture
		ammo_icon.visible = true
	else:
		ammo_icon.visible = false


func update_boost(boost_name: String, time_remaining: float) -> void:
	if boost_name.is_empty() or time_remaining <= 0.0:
		boost_icon.visible = false
		boost_timer_label.text = ""
	else:
		boost_icon.visible = true
		boost_timer_label.text = "%s %.1fs" % [boost_name, time_remaining]


func update_score(score: int) -> void:
	score_label.text = "Score: %d" % score


# --- Event listeners (filtered by player_id) ---

func _on_damage_dealt(target_id: int, _source_id: int, _amount: float) -> void:
	if target_id != player_id:
		return
	_refresh_hp()


func _on_tank_killed(victim_id: int, _killer_id: int) -> void:
	if victim_id == player_id:
		update_hp(0.0, hp_bar.max_value)
	_refresh_score()


func _on_pickup_collected(pid: int, _pickup_type: StringName) -> void:
	if pid != player_id:
		return
	_refresh_boost()


func _on_round_started(_round_number: int) -> void:
	_find_tank()
	_refresh_hp()
	_refresh_score()
	update_ammo("Standard", null)
	update_boost("", 0.0)


func _process(_delta: float) -> void:
	if not _tank or not is_instance_valid(_tank):
		return
	_refresh_hp()
	_refresh_boost_timer()


func _find_tank() -> void:
	_tank = null
	for t: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if t.player_id == player_id:
			_tank = t
			break
	if _tank:
		update_hp(_tank.hp, _tank.tank_data.max_hp if _tank.tank_data else 100.0)


func _refresh_hp() -> void:
	if _tank and is_instance_valid(_tank):
		var max_hp := _tank.tank_data.max_hp if _tank.tank_data else 100.0
		update_hp(_tank.hp, max_hp)


func _refresh_score() -> void:
	var data := PlayerManager.get_player(player_id)
	if data:
		update_score(data.score)


func _refresh_boost() -> void:
	_refresh_boost_timer()


func _refresh_boost_timer() -> void:
	if not _tank or not is_instance_valid(_tank):
		return
	if _tank.active_effects.is_empty():
		update_boost("", 0.0)
		return
	# Show the first active effect
	var fx: Dictionary = _tank.active_effects[0]
	var pickup: PickupData = fx.get("pickup")
	var remaining: float = fx.get("remaining", 0.0)
	var boost_name := pickup.resource_name if pickup else ""
	update_boost(boost_name, remaining)
