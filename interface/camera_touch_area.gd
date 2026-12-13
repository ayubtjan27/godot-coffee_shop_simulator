extends Control

signal orbit_requested(relative: Vector2)
signal pinch_zoom_requested(pinch_delta: float)

var _pointer_index := -1
var _touches: Dictionary = {}
var _last_pinch_distance := 0.0
var _mouse_dragging := false

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _pointer_index == -1:
				_pointer_index = event.index
			if _touches.size() >= 2:
				_last_pinch_distance = _current_pinch_distance()
			accept_event()
		else:
			_touches.erase(event.index)
			if event.index == _pointer_index:
				_pointer_index = -1
				for remaining_idx in _touches.keys():
					_pointer_index = int(remaining_idx)
					break
			if _touches.size() < 2:
				_last_pinch_distance = 0.0
			accept_event()
	elif event is InputEventScreenDrag:
		if _touches.has(event.index):
			_touches[event.index] = event.position
		if _touches.size() >= 2:
			var next_dist := _current_pinch_distance()
			if _last_pinch_distance > 0.01 and next_dist > 0.01:
				pinch_zoom_requested.emit(next_dist - _last_pinch_distance)
			_last_pinch_distance = next_dist
			accept_event()
		elif event.index == _pointer_index:
			orbit_requested.emit(event.relative)
			accept_event()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = event.pressed and _touches.is_empty()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_dragging and _touches.is_empty():
		_mouse_dragging = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if _mouse_dragging:
			orbit_requested.emit(event.relative)
			accept_event()

func _current_pinch_distance() -> float:
	var keys := _touches.keys()
	if keys.size() < 2:
		return 0.0
	var p0: Vector2 = _touches[keys[0]]
	var p1: Vector2 = _touches[keys[1]]
	return p0.distance_to(p1)
