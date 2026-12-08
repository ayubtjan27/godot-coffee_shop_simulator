extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LANDING := Vector3(6.11, 1.6, -2.11)
const STAIR_TOP := Vector3(2.65, 3.2, -2.11)
const ROOFTOP_STAIR_BOTTOM := Vector3(8.5, 3.2, -4.5)
const ROOFTOP_STAIR_LANDING := Vector3(8.5, 4.2, -1.2)
const ROOFTOP_STAIR_TOP := Vector3(4.5, 7.19, -1.2)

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
var _move_target := Vector3.ZERO
var _route_waypoints: Array[Vector3] = []
var _route_waypoint_index := 0
var _direct_stair_route := false
var _remaining_wait_minutes := 30
var _self_service_duration := 0.0
var _self_service_visits := 0
var _self_service_repeat := false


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
	set_guest_name(customer_name)
	set_order_bubble("%s\n%s" % [customer_name, order.get("drink", "Coffee")])
	move_to(target, next_state)


func set_guest_name(next_name: String) -> void:
	customer_name = next_name
	set_order_bubble(customer_name)


func set_order_bubble(text: String) -> void:
	if not is_instance_valid(_order_bubble):
		_order_bubble = Label3D.new()
		_order_bubble.name = "OrderBubble"
		_order_bubble.position = Vector3(0, 2.25, 0)
		_order_bubble.font_size = 30
		_order_bubble.pixel_size = 0.0026
		_order_bubble.outline_size = 8
		_order_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_order_bubble.no_depth_test = false
		add_child(_order_bubble)
	_order_bubble.text = text


func begin_waiting(maximum_minutes: int) -> void:
	_remaining_wait_minutes = clampi(maximum_minutes, 1, 30)


func advance_wait_minute() -> bool:
	if not ["queue", "counter", "waiting"].has(_state):
		return false
	_remaining_wait_minutes -= 1
	if _remaining_wait_minutes > 0:
		return false
	set_order_bubble("%s\nMENINGGALKAN ANTREAN" % customer_name)
	move_to(_exit_position, "leaving")
	return true


func start_self_service(target: Vector3) -> void:
	if _self_service_visits >= 2:
		move_to(_exit_position, "leaving")
		return
	order = {
		"customer_name": customer_name,
		"drink": "Self-service",
		"price": 22000,
		"serving": "dine_in",
	}
	_self_service_repeat = _self_service_visits > 0
	set_order_bubble("%s\nSELF-SERVICE" % customer_name)
	move_to(target, "self_service_travel")


func _finish_self_service() -> void:
	_self_service_visits += 1
	GameManager.complete_customer_self_service(self)
	set_order_bubble("%s\nKOPI SIAP" % customer_name)
	if _self_service_visits < 2 and _random.randf() < 0.08:
		_state = "self_service_pause"
		_idle_time = 0.0
		_self_service_duration = _random.randf_range(8.0, 20.0)
		return
	if _random.randf() < 0.7 and is_instance_valid(_cafe):
		_seat_record = _cafe.claim_customer_seat(self)
		if not _seat_record.is_empty():
			_seat_position = _seat_record.get("position", _seat_position)
			_seat_wait_time = _random.randf_range(12.0, 24.0)
			move_to(_seat_position, "seat")
			return
	move_to(_exit_position, "leaving")


