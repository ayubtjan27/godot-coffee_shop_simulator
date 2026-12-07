extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")
const MEZZANINE_FLOOR_Y := 3.2
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LANDING := Vector3(6.11, 1.6, -2.11)
const STAIR_TOP := Vector3(2.65, MEZZANINE_FLOOR_Y, -2.11)
const SERVICE_COUNTER_WEST_X := -5.65
const SERVICE_COUNTER_APPROACH_Z := -2.65
const ACADEMY_DOOR_EAST := Vector3(-6.35, 0.02, 2.0)
const ACADEMY_DOOR_WEST := Vector3(-7.65, 0.02, 2.0)
const EAST_WALKWAY_SOUTH := Vector3(8.3, 0.02, 5.4)
const EAST_WALKWAY_NORTH := Vector3(8.3, 0.02, -7.8)

const WALL_LAYER_BIT := 4
const CEILING_LAYER_BIT := 8
const FURNITURE_LAYER_BIT := 16
const CAMERA_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT | FURNITURE_LAYER_BIT
const CEILING_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT

const DEFAULT_CAMERA_DISTANCE := 1.75
const MIN_CAMERA_DISTANCE := 1.5
const MAX_CAMERA_DISTANCE := 2.4
const SHOULDER_RIGHT_OFFSET := 0.45
const STANDING_PIVOT_HEIGHT := 1.56
const SITTING_PIVOT_HEIGHT := 1.24
const CAMERA_SPHERE_RADIUS := 0.25
const CEILING_CHECK_HEIGHT := 1.45

signal sat_down(seat_index: int)
signal stood_up(seat_index: int)

@export var walk_speed := 3.3
@export var run_speed := 5.2
@export var movement_acceleration := 18.0
@export var movement_braking := 20.0
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-16.0)
@export var max_camera_pitch := deg_to_rad(36.0)
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var _virtual_move := Vector2.ZERO
var _sprint_pressed := false
var _camera_yaw := 0.0
var _movement_reference_yaw := 0.0
var _movement_input_active := false
var _camera_pitch := deg_to_rad(10.0)
var _effective_camera_pitch := deg_to_rad(10.0)
var _auto_tilt_down := 0.0
var _mouse_camera_drag := false
var _auto_move_target := Vector3.ZERO
var _auto_move_radius := 1.0
var _auto_move_active := false
var _auto_direct_waypoints := false
var _auto_waypoints: Array[Vector3] = []
var _auto_waypoint_index := 0
var _navigation_wait := 0.0
var _pending_seat := false
var _seat_target := Vector3.ZERO
var _seat_stand_position := Vector3.ZERO
var _seat_facing_yaw := 0.0
var _seat_visual_offset := Vector3(0.0, 0.06, 0.08)
var _seat_marker: Marker3D
var _active_chair_bodies: Array = []
var _standing_collision_mask := 31
var _seat_index := -1
var _is_sitting := false
var _collision_shape: CollisionShape3D
var _camera_distance := DEFAULT_CAMERA_DISTANCE
var _effective_camera_distance := DEFAULT_CAMERA_DISTANCE
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera_shapecast: ShapeCast3D
var _ceiling_raycast: RayCast3D
var _camera: Camera3D
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false


func _ready() -> void:
	floor_snap_length = 0.22
	_standing_collision_mask = collision_mask
	navigation_agent.path_desired_distance = 0.24
	navigation_agent.target_desired_distance = 0.3
	_collision_shape = $CollisionShape3D
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	_animation_player = CHARACTER_VISUAL.build(_visual_root, true, 101)
	rotation.y = 0.0

	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(-SHOULDER_RIGHT_OFFSET, STANDING_PIVOT_HEIGHT, 0.0)
	add_child(_camera_pivot)

	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = CAMERA_SPHERE_RADIUS

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpringArm"
	_spring_arm.shape = sphere_shape
	_spring_arm.collision_mask = CAMERA_COLLISION_MASK
	_spring_arm.spring_length = _camera_distance
	_spring_arm.margin = 0.04
	_spring_arm.rotation.y = PI
	_camera_pivot.add_child(_spring_arm)

	_camera_shapecast = ShapeCast3D.new()
	_camera_shapecast.name = "CameraShapeCast"
	_camera_shapecast.shape = sphere_shape
	_camera_shapecast.collision_mask = CAMERA_COLLISION_MASK
	_camera_shapecast.target_position = Vector3(0.0, 0.0, -_camera_distance)
	_camera_shapecast.max_results = 4
	_camera_shapecast.enabled = true
	_camera_pivot.add_child(_camera_shapecast)

	_ceiling_raycast = RayCast3D.new()
	_ceiling_raycast.name = "CeilingRayCast"
	_ceiling_raycast.collision_mask = CEILING_COLLISION_MASK
	_ceiling_raycast.target_position = Vector3(0.0, CEILING_CHECK_HEIGHT, 0.0)
	_ceiling_raycast.enabled = true
	_camera_pivot.add_child(_ceiling_raycast)

	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.current = true
	_camera.fov = 66.0
	_camera.near = 0.08
	_camera_pivot.add_child(_camera)
	_update_camera()


