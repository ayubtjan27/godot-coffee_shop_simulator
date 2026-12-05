extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")

@export var walk_speed := 3.3
@export var run_speed := 5.2
@export var movement_acceleration := 18.0
@export var movement_braking := 20.0
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-12.0)
@export var max_camera_pitch := deg_to_rad(38.0)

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
var _camera_distance := 3.0
var _camera_pivot: Node3D
var _camera: Camera3D
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false


func _ready() -> void:
	floor_snap_length = 0.2
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	_animation_player = CHARACTER_VISUAL.build(_visual_root, true, 101)
	rotation.y = 0.0
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(0, 2.6, 0)
	add_child(_camera_pivot)
	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.current = true
	_camera_pivot.add_child(_camera)
	_update_camera()


func set_move_input(input: Vector2) -> void:
	_virtual_move = input.limit_length(1.0)
	if _virtual_move.length_squared() > 0.01:
		_auto_move_active = false


func set_sprint_input(pressed: bool) -> void:
	_sprint_pressed = pressed


func orbit_camera(relative: Vector2) -> void:
	_orbit_camera(relative)


func set_move_target(target: Vector3, stop_distance: float = 1.0) -> void:
	_auto_move_target = target
	_auto_move_target.y = global_position.y
	_auto_move_radius = maxf(0.35, stop_distance)
	_auto_move_active = true
	_virtual_move = Vector2.ZERO


func cancel_auto_move() -> void:
	_auto_move_active = false


func teleport_to(target: Vector3) -> void:
	global_position = target
	velocity = Vector3.ZERO
	_auto_move_active = false
	_virtual_move = Vector2.ZERO


func _physics_process(delta: float) -> void:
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
		movement_strength = minf(input_vector.length(), 1.0)
		direction = _movement_direction(input_vector, _movement_reference_yaw)
	elif _auto_move_active:
		_movement_input_active = false
		var to_target := _auto_move_target - global_position
		to_target.y = 0.0
		if to_target.length() <= _auto_move_radius:
			_auto_move_active = false
		else:
			direction = to_target.normalized()
			movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
	else:
		_movement_input_active = false

	var current_speed := run_speed if _sprint_pressed and movement_strength > 0.0 else walk_speed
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
		velocity.y = 0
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
			_camera_distance = maxf(3.0, _camera_distance - 0.5)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_distance = minf(10.0, _camera_distance + 0.5)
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
	_camera_pivot.global_rotation = Vector3(_camera_pitch, _camera_yaw, 0)
	_camera.position = Vector3(0, 0, -_camera_distance)
	var look_direction := Vector3(0, 0, 1.5).rotated(Vector3.UP, _camera_yaw)
	_camera.look_at(_camera_pivot.global_position + Vector3(0, -0.8, 0) + look_direction, Vector3.UP)
