extends CanvasLayer

const JOYSTICK_SCRIPT = preload("res://scripts/virtual_joystick.gd")
const INTERACT_DISTANCE := 1.45
const AUTO_DIRECTION_STOP_DISTANCE := 0.45
const PANEL_COLOR := Color(0.035, 0.075, 0.06, 0.93)
const PANEL_BORDER := Color(0.48, 0.63, 0.48, 0.82)
const TEXT_PRIMARY := Color(0.96, 0.94, 0.86)
const TEXT_MUTED := Color(0.66, 0.75, 0.68)
const ACCENT := Color(0.82, 0.69, 0.43)

class CameraTouchArea extends Control:
	signal orbit_requested(relative: Vector2)

	var _pointer_index := -1

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _pointer_index == -1:
				_pointer_index = event.index
				accept_event()
			elif not event.pressed and event.index == _pointer_index:
				_pointer_index = -1
				accept_event()
		elif event is InputEventScreenDrag and event.index == _pointer_index:
			orbit_requested.emit(event.relative)
			accept_event()


class CafeMap extends Control:
	signal station_selected(station_id: String)
	signal area_selected(area_id: String)

	const AREA_POSITIONS := {
		"ground_floor": Vector3(0, 0, 3.8),
		"mezzanine": Vector3(0.0, 3.2, -2.8),
		"garden": Vector3(0, 0, 23.0),
		"academy": Vector3(-20.0, 0, 2.6),
		"self_service": Vector3(-12.2, 0, 4.7),
		"parking": Vector3(-8.0, 0, -18.0),
		"main_gate": Vector3(13.0, 0, -22.5),
		"main_road": Vector3(13.0, 0, 0),
	}
	const AREA_LABELS := {
		"ground_floor": "Lantai dasar",
		"mezzanine": "Mezzanine",
		"garden": "Taman & air mancur",
		"academy": "Coffee Academy",
		"self_service": "Self-Service Bar",
		"parking": "Parkir belakang",
		"main_gate": "Gerbang utama",
		"main_road": "Jalan utama",
	}
	const MAP_BOUNDS := {
		"ground_floor": Rect2(-7.0, -7.0, 14.0, 12.0),
		"mezzanine": Rect2(-7.0, -7.0, 14.0, 10.5),
		"garden": Rect2(-8.0, 5.0, 24.0, 27.0),
		"complex": Rect2(-31.0, -29.0, 49.0, 63.0),
	}

	var player_position := Vector3.ZERO
	var target_station := ""
	var expanded := false
	var map_floor := "ground_floor"

	func _draw() -> void:
		var map_rect := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		if map_rect.size.x <= 0.0 or map_rect.size.y <= 0.0:
			return
		draw_rect(map_rect, Color(0.08, 0.13, 0.105, 0.98), true)
		draw_rect(map_rect, Color(0.38, 0.49, 0.38, 0.75), false, 1.0)
		var floor_rect := Rect2(map_rect.position + Vector2(8, 8), map_rect.size - Vector2(16, 16))
		draw_rect(floor_rect, Color(0.12, 0.19, 0.15, 0.96), true)
		match map_floor:
			"mezzanine":
				_draw_mezzanine(floor_rect)
			"garden":
				_draw_garden(floor_rect)
			"complex":
				_draw_complex(floor_rect)
			_:
				_draw_ground_floor(floor_rect)
		if map_floor == "ground_floor":
			for station_id in GameManager.STATION_POSITIONS:
				var point := _world_to_map(floor_rect, GameManager.STATION_POSITIONS[station_id])
				if station_id == target_station:
					draw_arc(point, 11.0, 0.0, TAU, 28, ACCENT, 2.0)
				draw_circle(point, 5.0, ACCENT if station_id == target_station else Color(0.14, 0.35, 0.25))
				if expanded:
					draw_string(
						ThemeDB.fallback_font,
						point + Vector2(7, 4),
						str(GameManager.STATION_LABELS[station_id]),
						HORIZONTAL_ALIGNMENT_LEFT,
						-1,
						11,
						TEXT_PRIMARY
					)
		for area_id in AREA_POSITIONS:
			if _floor_for_area(area_id) != map_floor:
				continue
			var point := _world_to_map(floor_rect, AREA_POSITIONS[area_id])
			var marker := PackedVector2Array([
				point + Vector2(0, -8),
				point + Vector2(8, 0),
				point + Vector2(0, 8),
				point + Vector2(-8, 0),
			])
			draw_colored_polygon(marker, Color(0.72, 0.52, 0.25))
			if expanded:
				draw_string(
					ThemeDB.fallback_font,
					point + Vector2(8, 4),
					str(AREA_LABELS[area_id]),
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					10,
					TEXT_PRIMARY
				)
		var player_point := _world_to_map(floor_rect, player_position)
		if _floor_for_position(player_position) == map_floor:
			draw_circle(player_point, 6.0, Color(0.32, 0.72, 0.94))
			draw_arc(player_point, 9.0, 0.0, TAU, 24, Color(0.06, 0.13, 0.18), 1.5)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select_station_at(event.position)
		elif event is InputEventScreenTouch and event.pressed:
			_select_station_at(_to_local_position(event.position))

	func _to_local_position(position: Vector2) -> Vector2:
		return get_global_transform_with_canvas().affine_inverse() * position

	func _select_station_at(position: Vector2) -> void:
		var map_rect := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		var floor_rect := Rect2(map_rect.position + Vector2(8, 8), map_rect.size - Vector2(16, 16))
		if not floor_rect.has_point(position):
			return
		var closest_id := ""
		var closest_is_area := false
		var closest_distance := INF
		if map_floor == "ground_floor":
			for station_id in GameManager.STATION_POSITIONS:
				var station_position: Vector3 = GameManager.STATION_POSITIONS[station_id]
				var distance := _world_to_map(floor_rect, station_position).distance_to(position)
				if distance < closest_distance:
					closest_distance = distance
					closest_id = str(station_id)
					closest_is_area = false
		for area_id in AREA_POSITIONS:
			if _floor_for_area(area_id) != map_floor:
				continue
			var distance := _world_to_map(floor_rect, AREA_POSITIONS[area_id]).distance_to(position)
			if distance < closest_distance:
				closest_distance = distance
				closest_id = str(area_id)
				closest_is_area = true
		if not closest_id.is_empty() and closest_distance <= 34.0:
			if closest_is_area:
				area_selected.emit(closest_id)
			else:
				station_selected.emit(closest_id)
			accept_event()

	func _draw_world_box(rect: Rect2, top_left: Vector2, bottom_right: Vector2, color: Color) -> void:
		var first := _world_to_map(rect, Vector3(top_left.x, 0, top_left.y))
		var second := _world_to_map(rect, Vector3(bottom_right.x, 0, bottom_right.y))
		draw_rect(Rect2(first, second - first), color, true)

	func _draw_ground_floor(rect: Rect2) -> void:
		_draw_world_box(rect, Vector2(-7.0, -7.0), Vector2(7.0, 5.0), Color(0.61, 0.55, 0.42, 0.96))
		_draw_world_box(rect, Vector2(-6.65, -6.65), Vector2(6.65, 4.65), Color(0.72, 0.68, 0.58))
		_draw_world_box(rect, Vector2(-4.6, -2.2), Vector2(4.6, -0.95), Color(0.25, 0.16, 0.1))
		_draw_world_box(rect, Vector2(-4.6, -1.35), Vector2(4.6, -1.15), Color(0.48, 0.38, 0.27))
		_draw_world_box(rect, Vector2(4.1, -2.0), Vector2(6.2, -1.08), Color(0.56, 0.37, 0.22))
		_draw_world_box(rect, Vector2(-6.0, 1.65), Vector2(0.7, 3.4), Color(0.27, 0.37, 0.28))
		_draw_world_box(rect, Vector2(3.61, -0.65), Vector2(4.89, 1.95), Color(0.42, 0.29, 0.19))
		_draw_world_box(rect, Vector2(-6.8, -6.8), Vector2(-6.45, 4.8), Color(0.27, 0.21, 0.15))
		_draw_world_box(rect, Vector2(6.45, -6.8), Vector2(6.8, 4.8), Color(0.27, 0.21, 0.15))
		for x in [-5.2, -3.25, -1.3]:
			_draw_world_box(rect, Vector2(x - 0.55, 2.2), Vector2(x + 0.55, 2.7), Color(0.46, 0.31, 0.2))
		_draw_world_box(rect, Vector2(5.55, 3.15), Vector2(6.55, 3.85), Color(0.46, 0.31, 0.2))
		_draw_world_box(rect, Vector2(-0.85, -6.8), Vector2(2.2, -6.55), Color(0.18, 0.2, 0.17))
		_draw_world_box(rect, Vector2(-1.15, 4.7), Vector2(1.15, 4.9), Color(0.32, 0.22, 0.13))

	func _draw_mezzanine(rect: Rect2) -> void:
		_draw_world_box(rect, Vector2(-7.0, -7.0), Vector2(7.0, 3.5), Color(0.61, 0.55, 0.42))
		_draw_world_box(rect, Vector2(-6.7, -6.7), Vector2(6.7, -3.05), Color(0.76, 0.71, 0.59))
		_draw_world_box(rect, Vector2(-6.7, -3.05), Vector2(2.2, 1.55), Color(0.76, 0.71, 0.59))
		_draw_world_box(rect, Vector2(5.4, -3.05), Vector2(6.7, 1.55), Color(0.76, 0.71, 0.59))
		_draw_world_box(rect, Vector2(-1.9, 0.95), Vector2(6.45, 3.5), Color(0.12, 0.2, 0.16))
		_draw_world_box(rect, Vector2(3.61, -0.65), Vector2(4.89, 1.95), Color(0.42, 0.29, 0.19))
		_draw_world_box(rect, Vector2(4.25, -1.89), Vector2(4.4, -0.61), Color(0.52, 0.38, 0.25))
		_draw_world_box(rect, Vector2(1.9, -1.89), Vector2(4.25, -0.61), Color(0.52, 0.38, 0.25))
		for x in [-4.8, -1.8, 1.2]:
			_draw_world_box(rect, Vector2(x - 0.95, -5.8), Vector2(x + 0.95, -4.9), Color(0.23, 0.34, 0.25))
			_draw_world_box(rect, Vector2(x - 0.62, -4.25), Vector2(x + 0.62, -3.55), Color(0.46, 0.31, 0.2))
		_draw_world_box(rect, Vector2(-1.95, 3.35), Vector2(2.4, 3.5), Color(0.3, 0.2, 0.13))

	func _draw_garden(rect: Rect2) -> void:
		_draw_world_box(rect, Vector2(-7.0, 5.0), Vector2(7.0, 19.0), Color(0.39, 0.48, 0.34))
		_draw_world_box(rect, Vector2(-6.7, 5.3), Vector2(6.7, 18.7), Color(0.57, 0.58, 0.46))
		_draw_world_box(rect, Vector2(7.0, -5.0), Vector2(9.35, 17.0), Color(0.64, 0.59, 0.49))
		_draw_world_box(rect, Vector2(9.35, 3.8), Vector2(10.7, 6.2), Color(0.64, 0.59, 0.49))
		_draw_world_box(rect, Vector2(10.7, -10.0), Vector2(15.7, 20.0), Color(0.19, 0.22, 0.21))
		_draw_world_box(rect, Vector2(-4.95, 10.9), Vector2(2.4, 15.1), Color(0.42, 0.3, 0.21))
		_draw_world_box(rect, Vector2(-1.1, 5.4), Vector2(1.1, 16.3), Color(0.76, 0.67, 0.52))
		for index in range(8):
			var z := 5.4 + index * 1.35
			_draw_world_box(rect, Vector2(-1.1, z), Vector2(1.1, z + 0.95), Color(0.76, 0.67, 0.52))
		for table in [
			Vector2(-4.5, 10.2),
			Vector2(0.0, 14.5),
			Vector2(4.5, 10.2),
		]:
			_draw_world_box(rect, table - Vector2(0.65, 0.45), table + Vector2(0.65, 0.45), Color(0.46, 0.31, 0.2))
		_draw_world_box(rect, Vector2(-8.0, 19.0), Vector2(8.0, 31.0), Color(0.34, 0.46, 0.31))
		_draw_world_box(rect, Vector2(-5.3, 18.5), Vector2(-3.7, 31.0), Color(0.76, 0.67, 0.52))
		_draw_world_box(rect, Vector2(-4.3, 18.5), Vector2(-2.2, 31.0), Color(0.76, 0.67, 0.52))
		_draw_world_box(rect, Vector2(9.0, -29.0), Vector2(15.7, 33.0), Color(0.19, 0.22, 0.21))
		_draw_world_box(rect, Vector2(-14.9, -24.9), Vector2(-1.2, -11.0), Color(0.28, 0.3, 0.29))
		_draw_world_box(rect, Vector2(-29.0, -9.0), Vector2(-9.0, 9.0), Color(0.63, 0.58, 0.48))
		for z in range(-27, 35, 3):
			_draw_world_box(rect, Vector2(13.13, z), Vector2(13.27, z + 1.1), Color(0.86, 0.76, 0.53))

	func _draw_complex(rect: Rect2) -> void:
		_draw_world_box(rect, Vector2(-7, -7), Vector2(7, 5), Color(0.72, 0.68, 0.58))
		_draw_world_box(rect, Vector2(-29, -9), Vector2(-9, 9), Color(0.63, 0.58, 0.48))
		_draw_world_box(rect, Vector2(-8, 19), Vector2(8, 31), Color(0.34, 0.46, 0.31))
		_draw_world_box(rect, Vector2(-15, -25), Vector2(-1, -11), Color(0.28, 0.3, 0.29))
		_draw_world_box(rect, Vector2(10.0, -29), Vector2(15.9, 34), Color(0.19, 0.22, 0.21))
		_draw_world_box(rect, Vector2(-1, -21), Vector2(11, -18.5), Color(0.26, 0.28, 0.27))
		for route_point in [
			Vector3(0, 0, 4),
			Vector3(-6, 0, 6),
			Vector3(-10, 0, 4),
			Vector3(-10, 0, -10),
			Vector3(10, 0, -22),
		]:
			var route_start: Vector3 = route_point
			var route_end := route_start + Vector3(0.1, 0, 2.0)
			_draw_world_box(
				rect,
				Vector2(route_start.x - 0.32, route_start.z),
				Vector2(route_end.x + 0.32, route_end.z),
				Color(0.73, 0.66, 0.5)
			)
		for index in range(25):
			var z := -27.0 + index * 2.55
			_draw_world_box(rect, Vector2(13.13, z), Vector2(13.27, z + 1.1), Color(0.86, 0.76, 0.53))

	func _floor_for_area(area_id: String) -> String:
		match area_id:
			"mezzanine":
				return "mezzanine"
			"garden":
				return "garden"
			"academy", "self_service", "parking", "main_gate", "main_road":
				return "complex"
			_:
				return "ground_floor"

	func _floor_for_position(position: Vector3) -> String:
		if position.y > 1.0:
			return "mezzanine"
		if position.z > 5.0:
			return "garden"
		return "ground_floor"

	func _world_to_map(rect: Rect2, world_position: Vector3) -> Vector2:
		var bounds: Rect2 = MAP_BOUNDS.get(map_floor, MAP_BOUNDS["ground_floor"])
		var scale := minf(rect.size.x / bounds.size.x, rect.size.y / bounds.size.y)
		var fitted_size := bounds.size * scale
		var offset := rect.position + (rect.size - fitted_size) * 0.5
		return offset + Vector2(
			(world_position.x - bounds.position.x) * scale,
			(world_position.z - bounds.position.y) * scale
		)