func move_to(target: Vector3, next_state: String) -> void:
	_state = next_state
	_route_waypoints.clear()
	_route_waypoint_index = 0
	if target.y > 6.5:
		if global_position.y < 1.0:
			if global_position.z > 4.5:
				_route_waypoints.append(Vector3(0.0, 0.02, 4.2))
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
			_route_waypoints.append(STAIR_BOTTOM)
			_route_waypoints.append(STAIR_LANDING)
			_route_waypoints.append(STAIR_TOP)
		if global_position.y < 3.5:
			_route_waypoints.append(Vector3(2.8, 3.2, -3.4))
			_route_waypoints.append(Vector3(6.0, 3.2, -4.6))
			_route_waypoints.append(Vector3(8.5, 3.2, -5.3))
			_route_waypoints.append(ROOFTOP_STAIR_BOTTOM)
			_route_waypoints.append(ROOFTOP_STAIR_LANDING)
			_route_waypoints.append(ROOFTOP_STAIR_TOP)
		elif global_position.y < 6.5:
			_route_waypoints.append(ROOFTOP_STAIR_LANDING)
			_route_waypoints.append(ROOFTOP_STAIR_TOP)
	elif global_position.y > 6.5:
		_route_waypoints.append(ROOFTOP_STAIR_TOP)
		_route_waypoints.append(ROOFTOP_STAIR_LANDING)
		_route_waypoints.append(ROOFTOP_STAIR_BOTTOM)
		_route_waypoints.append(Vector3(8.5, 3.2, -5.3))
		_route_waypoints.append(Vector3(6.0, 3.2, -4.6))
		_route_waypoints.append(Vector3(2.8, 3.2, -3.4))
		if target.y < 1.0:
			_route_waypoints.append(STAIR_TOP)
			_route_waypoints.append(STAIR_LANDING)
			_route_waypoints.append(STAIR_BOTTOM)
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 5.4))
			_route_waypoints.append(Vector3(2.4, 0.02, 5.4))
			_route_waypoints.append(Vector3(2.4, 0.02, 4.2))
		_route_waypoints.append(target)
	elif target.y > 1.0 and global_position.y < 1.0:
		if global_position.z > 4.5:
			_route_waypoints.append(Vector3(0.0, 0.02, 4.2))
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
		_route_waypoints.append(STAIR_BOTTOM)
		_route_waypoints.append(STAIR_LANDING)
		_route_waypoints.append(STAIR_TOP)
		if target.z < -2.7:
			_route_waypoints.append(Vector3(1.7, target.y, -2.65))
			_route_waypoints.append(Vector3(target.x, target.y, -2.65))
			_route_waypoints.append(Vector3(target.x, target.y, -3.2))
		_route_waypoints.append(target)
	elif target.y < 1.0 and global_position.y > 1.0:
		if global_position.z < -3.05:
			_route_waypoints.append(Vector3(global_position.x, global_position.y, -2.65))
			_route_waypoints.append(Vector3(1.7, global_position.y, -2.65))
		_route_waypoints.append(Vector3(1.7, 3.2, STAIR_TOP.z))
		_route_waypoints.append(STAIR_TOP)
		_route_waypoints.append(STAIR_LANDING)
		_route_waypoints.append(STAIR_BOTTOM)
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 5.4))
		_route_waypoints.append(Vector3(2.4, 0.02, 5.4))
		_route_waypoints.append(Vector3(2.4, 0.02, 4.2))
		_route_waypoints.append(target)
	if target.y > 6.5:
		if global_position.y < 6.5:
			var rooftop_seat_approach_z := -5.5 if target.z < -4.0 else -2.0
			_route_waypoints.append(Vector3(2.0, ROOFTOP_STAIR_TOP.y, ROOFTOP_STAIR_TOP.z))
			_route_waypoints.append(Vector3(2.0, ROOFTOP_STAIR_TOP.y, rooftop_seat_approach_z))
			_route_waypoints.append(Vector3(target.x, ROOFTOP_STAIR_TOP.y, rooftop_seat_approach_z))
		_route_waypoints.append(target)
	_direct_stair_route = false
	_move_target = _route_waypoints[0] if not _route_waypoints.is_empty() else target
	if is_instance_valid(navigation_agent):
		navigation_agent.target_position = _move_target


