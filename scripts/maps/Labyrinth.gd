class_name Labyrinth
extends BaseMap

## Procedurally generated maze with narrow corridors.
## Favors bouncing Rimshots. Low lighting, deep shadows.

@onready var proc_obstacles: ProceduralObstacles = $ProceduralObstacles


func _setup() -> void:
	# Rebake navmesh after obstacles generate
	if navmesh_source:
		# Wait one frame for obstacles to be added to tree
		await get_tree().process_frame
		navmesh_source.bake_navigation_mesh()