var _barista: CharacterBody3D
var _cafe: CafeEnvironment
var _safe_area: Control
var _camera_touch_area: CameraTouchArea
var _business_label: Label
var _player_label: Label
var _level_badge: Label
var _day_badge: Label
var _cash_badge: Label
var _reputation_badge: Label
var _time_weather_label: Label
var _weather_state := "Cerah"
var _shop_button: Button
var _order_name: Label
var _order_detail: Label
var _queue_list: VBoxContainer
var _queue_toggle: Button
var _pickup_list: VBoxContainer
var _station_label: Label
var _station_detail: Label
var _station_panel: PanelContainer
var _station_body: VBoxContainer
var _academy_panel: PanelContainer
var _academy_step_label: Label
var _academy_step_button: Button
var _utility_button: Button
var _auto_direction_button: Button
var _choice_card: PanelContainer
var _choice_row: HBoxContainer
var _choice_label: Label
var _choice_options: HBoxContainer
var _selected_choice_index := -1
var _primary_button: Button
var _feedback_label: Label
var _order_panel: PanelContainer
var _pickup_panel: PanelContainer
var _map_board: CafeMap
var _map_floor_buttons: Dictionary = {}
var _phone_button: Button
var _sit_button: Button
var _respawn_button: Button
var _phone_overlay: Control
var _phone_backdrop: ColorRect
var _phone_frame: PanelContainer
var _phone_body: Control
var _phone_title: Label
var _phone_back_button: Button
var _phone_page := "apps"
var _settings_button: Button
var _pickup_toggle: Button
var _pickup_expanded := false
var _queue_expanded := false
var _utility_expanded := true
var _auto_direction_enabled := false
var _auto_direction_station := ""
var _selector_key := ""
var _selector_values: Array = []
var _layout_clock := 0.0
var _choice_rebuild_key := ""
var _pickup_signature := ""
var _queue_signature := ""
var _phone_time_label: Label
var _settings_overlay: Control
var _settings_frame: PanelContainer
var _settings_content: VBoxContainer