func set_move_input(input: Vector2) -> void:
	_virtual_move = input.limit_length(1.0)
	if _virtual_move.length_squared() > 0.01:
		if _is_sitting:
			_stand_up()
		_auto_move_active = false
		_auto_direct_waypoints = false
		_pending_seat = false


func set_sprint_input(pressed: bool) -> void:
	_sprint_pressed = pressed


func orbit_camera(relative: Vector2) -> void:
	_orbit_camera(relative)


func set_move_target(target: Vector3, stop_distance: float = 1.0) -> void:
	if _is_sitting:
		_stand_up()
	_auto_move_target = target
	_auto_move_radius = maxf(0.35, stop_distance)
	_auto_waypoints = _route_to_target(target)
	_auto_direct_waypoints = _auto_waypoints.size() > 1
	_auto_waypoint_index = 0
	_navigation_wait = 0.0
	_auto_move_active = true
	_virtual_move = Vector2.ZERO
	if not _auto_waypoints.is_empty():
		navigation_agent.target_position = _auto_waypoints[0]


func sit_at(seat: Dictionary) -> void:
	if _is_sitting:
		_stand_up()
		return
	_pending_seat = true
	_seat_target = seat.get("position", global_position)
	_seat_stand_position = seat.get("stand_position", _seat_target + Vector3(0, 0, -0.8))
	_seat_facing_yaw = float(seat.get("facing_yaw", rotation.y))
	_seat_visual_offset = seat.get("visual_offset", Vector3(0.0, 0.06, 0.08))
	_seat_marker = seat.get("marker", null) as Marker3D
	_active_chair_bodies = seat.get("chair_bodies", [])
	_seat_index = int(seat.get("index", -1))
	set_move_target(_seat_stand_position, 0.55)
	_auto_direct_waypoints = true
	_pending_seat = true


func stand_up() -> void:
	_stand_up()


func is_sitting() -> bool:
	return _is_sitting


func _route_to_target(target: Vector3) -> Array[Vector3]:
	var waypoints: Array[Vector3] = []
	var route_origin := global_position

	# 1. Descending from Mezzanine Floor 2 if target is on Ground Floor
	if target.y < 1.0 and route_origin.y > 1.0:
		waypoints.append(STAIR_TOP)
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		route_origin = waypoints[-1]

	# 2. Routing from Rear Parking Area (Z < -7.1) to South / Indoor areas
	if route_origin.z < -7.1 and target.z >= -7.0:
		waypoints.append(EAST_WALKWAY_NORTH)
		waypoints.append(EAST_WALKWAY_SOUTH)
		route_origin = waypoints[-1]

	# 3. Routing from Coffee Academy / Self-Service (X < -7.0) to Main Hall / Exterior
	if route_origin.x < -7.0 and target.x >= -7.0:
		if route_origin.z < 5.0:
			waypoints.append(ACADEMY_DOOR_WEST)
			waypoints.append(ACADEMY_DOOR_EAST)
			route_origin = waypoints[-1]

	# 4. Climbing to Mezzanine Floor 2 (only in Main Hall)
	if target.y > 1.0 and route_origin.y < 1.0:
		if route_origin.z > 4.6:
			waypoints.append(Vector3(0.0, 0.02, 4.2))
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_TOP)
		waypoints.append(target)
		return waypoints

	# 5. Routing into Rear Parking Area (Z < -7.1)
	if target.z < -7.1 and route_origin.z >= -7.1:
		if route_origin.z < 4.6 and route_origin.x < 7.0:
			waypoints.append(Vector3(0.0, 0.02, 5.4))
		waypoints.append(EAST_WALKWAY_SOUTH)
		waypoints.append(EAST_WALKWAY_NORTH)
		waypoints.append(target)
		return waypoints

	# 6. Routing into Coffee Academy / Self-Service Room (X < -7.0, Z < 5.0)
	if target.x < -7.0 and target.z < 5.0 and route_origin.x >= -7.0:
		if route_origin.z > 5.2:
			waypoints.append(Vector3(0.0, 0.02, 4.2))
		elif route_origin.z < -2.0:
			waypoints.append(Vector3(SERVICE_COUNTER_WEST_X, 0.02, SERVICE_COUNTER_APPROACH_Z))
			waypoints.append(Vector3(SERVICE_COUNTER_WEST_X, 0.02, 2.0))
		waypoints.append(ACADEMY_DOOR_EAST)
		waypoints.append(ACADEMY_DOOR_WEST)
		waypoints.append(target)
		return waypoints

	# 7. Routing behind Main Hall Service Counter
	if _needs_service_counter_entry(target, route_origin):
		if route_origin.z > 4.5:
			route_origin = Vector3(0.0, 0.02, 4.2)
			waypoints.append(route_origin)
		if route_origin.z > 1.55 and route_origin.z < 3.6:
			route_origin = Vector3(0.9, 0.02, 4.0)
			waypoints.append(route_origin)
		if route_origin.x > SERVICE_COUNTER_WEST_X:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, route_origin.z)
			waypoints.append(route_origin)
		if route_origin.z > SERVICE_COUNTER_APPROACH_Z:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, SERVICE_COUNTER_APPROACH_Z)
			waypoints.append(route_origin)
		waypoints.append(Vector3(target.x, 0.02, SERVICE_COUNTER_APPROACH_Z))

	waypoints.append(target)
	return waypoints


