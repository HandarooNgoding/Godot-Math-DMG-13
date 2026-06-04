extends RigidBody2D

signal lock_confirmed(highest_y: float)

var has_landed_permanently: bool = false
var is_touching_tower: bool = false

# Tracks structural items we are physically overlapping
var touching_bodies: Array[Node2D] = []

# Timer tracking
var contact_timer: float = 0.0
const STABLE_TIME_REQUIRED: float = 1.5

# Thresholds for stillness
const LINEAR_THRESHOLD = 10.0
const ANGULAR_THRESHOLD = 0.1

func _ready() -> void:
	if has_node("Area2D"):
		$Area2D.body_entered.connect(_on_contact_area_body_entered)
		$Area2D.body_exited.connect(_on_contact_area_body_exited)
	else:
		print("Warning: Area2D node not found on block!")

func _physics_process(delta: float) -> void:
	if has_landed_permanently:
		return
		
	# Update our main boolean flag based on whether our list has elements
	is_touching_tower = touching_bodies.size() > 0
	
	if is_touching_tower:
		# Check if the block is keeping quiet and barely moving
		var is_nearly_still = linear_velocity.length() < LINEAR_THRESHOLD and abs(angular_velocity) < ANGULAR_THRESHOLD
		
		if is_nearly_still:
			# Tick down the timer clock safely over real physics time
			contact_timer += delta
			if contact_timer >= STABLE_TIME_REQUIRED:
				lock_into_tower()
		else:
			# If it starts rolling or falls violently again, reset the clock!
			contact_timer = 0.0
	else:
		# If it slips completely off the tower into empty space, reset the clock!
		contact_timer = 0.0

func _on_contact_area_body_entered(body: Node2D) -> void:
	if body != self and (body.name == "BasePlatform" or body.is_in_group("DroppedBlocks") or body.is_in_group("FrozenBlocks")):
		if not touching_bodies.has(body):
			touching_bodies.append(body)

func _on_contact_area_body_exited(body: Node2D) -> void:
	if touching_bodies.has(body):
		touching_bodies.erase(body)

func lock_into_tower() -> void:
	has_landed_permanently = true
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	
	call_deferred("_safe_freeze_and_swap_groups")
	lock_confirmed.emit(global_position.y)

func _safe_freeze_and_swap_groups() -> void:
	freeze = true
	if is_in_group("DroppedBlocks"):
		remove_from_group("DroppedBlocks")
	add_to_group("FrozenBlocks")
	print(name, " has held still for 2.5s and is permanently frozen!")
	