func _ready() -> void:
	_build_ui()
	get_viewport().size_changed.connect(_layout_ui)
	GameManager.state_changed.connect(_refresh)
	GameManager.order_changed.connect(_refresh)
	GameManager.feedback_changed.connect(_set_feedback)
	_refresh()
	_layout_ui()


func _process(delta: float) -> void:
	_layout_clock += delta
	if _layout_clock < 0.15:
		return
	_layout_clock = 0.0
	if is_instance_valid(_barista) and is_instance_valid(_map_board) and _phone_page == "map":
		_map_board.player_position = _barista.global_position
		_map_board.target_station = _required_station()
		_map_board.queue_redraw()
	_update_action_state()
	_update_auto_direction()
	_update_academy_ui()
	_update_seat_button()
	_update_pickup_list()
	_update_clock_labels()
	if is_instance_valid(_phone_time_label):
		_phone_time_label.text = _format_game_time()


func _input(event: InputEvent) -> void:
	var tap_position := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		tap_position = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_position = event.position
	else:
		return

	if _settings_overlay.visible and not _settings_frame.get_global_rect().has_point(tap_position):
		_close_settings()
		get_viewport().set_input_as_handled()
		return
	if _pickup_expanded and not _pickup_panel.get_global_rect().has_point(tap_position) and not _pickup_toggle.get_global_rect().has_point(tap_position):
		_toggle_pickup()


func set_barista(barista: CharacterBody3D) -> void:
	_barista = barista
	_cafe = get_parent().get_node_or_null("CafeInterior") as CafeEnvironment
	if not _barista.is_connected("sat_down", Callable(self, "_on_player_sat_down")):
		_barista.connect("sat_down", Callable(self, "_on_player_sat_down"))
	if not _barista.is_connected("stood_up", Callable(self, "_on_player_stood_up")):
		_barista.connect("stood_up", Callable(self, "_on_player_stood_up"))
	if is_instance_valid(_safe_area):
		_add_joystick()


func _build_ui() -> void:
	_safe_area = Control.new()
	_safe_area.name = "SafeArea"
	_safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_area)
	_camera_touch_area = CameraTouchArea.new()
	_camera_touch_area.name = "CameraTouchArea"
	_camera_touch_area.anchor_left = 0.52
	_camera_touch_area.anchor_top = 0.16
	_camera_touch_area.anchor_right = 1.0
	_camera_touch_area.anchor_bottom = 0.78
	_camera_touch_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_camera_touch_area.orbit_requested.connect(_on_camera_orbit_requested)
	_safe_area.add_child(_camera_touch_area)

	var header := _panel(_safe_area, 0.015, 0.018, 0.985, 0.12)
	var header_margin := _margin(header, 12, 3, 12, 3)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header_margin.add_child(header_row)
	var brand_column := VBoxContainer.new()
	brand_column.add_theme_constant_override("separation", 0)
	header_row.add_child(brand_column)
	_business_label = _label(GameManager.business_name, 18, ACCENT)
	brand_column.add_child(_business_label)
	_player_label = _label(GameManager.display_name, 13, TEXT_MUTED)
	brand_column.add_child(_player_label)
	_time_weather_label = _label("", 12, TEXT_PRIMARY)
	brand_column.add_child(_time_weather_label)
	_add_separator(header_row, true)
	_shop_button = _button("BUKA TOKO", _on_toggle_open, false)
	_shop_button.custom_minimum_size = Vector2(112, 40)
	_shop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header_row.add_child(_shop_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)
	var status_badges := HBoxContainer.new()
	status_badges.add_theme_constant_override("separation", 6)
	header_row.add_child(status_badges)
	_level_badge = _status_pill(status_badges, 58)
	_day_badge = _status_pill(status_badges, 78)
	_cash_badge = _status_pill(status_badges, 158)
	_reputation_badge = _status_pill(status_badges, 58)
	_settings_button = _button("⚙", _toggle_settings, false)
	_settings_button.custom_minimum_size = Vector2(52, 44)
	_settings_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header_row.add_child(_settings_button)

	_order_panel = _panel(_safe_area, 0.015, 0.14, 0.31, 0.46)
	var order_content := _margin(_order_panel, 16, 11, 16, 11)
	var order_column := VBoxContainer.new()
	order_column.add_theme_constant_override("separation", 4)
	order_content.add_child(order_column)
	var order_header := HBoxContainer.new()
	order_header.add_child(_label("PESANAN AKTIF", 15, ACCENT))
	var order_header_spacer := Control.new()
	order_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_header.add_child(order_header_spacer)
	_queue_toggle = _button("TIKET 0 ▾", _toggle_queue, false)
	_queue_toggle.custom_minimum_size = Vector2(112, 38)
	_queue_toggle.add_theme_font_size_override("font_size", 13)
	_queue_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	order_header.add_child(_queue_toggle)
	order_column.add_child(order_header)
	_order_name = _label("Menunggu pelanggan", 20, TEXT_PRIMARY)
	order_column.add_child(_order_name)
	_order_detail = _label("Pelanggan berikutnya.", 16, TEXT_MUTED)
	_order_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_column.add_child(_order_detail)
	var queue_scroll := ScrollContainer.new()
	queue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	queue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	queue_scroll.visible = _queue_expanded
	order_column.add_child(queue_scroll)
	_queue_list = VBoxContainer.new()
	_queue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_list.add_theme_constant_override("separation", 3)
	queue_scroll.add_child(_queue_list)

	_pickup_toggle = _button("PICKUP · 0  ▾", _toggle_pickup, false)
	_pickup_toggle.anchor_left = 0.82
	_pickup_toggle.anchor_top = 0.91
	_pickup_toggle.anchor_right = 0.985
	_pickup_toggle.anchor_bottom = 0.985
	_pickup_toggle.offset_left = 0
	_pickup_toggle.offset_top = 0
	_pickup_toggle.offset_right = 0
	_pickup_toggle.offset_bottom = 0
	_pickup_toggle.custom_minimum_size = Vector2(220, 68)
	_pickup_toggle.add_theme_font_size_override("font_size", 18)
	_safe_area.add_child(_pickup_toggle)

	_pickup_panel = _panel(_safe_area, 0.66, 0.64, 0.985, 0.89)
	_pickup_panel.visible = false
	var pickup_content := _margin(_pickup_panel, 6, 2, 6, 2)
	var pickup_column := VBoxContainer.new()
	pickup_column.add_theme_constant_override("separation", 3)
	pickup_content.add_child(pickup_column)
	var pickup_header := HBoxContainer.new()
	pickup_header.add_child(_label("PESANAN PICKUP", 14, ACCENT))
	var pickup_spacer := Control.new()
	pickup_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pickup_header.add_child(pickup_spacer)
	var close_pickup_button := _button("×", _toggle_pickup, false)
	close_pickup_button.custom_minimum_size = Vector2(38, 34)
	close_pickup_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pickup_header.add_child(close_pickup_button)
	pickup_column.add_child(pickup_header)
	_pickup_list = VBoxContainer.new()
	_pickup_list.add_theme_constant_override("separation", 2)
	pickup_column.add_child(_pickup_list)

	_phone_button = _button("▯\nHP", _toggle_phone, false)
	_phone_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_phone_button.offset_left = 20
	_phone_button.offset_top = -76
	_phone_button.offset_right = 82
	_phone_button.offset_bottom = -14
	_phone_button.custom_minimum_size = Vector2(54, 64)
	_phone_button.add_theme_font_size_override("font_size", 15)
	_phone_button.add_theme_stylebox_override(
		"normal",
		_panel_style(Color(0.055, 0.075, 0.065), Color(0.83, 0.72, 0.52), 13)
	)
	_phone_button.add_theme_stylebox_override(
		"hover",
		_panel_style(Color(0.13, 0.2, 0.15), ACCENT, 13)
	)
	_safe_area.add_child(_phone_button)
	_sit_button = _button("DUDUK", _on_sit_button_pressed, false)
	_sit_button.anchor_left = 0.82
	_sit_button.anchor_top = 0.82
	_sit_button.anchor_right = 0.985
	_sit_button.anchor_bottom = 0.90
	_sit_button.offset_left = 0
	_sit_button.offset_top = 0
	_sit_button.offset_right = 0
	_sit_button.offset_bottom = 0
	_sit_button.custom_minimum_size = Vector2(220, 72)
	_sit_button.add_theme_font_size_override("font_size", 20)
	_sit_button.visible = false
	_safe_area.add_child(_sit_button)
	_respawn_button = _button("RESPAWN", _on_respawn_pressed, false)
	_respawn_button.anchor_left = 0.81
	_respawn_button.anchor_top = 0.70
	_respawn_button.anchor_right = 0.985
	_respawn_button.anchor_bottom = 0.80
	_respawn_button.custom_minimum_size.y = 54
	_respawn_button.add_theme_font_size_override("font_size", 16)
	_safe_area.add_child(_respawn_button)

	_station_panel = _panel(_safe_area, 0.61, 0.35, 0.985, 0.65)
	var station_content := _margin(_station_panel, 16, 12, 16, 12)
	var station_column := VBoxContainer.new()
	station_column.add_theme_constant_override("separation", 3)
	station_content.add_child(station_column)
	var station_header := HBoxContainer.new()
	_station_label = _label("STASIUN", 16, ACCENT)
	station_header.add_child(_station_label)
	var station_spacer := Control.new()
	station_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_header.add_child(station_spacer)
	_utility_button = _button("⋯", _toggle_utility, false)
	_utility_button.custom_minimum_size = Vector2(48, 42)
	_utility_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_auto_direction_button = _button("AUTO ARAH", _toggle_auto_direction, false)
	_auto_direction_button.custom_minimum_size = Vector2(148, 44)
	_auto_direction_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_auto_direction_button.add_theme_font_size_override("font_size", 14)
	station_header.add_child(_auto_direction_button)
	station_header.add_child(_utility_button)
	station_column.add_child(station_header)
	_station_body = VBoxContainer.new()
	_station_body.add_theme_constant_override("separation", 3)
	station_column.add_child(_station_body)
	_station_detail = _label("", 15, TEXT_MUTED)
	_station_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_body.add_child(_station_detail)
	_choice_card = _panel(_safe_area, 0.60, 0.59, 0.985, 0.84)
	_choice_card.name = "RecipeChoiceCard"
	_choice_card.visible = false
	var choice_content := _margin(_choice_card, 16, 10, 16, 10)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 8)
	choice_content.add_child(_choice_row)
	_choice_label = _label("", 15, TEXT_PRIMARY)
	_choice_label.custom_minimum_size.x = 112
	_choice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choice_row.add_child(_choice_label)
	_choice_options = HBoxContainer.new()
	_choice_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_options.add_theme_constant_override("separation", 4)
	_choice_row.add_child(_choice_options)
	_primary_button = _button("INTERAKSI", _on_primary_action, true)
	_primary_button.custom_minimum_size.y = 72
	_primary_button.add_theme_font_size_override("font_size", 22)
	_station_body.add_child(_primary_button)
	_academy_panel = _panel(_safe_area, 0.24, 0.24, 0.76, 0.76)
	_academy_panel.visible = false
	var academy_content := _margin(_academy_panel, 14, 10, 14, 10)
	var academy_column := VBoxContainer.new()
	academy_column.add_theme_constant_override("separation", 7)
	academy_content.add_child(academy_column)
	academy_column.add_child(_label("AKADEMI KOPI • RACIK MANDIRI", 18, ACCENT))
	_academy_step_label = _label("", 17, TEXT_PRIMARY)
	_academy_step_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	academy_column.add_child(_academy_step_label)
	_academy_step_button = _button("MULAI MERACIK", _on_academy_step_pressed, true)
	_academy_step_button.custom_minimum_size = Vector2(280, 76)
	_academy_step_button.add_theme_font_size_override("font_size", 20)
	academy_column.add_child(_academy_step_button)

	var feedback_panel := _panel(_safe_area, 0.31, 0.87, 0.68, 0.96)
	var feedback_margin := _margin(feedback_panel, 8, 3, 8, 3)
	_feedback_label = _label("", 13, Color(0.94, 0.84, 0.6))
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_margin.add_child(_feedback_label)
	_build_phone_overlay()
	_build_settings_overlay()


