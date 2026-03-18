class_name KillFeed
extends VBoxContainer

## Displays recent kills as colored text entries.
## Max 5 visible entries, each fades out after 4 seconds.

const MAX_ENTRIES: int = 5
const DISPLAY_DURATION: float = 4.0
const FADE_DURATION: float = 0.5

## Default player colors when tank isn't found.
var _player_colors: Array[Color] = [
	Color(0.2, 0.6, 1.0),   # Blue
	Color(1.0, 0.3, 0.2),   # Red
	Color(0.2, 0.9, 0.3),   # Green
	Color(1.0, 0.85, 0.1),  # Yellow
]


func _ready() -> void:
	EventBus.tank_killed.connect(_on_tank_killed)


func _on_tank_killed(victim_id: int, killer_id: int) -> void:
	var killer_name := _get_player_name(killer_id)
	var victim_name := _get_player_name(victim_id)
	var killer_color := _get_player_color(killer_id)
	var victim_color := _get_player_color(victim_id)

	var killer_hex := killer_color.to_html(false)
	var victim_hex := victim_color.to_html(false)

	var text: String
	if killer_id < 0 or killer_id == victim_id:
		text = "[color=#%s]%s[/color] s'est éliminé" % [victim_hex, victim_name]
	else:
		text = "[color=#%s]%s[/color] → [color=#%s]%s[/color]" % [
			killer_hex, killer_name, victim_hex, victim_name
		]

	_add_entry(text)


func _add_entry(bbcode: String) -> void:
	# Enforce max entries
	while get_child_count() >= MAX_ENTRIES:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()

	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = bbcode
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size = Vector2(300, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("default_color", Color.WHITE)
	add_child(label)

	# Fade out after duration
	var tw := create_tween()
	tw.tween_interval(DISPLAY_DURATION)
	tw.tween_property(label, "modulate:a", 0.0, FADE_DURATION)
	tw.tween_callback(label.queue_free)


func _get_player_name(player_id: int) -> String:
	if player_id < 0:
		return "???"

	# Try finding the tank for a custom name
	for t: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if t.player_id == player_id and t.tank_data:
			return "Player %d" % (player_id + 1)

	return "Player %d" % (player_id + 1)


func _get_player_color(player_id: int) -> Color:
	if player_id < 0:
		return Color.GRAY

	# Try reading from the live tank
	for t: Tank in get_tree().get_nodes_in_group(&"tanks"):
		if t.player_id == player_id:
			return t.player_color

	# Fallback to default palette
	if player_id < _player_colors.size():
		return _player_colors[player_id]
	return Color.WHITE