func _needs_service_counter_entry(target: Vector3, route_origin: Vector3) -> bool:
	return (
		target.y < 1.0
		and target.x >= -6.8
		and target.x <= 5.5
		and target.z < -2.0
		and target.z >= -6.9
		and route_origin.y < 1.0
		and route_origin.z > -2.0
	)


func _set_next_auto_waypoint() -> void:
	_auto_waypoint_index += 1
	if _auto_waypoint_index >= _auto_waypoints.size():
		_auto_move_active = false
		_finish_pending_seat()
		return
	navigation_agent.target_position = _auto_waypoints[_auto_waypoint_index]
	_navigation_wait = 0.0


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


func _finish_pending_seat() -> void:
	if not _pending_seat:
		return
	global_position = _seat_target
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_auto_move_active = false
	_is_sitting = true
	_pending_seat = false
	_set_chair_collision_disabled(true)
	_collision_shape.set_deferred("disabled", true)
	if is_instance_valid(_seat_marker) and _seat_marker.has_meta("visual_offset"):
		_seat_visual_offset = _seat_marker.get_meta("visual_offset")
	_visual_root.position = _seat_visual_offset
	sat_down.emit(_seat_index)
	_is_walking = false
	CHARACTER_VISUAL.set_sitting(_animation_player, true, _visual_root)
	if is_instance_valid(_animation_player):
		_animation_player.speed_scale = 1.0
	_update_camera()


func _stand_up() -> void:
	if not _is_sitting:
		return
	global_position = _seat_stand_position
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_is_sitting = false
	_visual_root.position = Vector3.ZERO
	CHARACTER_VISUAL.set_sitting(_animation_player, false, _visual_root)
	_collision_shape.set_deferred("disabled", false)
	_set_chair_collision_disabled(false)
	_seat_marker = null
	stood_up.emit(_seat_index)
	_seat_index = -1
	_update_camera()


func cancel_auto_move() -> void:
	_auto_move_active = false
	_auto_direct_waypoints = false


func teleport_to(target: Vector3) -> void:
	if _is_sitting:
		_stand_up()
	global_position = target
	velocity = Vector3.ZERO
	_auto_move_active = false
	_auto_direct_waypoints = false
	_virtual_move = Vector2.ZERO
	_pending_seat = false
	_update_camera()