func _add_joystick() -> void:
	if not is_instance_valid(_barista) or _safe_area.has_node("MovementJoystick"):
		return
	var joystick := JOYSTICK_SCRIPT.new()
	joystick.name = "MovementJoystick"
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 20
	joystick.offset_top = -170
	joystick.offset_right = 168
	joystick.offset_bottom = -22
	joystick.input_changed.connect(_on_joystick_input_changed)
	joystick.sprint_changed.connect(_on_joystick_sprint_changed)
	_safe_area.add_child(joystick)
	_layout_ui()


func _layout_ui() -> void:
	if not is_instance_valid(_safe_area):
		return
	var screen_size := get_viewport().get_visible_rect().size
	_station_panel.anchor_top = 0.35 if screen_size.y < 440.0 else 0.38
	_station_panel.anchor_bottom = _station_panel.anchor_top + (0.34 if _utility_expanded else 0.18)
	var joystick := _safe_area.get_node_or_null("MovementJoystick") as Control
	if is_instance_valid(joystick):
		var diameter := clampf(minf(screen_size.x, screen_size.y) * 0.36, 204.0, 220.0)
		joystick.offset_left = 18
		joystick.offset_top = -diameter - 92
		joystick.offset_right = diameter + 18
		joystick.offset_bottom = -92
		if screen_size.y < 440.0:
			joystick.offset_left = 12
			joystick.offset_right = diameter + 12
	_phone_button.offset_left = 18 if screen_size.y >= 440.0 else 12
	_phone_button.offset_right = _phone_button.offset_left + 62
	if screen_size.y < 440.0:
		_order_panel.anchor_bottom = 0.45
		_pickup_panel.anchor_top = 0.75
		_pickup_panel.anchor_bottom = 0.90
		_choice_card.anchor_top = 0.63
		_choice_card.anchor_bottom = 0.84
		feedback_panel_layout(0.31, 0.87, 0.68, 0.96)
	else:
		_pickup_panel.anchor_top = 0.79
		_pickup_panel.anchor_bottom = 0.90


func feedback_panel_layout(left: float, top: float, right: float, bottom: float) -> void:
	var panel := _safe_area.get_node_or_null("FeedbackPanel") as Control
	if not is_instance_valid(panel):
		return
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom


func _toggle_queue() -> void:
	_queue_expanded = not _queue_expanded
	_queue_list.get_parent().visible = _queue_expanded
	_queue_toggle.text = "TIKET %d %s" % [GameManager.queued_customers.size(), "▴" if _queue_expanded else "▾"]


func _toggle_utility() -> void:
	_utility_expanded = not _utility_expanded
	_station_body.visible = _utility_expanded
	_station_detail.visible = _utility_expanded
	_utility_button.text = "⋯" if _utility_expanded else "＋"
	var screen_size := get_viewport().get_visible_rect().size
	_station_panel.anchor_top = 0.35 if screen_size.y < 440.0 else 0.38
	_station_panel.anchor_bottom = _station_panel.anchor_top + (0.34 if _utility_expanded else 0.18)


func _toggle_pickup() -> void:
	_pickup_expanded = not _pickup_expanded
	_pickup_panel.visible = _pickup_expanded
	_pickup_toggle.text = "PICKUP · %d  %s" % [
		GameManager.pickup_orders.size(),
		"▴" if _pickup_expanded else "▾",
	]


func _on_respawn_pressed() -> void:
	if not is_instance_valid(_barista):
		return
	_barista.call("respawn")
	_set_feedback("Barista dikembalikan ke pintu utama.")


func _toggle_phone() -> void:
	if _settings_overlay.visible:
		_close_settings()
	if _phone_overlay.visible:
		_close_phone()
	else:
		_phone_overlay.visible = true
		_show_phone_apps()


func _close_phone() -> void:
	_phone_overlay.visible = false
	_phone_page = "apps"
	_layout_overlays()


func _on_phone_backdrop_input(event: InputEvent) -> void:
	var pressed: bool = (
		event is InputEventScreenTouch and event.pressed
	) or (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	)
	if pressed and _phone_overlay.visible:
		_close_phone()
		get_viewport().set_input_as_handled()


func _update_seat_button() -> void:
	if not is_instance_valid(_sit_button) or not is_instance_valid(_barista):
		return
	var pending_seat := bool(_barista.get("_pending_seat"))
	if bool(_barista.call("is_sitting")):
		_sit_button.text = "BERDIRI"
		_sit_button.visible = true
	elif pending_seat:
		_sit_button.text = "MENUJU KURSI"
		_sit_button.visible = true
	else:
		var seat := _cafe.find_player_seat(_barista.global_position) if is_instance_valid(_cafe) else {}
		_sit_button.visible = not seat.is_empty()
		_sit_button.text = "DUDUK"


func _on_sit_button_pressed() -> void:
	if not is_instance_valid(_barista):
		return
	if bool(_barista.call("is_sitting")):
		_barista.call("stand_up")
		return
	if not is_instance_valid(_cafe):
		return
	var seat := _cafe.find_player_seat(_barista.global_position)
	if seat.is_empty():
		return
	_barista.call("sit_at", seat)


func _on_player_sat_down(seat_index: int) -> void:
	if is_instance_valid(_cafe):
		_cafe.reserve_seat_for_player(seat_index)


func _on_player_stood_up(seat_index: int) -> void:
	if is_instance_valid(_cafe):
		_cafe.release_seat_for_player(seat_index)


func set_environment_status(weather: String) -> void:
	_weather_state = weather
	_update_clock_labels()