func _physics_process(delta: float) -> void:
	if (
		_state == "idle"
		or _state == "seated"
		or _state == "pickup_wait"
		or _state == "self_service_wait"
		or _state == "self_service_pause"
	):
		_process_idle_state(delta)
		return
	if (
		(_direct_stair_route or navigation_agent.is_navigation_finished())
		and global_position.distance_to(_move_target) <= navigation_agent.target_desired_distance
	):
		if _route_waypoint_index < _route_waypoints.size() - 1:
			_route_waypoint_index += 1
			_move_target = _route_waypoints[_route_waypoint_index]
			var current_waypoint := _route_waypoints[_route_waypoint_index]
			var previous_waypoint := _route_waypoints[_route_waypoint_index - 1]
			_direct_stair_route = (
				current_waypoint.distance_to(ROOFTOP_STAIR_LANDING) < 0.1
				or (
					previous_waypoint.distance_to(ROOFTOP_STAIR_LANDING) < 0.1
					and (
						current_waypoint.distance_to(ROOFTOP_STAIR_TOP) < 0.1
						or current_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
					)
				)
				or current_waypoint.distance_to(STAIR_LANDING) < 0.1
				or (
					previous_waypoint.distance_to(STAIR_LANDING) < 0.1
					and (
						current_waypoint.distance_to(STAIR_TOP) < 0.1
						or current_waypoint.distance_to(STAIR_BOTTOM) < 0.1
					)
				)
				or (
					previous_waypoint.distance_to(STAIR_BOTTOM) < 0.1
					and current_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 4.0)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 4.0)) < 0.1
					and current_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 5.4)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(6.0, 3.2, -4.6)) < 0.1
					and current_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
					and current_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
				)
				or (
					previous_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
					and current_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
				)
			)
			navigation_agent.target_position = _move_target
			_set_walking(false)
			velocity = Vector3.ZERO
			return
		_route_waypoints.clear()
		_complete_move()
		if not is_inside_tree() or _state == "seated" or _state == "pickup_wait" or _state == "leaving":
			return
	var next_position := _move_target
	if not _direct_stair_route and not navigation_agent.is_navigation_finished():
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
	_visual_root.position.y = absf(sin(_walk_clock)) * 0.035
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
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 0.12)
	move_and_slide()


func _process_idle_state(delta: float) -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	if _state == "self_service_wait":
		_idle_time += delta
		if _idle_time >= _self_service_duration:
			_finish_self_service()
		return
	if _state == "self_service_pause":
		_idle_time += delta
		if _idle_time >= _self_service_duration:
			start_self_service(Vector3(-12.2, 0.02, 4.7))
		return
	if _state == "seated":
		_idle_time += delta
		if _idle_time >= _seat_wait_time:
			_state = "seat_exit"
			move_to(_seat_record.get("stand_position", _exit_position), "seat_exit")


func _complete_move() -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	if _state == "seat":
		global_position = _seat_position
		_collision_shape.set_deferred("disabled", true)
		rotation.y = float(_seat_record.get("facing_yaw", rotation.y))
		var visual_offset: Vector3 = _seat_record.get("visual_offset", Vector3.ZERO)
		var marker := _seat_record.get("marker", null) as Marker3D
		if is_instance_valid(marker) and marker.has_meta("visual_offset"):
			visual_offset = marker.get_meta("visual_offset")
		_visual_root.position = visual_offset
		CHARACTER_VISUAL.set_sitting(_animation_player, true)
		if is_instance_valid(_order_bubble):
			_order_bubble.text = "%s\nMENIKMATI KOPI" % customer_name
		_state = "seated"
		_idle_time = 0.0
	elif _state == "seat_exit":
		global_position = _seat_record.get("stand_position", _exit_position)
		rotation.y = float(_seat_record.get("facing_yaw", rotation.y))
		_collision_shape.set_deferred("disabled", false)
		_visual_root.position.y = 0.0
		CHARACTER_VISUAL.set_sitting(_animation_player, false)
		if is_instance_valid(_cafe):
			_cafe.release_customer_seat(self)
		_seat_record.clear()
		move_to(_exit_position, "leaving")
	elif _state == "counter":
		_state = "waiting"
		GameManager.customer_at_counter.emit(self)
	elif _state == "pickup_travel":
		_state = "pickup_wait"
		GameManager.customer_at_pickup.emit(self)
	elif _state == "self_service_travel":
		_state = "self_service_wait"
		_idle_time = 0.0
		_self_service_duration = _random.randf_range(3.0, 7.0)
	elif _state == "leaving":
		queue_free()


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	if _state == "seated":
		CHARACTER_VISUAL.set_sitting(_animation_player, not walking)
	else:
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
