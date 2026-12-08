extends Control
class_name CoffeeShopVirtualJoystick

signal input_changed(value: Vector2)
signal sprint_changed(pressed: bool)

const RUN_TRIGGER_RATIO := 0.68
var _pointer := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _run_icon_visible := false
var _sprint_active := false
var _touch_origin := Vector2.ZERO
var _visual_center := Vector2.ZERO
var _travel := 44.0


func _ready() -> void:
	custom_minimum_size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_PASS
	_update_dimensions()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_dimensions()


func _update_dimensions() -> void:
	_visual_center = Vector2(size.x * 0.42, size.y * 0.53)
	_travel = minf(size.x * 0.22, size.y * 0.24)
	_travel = clampf(_travel, 65.0, 76.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer == -1:
			_pointer = event.index
			_touch_origin = event.position
			_origin = _visual_center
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
			_origin = _visual_center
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
	var drag_offset := local_position - _touch_origin
	_knob = drag_offset.limit_length(_travel)
	input_changed.emit(Vector2(_knob.x / _travel, _knob.y / _travel))
	_run_icon_visible = _pointer != -1 and drag_offset.length() >= _travel * RUN_TRIGGER_RATIO
	var run_icon_position := _origin + drag_offset.normalized() * _travel * 0.9
	var icon_radius := _travel * 0.14
	_set_sprint_active(
		_run_icon_visible and local_position.distance_to(run_icon_position) <= icon_radius
	)
	queue_redraw()


func _release() -> void:
	_pointer = -1
	_knob = Vector2.ZERO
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
	var outer_radius := _travel / 0.72
	var knob_radius := outer_radius * 0.34
	draw_circle(_visual_center, outer_radius, Color(0.04, 0.08, 0.06, 0.62))
	draw_arc(_visual_center, outer_radius, 0.0, TAU, 48, Color(0.83, 0.70, 0.48, 0.92), 2.0)
	draw_circle(_visual_center + _knob, knob_radius, Color(0.89, 0.82, 0.68, 0.96))
	draw_arc(_visual_center + _knob, knob_radius, 0.0, TAU, 32, Color(0.13, 0.31, 0.21), 2.0)
	if _run_icon_visible:
		_draw_run_icon(_visual_center + _knob.normalized() * _travel * 0.9, outer_radius * 0.14)


func _draw_run_icon(icon_center: Vector2, icon_radius: float) -> void:
	draw_circle(
		icon_center,
		icon_radius,
		Color(0.82, 0.69, 0.43, 0.98) if _sprint_active else Color(0.035, 0.12, 0.08, 0.96)
	)
	draw_arc(icon_center, icon_radius, 0.0, TAU, 32, Color(0.9, 0.75, 0.42), 2.0)
	var icon_color := Color(0.035, 0.12, 0.08) if _sprint_active else Color(0.98, 0.94, 0.82)
	draw_circle(icon_center + Vector2(1, -6), 2.4, icon_color)
	draw_line(icon_center + Vector2(0, -3), icon_center + Vector2(-2, 2), icon_color, 2.4, true)
	draw_line(icon_center + Vector2(-1, -1), icon_center + Vector2(5, -3), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-1, 0), icon_center + Vector2(-6, -1), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(4, 5), icon_color, 2.2, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(-6, 6), icon_color, 2.2, true)