func _update_clock_labels() -> void:
	if is_instance_valid(_time_weather_label):
		_time_weather_label.text = "%s  •  %s" % [_format_game_time(), _weather_state.to_upper()]


func _format_game_time() -> String:
	var hour := int(GameManager.world_time_minutes / 60) % 24
	var minute := GameManager.world_time_minutes % 60
	return "%02d:%02d" % [hour, minute]


func _toggle_settings() -> void:
	if _phone_overlay.visible:
		_close_phone()
	_settings_overlay.visible = not _settings_overlay.visible
	if _settings_overlay.visible:
		_show_settings_menu()


func _close_settings() -> void:
	_settings_overlay.visible = false


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.visible = false
	add_child(_settings_overlay)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.015, 0.025, 0.02, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(backdrop)
	_settings_frame = _panel(_settings_overlay, 0.30, 0.08, 0.70, 0.92)
	_settings_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.055, 0.075, 0.065, 0.99), Color(0.76, 0.69, 0.48), 16)
	)
	var content_margin := _margin(_settings_frame, 14, 12, 14, 12)
	_settings_content = VBoxContainer.new()
	_settings_content.add_theme_constant_override("separation", 8)
	content_margin.add_child(_settings_content)


func _show_settings_menu() -> void:
	_clear_settings_content()
	var header := HBoxContainer.new()
	var heading := _label("PENGATURAN", 18, ACCENT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close_button := _button("×", _close_settings, false)
	close_button.custom_minimum_size = Vector2(42, 40)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(close_button)
	_settings_content.add_child(header)
	_settings_content.add_child(_label("Menu kedai", 14, TEXT_MUTED))
	_settings_content.add_child(_button("Simpan progres", _save_game, false))
	_settings_content.add_child(_button("Bantuan", _show_help_page, false))
	_settings_content.add_child(_button("Pengaturan kontrol", _show_control_settings, false))
	_settings_content.add_child(_button("Dukung pengembangan", _show_support_page, false))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_content.add_child(spacer)
	_settings_content.add_child(_button("Simpan & keluar", _save_and_exit, true))


func _clear_settings_content() -> void:
	for child in _settings_content.get_children():
		child.free()


func _show_settings_page(title: String, description: String) -> void:
	_clear_settings_content()
	var header := HBoxContainer.new()
	var back_button := _button("‹", _show_settings_menu, false)
	back_button.custom_minimum_size = Vector2(42, 40)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(back_button)
	header.add_child(_label(title, 17, ACCENT))
	_settings_content.add_child(header)
	var explanation := _label(description, 15, TEXT_PRIMARY)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_content.add_child(explanation)


func _show_help_page() -> void:
	_show_settings_page(
		"BANTUAN",
		"Terima pesanan di kasir, pilih setiap opsi racikan lalu konfirmasi langkahnya. AUTO ARAH akan mengantar barista ke stasiun berikutnya. Joystick menggerakkan karakter; area kanan digunakan untuk kamera."
	)


func _show_control_settings() -> void:
	_show_settings_page("KONTROL", "Atur sensitivitas geser kamera.")
	if is_instance_valid(_barista):
		var current_value := float(_barista.get("look_sensitivity"))
		var sensitivity := HSlider.new()
		sensitivity.min_value = 0.003
		sensitivity.max_value = 0.015
		sensitivity.step = 0.001
		sensitivity.value = current_value
		sensitivity.value_changed.connect(
			func(value: float) -> void:
				if is_instance_valid(_barista):
					_barista.set("look_sensitivity", value)
		)
		_settings_content.add_child(sensitivity)


func _show_support_page() -> void:
	_show_settings_page(
		"DUKUNG PENGEMBANGAN",
		"Terima kasih sudah memainkan Bean & Bloom. Fitur dukungan dan pembayaran belum tersedia di versi ini."
	)


func _save_game() -> void:
	GameManager.save_progress()


func _save_and_exit() -> void:
	GameManager.save_progress()
	await get_tree().create_timer(0.35).timeout
	get_tree().quit()


func _build_phone_overlay() -> void:
	_phone_overlay = Control.new()
	_phone_overlay.name = "PhoneOverlay"
	_phone_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_phone_overlay.visible = false
	add_child(_phone_overlay)

	_phone_backdrop = ColorRect.new()
	_phone_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_backdrop.color = Color(0.015, 0.025, 0.02, 0.78)
	_phone_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_phone_backdrop.gui_input.connect(_on_phone_backdrop_input)
	_phone_overlay.add_child(_phone_backdrop)

	_phone_frame = _panel(_phone_overlay, 0.30, 0.075, 0.70, 0.925)
	_phone_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.045, 0.07, 0.055, 0.98), Color(0.76, 0.69, 0.48), 26)
	)
	var phone_margin := _margin(_phone_frame, 14, 10, 14, 12)
	var phone_column := VBoxContainer.new()
	phone_column.add_theme_constant_override("separation", 8)
	phone_margin.add_child(phone_column)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 3)
	_phone_back_button = _button("‹", _show_phone_apps, false)
	_phone_back_button.custom_minimum_size = Vector2(42, 40)
	_phone_back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_phone_back_button.visible = false
	status_row.add_child(_phone_back_button)
	_phone_title = _label("Semua aplikasi", 18, TEXT_PRIMARY)
	_phone_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(_phone_title)
	_phone_time_label = _label("09:45", 13, TEXT_MUTED)
	_phone_time_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(_phone_time_label)
	var phone_signal := _label("● ▰", 11, ACCENT)
	phone_signal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(phone_signal)
	var close_phone_button := _button("×", _close_phone, false)
	close_phone_button.custom_minimum_size = Vector2(42, 40)
	close_phone_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(close_phone_button)
	phone_column.add_child(status_row)

	var separator := HSeparator.new()
	separator.add_theme_color_override("separator", PANEL_BORDER)
	phone_column.add_child(separator)
	_phone_body = VBoxContainer.new()
	_phone_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_body.add_theme_constant_override("separation", 8)
	phone_column.add_child(_phone_body)
	_phone_overlay.resized.connect(_layout_overlays)


func _layout_overlays() -> void:
	if not is_instance_valid(_phone_frame):
		return
	if _phone_page == "map":
		_phone_frame.anchor_left = 0.0
		_phone_frame.anchor_top = 0.0
		_phone_frame.anchor_right = 1.0
		_phone_frame.anchor_bottom = 1.0
		_phone_frame.offset_left = 10
		_phone_frame.offset_top = 10
		_phone_frame.offset_right = -10
		_phone_frame.offset_bottom = -10
	else:
		_phone_frame.anchor_left = 0.30
		_phone_frame.anchor_top = 0.04
		_phone_frame.anchor_right = 0.70
		_phone_frame.anchor_bottom = 0.96
		_phone_frame.offset_left = 0
		_phone_frame.offset_top = 0
		_phone_frame.offset_right = 0
		_phone_frame.offset_bottom = 0
	if is_instance_valid(_settings_frame):
		_settings_frame.anchor_left = 0.30
		_settings_frame.anchor_right = 0.70


func _clear_phone_body() -> void:
	for child in _phone_body.get_children():
		_phone_body.remove_child(child)
		child.queue_free()


