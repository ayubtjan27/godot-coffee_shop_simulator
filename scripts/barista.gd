extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://scripts/character_visual.gd")

@export var walk_speed := 3.3
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-12.0)
@export var max_camera_pitch := deg_to_rad(38.0)

var _virtual_move := Vector2.ZERO
var _camera_yaw := 0.0
var _camera_pitch := deg_to_rad(12.0)
var _touch_positions: Dictionary = {}
var _camera_distance := 4.5
var _camera_pivot: Node3D
var _camera: Camera3D
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false
var _walk_clock := 0.0


func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	_animation_player = CHARACTER_VISUAL.build(_visual_root, true, 101)
	rotation.y = PI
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


func _physics_process(_delta: float) -> void:
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	var input_vector := _virtual_move if _virtual_move.length_squared() > 0.001 else keyboard
	var direction := Vector3(input_vector.x, 0, -input_vector.y)
	direction = direction.rotated(Vector3.UP, _camera_yaw).normalized()
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * _delta
	else:
		velocity.y = 0
	if direction.length_squared() > 0.01:
		_set_walking(true)
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 0.16)
		_walk_clock += _delta * 9.0
		_visual_root.position.y = absf(sin(_walk_clock)) * 0.045
	else:
		_set_walking(false)
		_visual_root.position.y = move_toward(_visual_root.position.y, 0.0, _delta * 0.25)
	move_and_slide()


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	CHARACTER_VISUAL.set_walking(_animation_player, walking)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_positions[event.index] = event.position
		else:
			_touch_positions.erase(event.index)
	elif event is InputEventScreenDrag:
		var old_distance := _current_pinch_distance()
		_touch_positions[event.index] = event.position
		if _touch_positions.size() >= 2:
			var new_distance := _current_pinch_distance()
			if old_distance > 0.0:
				_camera_distance = clampf(_camera_distance - (new_distance - old_distance) * 0.012, 3.0, 10.0)
		elif event.index == 0:
			_orbit_camera(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera_distance = maxf(3.0, _camera_distance - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_distance = minf(10.0, _camera_distance + 0.5)
	_update_camera()


func _current_pinch_distance() -> float:
	var points: Array = _touch_positions.values()
	if points.size() < 2:
		return 0.0
	return points[0].distance_to(points[1])


func _orbit_camera(delta: Vector2) -> void:
	_camera_yaw -= delta.x * look_sensitivity
	_camera_pitch = clampf(_camera_pitch - delta.y * look_sensitivity, min_camera_pitch, max_camera_pitch)
	_update_camera()


func _update_camera() -> void:
	if not is_instance_valid(_camera_pivot) or not is_instance_valid(_camera):
		return
	_camera_pivot.rotation = Vector3(_camera_pitch, _camera_yaw, 0)
	_camera.position = Vector3(0, 0, _camera_distance)
	_camera.look_at(_camera_pivot.global_position + Vector3(0, -0.8, 1.5), Vector3.UP)
