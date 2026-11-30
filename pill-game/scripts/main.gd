extends Node3D

# exported variables
@export var num_cpus : int = 2
@export var pill_colors : Array[Color] = [Color.RED, Color.BLUE, Color.GREEN, Color.YELLOW]
@export var num_pills : int = 5

@export var table_radius : int = 1.5
@export var table_top_ycord : float = 0

# scene imports
@export var pill_scene : PackedScene
@export var cpu_scene : PackedScene

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_cpus()
	spawn_pills()
	#pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func spawn_cpus() -> void:
	# total = player + num cpus
	var tot_players : int = num_cpus + 1
	
	# for each player, spawn sprites evenly spaced?
	for i in range(1, tot_players):
		# divide 360 by tot number
		# add cpu scene to location
		var angle := TAU * i / tot_players
		var cpu := cpu_scene.instantiate()
		add_child(cpu)
		
		var seat_distance := table_radius + 0.5
		cpu.position = Vector3(sin(angle) * seat_distance, 1.2, cos(angle) * seat_distance)
	
func spawn_pills() -> void:
	var spacing := 0.12
	# Center the row of pills in front of the player
	var start_x := -spacing * (num_pills - 1) / 2.0
	for i in num_pills:
		var pill := pill_scene.instantiate()
		add_child(pill)
		pill.position = Vector3(start_x + i * spacing, table_top_ycord + 0.03, table_radius - 0.3)
		pill.rotation.z = PI / 2  # lay the capsule on its side
		# Give each pill its own material so the colors don't all share one
		var mat := StandardMaterial3D.new()
		mat.albedo_color = pill_colors.pick_random()
		pill.material_override = mat