func _show_phone_apps() -> void:
	_phone_page = "apps"
	_layout_overlays()
	_phone_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.045, 0.07, 0.055, 0.98), Color(0.76, 0.69, 0.48), 26)
	)
	_phone_backdrop.color = Color(0.015, 0.025, 0.02, 0.78)
	_phone_back_button.visible = false
	_phone_title.text = "Semua aplikasi"
	_clear_phone_body()
	_phone_body.add_child(_label("RINGKASAN HARI INI", 13, ACCENT))
	var summary := PanelContainer.new()
	summary.custom_minimum_size.y = 88
	summary.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.11, 0.17, 0.13), Color(0.31, 0.42, 0.34), 12)
	)
	var summary_margin := _margin(summary, 10, 7, 10, 7)
	var summary_column := VBoxContainer.new()
	summary_column.add_theme_constant_override("separation", 1)
	summary_column.add_child(_label("%s  •  KEDAI AKTIF" % GameManager.business_name, 12, TEXT_MUTED))
	summary_column.add_child(_label("Rp %s     ★ %d" % [_format_money(GameManager.cash), GameManager.reputation], 18, TEXT_PRIMARY))
	summary_margin.add_child(summary_column)
	_phone_body.add_child(summary)
	_phone_body.add_child(_label("APLIKASI", 13, ACCENT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	_phone_body.add_child(grid)
	_add_phone_app(grid, "Peta", "⌖", Color(0.23, 0.43, 0.32), _show_full_map)
	_add_phone_app(grid, "Persediaan", "▦", Color(0.42, 0.33, 0.2), _open_stock_app)
	_add_phone_app(grid, "Kedai", "☕", Color(0.35, 0.25, 0.18), _open_shop_app)
	_add_phone_app(grid, "Antrean", "≡", Color(0.24, 0.34, 0.45), _open_queue_app)
	_add_phone_app(grid, "Ulasan", "★", Color(0.48, 0.34, 0.18), _open_reviews_app)
	_add_phone_app(grid, "Bantuan", "?", Color(0.27, 0.31, 0.29), _open_phone_help)
	_add_phone_app(grid, "Laporan", "▤", Color(0.25, 0.34, 0.32), _open_phone_report)
	var hint := _label("Pilih aplikasi untuk mengelola kedai.", 13, TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_body.add_child(hint)


func _add_phone_app(
	grid: GridContainer,
	app_name: String,
	glyph: String,
	tile_color: Color,
	callback: Callable
) -> void:
	var app_column := VBoxContainer.new()
	app_column.add_theme_constant_override("separation", 4)
	var icon := _button(glyph, callback, false)
	icon.custom_minimum_size = Vector2(82, 78)
	icon.add_theme_stylebox_override("normal", _panel_style(tile_color, Color(tile_color, 0.85), 16))
	icon.add_theme_stylebox_override("hover", _panel_style(tile_color.lightened(0.12), ACCENT, 16))
	icon.add_theme_font_size_override("font_size", 25)
	app_column.add_child(icon)
	var caption := _label(app_name, 13, TEXT_PRIMARY)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app_column.add_child(caption)
	grid.add_child(app_column)


func _open_phone_help() -> void:
	_phone_page = "info"
	_phone_title.text = "Panduan barista"
	_phone_back_button.visible = true
	_clear_phone_body()
	var guide := _label(
		"1  Terima pesanan di kasir\n\n2  Pilih shot, susu, sirup dan opsi lain, lalu konfirmasi tiap langkah.\n\n3  AUTO ARAH membantu menuju stasiun berikutnya.\n\n4  Ambil minuman di meja pickup.",
		15,
		TEXT_PRIMARY
	)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phone_body.add_child(guide)


func _open_phone_report() -> void:
	_phone_page = "info"
	_phone_title.text = "Laporan kedai"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("CUP TERJUAL", 13, TEXT_MUTED))
	_phone_body.add_child(_label(str(GameManager.cups_sold), 22, ACCENT))
	_phone_body.add_child(_label("Level kedai  %d" % GameManager.business_level, 15, TEXT_PRIMARY))


func _show_full_map() -> void:
	_phone_page = "map"
	_layout_overlays()
	_phone_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.035, 0.06, 0.045, 0.99), Color(0.42, 0.55, 0.44), 0)
	)
	_phone_backdrop.color = Color(0.01, 0.02, 0.015, 0.96)
	_phone_back_button.visible = true
	_phone_title.text = "Peta • Coffee Shop"
	_clear_phone_body()
	var map_layout := HBoxContainer.new()
	map_layout.add_theme_constant_override("separation", 12)
	map_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_body.add_child(map_layout)
	var destination_scroll := ScrollContainer.new()
	destination_scroll.custom_minimum_size.x = minf(
		240.0,
		maxf(140.0, get_viewport().get_visible_rect().size.x * 0.25)
	)
	destination_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	destination_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	map_layout.add_child(destination_scroll)
	var destinations := VBoxContainer.new()
	destinations.add_theme_constant_override("separation", 5)
	destination_scroll.add_child(destinations)
	destinations.add_child(_label("AREA", 13, ACCENT))
	destinations.add_child(_button("Lantai dasar", Callable(self, "_teleport_to_area").bind("ground_floor"), false))
	destinations.add_child(_button("Mezzanine", Callable(self, "_teleport_to_area").bind("mezzanine"), false))
	for area_id in ["academy", "self_service", "garden", "parking", "main_gate", "main_road"]:
		destinations.add_child(
			_button(
				str(CafeMap.AREA_LABELS[area_id]),
				Callable(self, "_teleport_to_area").bind(area_id),
				false
			)
		)
	_add_separator(destinations, false)
	destinations.add_child(_label("TELEPORT STASIUN", 13, ACCENT))
	for station_id in GameManager.STATION_POSITIONS:
		var station_name: String = GameManager.STATION_LABELS[station_id]
		destinations.add_child(
			_button(
				station_name,
				Callable(self, "_teleport_to_station").bind(str(station_id)),
				false
			)
		)
	var map_panel := PanelContainer.new()
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_panel.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.055, 0.09, 0.07), PANEL_BORDER, 14)
	)
	map_layout.add_child(map_panel)
	var map_margin := _margin(map_panel, 9, 8, 9, 8)
	var map_content := VBoxContainer.new()
	map_content.add_theme_constant_override("separation", 6)
	map_margin.add_child(map_content)
	map_content.add_child(_label("PETA AREA • PILIH LANTAI", 14, ACCENT))
	var floor_tabs := HBoxContainer.new()
	floor_tabs.add_theme_constant_override("separation", 6)
	map_content.add_child(floor_tabs)
	var floor_group := ButtonGroup.new()
	_map_floor_buttons.clear()
	for floor_info in [
		["ground_floor", "LANTAI DASAR"],
		["mezzanine", "MEZZANINE"],
		["garden", "TAMAN"],
		["complex", "KOMPLEKS"],
	]:
		var floor_id: String = floor_info[0]
		var floor_button := _button(
			floor_info[1],
			Callable(self, "_set_map_floor").bind(floor_id),
			floor_id == "ground_floor"
		)
		floor_button.toggle_mode = true
		floor_button.button_group = floor_group
		var floor_button_width := maxf(
			110.0,
			minf(150.0, get_viewport().get_visible_rect().size.x * 0.075)
		)
		floor_button.custom_minimum_size = Vector2(floor_button_width, 42)
		floor_button.add_theme_font_size_override("font_size", 12)
		floor_tabs.add_child(floor_button)
		_map_floor_buttons[floor_id] = floor_button
	map_content.add_child(_label("Pilih penanda di peta untuk berpindah langsung.", 12, TEXT_MUTED))
	_map_board = CafeMap.new()
	_map_board.expanded = true
	_map_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_board.custom_minimum_size = Vector2(320, 220)
	map_content.add_child(_map_board)
	_map_board.station_selected.connect(_teleport_to_station)
	_map_board.area_selected.connect(_teleport_to_area)
	_map_board.player_position = _barista.global_position if is_instance_valid(_barista) else Vector3.ZERO
	_map_board.target_station = _required_station()
	_map_floor_buttons["ground_floor"].button_pressed = true


func _set_map_floor(floor_id: String) -> void:
	if not is_instance_valid(_map_board):
		return
	if not CafeMap.MAP_BOUNDS.has(floor_id):
		push_error("Unknown map floor: %s" % floor_id)
		return
	_map_board.map_floor = floor_id
	_map_board.queue_redraw()
	var selected_button := _map_floor_buttons.get(floor_id) as Button
	if is_instance_valid(selected_button):
		selected_button.button_pressed = true


func _teleport_to_station(station_id: String) -> void:
	if not is_instance_valid(_barista):
		return
	var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
	_barista.call("teleport_to", target)
	_close_phone()
	_set_feedback("Berpindah ke %s." % GameManager.STATION_LABELS.get(station_id, "stasiun"))


func _teleport_to_area(area_id: String) -> void:
	if not is_instance_valid(_barista) or not CafeMap.AREA_POSITIONS.has(area_id):
		return
	var target: Vector3 = CafeMap.AREA_POSITIONS[area_id]
	_barista.call("teleport_to", target)
	_close_phone()
	_set_feedback("Berpindah ke %s." % CafeMap.AREA_LABELS.get(area_id, "area"))


func _update_academy_ui() -> void:
	if not is_instance_valid(_academy_panel):
		return
	var interaction := ""
	if is_instance_valid(_barista) and is_instance_valid(_cafe):
		interaction = _cafe.get_academy_interaction(_barista.global_position)
	_academy_panel.visible = not interaction.is_empty()
	if interaction.is_empty():
		return
	var step := int(_cafe.get_academy_step())
	_academy_step_label.text = "%s\n%s" % [
		"COFFEE ACADEMY" if interaction == "academy" else "SELF-SERVICE BAR",
		_cafe.get_academy_step_label(),
	]
	_academy_step_button.text = (
		"MULAI MERACIK" if step < 0 else ("LATTE ART ✓ SELESAI" if step >= 4 else "LANJUTKAN • LANGKAH %d" % (step + 2))
	)
	_academy_step_button.disabled = step >= 4


func _on_academy_step_pressed() -> void:
	if not is_instance_valid(_cafe):
		push_error("The coffee academy interaction has no active cafe environment.")
		return
	_set_feedback(_cafe.advance_academy_step())
	_update_academy_ui()


func _open_stock_app() -> void:
	GameManager.buy_supplies()
	_close_phone()


func _open_shop_app() -> void:
	GameManager.set_shop_open(not GameManager.shop_is_open)
	_close_phone()


func _open_queue_app() -> void:
	_queue_expanded = true
	_queue_list.get_parent().visible = true
	_close_phone()


