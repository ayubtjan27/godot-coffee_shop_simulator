extends Control
class_name CoffeeShopVirtualJoystick

signal input_changed(value: Vector2)
signal sprint_changed(pressed: bool)

const OUTER_RING_RADIUS := 95.0
const KNOB_RADIUS := 30.0
const RUN_TRIGGER_RATIO := 0.68
const RUN_ICON_DISTANCE := 50.0
const RUN_ICON_RADIUS := 14.0

var _pointer := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _run_icon_visible := false
var _sprint_active := false
var _travel := 44.0


func _ready() -> void:
	custom_minimum_size = Vector2(196, 196)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer == -1:
			_pointer = event.index
			_origin = size * 0.5
			_update_knob(_origin)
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
			_origin = size * 0.5
			_update_knob(_origin)
			accept_event()
		elif not event.pressed and _pointer == 0:
			_release()
			accept_event()
	elif event is InputEventMouseMotion and _pointer == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_knob(event.position)
		accept_event()


func _update_knob(local_position: Vector2) -> void:
	var drag_offset := local_position - _origin
	_knob = drag_offset.limit_length(_travel)
	input_changed.emit(Vector2(_knob.x / _travel, _knob.y / _travel))
	_run_icon_visible = _pointer != -1 and drag_offset.length() >= _travel * RUN_TRIGGER_RATIO
	var run_icon_position := _origin + drag_offset.normalized() * RUN_ICON_DISTANCE
	_set_sprint_active(
		_run_icon_visible and local_position.distance_to(run_icon_position) <= RUN_ICON_RADIUS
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
	var center := size * 0.5
	var outer_r := minf(OUTER_RING_RADIUS, minf(size.x, size.y) * 0.48)
	draw_circle(center, outer_r, Color(0.082, 0.149, 0.118, 0.36))
	draw_arc(center, outer_r, 0.0, TAU, 64, Color(0.831, 0.686, 0.216, 0.90), 2.2)
	draw_circle(center + _knob, KNOB_RADIUS, Color(0.76, 0.71, 0.56, 0.88))
	draw_arc(center + _knob, KNOB_RADIUS, 0.0, TAU, 40, Color(0.831, 0.686, 0.216, 0.95), 2.0)
	if _run_icon_visible:
		_draw_run_icon(_origin + _knob.normalized() * RUN_ICON_DISTANCE)


func _draw_run_icon(icon_center: Vector2) -> void:
	draw_circle(
		icon_center,
		RUN_ICON_RADIUS,
		Color(0.831, 0.686, 0.216, 0.98) if _sprint_active else Color(0.082, 0.149, 0.118, 0.96)
	)
	draw_arc(icon_center, RUN_ICON_RADIUS, 0.0, TAU, 32, Color(0.831, 0.686, 0.216), 2.0)
	var icon_color := Color(0.082, 0.149, 0.118) if _sprint_active else Color(0.961, 0.961, 0.941)
	draw_circle(icon_center + Vector2(1, -6), 2.4, icon_color)
	draw_line(icon_center + Vector2(0, -3), icon_center + Vector2(-2, 2), icon_color, 2.4, true)
	draw_line(icon_center + Vector2(-1, -1), icon_center + Vector2(5, -3), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-1, 0), icon_center + Vector2(-6, -1), icon_color, 2.0, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(4, 5), icon_color, 2.2, true)
	draw_line(icon_center + Vector2(-2, 2), icon_center + Vector2(-6, 6), icon_color, 2.2, true)
