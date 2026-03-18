class_name Lobby
extends CanvasLayer

## Main lobby screen: player connection, game mode selection, map selection.
## Navigable via gamepad (ui_left/ui_right/ui_accept).

const MAX_PLAYERS := 4

const PLAYER_COLORS: Array[Color] = [
	Color(0.2, 0.6, 1.0),   # Blue
	Color(1.0, 0.3, 0.2),   # Red
	Color(0.2, 0.9, 0.3),   # Green
	Color(1.0, 0.85, 0.1),  # Yellow
]

const TANK_TYPES: Array[StringName] = [
	&"default", &"heavy", &"fast", &"stealth", &"artillery",
]

const TANK_TYPE_LABELS: Array[String] = [
	"Standard", "Heavy", "Fast", "Stealth", "Artillery",
]

const MODE_NAMES: Dictionary = {
	GameModeConfig.Mode.DEATHMATCH: "Deathmatch",
	GameModeConfig.Mode.LTS: "Last Tank Standing",
	GameModeConfig.Mode.CTF: "Capture the Flag",
	GameModeConfig.Mode.KING_OF_HILL: "King of the Hill",
	GameModeConfig.Mode.COIN_COLLECT: "Coin Collect",
	GameModeConfig.Mode.REGICIDE: "Regicide",
	GameModeConfig.Mode.HORDE: "Horde",
	GameModeConfig.Mode.DEFENSE: "Defense",
	GameModeConfig.Mode.BOSS_RUSH: "Boss Rush",
	GameModeConfig.Mode.TRAITOR: "Traitor",
}

const MODE_DESCRIPTIONS: Dictionary = {
	GameModeConfig.Mode.DEATHMATCH: "Score des points en éliminant les adversaires. Premier au score limite gagne.",
	GameModeConfig.Mode.LTS: "Chaque joueur a des vies limitées. Le dernier en vie gagne la manche.",
	GameModeConfig.Mode.CTF: "Capturez le drapeau ennemi et ramenez-le à votre base.",
	GameModeConfig.Mode.KING_OF_HILL: "Contrôlez la zone centrale pour accumuler des points.",
	GameModeConfig.Mode.COIN_COLLECT: "Ramassez les pièces qui apparaissent sur la carte. Les éliminations font perdre des pièces.",
	GameModeConfig.Mode.REGICIDE: "Éliminez le roi pour devenir roi. Le roi marque des points avec le temps.",
	GameModeConfig.Mode.HORDE: "Coopération : survivez aux vagues d'ennemis IA.",
	GameModeConfig.Mode.DEFENSE: "Coopération : défendez votre base contre les vagues ennemies.",
	GameModeConfig.Mode.BOSS_RUSH: "Coopération : affrontez une série de boss.",
	GameModeConfig.Mode.TRAITOR: "Un joueur est secrètement un traître. Démasquez-le avant qu'il ne vous élimine.",
}

const MAP_NAMES: Array[String] = [
	"ArenaClassic", "Labyrinth", "IceArena", "VolcanoMap", "SpaceMap",
]

# --- Node references ---
@onready var tab_container: TabContainer = $TabContainer

# Screen 1 — Connection
@onready var slots_container: HBoxContainer = $TabContainer/Connexion/SlotsContainer
@onready var start_button: Button = $TabContainer/Connexion/StartButton

# Screen 2 — Game Mode
@onready var mode_grid: GridContainer = $TabContainer/Mode/ModeGrid
@onready var mode_description: Label = $TabContainer/Mode/ModeDescription
@onready var score_limit_spin: SpinBox = $TabContainer/Mode/OptionsBox/ScoreLimitSpin
@onready var time_limit_spin: SpinBox = $TabContainer/Mode/OptionsBox/TimeLimitSpin
@onready var teams_option: OptionButton = $TabContainer/Mode/OptionsBox/TeamsOption
@onready var mode_confirm_button: Button = $TabContainer/Mode/ModeConfirmButton