func _physics_process(delta: float) -> void:
	if _is_sitting:
		global_position = _seat_target
		velocity = Vector3.ZERO
		_update_camera()
		return
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	var input_vector := _virtual_move if _virtual_move.length_squared() > 0.001 else keyboard.limit_length(1.0)
	var movement_strength := 0.0
	var direction := Vector3.ZERO
	if input_vector.length_squared() > 0.01:
		if not _movement_input_active:
			_movement_reference_yaw = _camera_yaw
		_movement_input_active = true
		_auto_move_active = false
		_auto_direct_waypoints = false
		movement_strength = minf(input_vector.length(), 1.0)
		direction = _movement_direction(input_vector, _movement_reference_yaw)
	elif _auto_move_active:
		_movement_input_active = false
		var to_target := _auto_move_target - global_position
		var vertical_gap := absf(_auto_move_target.y - global_position.y)
		to_target.y = 0.0
		var arrival_radius := _auto_move_radius + (0.05 if _pending_seat else 0.0)
		if to_target.length() <= arrival_radius and vertical_gap < 0.75:
			_auto_move_active = false
			_finish_pending_seat()
		elif _auto_direct_waypoints:
			var to_waypoint := _auto_waypoints[_auto_waypoint_index] - global_position
			to_waypoint.y = 0.0
			if to_waypoint.length() <= navigation_agent.path_desired_distance:
				_set_next_auto_waypoint()
				if _auto_move_active:
					to_waypoint = _auto_waypoints[_auto_waypoint_index] - global_position
					to_waypoint.y = 0.0
			if _auto_move_active:
				direction = to_waypoint.normalized()
				movement_strength = clampf((to_target.length() + vertical_gap - _auto_move_radius) / 0.7, 0.35, 1.0)
		elif navigation_agent.is_navigation_finished():
			var waypoint := _auto_waypoints[_auto_waypoint_index]
			var to_waypoint := waypoint - global_position
			to_waypoint.y = 0.0
			if to_waypoint.length() <= navigation_agent.target_desired_distance:
				_set_next_auto_waypoint()
				if _auto_move_active:
					direction = (navigation_agent.get_next_path_position() - global_position)
					direction.y = 0.0
					direction = direction.normalized()
					movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
			else:
				_navigation_wait += delta
				direction = to_waypoint.normalized()
				movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
		else:
			direction = navigation_agent.get_next_path_position() - global_position
			direction.y = 0.0
			direction = direction.normalized()
			movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
	else:
		_movement_input_active = false

	if _is_sitting:
		_update_camera()
		return

	var current_speed := run_speed if _sprint_pressed and movement_strength > 0.0 else walk_speed
	if movement_strength > 0.0 and is_on_floor():
		var floor_normal := get_floor_normal()
		if floor_normal.y > 0.01:
			direction = direction.slide(floor_normal).normalized()
	var target_velocity := direction * current_speed * movement_strength
	var horizontal_velocity := Vector2(velocity.x, velocity.z)
	var change_rate := movement_acceleration if movement_strength > 0.0 else movement_braking
	horizontal_velocity = horizontal_velocity.move_toward(
		Vector2(target_velocity.x, target_velocity.z),
		change_rate * delta
	)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.y
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		var floor_normal := get_floor_normal()
		velocity.y = (
			-(velocity.x * floor_normal.x + velocity.z * floor_normal.z) / floor_normal.y
			if floor_normal.y > 0.01
			else 0.0
		)
	var horizontal_speed := horizontal_velocity.length()
	if horizontal_speed > 0.12:
		_set_walking(true)
		if is_instance_valid(_animation_player):
			_animation_player.speed_scale = clampf(horizontal_speed / current_speed, 0.15, 1.0)
		var turn_weight := 1.0 - exp(-12.0 * delta)
		var facing_direction := direction if movement_strength > 0.01 else Vector3(
			horizontal_velocity.x, 0.0, horizontal_velocity.y
		).normalized()
		rotation.y = lerp_angle(rotation.y, _facing_yaw(Vector2(facing_direction.x, facing_direction.z)), turn_weight)
	else:
		_set_walking(false)
		if is_instance_valid(_animation_player):
			_animation_player.speed_scale = 1.0
	move_and_slide()
	if (
		_pending_seat
		and _auto_move_active
		and absf(_seat_target.y - global_position.y) < 0.75
		and Vector2(_seat_target.x - global_position.x, _seat_target.z - global_position.z).length() <= _auto_move_radius
	):
		_auto_move_active = false
		_finish_pending_seat()
	_update_camera()


func _movement_direction(input_vector: Vector2, camera_yaw: float) -> Vector3:
	var local_direction := Vector3(-input_vector.x, 0.0, -input_vector.y)
	return local_direction.rotated(Vector3.UP, camera_yaw).normalized()