func _open_reviews_app() -> void:
	_phone_page = "info"
	_phone_title.text = "Ulasan kedai"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("Reputasi %d / 100" % GameManager.reputation, 18, ACCENT))
	_phone_body.add_child(_label("Pelanggan memberi rating setelah mengambil pesanannya.", 12, TEXT_MUTED))


func _open_settings_app() -> void:
	_close_phone()
	_toggle_settings()


func _on_joystick_sprint_changed(pressed: bool) -> void:
	if is_instance_valid(_barista):
		_barista.call("set_sprint_input", pressed)


func _on_joystick_input_changed(value: Vector2) -> void:
	if value.length_squared() > 0.01 and _auto_direction_enabled:
		_auto_direction_enabled = false
		_auto_direction_station = ""
		if is_instance_valid(_barista):
			_barista.call("cancel_auto_move")
		_update_auto_direction_button()
	if is_instance_valid(_barista):
		_barista.call("set_move_input", value)


func _on_camera_orbit_requested(relative: Vector2) -> void:
	if is_instance_valid(_barista):
		_barista.call("orbit_camera", relative)


func _show_queued_task(customer: Node3D) -> void:
	if not is_instance_valid(customer):
		return
	var order: Dictionary = customer.get("order")
	_feedback_label.text = "ANTREAN • %s: %s" % [
		order.get("customer_name", "Pelanggan"),
		order.get("drink", "Kopi"),
	]


func _panel(parent: Control, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom
	panel.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, PANEL_BORDER, 12))
	parent.add_child(panel)
	return panel