# Screen 3 — Map Selection
@onready var maps_container: HBoxContainer = $TabContainer/Map/MapsContainer
@onready var random_map_button: Button = $TabContainer/Map/ButtonRow/RandomButton
@onready var launch_button: Button = $TabContainer/Map/ButtonRow/LaunchButton

# --- State ---
var _connected_players: Dictionary = {} # player_id -> device_id
var _selected_mode: GameModeConfig.Mode = GameModeConfig.Mode.DEATHMATCH
var _selected_map: String = "ArenaClassic"
var _keyboard_registered: bool = false


func _ready() -> void:
	tab_container.current_tab = 0
	_setup_connection_screen()
	_setup_mode_screen()
	_setup_map_screen()

	start_button.pressed.connect(_on_start_pressed)
	mode_confirm_button.pressed.connect(_on_mode_confirm_pressed)
	random_map_button.pressed.connect(_on_random_map_pressed)
	launch_button.pressed.connect(_on_launch_pressed)

	start_button.disabled = true


# =========================================================================
# Screen 1 — Connection
# =========================================================================

func _setup_connection_screen() -> void:
	for i in MAX_PLAYERS:
		var slot := slots_container.get_child(i) as PanelContainer
		_reset_slot(slot, i)


func _reset_slot(slot: PanelContainer, index: int) -> void:
	var label := slot.get_node("VBox/StatusLabel") as Label
	var color_rect := slot.get_node("VBox/ColorRect") as ColorRect
	var tank_option := slot.get_node("VBox/TankOption") as OptionButton

	label.text = "Appuyez sur Start"
	color_rect.color = Color(0.2, 0.2, 0.2, 0.5)
	tank_option.visible = false
	tank_option.clear()
	for j in TANK_TYPE_LABELS.size():
		tank_option.add_item(TANK_TYPE_LABELS[j], j)
	tank_option.selected = 0


func _activate_slot(slot: PanelContainer, index: int, player_id: int) -> void:
	var label := slot.get_node("VBox/StatusLabel") as Label
	var color_rect := slot.get_node("VBox/ColorRect") as ColorRect
	var tank_option := slot.get_node("VBox/TankOption") as OptionButton

	label.text = "Player %d" % (player_id + 1)
	color_rect.color = PLAYER_COLORS[player_id % PLAYER_COLORS.size()]
	tank_option.visible = true

	# Connect tank type selection
	if not tank_option.item_selected.is_connected(_on_tank_type_selected.bind(player_id)):
		tank_option.item_selected.connect(_on_tank_type_selected.bind(player_id))


func _on_tank_type_selected(idx: int, player_id: int) -> void:
	if idx < TANK_TYPES.size():
		PlayerManager.set_tank_type(player_id, TANK_TYPES[idx])


func _process(_delta: float) -> void:
	if tab_container.current_tab != 0:
		return

	# Keyboard player (Enter)
	if not _keyboard_registered and Input.is_physical_key_pressed(KEY_ENTER):
		_try_register_device(-1)

	# Gamepad players (Start button)
	for device_id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(device_id, JOY_BUTTON_START):
			_try_register_device(device_id)

	start_button.disabled = _connected_players.size() < 2


func _try_register_device(device_id: int) -> void:
	if PlayerManager.is_device_assigned(device_id):
		return

	var player_id := PlayerManager.register_player(device_id)
	if player_id < 0:
		return

	_connected_players[player_id] = device_id
	if device_id < 0:
		_keyboard_registered = true

	# Find the next free slot
	var slot_idx := player_id % MAX_PLAYERS
	if slot_idx < slots_container.get_child_count():
		var slot := slots_container.get_child(slot_idx) as PanelContainer
		_activate_slot(slot, slot_idx, player_id)


func _on_start_pressed() -> void:
	if _connected_players.size() >= 2:
		tab_container.current_tab = 1


# =========================================================================
# Screen 2 — Game Mode
# =========================================================================

