extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")
const STAIR_BOTTOM := Vector3(4.25, 0.0, 2.45)
const STAIR_LANDING := Vector3(4.25, 1.65, -1.25)
const STAIR_TOP := Vector3(2.2, 3.2, -1.25)
const SERVICE_COUNTER_WEST_X := -6.25
const SERVICE_COUNTER_APPROACH_Z := -2.8
const RESPAWN_POSITION := Vector3(0.0, 0.02, 4.1)
const AUTO_TELEPORT_DISTANCE := 50.0
const FALL_RESPAWN_HEIGHT := -2.0
signal sat_down(seat_index: int)
signal stood_up(seat_index: int)

@export var walk_speed := 3.3
@export var run_speed := 5.2
@export var movement_acceleration := 18.0
@export var movement_braking := 20.0
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-12.0)
@export var max_camera_pitch := deg_to_rad(38.0)
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var _virtual_move := Vector2.ZERO
var _sprint_pressed := false
var _camera_yaw := 0.0
var _movement_reference_yaw := 0.0
var _movement_input_active := false
var _camera_pitch := deg_to_rad(12.0)
var _mouse_camera_drag := false
var _auto_move_target := Vector3.ZERO
var _auto_move_radius := 1.0
var _auto_move_active := false
var _auto_direct_waypoints := false
var _auto_direct_route := false
var _auto_waypoints: Array[Vector3] = []
var _auto_waypoint_index := 0
var _navigation_wait := 0.0
var _pending_seat := false
var _seat_target := Vector3.ZERO
var _seat_stand_position := Vector3.ZERO
var _seat_facing_yaw := 0.0
var _seat_index := -1
var _is_sitting := false
var _collision_shape: CollisionShape3D
var _camera_distance := 2.4
var _camera_collision_distance := 2.4
var _camera_pivot: Node3D
var _camera: Camera3D
var _camera_collision_probe: RayCast3D
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false


func _ready() -> void:
	floor_snap_length = 0.2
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
	_camera_pivot.position = Vector3(0, 1.55, 0)
	add_child(_camera_pivot)
	_camera_collision_probe = RayCast3D.new()
	_camera_collision_probe.name = "CameraCollisionProbe"
	_camera_collision_probe.collision_mask = 1
	_camera_collision_probe.add_exception(self)
	_camera_pivot.add_child(_camera_collision_probe)
	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.current = true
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
	if global_position.distance_to(target) > AUTO_TELEPORT_DISTANCE:
		teleport_to(target)
		return
	_auto_move_target = target
	_auto_move_radius = maxf(0.35, stop_distance)
	_auto_direct_route = (
		(target.x < -9.0 and global_position.x > -8.0)
		or _is_parking_to_road_route(target, global_position)
	)
	_auto_direct_waypoints = (
		_auto_direct_route
		or (
			global_position.y < 1.0
			and _needs_service_counter_entry(target, global_position)
		)
	)
	_auto_waypoints = _route_to_target(target)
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
	if target.x < -9.0 and global_position.x > -8.0:
		var route_z := global_position.z
		if route_z > 1.55 and route_z < 4.5:
			route_z = 4.2
			waypoints.append(Vector3(global_position.x, 0.02, route_z))
		waypoints.append(Vector3(-6.25, 0.02, route_z))
		waypoints.append(Vector3(-6.25, 0.02, 0.0))
		waypoints.append(Vector3(-8.2, 0.02, 0.0))
		waypoints.append(Vector3(-10.0, 0.02, 0.0))
		waypoints.append(Vector3(-10.5, 0.02, -3.0))
		waypoints.append(Vector3(-16.0, 0.02, -3.0))
		waypoints.append(Vector3(target.x, 0.02, -3.0))
	elif _is_parking_to_road_route(target, global_position):
		waypoints.append(Vector3(4.4, 0.02, -19.7))
		waypoints.append(Vector3(10.4, 0.02, -18.0))
		waypoints.append(target)
	elif target.y > 1.0 and global_position.y < 1.0:
		if global_position.z > 4.5:
			waypoints.append(Vector3(0.0, 0.02, 4.2))
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_TOP)
	elif target.y < 1.0 and global_position.y > 1.0:
		if global_position.z < -3.05:
			waypoints.append(Vector3(global_position.x, global_position.y, -2.65))
		if global_position.x > 2.2:
			waypoints.append(Vector3(1.7, global_position.y, -2.65))
		waypoints.append(Vector3(1.7, global_position.y, -1.25))
		waypoints.append(STAIR_TOP)
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
	var route_origin := global_position if waypoints.is_empty() else waypoints[-1]
	if _needs_service_counter_entry(target, route_origin):
		if route_origin.z > 4.5:
			route_origin = Vector3(0.0, 0.02, 4.2)
			waypoints.append(route_origin)
		if route_origin.z > 1.55 and route_origin.z < 3.6:
			route_origin = Vector3(0.9, 0.02, 4.0)
			waypoints.append(route_origin)
		if route_origin.x > SERVICE_COUNTER_WEST_X:
			route_origin.x = SERVICE_COUNTER_WEST_X
			waypoints.append(route_origin)
		if route_origin.z > SERVICE_COUNTER_APPROACH_Z:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, SERVICE_COUNTER_APPROACH_Z)
			waypoints.append(route_origin)
		waypoints.append(Vector3(target.x, 0.02, SERVICE_COUNTER_APPROACH_Z))
	if target.y > 1.0 and target.z < -2.7 and route_origin.z > -2.7:
		waypoints.append(Vector3(1.7, target.y, STAIR_TOP.z))
		waypoints.append(Vector3(1.7, target.y, -2.65))
		waypoints.append(Vector3(target.x, target.y, -2.65))
		waypoints.append(Vector3(target.x, target.y, -3.2))
	waypoints.append(target)
	return waypoints


