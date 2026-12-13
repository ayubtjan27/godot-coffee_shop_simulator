extends CharacterBody3D

const WALL_LAYER_BIT := 4
const CEILING_LAYER_BIT := 8
const FURNITURE_LAYER_BIT := 16
const CUSTOMER_ONLY_GATE_BIT := 32
const CAMERA_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT | FURNITURE_LAYER_BIT
const CEILING_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT

const DEFAULT_CAMERA_DISTANCE := 1.75
const DEFAULT_MIN_ZOOM := 0.60
const DEFAULT_MAX_ZOOM := 8.50
const SHOULDER_RIGHT_OFFSET := 0.45
const STANDING_PIVOT_HEIGHT := 1.56
const SITTING_PIVOT_HEIGHT := 1.24
const CAMERA_SPHERE_RADIUS := 0.25
const CEILING_CHECK_HEIGHT := 1.45
const TPP_WALL_CLEARANCE := 2.10
const TPP_WALL_ANGLES := [PI / 6.0, PI / 3.0, PI / 2.0, 2.0 * PI / 3.0, 5.0 * PI / 6.0]

var city_mode: bool = false
var tpp_wall_avoidance: bool = false
var _movement_reference_yaw := 0.0
var _stance_camera_offset: float = 0.0
var _block_manual_movement: bool = false
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-28.0)
@export var max_camera_pitch := deg_to_rad(46.0)
var _camera_view_mode := "first_person_hands"
var _camera_yaw := 0.0
var _camera_pitch := deg_to_rad(10.0)
var _effective_camera_pitch := deg_to_rad(10.0)
var _auto_tilt_down := 0.0
var _mouse_camera_drag := false
var _min_zoom := DEFAULT_MIN_ZOOM
var _max_zoom := DEFAULT_MAX_ZOOM
var _pinch_sensitivity := 1.0
var _wheel_sensitivity := 1.0
var _is_sitting := false
var _camera_distance := DEFAULT_CAMERA_DISTANCE
var _effective_camera_distance := DEFAULT_CAMERA_DISTANCE
var _tpp_wall_yaw := 0.0
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera_shapecast: ShapeCast3D
var _ceiling_raycast: RayCast3D
var _camera: Camera3D
var _visual_root: Node3D
var _fpp_hands_root: Node3D
var _fpp_body_lean_offset := Vector3.ZERO


func _setup_camera() -> void:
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
	_camera.near = 0.06
	_camera_pivot.add_child(_camera)
	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if manager != null and manager.has_signal("camera_settings_changed"):
		manager.connect("camera_settings_changed", _on_manager_camera_settings_changed)


func _sync_avatar_visibility_for_camera() -> void:
	var show_body := _camera_view_mode != "first_person_hands"
	if is_instance_valid(_visual_root):
		var human := _visual_root.get_node_or_null("HumanModel") as Node3D
		if is_instance_valid(human):
			human.visible = show_body
		var apron := _visual_root.get_node_or_null("GreenApron") as Node3D
		if is_instance_valid(apron):
			apron.visible = show_body
	if is_instance_valid(_fpp_hands_root):
		_fpp_hands_root.visible = not show_body


func restore_heading(yaw: float) -> void:
	rotation.y = yaw
	_camera_yaw = yaw
	_movement_reference_yaw = yaw
	_update_camera()


func _on_manager_camera_settings_changed() -> void:
	if city_mode:
		return
	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if manager != null and manager.get("camera_settings") is Dictionary:
		apply_camera_settings(manager.get("camera_settings"))


func apply_camera_settings(settings: Dictionary) -> void:
	_min_zoom = clampf(float(settings.get("min_zoom", DEFAULT_MIN_ZOOM)), 0.45, 2.0)
	_max_zoom = clampf(float(settings.get("max_zoom", DEFAULT_MAX_ZOOM)), 2.4, 12.0)
	_pinch_sensitivity = clampf(float(settings.get("pinch_sensitivity", 1.0)), 0.25, 3.0)
	_wheel_sensitivity = clampf(float(settings.get("wheel_sensitivity", 1.0)), 0.25, 3.0)
	look_sensitivity = clampf(float(settings.get("look_sensitivity", look_sensitivity)), 0.003, 0.02)
	var next_mode := _normalize_camera_view_mode(str(settings.get("view_mode", _camera_view_mode)))
	if not next_mode.is_empty():
		_camera_view_mode = next_mode
	var target_zoom := float(settings.get("zoom_distance", _camera_distance))
	if _camera_view_mode == "third_person_follow" and target_zoom < 2.4:
		target_zoom = 3.0
	_camera_distance = clampf(target_zoom, _min_zoom, _max_zoom)
	_sync_avatar_visibility_for_camera()
	_update_camera()