func _setup_mode_screen() -> void:
	for mode_val: int in GameModeConfig.Mode.values():
		var mode: GameModeConfig.Mode = mode_val as GameModeConfig.Mode
		var btn := Button.new()
		btn.text = MODE_NAMES.get(mode, "???")
		btn.custom_minimum_size = Vector2(180, 50)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_on_mode_selected.bind(mode))
		mode_grid.add_child(btn)

	# Teams option
	teams_option.clear()
	teams_option.add_item("Pas d'équipes", 0)
	teams_option.add_item("2 équipes", 2)
	teams_option.add_item("3 équipes", 3)
	teams_option.add_item("4 équipes", 4)

	score_limit_spin.min_value = 1
	score_limit_spin.max_value = 50
	score_limit_spin.value = 10

	time_limit_spin.min_value = 60
	time_limit_spin.max_value = 600
	time_limit_spin.step = 30
	time_limit_spin.value = 300

	_update_mode_description(_selected_mode)


func _on_mode_selected(mode: GameModeConfig.Mode) -> void:
	_selected_mode = mode
	_update_mode_description(mode)


func _update_mode_description(mode: GameModeConfig.Mode) -> void:
	mode_description.text = MODE_DESCRIPTIONS.get(mode, "")

	# Show/hide teams option for team-based modes
	var is_team_mode := mode in [
		GameModeConfig.Mode.CTF,
		GameModeConfig.Mode.HORDE,
		GameModeConfig.Mode.DEFENSE,
		GameModeConfig.Mode.BOSS_RUSH,
	]
	teams_option.visible = is_team_mode


func _on_mode_confirm_pressed() -> void:
	tab_container.current_tab = 2


# =========================================================================
# Screen 3 — Map Selection
# =========================================================================

func _setup_map_screen() -> void:
	for map_name in MAP_NAMES:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(160, 120)

		var vbox := VBoxContainer.new()
		card.add_child(vbox)

		var icon := ColorRect.new()
		icon.custom_minimum_size = Vector2(140, 80)
		icon.color = _map_preview_color(map_name)
		vbox.add_child(icon)

		var label := Label.new()
		label.text = map_name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(label)

		var btn := Button.new()
		btn.text = map_name
		btn.custom_minimum_size = Vector2(160, 120)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_on_map_selected.bind(map_name))

		# Use button as overlay
		card.add_child(btn)
		btn.modulate.a = 0.0
		# Make card clickable via button
		btn.anchors_preset = Control.PRESET_FULL_RECT
		btn.mouse_filter = Control.MOUSE_FILTER_PASS

		maps_container.add_child(card)

	_select_map(MAP_NAMES[0])


func _map_preview_color(map_name: String) -> Color:
	match map_name:
		"ArenaClassic": return Color(0.25, 0.28, 0.3)
		"Labyrinth": return Color(0.2, 0.25, 0.2)
		"IceArena": return Color(0.6, 0.8, 0.95)
		"VolcanoMap": return Color(0.4, 0.15, 0.05)
		"SpaceMap": return Color(0.05, 0.05, 0.15)
	return Color(0.3, 0.3, 0.3)


func _on_map_selected(map_name: String) -> void:
	_select_map(map_name)


func _select_map(map_name: String) -> void:
	_selected_map = map_name
	# Highlight selected
	for i in maps_container.get_child_count():
		var card := maps_container.get_child(i) as PanelContainer
		if card:
			var is_selected := MAP_NAMES[i] == map_name
			card.modulate = Color.WHITE if is_selected else Color(0.6, 0.6, 0.6)


func _on_random_map_pressed() -> void:
	var rand_map := MAP_NAMES[randi() % MAP_NAMES.size()]
	_select_map(rand_map)


func _on_launch_pressed() -> void:
	# Build config
	var config := GameModeConfig.new()
	config.mode = _selected_mode
	config.score_limit = int(score_limit_spin.value)
	config.time_limit = time_limit_spin.value
	config.team_count = teams_option.get_selected_id()

	# Start game — GameManager handles map loading and tank spawning
	GameManager.start_game(config, 3, _selected_map)

	# Hide lobby
	visible = false