func _is_parking_to_road_route(target: Vector3, origin: Vector3) -> bool:
	return (
		target.x >= 10.0
		and target.x <= 16.0
		and target.z >= -30.0
		and target.z <= 35.0
		and origin.x < 10.0
		and origin.z >= -25.0
		and origin.z <= -11.0
	)


func _needs_service_counter_entry(target: Vector3, route_origin: Vector3) -> bool:
	return (
		target.y < 1.0
		and target.z < -2.0
		and absf(target.x) <= 4.5
		and route_origin.y < 1.0
		and route_origin.z > -2.0
	)


func _set_next_auto_waypoint() -> void:
	_auto_waypoint_index += 1
	if _auto_waypoint_index >= _auto_waypoints.size():
		_auto_move_active = false
		_finish_pending_seat()
		return
	var current_waypoint := _auto_waypoints[_auto_waypoint_index]
	var previous_waypoint := _auto_waypoints[_auto_waypoint_index - 1]
	_auto_direct_waypoints = (
		_auto_direct_route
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
	)
	navigation_agent.target_position = _auto_waypoints[_auto_waypoint_index]
	_navigation_wait = 0.0


func _finish_pending_seat() -> void:
	if not _pending_seat:
		return
	global_position = _seat_target
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_auto_move_active = false
	_is_sitting = true
	_pending_seat = false
	_collision_shape.set_deferred("disabled", true)
	_visual_root.position.y = 0.0
	_camera_pivot.position.y = 1.25
	CHARACTER_VISUAL.set_sitting(_animation_player, true)
	sat_down.emit(_seat_index)
	if is_instance_valid(_animation_player):
		_animation_player.speed_scale = 1.0


func _stand_up() -> void:
	if not _is_sitting:
		return
	global_position = _seat_stand_position
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_is_sitting = false
	_collision_shape.set_deferred("disabled", false)
	_visual_root.position.y = 0.0
	_camera_pivot.position.y = 1.55
	CHARACTER_VISUAL.set_sitting(_animation_player, false)
	stood_up.emit(_seat_index)
	_seat_index = -1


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
	_auto_direct_route = false
	_auto_waypoints.clear()
	_auto_waypoint_index = 0
	_navigation_wait = 0.0
	_virtual_move = Vector2.ZERO
	_pending_seat = false
	_movement_input_active = false


func respawn() -> void:
	teleport_to(RESPAWN_POSITION)
	rotation.y = 0.0
	_camera_yaw = 0.0
	_camera_pitch = deg_to_rad(12.0)
	_camera_collision_distance = _camera_distance
	_sprint_pressed = false
	_seat_index = -1
	_visual_root.position = Vector3.ZERO
	_camera_pivot.position.y = 1.55
	_collision_shape.set_deferred("disabled", false)
	_set_walking(false)
	_update_camera()


func _physics_process(delta: float) -> void:
	if global_position.y < FALL_RESPAWN_HEIGHT:
		respawn()
		return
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
		to_target.y = 0.0
		var arrival_radius := _auto_move_radius + (0.05 if _pending_seat else 0.0)
		if to_target.length() <= arrival_radius:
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
				movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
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
	if _pending_seat and _auto_move_active and Vector2(_seat_target.x - global_position.x, _seat_target.z - global_position.z).length() <= _auto_move_radius:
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
			_camera_distance = maxf(1.7, _camera_distance - 0.35)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_distance = minf(8.0, _camera_distance + 0.35)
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


func _update_camera(delta: float = 1.0 / 60.0) -> void:
	if not is_instance_valid(_camera_pivot) or not is_instance_valid(_camera):
		return
	_camera_pivot.global_rotation = Vector3(_camera_pitch, _camera_yaw, 0)
	_camera_collision_probe.target_position = Vector3(0, 0, -_camera_distance)
	_camera_collision_probe.force_raycast_update()
	if _camera_collision_probe.is_colliding() and _camera_collision_probe.get_collision_normal().y < -0.7:
		_camera_pitch = minf(_camera_pitch, deg_to_rad(4.0))
		_camera_pivot.global_rotation = Vector3(_camera_pitch, _camera_yaw, 0)
		_camera_collision_probe.force_raycast_update()
	if _camera_collision_probe.is_colliding():
		var hit_distance := _camera_pivot.global_position.distance_to(
			_camera_collision_probe.get_collision_point()
		)
		_camera_collision_distance = minf(_camera_collision_distance, maxf(0.45, hit_distance - 0.28))
	else:
		_camera_collision_distance = move_toward(
			_camera_collision_distance,
			_camera_distance,
			maxf(delta, 0.0) * 5.5
		)
	_camera.position = Vector3(0, 0, -_camera_collision_distance)
	_camera.look_at(_camera_pivot.global_position, Vector3.UP)
