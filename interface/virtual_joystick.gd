extends Control
class_name CoffeeShopVirtualJoystick

signal input_changed(value: Vector2)
signal sprint_changed(pressed: bool)

const RUN_TRIGGER_RATIO := 0.68
const SURROUND_TOUCH_PADDING := 54.0

var _pointer := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _run_icon_visible := false
var _sprint_active := false
var _touch_origin := Vector2.ZERO
var _visual_center := Vector2.ZERO
var _active_center := Vector2.ZERO
var _travel := 68.0
var _active_alpha := 0.0
var _smoothed_output := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(true)
	_update_dimensions()
	queue_redraw()


func _process(delta: float) -> void:
	var target_alpha := 1.0 if _pointer != -1 else 0.0
	if not is_equal_approx(_active_alpha, target_alpha):
		_active_alpha = move_toward(_active_alpha, target_alpha, delta * 7.5)
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_dimensions()


func _update_dimensions() -> void:
	_visual_center = Vector2(size.x * 0.42, size.y * 0.53)
	if _pointer == -1:
		_active_center = _visual_center
	_travel = minf(size.x * 0.22, size.y * 0.24)
	_travel = clampf(_travel, 65.0, 76.0)


func _has_point(point: Vector2) -> bool:
	var expanded := Rect2(
		Vector2(-SURROUND_TOUCH_PADDING * 0.65, -SURROUND_TOUCH_PADDING * 0.45),
		size + Vector2(SURROUND_TOUCH_PADDING * 1.45, SURROUND_TOUCH_PADDING * 0.95)
	)
	if not expanded.has_point(point):
		return false
	if is_inside_tree():
		var vp_size := get_viewport_rect().size
		var global_pt := get_global_transform_with_canvas() * point
		if global_pt.x >= vp_size.x * 0.48:
			return false
		if global_pt.y <= vp_size.y * 0.38:
			return false
	return true


func _clamp_floating_center(local_pos: Vector2) -> Vector2:
	var max_shift := 42.0
	var offset := (local_pos - _visual_center).limit_length(max_shift)
	return _visual_center + offset


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer == -1:
			_pointer = event.index
			_touch_origin = event.position
			_active_center = _clamp_floating_center(event.position)
			_origin = _active_center
			_active_alpha = maxf(_active_alpha, 0.65)
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and event.index == _pointer:
			_release()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _pointer:
		_update_knob(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _pointer == -1:
			_pointer = 0
			_touch_origin = event.position
			_active_center = _clamp_floating_center(event.position)
			_origin = _active_center
			_active_alpha = maxf(_active_alpha, 0.65)
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and _pointer == 0:
			_release()
			accept_event()
	elif event is InputEventMouseMotion and _pointer == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_knob(event.position)
		accept_event()


func _update_knob(local_position: Vector2) -> void:
	_update_dimensions()
	var anchor := _touch_origin if _pointer != -1 else _visual_center
	if _pointer == -1:
		_origin = _visual_center
		_active_center = _visual_center
	var drag_offset := local_position - anchor
	_knob = drag_offset.limit_length(_travel)
	var raw_vec := Vector2(_knob.x / _travel, _knob.y / _travel)
	var mag := raw_vec.length()
	if mag < 0.045:
		_smoothed_output = Vector2.ZERO
	else:
		var curved_mag := clampf((mag - 0.045) / 0.955, 0.0, 1.0)
		_smoothed_output = raw_vec.normalized() * lerpf(mag, curved_mag, 0.35)
	input_changed.emit(raw_vec if _pointer == -1 else _smoothed_output)

	var active_flag := _pointer != -1 or drag_offset.length() > 0.01
	_run_icon_visible = active_flag and drag_offset.length() >= _travel * RUN_TRIGGER_RATIO
	var run_icon_position := anchor + drag_offset.normalized() * _travel * 0.9
	var icon_radius := _travel * 0.16
	_set_sprint_active(
		_run_icon_visible and (
			local_position.distance_to(run_icon_position) <= icon_radius
			or drag_offset.length() >= _travel * 0.88
		)
	)
	queue_redraw()


func _release() -> void:
	_pointer = -1
	_knob = Vector2.ZERO
	_smoothed_output = Vector2.ZERO
	_active_center = _visual_center
	_run_icon_visible = false
	_set_sprint_active(false)
	input_changed.emit(Vector2.ZERO)
	queue_redraw()


func _set_sprint_active(active: bool) -> void:
	if _sprint_active == active:
		return
	_sprint_active = active
	sprint_changed.emit(active)


func _draw() -> void:
	var center := _active_center if _pointer != -1 else _visual_center
	var lift_scale := lerpf(0.94, 1.04, _active_alpha)
	var outer_radius := (_travel / 0.72) * lift_scale
	var knob_radius := outer_radius * 0.34

	var bg_alpha := lerpf(0.14, 0.56, _active_alpha)
	var ring_alpha := lerpf(0.26, 0.92, _active_alpha)
	var knob_alpha := lerpf(0.28, 0.96, _active_alpha)

	if _active_alpha > 0.05:
		draw_circle(center + Vector2(0, 4), outer_radius + 4.0, Color(0.0, 0.0, 0.0, 0.22 * _active_alpha))
	draw_circle(center, outer_radius, Color(0.04, 0.09, 0.07, bg_alpha))
	draw_arc(center, outer_radius, 0.0, TAU, 48, Color(0.83, 0.70, 0.42, ring_alpha), lerpf(1.4, 2.6, _active_alpha))
	draw_arc(center, outer_radius * 0.68, 0.0, TAU, 36, Color(0.83, 0.70, 0.42, ring_alpha * 0.28), 1.0)

	var cardinal_dirs: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	for dir_vec in cardinal_dirs:
		var chevron_pos: Vector2 = center + dir_vec * (outer_radius * 0.80)
		draw_circle(chevron_pos, 2.2, Color(0.92, 0.84, 0.62, ring_alpha * 0.65))

	var knob_pos := center + _knob
	if _active_alpha > 0.05:
		draw_circle(knob_pos + Vector2(0, 3), knob_radius + 2.5, Color(0.0, 0.0, 0.0, 0.28 * _active_alpha))
	draw_circle(knob_pos, knob_radius, Color(0.90, 0.83, 0.66, knob_alpha))
	draw_arc(knob_pos, knob_radius, 0.0, TAU, 32, Color(0.14, 0.38, 0.26, knob_alpha), 2.2)

	if _run_icon_visible:
		_draw_run_icon(center + _knob.normalized() * _travel * 0.9, outer_radius * 0.15)


func _draw_run_icon(icon_center: Vector2, icon_radius: float) -> void:
	draw_circle(
		icon_center,
		icon_radius,
		Color(0.85, 0.71, 0.32, 0.98) if _sprint_active else Color(0.035, 0.12, 0.08, 0.92)
	)
	draw_arc(icon_center, icon_radius, 0.0, TAU, 32, Color(0.92, 0.78, 0.42), 2.0)
	var icon_color := Color(0.035, 0.12, 0.08) if _sprint_active else Color(0.98, 0.94, 0.82)
	draw_circle(icon_center + Vector2(1, -6), 2.4, icon_color)
	draw_line(icon_center + Vector2(0, -3), icon_center + Vector2(-2, 2), icon_color, 2.4, true)
	draw_line(icon_center + Vector2(-1, -1), icon_center + Vector2(5, -3), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-1, 0), icon_center + Vector2(-6, -1), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(4, 5), icon_color, 2.2, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(-6, 6), icon_color, 2.2, true)
