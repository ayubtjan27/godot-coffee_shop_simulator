extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")

@export var walk_speed := 2.0
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var customer_name := "Guest"
var order: Dictionary = {}
var _seat_position := Vector3.ZERO
var _exit_position := Vector3.ZERO
var _pickup_position := Vector3.ZERO
var _cafe: CafeEnvironment
var _seat_record: Dictionary = {}
var _state := "idle"
var _idle_time := 0.0
var _seat_wait_time := 16.0
var _random := RandomNumberGenerator.new()
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false
var _walk_clock := 0.0
var _collision_shape: CollisionShape3D
var _order_bubble: Label3D


func _ready() -> void:
	_random.randomize()
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	_collision_shape = $CollisionShape3D
	_animation_player = CHARACTER_VISUAL.build(_visual_root, false, _random.randi())
	GameManager.customer_served.connect(_on_customer_served)


func _exit_tree() -> void:
	if GameManager.customer_served.is_connected(_on_customer_served):
		GameManager.customer_served.disconnect(_on_customer_served)
	if is_instance_valid(_cafe):
		_cafe.release_customer_seat(self)


func configure(
	seat_position: Vector3,
	exit_position: Vector3,
	pickup_position: Vector3,
	cafe: CafeEnvironment = null
) -> void:
	_seat_position = seat_position
	_exit_position = exit_position
	_pickup_position = pickup_position
	_cafe = cafe


func assign_order(next_order: Dictionary, target: Vector3, next_state: String = "counter") -> void:
	order = next_order
	customer_name = str(order.get("customer_name", "Guest"))
	_order_bubble = Label3D.new()
	_order_bubble.name = "OrderBubble"
	_order_bubble.position = Vector3(0, 2.25, 0)
	_order_bubble.text = "%s\n%s" % [customer_name, order.get("drink", "Coffee")]
	_order_bubble.font_size = 18
	_order_bubble.pixel_size = 0.002
	_order_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_order_bubble.no_depth_test = false
	add_child(_order_bubble)
	move_to(target, next_state)


func move_to(target: Vector3, next_state: String) -> void:
	_state = next_state
	if is_instance_valid(navigation_agent):
		navigation_agent.target_position = target


func _physics_process(delta: float) -> void:
	if _state == "idle" or _state == "seated" or _state == "pickup_wait" or _state == "leaving":
		_set_walking(false)
		velocity = Vector3.ZERO
		if _state == "seated":
			_idle_time += delta
			if _idle_time >= _seat_wait_time:
				_state = "seat_exit"
				navigation_agent.target_position = _seat_record.get("stand_position", _exit_position)
		if _state == "leaving" and navigation_agent.is_navigation_finished():
			queue_free()
		return
	if navigation_agent.is_navigation_finished():
		_set_walking(false)
		velocity = Vector3.ZERO
		if _state == "seat":
			global_position = _seat_position
			_collision_shape.set_deferred("disabled", true)
			_visual_root.position.y = -0.2
			if is_instance_valid(_order_bubble):
				_order_bubble.text = "%s\nMENIKMATI KOPI" % customer_name
			_state = "seated"
			_idle_time = 0.0
		elif _state == "seat_exit":
			global_position = _seat_record.get("stand_position", _exit_position)
			_collision_shape.set_deferred("disabled", false)
			_visual_root.position.y = 0.0
			if is_instance_valid(_cafe):
				_cafe.release_customer_seat(self)
			_seat_record.clear()
			move_to(_exit_position, "leaving")
		elif _state == "counter":
			_state = "waiting"
		elif _state == "pickup_travel":
			_state = "pickup_wait"
			GameManager.customer_at_pickup.emit(self)
		return
	var next_position := navigation_agent.get_next_path_position()
	var direction := next_position - global_position
	direction.y = 0
	if direction.length_squared() < 0.0025:
		_set_walking(false)
		velocity = Vector3.ZERO
		return
	direction = direction.normalized()
	_set_walking(true)
	_walk_clock += delta * 8.0
	_visual_root.position.y = absf(sin(_walk_clock)) * 0.035
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if is_on_floor():
		velocity.y = 0
	else:
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 0.12)
	move_and_slide()


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	CHARACTER_VISUAL.set_walking(_animation_player, walking)


func _on_customer_served(customer: Node3D) -> void:
	if customer != self:
		return
	if order.get("serving") == "dine_in":
		if is_instance_valid(_cafe):
			_seat_record = _cafe.claim_customer_seat(self)
		if _seat_record.is_empty():
			move_to(_exit_position, "leaving")
			return
		_seat_position = _seat_record.get("position", _seat_position)
		_seat_wait_time = _random.randf_range(12.0, 24.0)
		move_to(_seat_position, "seat")
	else:
		move_to(_exit_position, "leaving")


func call_to_pickup(target: Vector3) -> void:
	_pickup_position = target
	move_to(_pickup_position, "pickup_travel")
