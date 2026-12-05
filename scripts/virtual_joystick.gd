extends Control
class_name CoffeeShopVirtualJoystick

signal input_changed(value: Vector2)

var _pointer := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _travel := 44.0


func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer == -1:
			_pointer = event.index
			_origin = _to_local_position(event.position)
			_update_knob(event.position)
		elif not event.pressed and event.index == _pointer:
			_release()
	elif event is InputEventScreenDrag and event.index == _pointer:
		_update_knob(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _pointer == -1:
			_pointer = 0
			_origin = _to_local_position(event.position)
			_update_knob(event.position)
		elif not event.pressed and _pointer == 0:
			_release()
	elif event is InputEventMouseMotion and _pointer == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_knob(event.position)


func _update_knob(position: Vector2) -> void:
	var local_position := _to_local_position(position)
	_knob = (local_position - _origin).limit_length(_travel)
	input_changed.emit(Vector2(_knob.x / _travel, _knob.y / _travel))
	queue_redraw()


func _to_local_position(position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * position


func _release() -> void:
	_pointer = -1
	_knob = Vector2.ZERO
	input_changed.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 55.0, Color(0.04, 0.08, 0.06, 0.62))
	draw_arc(center, 55.0, 0.0, TAU, 48, Color(0.83, 0.70, 0.48, 0.92), 2.0)
	draw_circle(center + _knob, 19.0, Color(0.89, 0.82, 0.68, 0.96))
	draw_arc(center + _knob, 19.0, 0.0, TAU, 32, Color(0.13, 0.31, 0.21), 2.0)
