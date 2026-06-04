extends Node2D

@export var target_height: float = 400.0 

# Existing Core Nodes
@onready var platform: StaticBody2D = $BasePlatform
@onready var height_label: Label = $CanvasLayer/HeightLabel
@onready var dead_zone: Area2D = $DeadZone
@onready var camera: Camera2D = $Camera2D
@onready var spawner: Node2D = $Spawner
@onready var preview_icon: TextureRect = $CanvasLayer/VBoxContainer/NextBlockWindow/PreviewIcon

# NEW: UI Screen Connections
@onready var start_screen: Control = $CanvasLayer/StartScreen
@onready var game_over_screen: Control = $CanvasLayer/GameOverScreen
@onready var start_button: Button = $CanvasLayer/StartScreen/VBoxContainer/StartButton
@onready var restart_button: Button = $CanvasLayer/GameOverScreen/VBoxContainer/RestartButton

var current_max_height: float = 0.0
var target_camera_y: float = 324.0
var has_won: bool = false
var is_game_active: bool = false

func _ready() -> void:
	# 1. Core Physics & Boundary Signals
	dead_zone.body_entered.connect(_on_dead_zone_body_entered)
	target_camera_y = camera.global_position.y
	
	# 2. Wire up UI Buttons
	start_button.pressed.connect(_on_start_button_pressed)
	restart_button.pressed.connect(_on_restart_button_pressed)
	
	# 3. Connect Next-Block Display Preview Window & FORCE INITIAL UPDATE
	if has_node("Spawner"):
		var spawner_node = $Spawner
		# Connect the signal for all FUTURE block updates
		spawner_node.next_block_changed.connect(_on_next_block_changed)
		
		# CRITICAL FIX: Force the UI texture to display the current next_block_index right now!
		if spawner_node.block_textures.size() > 0:
			var initial_idx = spawner_node.next_block_index
			if initial_idx < spawner_node.block_textures.size():
				_on_next_block_changed(spawner_node.block_textures[initial_idx])
			
	# 4. DYNAMIC INITIAL STATE PASS:
	if GameManager.skip_main_menu:
		GameManager.skip_main_menu = false
		
		# Jump straight into the game
		start_screen.visible = false
		game_over_screen.visible = false
		is_game_active = true
		spawner.set_process(true)
		spawner.set_process_unhandled_input(true)
	else:
		# Standard fresh boot: Show start menu, lock spawner
		start_screen.visible = true
		game_over_screen.visible = false
		spawner.set_process(false)
		spawner.set_process_unhandled_input(false)

func _process(delta: float) -> void:
	if not is_game_active:
		return
		
	calculate_tower_height()
	
	# Smoothly slide camera and anchor tracking zones
	camera.global_position.y = lerp(camera.global_position.y, target_camera_y, 2.0 * delta)
	spawner.global_position.y = camera.global_position.y - 274.0
	dead_zone.global_position.y = camera.global_position.y + 350.0

func calculate_tower_height() -> void:
	var highest_point = platform.global_position.y
	var active_blocks = get_tree().get_nodes_in_group("DroppedBlocks")
	var frozen_blocks = get_tree().get_nodes_in_group("FrozenBlocks")
	
	var all_blocks = active_blocks + frozen_blocks
	var spawner_ceiling = spawner.global_position.y
	
	var highest_frozen_y: float = INF
		
	for block in all_blocks:
		if block is RigidBody2D:
			if block.global_position.y > (spawner_ceiling + 80.0):
				if block.global_position.y < highest_point:
					highest_point = block.global_position.y
					
	for block in frozen_blocks:
		if block is RigidBody2D:
			if block.global_position.y < highest_frozen_y:
				highest_frozen_y = block.global_position.y
				
	if highest_frozen_y != INF:
		var desired_camera_y = highest_frozen_y - 50.0
		if desired_camera_y < target_camera_y:
			target_camera_y = desired_camera_y
				
	current_max_height = platform.global_position.y - highest_point
	height_label.text = "Height: " + str(int(current_max_height / 10))
	
	if current_max_height >= target_height:
		check_win_condition()

func _on_next_block_changed(new_texture: Texture2D) -> void:
	if preview_icon:
		preview_icon.texture = new_texture

# UI BUTTON CALLBACK: Start Game Engine
func _on_start_button_pressed() -> void:
	start_screen.visible = false
	is_game_active = true
	
	# Wake up the spawner so it follows the mouse and listens to clicks!
	spawner.set_process(true)
	spawner.set_process_unhandled_input(true)

# UI BUTTON CALLBACK: Reset Session
func _on_restart_button_pressed() -> void:
	# Flip our global flag to TRUE so the reloaded world knows to skip the menu!
	GameManager.skip_main_menu = true
	get_tree().reload_current_scene()

# BOUNDARY TRIGGER: Handle Falling Out of Bounds
func _on_dead_zone_body_entered(body: Node) -> void:
	# Only fail if an active block completely slides off the structural layers
	if body.is_in_group("DroppedBlocks") and is_game_active:
		trigger_game_over()

func trigger_game_over() -> void:
	is_game_active = false
	game_over_screen.visible = true
	
	# Freeze the spawner control so players can't click to drop anything anymore
	spawner.set_process(false)
	spawner.set_process_unhandled_input(false)
	print("Game Over menu active.")

func check_win_condition() -> void:
	if has_won:
		return
		
	var is_stable = true
	for block in get_tree().get_nodes_in_group("DroppedBlocks"):
		if block is RigidBody2D:
			if block.linear_velocity.length() > 8.0 or abs(block.angular_velocity) > 0.1:
				is_stable = false
				break
				
	if is_stable:
		has_won = true
		print("You Win! The tower holds steady!")
		