func set_camera_view_mode(view_mode: String) -> void:
	var normalized_mode := _normalize_camera_view_mode(view_mode)
	if normalized_mode.is_empty():
		return
	_camera_view_mode = normalized_mode
	if normalized_mode == "second_person_back":
		_camera_distance = clampf(1.75, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	elif normalized_mode == "third_person_follow":
		_camera_distance = clampf(2.45, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	else:
		_camera_distance = clampf(1.20, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	_sync_avatar_visibility_for_camera()
	_persist_zoom_to_manager()
	_update_camera()


func get_camera_view_mode() -> String:
	return _camera_view_mode


func _normalize_camera_view_mode(view_mode: String) -> String:
	match view_mode:
		"first_person_hands":
			return "first_person_hands"
		"second_person_back", "third_person_back":
			return "second_person_back"
		"third_person_follow", "five_person_wide":
			return "third_person_follow"
	return ""


func zoom_camera(distance_delta: float) -> void:
	_camera_distance = clampf(_camera_distance + distance_delta, _min_zoom, _max_zoom)
	_persist_zoom_to_manager()
	_update_camera()


func apply_pinch_zoom(pinch_pixel_delta: float) -> void:
	if absf(pinch_pixel_delta) < 0.25:
		return
	zoom_camera(-pinch_pixel_delta * 0.014 * _pinch_sensitivity)


func _persist_zoom_to_manager() -> void:
	if not is_inside_tree():
		return
	var manager := get_tree().root.get_node_or_null("GameManager")
	if manager != null and manager.get("camera_settings") is Dictionary:
		var cs: Dictionary = manager.get("camera_settings")
		cs["view_mode"] = _camera_view_mode
		cs["zoom_distance"] = snappedf(_camera_distance, 0.01)
		if manager.has_method("record_mission_progress"):
			manager.call("record_mission_progress", "zoom_view_check", 1)


func orbit_camera(relative: Vector2) -> void:
	_orbit_camera(relative)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and OS.get_name() != "Android":
			_mouse_camera_drag = event.pressed and _is_camera_drag_position(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_camera(-0.22 * _wheel_sensitivity)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_camera(0.22 * _wheel_sensitivity)
	elif event is InputEventMagnifyGesture:
		zoom_camera((1.0 - event.factor) * 2.4 * _pinch_sensitivity)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_EQUAL, KEY_KP_ADD]:
			zoom_camera(-0.25 * _wheel_sensitivity)
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			zoom_camera(0.25 * _wheel_sensitivity)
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
	var pitch_low := deg_to_rad(-48.0) if _camera_view_mode == "first_person_hands" else min_camera_pitch
	var pitch_high := deg_to_rad(52.0) if _camera_view_mode != "second_person_back" else max_camera_pitch
	if _camera_view_mode == "third_person_follow":
		pitch_low = deg_to_rad(-36.0)
		pitch_high = deg_to_rad(36.0)
	_camera_pitch = clampf(_camera_pitch + delta.y * look_sensitivity, pitch_low, pitch_high)
	_update_camera()


func _update_camera() -> void:
	if not is_instance_valid(_camera_pivot) or not is_instance_valid(_camera):
		return
	_sync_avatar_visibility_for_camera()

	# Mode 1: First Person (Hands / Eyes)
	if _camera_view_mode == "first_person_hands":
		_tpp_wall_yaw = 0.0
		var eye_h: float = SITTING_PIVOT_HEIGHT if _is_sitting else 1.58 + _stance_camera_offset
		var forward_flat := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, _camera_yaw)
		var eye_pos := global_position + Vector3(0.0, eye_h, 0.0) + forward_flat * 0.10 + _fpp_body_lean_offset
		if is_inside_tree():
			_camera_pivot.global_position = eye_pos
			_camera_pivot.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
		else:
			_camera_pivot.position = Vector3(0.0, eye_h, 0.0)
		_camera.position = Vector3.ZERO
		var zoom_t := inverse_lerp(_min_zoom, _max_zoom, clampf(_camera_distance, _min_zoom, _max_zoom))
		_camera.fov = lerpf(44.0, 76.0, zoom_t)
		_effective_camera_distance = 0.0
		var fpp_pitch := clampf(_camera_pitch, deg_to_rad(-48.0), deg_to_rad(48.0))
		var look_dir := Vector3(0.0, -sin(fpp_pitch), cos(fpp_pitch)).rotated(Vector3.UP, _camera_yaw)
		if is_inside_tree():
			_camera.look_at(_camera_pivot.global_position + look_dir * 2.5, Vector3.UP)
		return

	# SPP & TPP: Monster Hunter Outlanders style orbit camera locked to the character's face at screen center
	var is_tpp := _camera_view_mode == "third_person_follow"
	_camera.fov = 60.0 if is_tpp else 38.0
	var face_height: float = SITTING_PIVOT_HEIGHT if _is_sitting else STANDING_PIVOT_HEIGHT + _stance_camera_offset
	var face_pivot := global_position + Vector3(0.0, face_height, 0.0)
	if is_inside_tree():
		_camera_pivot.global_position = face_pivot
		_camera_pivot.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
	else:
		_camera_pivot.position = Vector3(0.0, face_height, 0.0)
		_camera_pivot.rotation = Vector3(0.0, _camera_yaw, 0.0)

	_auto_tilt_down = 0.0
	_effective_camera_pitch = clampf(_camera_pitch, min_camera_pitch, deg_to_rad(44.0))
	var orbit_dir_local := Vector3(0.0, sin(_effective_camera_pitch), -cos(_effective_camera_pitch)).normalized()
	var desired_distance := _camera_distance
	if is_instance_valid(_spring_arm):
		_spring_arm.spring_length = desired_distance
	var safe_distance := desired_distance
	if is_inside_tree() and is_instance_valid(_camera_shapecast) and get_world_3d() != null:
		safe_distance = _camera_clearance(orbit_dir_local, desired_distance)
		if is_tpp and (tpp_wall_avoidance or _tpp_wall_yaw != 0.0):
			var target_yaw := 0.0
			var clearance := minf(desired_distance, TPP_WALL_CLEARANCE)
			if tpp_wall_avoidance and safe_distance < clearance:
				target_yaw = _tpp_open_side(orbit_dir_local, desired_distance, safe_distance, clearance)
			var weight := 1.0 - exp(-14.0 * get_physics_process_delta_time())
			_tpp_wall_yaw = lerp_angle(_tpp_wall_yaw, target_yaw, weight)
			if absf(angle_difference(_tpp_wall_yaw, target_yaw)) < .01:
				_tpp_wall_yaw = target_yaw
			if _tpp_wall_yaw != 0.0:
				orbit_dir_local = orbit_dir_local.rotated(Vector3.UP, _tpp_wall_yaw)
				safe_distance = _camera_clearance(orbit_dir_local, desired_distance)
		else:
			_tpp_wall_yaw = 0.0
	_effective_camera_distance = safe_distance
	var cam_local := orbit_dir_local * safe_distance
	var min_local_y := (global_position.y + 0.25) - face_pivot.y
	if cam_local.y < min_local_y:
		cam_local.y = min_local_y
	_camera.position = cam_local

	if is_inside_tree() and is_instance_valid(_ceiling_raycast) and get_world_3d() != null:
		_ceiling_raycast.global_position = _camera.global_position
		_ceiling_raycast.global_rotation = Vector3.ZERO
		_ceiling_raycast.target_position = Vector3(0.0, CEILING_CHECK_HEIGHT, 0.0)
		_ceiling_raycast.force_raycast_update()
		if _ceiling_raycast.is_colliding():
			var hit_point := _ceiling_raycast.get_collision_point()
			var clearance := hit_point.y - _camera.global_position.y
			if clearance < 0.30:
				_camera.global_position.y = hit_point.y - 0.30

	if is_inside_tree():
		_camera.look_at(_camera_pivot.global_position, Vector3.UP)


func _camera_clearance(direction: Vector3, distance: float) -> float:
	_camera_shapecast.target_position = direction * distance
	_camera_shapecast.force_shapecast_update()
	if _camera_shapecast.is_colliding():
		var safe_fraction := _camera_shapecast.get_closest_collision_safe_fraction()
		return maxf(0.38, distance * safe_fraction - 0.05)
	return distance


func _tpp_open_side(direction: Vector3, distance: float, current_clearance: float, wanted: float) -> float:
	# Retain the current side while it still has room so the orbit stays stable along a wall.
	if _tpp_wall_yaw != 0.0 and _camera_clearance(direction.rotated(Vector3.UP, _tpp_wall_yaw), distance) >= wanted:
		return _tpp_wall_yaw
	var preferred_side := -1.0 if _tpp_wall_yaw < 0.0 else 1.0
	var best_yaw := 0.0
	var best_clearance := current_clearance
	for angle: float in TPP_WALL_ANGLES:
		for side: float in [preferred_side, -preferred_side]:
			var yaw := angle * side
			var clearance := _camera_clearance(direction.rotated(Vector3.UP, yaw), distance)
			if clearance >= wanted:
				return yaw
			if clearance > best_clearance:
				best_yaw = yaw
				best_clearance = clearance
	return best_yaw
