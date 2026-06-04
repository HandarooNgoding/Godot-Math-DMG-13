extends Node2D

@export var block_scenes: Array[PackedScene] = []
# NEW: Assign your matching sprite asset textures here in the EXACT same order!
# (e.g. Element 0 = Square PNG, Element 1 = Triangle PNG...)
@export var block_textures: Array[Texture2D] = []

# Broadcasts the new preview texture out to the world whenever the index changes
signal next_block_changed(texture: Texture2D)

var current_block: RigidBody2D = null
var next_block_index: int = 0

var last_shape_index: int = -1
var second_to_last_shape_index: int = -1

func _ready() -> void:
	randomize()
	choose_random_next_index()
	spawn_current_block()

func _process(_delta: float) -> void:
	var mouse_pos = get_global_mouse_position()
	global_position.x = mouse_pos.x
	if current_block and current_block.freeze:
		current_block.global_position = global_position

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		if current_block and current_block.freeze:
			drop_current_block()

func spawn_current_block() -> void:
	if block_scenes.is_empty():
		return
		
	current_block = block_scenes[next_block_index].instantiate() as RigidBody2D
	current_block.freeze = true 
	
	get_parent().call_deferred("add_child", current_block)
	current_block.set_deferred("global_position", global_position)
	
	if get_parent().has_method("register_new_block"):
		get_parent().register_new_block(current_block)
		
	choose_random_next_index()

func drop_current_block() -> void:
	current_block.freeze = false
	current_block.add_to_group("DroppedBlocks")
	current_block = null
	
	await get_tree().create_timer(1.2).timeout
	spawn_current_block()

func choose_random_next_index() -> void:
	if block_scenes.is_empty():
		return
		
	var valid_indices: Array[int] = []
	for i in range(block_scenes.size()):
		valid_indices.append(i)
		
	if last_shape_index != -1 and last_shape_index == second_to_last_shape_index:
		valid_indices.erase(last_shape_index)
		
	var chosen_pool_idx = randi() % valid_indices.size()
	next_block_index = valid_indices[chosen_pool_idx]
	
	second_to_last_shape_index = last_shape_index
	last_shape_index = next_block_index
	
	# NEW: Fire off the update signal to change the UI preview graphic automatically!
	if not block_textures.is_empty() and next_block_index < block_textures.size():
		next_block_changed.emit(block_textures[next_block_index])
		
