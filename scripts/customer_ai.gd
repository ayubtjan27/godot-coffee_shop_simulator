extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")
const MEZZANINE_FLOOR_Y := 3.2
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LANDING := Vector3(6.11, 1.6, -2.11)
const STAIR_TOP := Vector3(2.65, MEZZANINE_FLOOR_Y, -2.11)
const ACADEMY_DOOR_EAST := Vector3(-6.35, 0.02, 2.0)
const ACADEMY_DOOR_WEST := Vector3(-7.65, 0.02, 2.0)
const FURNITURE_LAYER_BIT := 16

@export var walk_speed := 2.0
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var customer_name := "Guest"
var order: Dictionary = {}
var _seat_position := Vector3.ZERO
var _exit_position := Vector3.ZERO
var _pickup_position := Vector3.ZERO
var _cafe: CafeEnvironment
var _seat_record: Dictionary = {}
var _active_chair_bodies: Array = []
var _standing_collision_mask := 29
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
var _move_target := Vector3.ZERO
var _route_waypoints: Array[Vector3] = []
var _route_waypoint_index := 0


func _ready() -> void:
	_random.randomize()
	_standing_collision_mask = collision_mask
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
	_route_waypoints.clear()
	_route_waypoint_index = 0
	if target.y > 1.0 and global_position.y < 1.0:
		_route_waypoints.assign([STAIR_BOTTOM, STAIR_LANDING, STAIR_TOP, target])
	elif target.y < 1.0 and global_position.y > 1.0:
		_route_waypoints.assign([STAIR_TOP, STAIR_LANDING, STAIR_BOTTOM, target])
	elif target.x < -7.0 and target.z < 5.0 and global_position.x >= -7.0:
		_route_waypoints.assign([ACADEMY_DOOR_EAST, ACADEMY_DOOR_WEST, target])
	elif target.x >= -7.0 and global_position.x < -7.0 and global_position.z < 5.0:
		_route_waypoints.assign([ACADEMY_DOOR_WEST, ACADEMY_DOOR_EAST, target])
	_move_target = _route_waypoints[0] if not _route_waypoints.is_empty() else target
	if is_instance_valid(navigation_agent):
		navigation_agent.target_position = _move_target


func _physics_process(delta: float) -> void:
	if _state == "idle" or _state == "seated" or _state == "pickup_wait":
		_process_idle_state(delta)
		return
	if navigation_agent.is_navigation_finished() and global_position.distance_to(_move_target) <= navigation_agent.target_desired_distance:
		if _route_waypoint_index < _route_waypoints.size() - 1:
			_route_waypoint_index += 1
			_move_target = _route_waypoints[_route_waypoint_index]
			navigation_agent.target_position = _move_target
			_set_walking(false)
			velocity = Vector3.ZERO
			return
		_route_waypoints.clear()
		_complete_move()
		if not is_inside_tree() or _state == "seated" or _state == "pickup_wait" or _state == "leaving":
			return
	var next_position := _move_target
	if not navigation_agent.is_navigation_finished():
		next_position = navigation_agent.get_next_path_position()
	var direction := next_position - global_position
	direction.y = 0
	if direction.length_squared() < 0.0025:
		direction = _move_target - global_position
		direction.y = 0
	if direction.length_squared() < 0.0025:
		_set_walking(false)
		velocity = Vector3.ZERO
		return
	direction = direction.normalized()
	if is_on_floor():
		var floor_normal := get_floor_normal()
		if floor_normal.y > 0.01:
			direction = direction.slide(floor_normal).normalized()
	_set_walking(true)
	_walk_clock += delta * 8.0
	_visual_root.position = Vector3(0.0, absf(sin(_walk_clock)) * 0.018, 0.0)
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		var floor_normal := get_floor_normal()
		velocity.y = (
			-(velocity.x * floor_normal.x + velocity.z * floor_normal.z) / floor_normal.y
			if floor_normal.y > 0.01
			else 0.0
		)
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), 0.14)
	move_and_slide()


func _process_idle_state(delta: float) -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	if _state == "seated":
		_idle_time += delta
		if _idle_time >= _seat_wait_time:
			_state = "seat_exit"
			move_to(_seat_record.get("stand_position", _exit_position), "seat_exit")


func _set_chair_collision_disabled(disabled: bool) -> void:
	if disabled:
		collision_mask = _standing_collision_mask & (~FURNITURE_LAYER_BIT)
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				add_collision_exception_with(body)
	else:
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				remove_collision_exception_with(body)
		_active_chair_bodies.clear()
		collision_mask = _standing_collision_mask


func _complete_move() -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	if _state == "seat":
		global_position = _seat_position
		rotation.y = float(_seat_record.get("facing_yaw", rotation.y))
		_active_chair_bodies = _seat_record.get("chair_bodies", [])
		_set_chair_collision_disabled(true)
		_collision_shape.set_deferred("disabled", true)
		var visual_offset: Vector3 = _seat_record.get("visual_offset", Vector3(0.0, 0.06, 0.08))
		var marker := _seat_record.get("marker", null) as Marker3D
		if is_instance_valid(marker) and marker.has_meta("visual_offset"):
			visual_offset = marker.get_meta("visual_offset")
		_visual_root.position = visual_offset
		CHARACTER_VISUAL.set_sitting(_animation_player, true, _visual_root)
		if is_instance_valid(_order_bubble):
			_order_bubble.text = "%s\nMENIKMATI KOPI" % customer_name
		_state = "seated"
		_idle_time = 0.0
	elif _state == "seat_exit":
		global_position = _seat_record.get("stand_position", _exit_position)
		_visual_root.position = Vector3.ZERO
		CHARACTER_VISUAL.set_sitting(_animation_player, false, _visual_root)
		_collision_shape.set_deferred("disabled", false)
		_set_chair_collision_disabled(false)
		if is_instance_valid(_cafe):
			_cafe.release_customer_seat(self)
		_seat_record.clear()
		move_to(_exit_position, "leaving")
	elif _state == "counter":
		_state = "waiting"
	elif _state == "pickup_travel":
		_state = "pickup_wait"
		GameManager.customer_at_pickup.emit(self)
	elif _state == "leaving":
		queue_free()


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
		_seat_wait_time = _random.randf_range(14.0, 26.0)
		move_to(_seat_record.get("stand_position", _seat_position), "seat")
	else:
		move_to(_exit_position, "leaving")


func call_to_pickup(target: Vector3) -> void:
	_pickup_position = target
	move_to(_pickup_position, "pickup_travel")
