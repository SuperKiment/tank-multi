extends Node

# --- Tank signals ---
signal tank_killed(victim_id: int, killer_id: int)
signal damage_dealt(target_id: int, source_id: int, amount: float)

# --- Round signals ---
signal round_started(round_number: int)
signal round_ended(winner_id: int)

# --- Pickup signals ---
signal pickup_collected(player_id: int, pickup_type: StringName)
signal pickup_spawned(position: Vector2, pickup_type: StringName)

# --- Game phase signals ---
signal phase_changed(new_phase: StringName)
signal game_mode_changed(new_mode: StringName)

# --- Player signals ---
signal player_joined(player_id: int)
signal player_left(player_id: int)

# --- Projectile signals ---
signal emp_hit(target_id: int, source_id: int)
signal decoy_spawned(decoy: Node3D)
signal decoy_destroyed(decoy: Node3D)

# --- Respawn signals ---
signal respawn_requested(player_id: int)
signal respawn_completed(player_id: int)

# --- Game mode signals ---
signal flag_picked_up(carrier_id: int, flag_team: int)
signal flag_dropped(flag_team: int, position: Vector3)
signal flag_captured(team_id: int, carrier_id: int)
signal flag_returned(flag_team: int)
signal king_changed(new_king_id: int)
signal coin_spawned(position: Vector3)

# --- Co-op mode signals ---
signal wave_started(wave_number: int, enemy_count: int)
signal wave_cleared(wave_number: int)
signal base_damaged(current_hp: float, max_hp: float)
signal base_destroyed()
signal boss_spawned(boss_index: int, boss_name: String, max_hp: float)
signal boss_defeated(boss_index: int)
signal boss_hp_changed(current_hp: float, max_hp: float)
signal traitor_assigned(traitor_id: int)
signal ai_tank_spawned(tank: Node3D)
signal all_players_dead()

# --- Effect signals ---
signal explosion_triggered(position: Vector3, radius: float)

# --- Map signals ---
signal map_load_started(map_name: String)
signal map_load_finished(map_name: String)
signal wall_destroyed(position: Vector3)