func _panel_style(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style


func _margin(parent: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	parent.add_child(margin)
	return margin


func _add_separator(parent: Control, vertical: bool) -> void:
	var separator: Control = VSeparator.new() if vertical else HSeparator.new()
	separator.add_theme_color_override("separator", PANEL_BORDER)
	parent.add_child(separator)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _status_pill(parent: Control, minimum_width: float) -> Label:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(minimum_width, 36)
	pill.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.08, 0.13, 0.1, 0.98), ACCENT, 9)
	)
	parent.add_child(pill)
	var margin := _margin(pill, 8, 2, 8, 2)
	var label := _label("", 14, TEXT_PRIMARY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	margin.add_child(label)
	return label


func _button(text: String, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	var normal_color := Color(0.16, 0.32, 0.23) if primary else Color(0.11, 0.18, 0.14)
	button.add_theme_stylebox_override("normal", _panel_style(normal_color, PANEL_BORDER, 8))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.22, 0.4, 0.29), ACCENT, 8))
	button.add_theme_stylebox_override("pressed", _panel_style(Color(0.09, 0.23, 0.16), ACCENT, 8))
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.09, 0.12, 0.1, 0.86), Color(0.28, 0.34, 0.29), 8))
	button.add_theme_color_override("font_color", TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	button.add_theme_font_size_override("font_size", 15 if primary else 13)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button


func _required_station() -> String:
	match GameManager.stage:
		"waiting":
			return "cashier"
		"accepted":
			return "espresso"
		"brewing":
			var steps: Array = GameManager.current_order.get("steps", [])
			if GameManager.current_step >= steps.size():
				return "mixing"
			var step: Dictionary = steps[GameManager.current_step]
			match str(step.get("kind", "")):
				"beans", "espresso":
					return "espresso"
				"milk_type", "milk":
					return "milk"
				"syrup":
					return "syrup"
				_:
					return "mixing"
		"ready":
			return "pickup"
	return "cashier"


func _is_near_station(station_id: String, max_distance: float = INTERACT_DISTANCE) -> bool:
	if not is_instance_valid(_barista):
		return false
	var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
	var player_position := _barista.global_position
	player_position.y = 0
	target.y = 0
	return player_position.distance_to(target) <= max_distance


func _update_action_state() -> void:
	if not is_instance_valid(_primary_button):
		return
	var station_id := _required_station()
	var station_name: String = GameManager.STATION_LABELS.get(station_id, "Stasiun")
	var near := _is_near_station(station_id)
	if near:
		_station_label.text = "ANDA DI • %s" % station_name.to_upper()
	else:
		var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
		var distance := 0.0
		if is_instance_valid(_barista):
			distance = _barista.global_position.distance_to(target)
		_station_label.text = "TUJUAN • %s" % station_name.to_upper()
		_station_detail.text = "Berjalan ke stasiun yang ditandai di peta • %.1f m" % distance

	match GameManager.stage:
		"waiting":
			if not GameManager.shop_is_open:
				_primary_button.text = "TOKO TUTUP"
			elif GameManager.active_customer == null:
				_primary_button.text = "MENUNGGU PELANGGAN"
			else:
				_primary_button.text = "AMBIL PESANAN" if near else "KE KASIR"
		"accepted":
			_primary_button.text = "MULAI RACIKAN" if near else "KE MESIN ESPRESSO"
		"brewing":
			var steps: Array = GameManager.current_order.get("steps", [])
			var step_label := "LANGKAH RACIKAN"
			if GameManager.current_step < steps.size():
				step_label = str(steps[GameManager.current_step].get("label", step_label))
			_primary_button.text = "LANJUTKAN LANGKAH" if near else "KE %s" % station_name.to_upper()
			if near:
				_station_detail.text = "LANGKAH %d/%d • %s" % [
					GameManager.current_step + 1,
					steps.size(),
					step_label,
				]
		"ready":
			_primary_button.text = "PANGGIL PESANAN" if near else "KE MEJA PICKUP"
	if not near and _has_action():
		_primary_button.text = "JALAN KE %s" % station_name.to_upper()
	var needs_choice := near and not _selector_key.is_empty()
	if needs_choice:
		if _selected_choice_index < 0:
			_primary_button.text = "PILIH %s DULU" % _choice_label.text.to_upper()
		else:
			var selected_button := _choice_options.get_child(_selected_choice_index) as Button
			var selected_option := selected_button.text
			_primary_button.text = "KONFIRMASI • %s" % selected_option.to_upper()
	_primary_button.disabled = not _has_action() or (needs_choice and _selected_choice_index < 0)
	_update_auto_direction_button()


func _has_action() -> bool:
	match GameManager.stage:
		"waiting":
			return GameManager.shop_is_open and GameManager.active_customer != null
		"accepted", "brewing", "ready":
			return true
	return false


func _on_primary_action() -> void:
	var station_id := _required_station()
	if not _is_near_station(station_id):
		if is_instance_valid(_barista):
			var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
			_barista.call("set_move_target", target, AUTO_DIRECTION_STOP_DISTANCE)
			_set_feedback("Berjalan otomatis ke %s." % GameManager.STATION_LABELS.get(station_id, "stasiun"))
		return
	if not _selector_key.is_empty() and _selected_choice_index < 0:
		_set_feedback("Pilih opsi racikan sebelum melanjutkan.")
		return
	match GameManager.stage:
		"waiting":
			GameManager.accept_customer()
		"accepted":
			GameManager.start_brewing()
		"brewing":
			var choices: Dictionary = {}
			if not _selector_key.is_empty() and not _selector_values.is_empty():
				choices[_selector_key] = _selector_values[_selected_choice_index]
			GameManager.perform_next_step(choices)
		"ready":
			if not _selector_key.is_empty() and not _selector_values.is_empty():
				GameManager.serve_order(str(_selector_values[_selected_choice_index]))


func _toggle_auto_direction() -> void:
	if _auto_direction_enabled:
		_auto_direction_enabled = false
		_auto_direction_station = ""
		if is_instance_valid(_barista):
			_barista.call("cancel_auto_move")
	else:
		if not _has_action() or not is_instance_valid(_barista):
			return
		_auto_direction_enabled = true
		_auto_direction_station = ""
	_update_auto_direction_button()
	_update_auto_direction()


func _update_auto_direction() -> void:
	if not _auto_direction_enabled or not is_instance_valid(_barista):
		return
	if GameManager.stage == "waiting":
		if not GameManager.shop_is_open or not is_instance_valid(GameManager.active_customer):
			_auto_direction_enabled = false
			_auto_direction_station = ""
			_barista.call("cancel_auto_move")
			_update_auto_direction_button()
			return
		var customer := GameManager.active_customer
		if (
			_is_near_station("cashier", AUTO_DIRECTION_STOP_DISTANCE)
			and customer.global_position.distance_to(GameManager.cashier_position) <= 0.9
		):
			GameManager.accept_customer()
		else:
			_move_auto_direction_to("cashier")
			return
	var station_id := _required_station()
	if _is_near_station(station_id):
		if _auto_direction_station != station_id or not bool(_barista.get("_auto_move_active")):
			_barista.call("cancel_auto_move")
			_auto_direction_station = ""
	else:
		_move_auto_direction_to(station_id)
	_update_auto_direction_button()


func _move_auto_direction_to(station_id: String) -> void:
	if _auto_direction_station == station_id:
		return
	var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
	_barista.call("set_move_target", target, AUTO_DIRECTION_STOP_DISTANCE)
	_auto_direction_station = station_id


func _update_auto_direction_button() -> void:
	if not is_instance_valid(_auto_direction_button):
		return
	_auto_direction_button.text = "HENTIKAN" if _auto_direction_enabled else "AUTO ARAH"
	_auto_direction_button.disabled = not _auto_direction_enabled and (
		not is_instance_valid(_barista) or not _has_action()
	)


func _on_toggle_open() -> void:
	GameManager.set_shop_open(not GameManager.shop_is_open)


func _set_feedback(message: String) -> void:
	_feedback_label.text = message


func _refresh() -> void:
	if not is_instance_valid(_level_badge):
		return
	_business_label.text = GameManager.business_name
	_player_label.text = GameManager.display_name
	_update_clock_labels()
	_shop_button.text = "TUTUP TOKO" if GameManager.shop_is_open else "BUKA TOKO"
	_level_badge.text = "LV %d" % GameManager.player_level
	_day_badge.text = "HARI %d" % GameManager.day_count
	_cash_badge.text = "Rp %s" % _format_money(GameManager.cash)
	_reputation_badge.text = "★ %d" % GameManager.reputation
	_queue_toggle.text = "ANTREAN (%d) %s" % [
		GameManager.queued_customers.size(),
		"▴" if _queue_expanded else "▾",
	]
	_pickup_toggle.text = "PICKUP · %d  %s" % [
		GameManager.pickup_orders.size(),
		"▴" if _pickup_expanded else "▾",
	]
	if GameManager.current_order.is_empty():
		_order_name.text = "Menunggu pelanggan"
		_order_detail.text = "Jaga area kasir; pesanan berikutnya muncul otomatis."
	else:
		var order: Dictionary = GameManager.current_order
		_order_name.text = "%s • %s" % [
			order.get("customer_name", "Pelanggan"),
			order.get("drink", "Kopi"),
		]
		_order_detail.text = "%s\nRp %s" % [
			order.get("notes", ""),
			_format_money(int(order.get("price", 0))),
		]
	_configure_choice()
	_update_queue_list()
	_update_pickup_list()
	_update_action_state()


func _update_queue_list() -> void:
	if not is_instance_valid(_queue_list):
		return
	var signature_parts: PackedStringArray = []
	for customer in GameManager.queued_customers:
		if is_instance_valid(customer):
			var order: Dictionary = customer.get("order")
			signature_parts.append("%d:%s:%s" % [
				customer.get_instance_id(),
				order.get("customer_name", ""),
				order.get("drink", ""),
			])
	var signature := "|".join(signature_parts)
	if signature == _queue_signature and _queue_list.get_child_count() > 0:
		return
	_queue_signature = signature
	for child in _queue_list.get_children():
		child.queue_free()
	if GameManager.queued_customers.is_empty():
		_queue_list.add_child(_label("Belum ada pesanan lain.", 13, TEXT_MUTED))
		return
	for customer in GameManager.queued_customers:
		if not is_instance_valid(customer):
			continue
		var order: Dictionary = customer.get("order")
		var task_button := _button(
			"%s • %s" % [
				order.get("customer_name", "Pelanggan"),
				order.get("drink", "Kopi"),
			],
			Callable(self, "_show_queued_task").bind(customer),
			false
		)
		task_button.custom_minimum_size.y = 42
		_queue_list.add_child(task_button)


func _configure_choice() -> void:
	var option_data: Dictionary = {}
	if GameManager.stage == "brewing":
		var steps: Array = GameManager.current_order.get("steps", [])
		if GameManager.current_step < steps.size():
			var step: Dictionary = steps[GameManager.current_step]
			var kind := str(step.get("kind", ""))
			match kind:
				"beans":
					option_data = {
						"key": "coffee_bean",
						"label": "Biji kopi",
						"options": ["House blend", "Single origin"],
						"values": ["House Blend", "Single Origin"],
					}
				"espresso":
					option_data = {"key": "shots", "label": "Shot", "options": ["Single", "Double"], "values": [1, 2]}
				"syrup":
					option_data = {"key": "syrup_pumps", "label": "Pump sirup", "options": ["0", "1", "2", "3"], "values": [0, 1, 2, 3]}
				"milk_type":
					option_data = {
						"key": "milk_type",
						"label": "Varian susu",
						"options": ["Full cream", "Oat", "Soy"],
						"values": ["Full cream", "Oat", "Soy"],
					}
				"milk":
					option_data = {"key": "milk_temp", "label": "Suhu susu", "options": ["55°C", "60°C", "65°C"], "values": [55, 60, 65]}
				"sugar":
					option_data = {"key": "sugar_level", "label": "Gula", "options": ["0", "1", "2"], "values": [0, 1, 2]}
				"ice":
					option_data = {"key": "ice_level", "label": "Es", "options": ["0", "1", "2"], "values": [0, 1, 2]}
	elif GameManager.stage == "ready":
		option_data = {
			"key": "serving",
			"label": "Sajian",
			"options": ["Dine-in", "Take-away"],
			"values": ["dine_in", "takeaway"],
		}

	var config_key := str(option_data.get("key", ""))
	if config_key == _choice_rebuild_key:
		return
	_choice_rebuild_key = config_key
	_selector_key = config_key
	_selector_values = option_data.get("values", [])
	_selected_choice_index = -1
	_choice_label.text = "PILIH %s" % str(option_data.get("label", "")).to_upper()
	for child in _choice_options.get_children():
		child.free()
	_choice_card.visible = not config_key.is_empty()
	_choice_options.visible = not config_key.is_empty()
	_choice_label.visible = not config_key.is_empty()
	for index in range(option_data.get("options", []).size()):
		var option_button := _button(
			str(option_data["options"][index]),
			Callable(self, "_select_choice").bind(index),
			index == _selected_choice_index
		)
		option_button.custom_minimum_size = Vector2(0, 42)
		option_button.add_theme_font_size_override("font_size", 13)
		_choice_options.add_child(option_button)


func _select_choice(index: int) -> void:
	_selected_choice_index = index
	for option_index in range(_choice_options.get_child_count()):
		var option_button := _choice_options.get_child(option_index) as Button
		var selected := option_index == _selected_choice_index
		var fill := Color(0.16, 0.32, 0.23) if selected else Color(0.11, 0.18, 0.14)
		option_button.add_theme_stylebox_override(
			"normal",
			_panel_style(fill, ACCENT if selected else PANEL_BORDER, 8)
		)
		option_button.add_theme_stylebox_override("hover", _panel_style(fill.lightened(0.12), ACCENT, 8))
	_update_action_state()


func _update_pickup_list() -> void:
	if not is_instance_valid(_pickup_list):
		return
	var signature_parts: PackedStringArray = []
	for pickup in GameManager.pickup_orders:
		var order: Dictionary = pickup.get("order", {})
		signature_parts.append("%s:%d:%s" % [
			order.get("customer_name", "Pelanggan"),
			ceili(float(pickup.get("remaining", 0.0))),
			"%s:%s" % [str(pickup.get("started", false)), str(pickup.get("recall_used", false))],
		])
	var signature := "|".join(signature_parts)
	if signature == _pickup_signature:
		return
	_pickup_signature = signature
	for child in _pickup_list.get_children():
		child.queue_free()
	if GameManager.pickup_orders.is_empty():
		var empty_label := _label("Belum ada minuman siap.", 13, TEXT_MUTED)
		_pickup_list.add_child(empty_label)
		return
	var visible_count := mini(GameManager.pickup_orders.size(), 1)
	for index in range(visible_count):
		var pickup: Dictionary = GameManager.pickup_orders[index]
		var order: Dictionary = pickup.get("order", {})
		var customer_name := str(order.get("customer_name", "Pelanggan"))
		var remaining := float(pickup.get("remaining", 0.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var status_text := "%s • %s" % [customer_name, _format_time(remaining)]
		if not bool(pickup.get("started", false)):
			status_text = "%s • menuju pickup" % customer_name
		var status := _label(status_text, 13, TEXT_PRIMARY)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
		if bool(pickup.get("started", false)) and not bool(pickup.get("recall_used", false)) and float(pickup.get("elapsed", 0.0)) >= 3.0:
			var pickup_index := index
			var recall_button := _button("PANGGIL", func(): GameManager.recall_pickup(pickup_index), false)
			recall_button.custom_minimum_size = Vector2(96, 36)
			row.add_child(recall_button)
		_pickup_list.add_child(row)


func _format_time(seconds: float) -> String:
	var safe_seconds := maxi(0, ceili(seconds))
	return "%d dtk" % safe_seconds


func _format_money(amount: int) -> String:
	var text := str(amount)
	var parts := ""
	for index in range(text.length()):
		if index > 0 and (text.length() - index) % 3 == 0:
			parts += "."
		parts += text[index]
	return parts
