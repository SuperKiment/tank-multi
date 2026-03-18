class_name ScoreScreen
extends CanvasLayer

## End-of-round / end-of-game score screen.
## Call show_scores() with stats dictionary to populate and display.

const PLAYER_COLORS: Array[Color] = [
	Color(0.2, 0.6, 1.0),
	Color(1.0, 0.3, 0.2),
	Color(0.2, 0.9, 0.3),
	Color(1.0, 0.85, 0.1),
]
const GOLD := Color(1.0, 0.84, 0.0)
const ROW_SLIDE_DELAY := 0.15
const ROW_SLIDE_DURATION := 0.25

@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/VBox/TitleLabel
@onready var score_grid: GridContainer = $Panel/VBox/ScoreGrid
@onready var mvp_label: Label = $Panel/VBox/MVPLabel
@onready var btn_rematch: Button = $Panel/VBox/Buttons/BtnRematch
@onready var btn_menu: Button = $Panel/VBox/Buttons/BtnMenu

var _row_nodes: Array[Array] = [] # Array of [Control, Control, Control, Control] per row


func _ready() -> void:
	add_to_group(&"score_screen")
	visible = false
	btn_rematch.pressed.connect(_on_rematch)
	btn_menu.pressed.connect(_on_menu)


## Show scores.
## stats format: { player_id: { kills: int, deaths: int, score: int, damage_dealt: float } }
func show_scores(stats: Dictionary, is_final: bool) -> void:
	_clear_grid()
	visible = true
	panel.modulate.a = 0.0

	# Fade in panel
	var tw_panel := create_tween()
	tw_panel.tween_property(panel, "modulate:a", 1.0, 0.3)

	# Determine winner & MVP
	var best_pid := -1
	var best_mvp_score := -1
	for pid: int in stats:
		var s: Dictionary = stats[pid]
		var mvp_val: int = s.get("kills", 0) + s.get("score", 0)
		if mvp_val > best_mvp_score:
			best_mvp_score = mvp_val
			best_pid = pid

	# Title
	if is_final and best_pid >= 0:
		title_label.text = "VICTOIRE — Player %d" % (best_pid + 1)
	elif is_final:
		title_label.text = "RÉSULTATS FINAUX"
	else:
		title_label.text = "RÉSULTATS"

	# Header row
	_add_header_row()

	# Sort players by score descending
	var sorted_pids: Array[int] = []
	for pid: int in stats:
		sorted_pids.append(pid)
	sorted_pids.sort_custom(func(a: int, b: int) -> bool:
		return stats[a].get("score", 0) > stats[b].get("score", 0)
	)

	# Populate rows
	for pid in sorted_pids:
		var s: Dictionary = stats[pid]
		var is_winner := is_final and pid == best_pid
		_add_player_row(pid, s, is_winner)

	# MVP label
	if best_pid >= 0:
		mvp_label.text = "MVP : Player %d" % (best_pid + 1)
		mvp_label.add_theme_color_override("font_color", GOLD)
	else:
		mvp_label.text = ""

	# Animate rows sequentially (slide from left)
	_animate_rows()

	# Focus rematch button for gamepad
	btn_rematch.grab_focus()


func _clear_grid() -> void:
	_row_nodes.clear()
	# Remove all children except nothing (grid starts empty in scene)
	for child in score_grid.get_children():
		score_grid.remove_child(child)
		child.queue_free()


func _add_header_row() -> void:
	var headers := ["Joueur", "Kills", "Deaths", "Score"]
	var row: Array[Control] = []
	for h in headers:
		var lbl := Label.new()
		lbl.text = h
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		score_grid.add_child(lbl)
		row.append(lbl)
	_row_nodes.append(row)


func _add_player_row(pid: int, stats: Dictionary, is_winner: bool) -> void:
	var color := PLAYER_COLORS[pid % PLAYER_COLORS.size()]
	if is_winner:
		color = GOLD

	var kills: int = stats.get("kills", 0)
	var deaths: int = stats.get("deaths", 0)
	var score: int = stats.get("score", 0)

	var values := [
		"Player %d" % (pid + 1),
		str(kills),
		str(deaths),
		str(score),
	]

	var row: Array[Control] = []
	for i in values.size():
		var lbl := Label.new()
		lbl.text = values[i]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_color_override("font_color", color)
		lbl.position.x = -400.0 # Start offscreen left
		lbl.modulate.a = 0.0
		score_grid.add_child(lbl)
		row.append(lbl)

	_row_nodes.append(row)


func _animate_rows() -> void:
	var tw := create_tween()
	# Skip header (index 0), animate data rows
	for row_idx in range(1, _row_nodes.size()):
		var row: Array = _row_nodes[row_idx]
		var delay := (row_idx - 1) * ROW_SLIDE_DELAY
		for ctrl: Control in row:
			tw.parallel().tween_property(ctrl, "position:x", 0.0, ROW_SLIDE_DURATION).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(ctrl, "modulate:a", 1.0, ROW_SLIDE_DURATION * 0.6).set_delay(delay)


func _on_rematch() -> void:
	visible = false
	GameManager.restart_same_config()


func _on_menu() -> void:
	visible = false
	GameManager.go_to_lobby()