func _facing_yaw(horizontal_velocity: Vector2) -> float:
	return atan2(horizontal_velocity.x, horizontal_velocity.y)


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	CHARACTER_VISUAL.set_walking(_animation_player, walking)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and OS.get_name() != "Android":
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_camera_drag = event.pressed and _is_camera_drag_position(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera_distance = maxf(MIN_CAMERA_DISTANCE, _camera_distance - 0.15)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_distance = minf(MAX_CAMERA_DISTANCE, _camera_distance + 0.15)
	elif (
		event is InputEventMouseMotion
		and OS.get_name() != "Android"
		and _mouse_camera_drag
		and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	):
		_orbit_camera(event.relative)
	_update_camera()


func _is_camera_drag_position(position: Vector2) -> bool:
	var viewport_size := get_viewport().get_visible_rect().size
	return (
		position.x >= viewport_size.x * 0.52
		and position.y >= viewport_size.y * 0.16
		and position.y <= viewport_size.y * 0.78
	)


func _orbit_camera(delta: Vector2) -> void:
	_camera_yaw -= delta.x * look_sensitivity
	_camera_pitch = clampf(_camera_pitch - delta.y * look_sensitivity, min_camera_pitch, max_camera_pitch)
	_update_camera()


func _update_camera() -> void:
	if not is_instance_valid(_camera_pivot) or not is_instance_valid(_camera):
		return
	var pivot_height := SITTING_PIVOT_HEIGHT if _is_sitting else STANDING_PIVOT_HEIGHT
	var shoulder_world := Vector3(-SHOULDER_RIGHT_OFFSET, 0.0, 0.0).rotated(Vector3.UP, _camera_yaw)
	if is_inside_tree() and get_world_3d() != null:
		# Prevent the right-shoulder pivot itself from entering a side wall
		var space_state := get_world_3d().direct_space_state
		var head_origin := global_position + Vector3(0.0, pivot_height, 0.0)
		var shoulder_query := PhysicsRayQueryParameters3D.create(
			head_origin,
			head_origin + shoulder_world * 1.35,
			CAMERA_COLLISION_MASK
		)
		var shoulder_hit := space_state.intersect_ray(shoulder_query)
		if not shoulder_hit.is_empty():
			var safe_len := maxf(0.0, head_origin.distance_to(shoulder_hit["position"]) - CAMERA_SPHERE_RADIUS)
			shoulder_world = shoulder_world.normalized() * minf(SHOULDER_RIGHT_OFFSET, safe_len)
		_camera_pivot.global_position = head_origin + shoulder_world
	else:
		_camera_pivot.position = Vector3(shoulder_world.x, pivot_height, shoulder_world.z)

	_camera_pivot.global_rotation = Vector3(_camera_pitch, _camera_yaw, 0.0)

	# 1. Anti-clipping zoom-in using SpringArm3D + ShapeCast3D (SphereShape radius 0.25m)
	var desired_distance := _camera_distance
	if is_instance_valid(_spring_arm):
		_spring_arm.spring_length = desired_distance
	var safe_distance := desired_distance
	if is_inside_tree() and is_instance_valid(_camera_shapecast) and get_world_3d() != null:
		_camera_shapecast.target_position = Vector3(0.0, 0.0, -desired_distance)
		_camera_shapecast.force_shapecast_update()
		if _camera_shapecast.is_colliding():
			var safe_fraction := _camera_shapecast.get_closest_collision_safe_fraction()
			safe_distance = maxf(0.36, desired_distance * safe_fraction - 0.05)
	_effective_camera_distance = safe_distance

	var desired_cam_local := Vector3(0.0, 0.0, -safe_distance)
	_camera.position = desired_cam_local

	# 2. Ceiling/roof proximity detection (RayCast3D upward + auto tilt-down)
	_auto_tilt_down = 0.0
	if is_inside_tree() and is_instance_valid(_ceiling_raycast) and get_world_3d() != null:
		_ceiling_raycast.global_position = _camera.global_position
		_ceiling_raycast.global_rotation = Vector3.ZERO
		_ceiling_raycast.target_position = Vector3(0.0, CEILING_CHECK_HEIGHT, 0.0)
		_ceiling_raycast.force_raycast_update()
		if _ceiling_raycast.is_colliding():
			var hit_point := _ceiling_raycast.get_collision_point()
			var clearance := hit_point.y - _camera.global_position.y
			if clearance < CEILING_CHECK_HEIGHT:
				var proximity_ratio := clampf((CEILING_CHECK_HEIGHT - clearance) / CEILING_CHECK_HEIGHT, 0.0, 1.0)
				_auto_tilt_down = proximity_ratio * deg_to_rad(26.0)
				if clearance < 0.30:
					_camera.global_position.y = hit_point.y - 0.30

	_effective_camera_pitch = clampf(_camera_pitch + _auto_tilt_down, min_camera_pitch, deg_to_rad(44.0))
	var forward_dir := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, _camera_yaw)
	var look_drop := -0.32 - tan(_auto_tilt_down) * 1.45
	var look_target := _camera_pivot.global_position + Vector3(0.0, look_drop, 0.0) + forward_dir * 2.2
	if is_inside_tree():
		_camera.look_at(look_target, Vector3.UP)
