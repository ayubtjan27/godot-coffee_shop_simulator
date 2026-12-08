extends CanvasLayer

const JOYSTICK_SCRIPT = preload("res://scripts/virtual_joystick.gd")
const INTERACT_DISTANCE := 1.55
const AUTO_DIRECTION_STOP_DISTANCE := 0.45
const UI_FONT_SCALE := 1.2

# Revamped Pre-Phase 5 Android Palette:
# Dark Forest Green (#15261E, alpha 0.88), Emerald Green (#28724F), Soft Gold (#D4AF37), Ivory White (#F5F5F0)
const PANEL_COLOR := Color(0.082, 0.149, 0.118, 0.88)
const PANEL_SOLID := Color(0.072, 0.132, 0.104, 0.96)
const EMERALD := Color(0.157, 0.447, 0.310, 1.0)
const PANEL_BORDER := Color(0.831, 0.686, 0.216, 0.88)
const TEXT_PRIMARY := Color(0.961, 0.961, 0.941, 1.0)
const TEXT_MUTED := Color(0.76, 0.83, 0.78, 1.0)
const ACCENT := Color(0.831, 0.686, 0.216, 1.0)

const ICON_PATHS := {
	"beans": "res://assets/textures/ui_icons/beans.png",
	"syrup": "res://assets/textures/ui_icons/syrup.png",
	"milk": "res://assets/textures/ui_icons/milk.png",
	"sugar": "res://assets/textures/ui_icons/sugar.png",
	"ice": "res://assets/textures/ui_icons/ice.png",
	"grinder": "res://assets/textures/ui_icons/grinder.png",
	"espresso": "res://assets/textures/ui_icons/espresso.png",
	"pitcher": "res://assets/textures/ui_icons/pitcher.png",
	"thermometer": "res://assets/textures/ui_icons/thermometer.png",
	"latte_art": "res://assets/textures/ui_icons/latte_art.png",
	"chair": "res://assets/textures/ui_icons/chair.png",
	"pickup": "res://assets/textures/ui_icons/pickup.png",
	"coin": "res://assets/textures/ui_icons/coin.png",
}


class PatienceGradientBar extends Control:
	var ratio := 1.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		draw_rect(r, Color(0.05, 0.09, 0.07, 0.95), true)
		var fill_w := clampf(ratio, 0.0, 1.0) * (r.size.x - 4.0)
		var stops := [
			Color(0.88, 0.32, 0.42),
			Color(0.95, 0.75, 0.24),
			Color(0.20, 0.78, 0.42),
			Color(0.24, 0.68, 0.88),
		]
		var segments := 24
		for i in range(segments):
			var t0 := float(i) / float(segments)
			var t1 := float(i + 1) / float(segments)
			var x0 := 2.0 + t0 * (r.size.x - 4.0)
			var x1 := 2.0 + t1 * (r.size.x - 4.0)
			if x0 >= 2.0 + fill_w:
				break
			var seg_w := minf(x1, 2.0 + fill_w) - x0
			var scaled := t0 * float(stops.size() - 1)
			var idx := mini(int(floor(scaled)), stops.size() - 2)
			var col: Color = stops[idx].lerp(stops[idx + 1], scaled - float(idx))
			draw_rect(Rect2(Vector2(x0, 2.0), Vector2(seg_w, r.size.y - 4.0)), col, true)
		draw_rect(r, Color(0.831, 0.686, 0.216, 0.55), false, 1.0)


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
		"ground_floor": Vector3(0.0, 0.0, 2.8),
		"academy_zone": Vector3(-13.0, 0.0, 0.2),
		"mezzanine": Vector3(0.0, 3.2, -3.4),
		"patio": Vector3(-2.0, 0.0, 8.6),
		"garden": Vector3(0.0, 0.0, 15.2),
		"main_gate": Vector3(8.8, 0.0, 6.2),
		"main_road": Vector3(12.0, 0.0, 4.0),
		"parking": Vector3(-4.0, 0.0, -13.5),
	}
	const AREA_LABELS := {
		"ground_floor": "Main Hall Lt.1",
		"academy_zone": "Academy & Bar Mandiri",
		"mezzanine": "Mezzanine Lt.2",
		"patio": "Outdoor Patio",
		"garden": "Taman Hijau",
		"main_gate": "Gerbang Utama",
		"main_road": "Jalan Utama",
		"parking": "Area Parkir",
	}
	const MAP_BOUNDS := {
		"ground_floor": Rect2(-19.5, -7.5, 27.5, 13.5),
		"mezzanine": Rect2(-7.5, -7.5, 15.0, 12.0),
		"garden": Rect2(-19.5, -21.5, 42.5, 42.5),
	}

	var player_position := Vector3.ZERO
	var target_station := ""
	var expanded := false
	var map_floor := "ground_floor"

	func _draw() -> void:
		var map_rect := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		if map_rect.size.x <= 0.0 or map_rect.size.y <= 0.0:
			return
		draw_rect(map_rect, Color(0.06, 0.11, 0.088, 0.98), true)
		draw_rect(map_rect, PANEL_BORDER, false, 1.5)
		var floor_rect := Rect2(map_rect.position + Vector2(8, 8), map_rect.size - Vector2(16, 16))
		draw_rect(floor_rect, Color(0.09, 0.16, 0.125, 0.96), true)
		match map_floor:
			"mezzanine":
				_draw_mezzanine(floor_rect)
			"garden":
				_draw_garden(floor_rect)
			_:
				_draw_ground_floor(floor_rect)
		if map_floor == "ground_floor":
			for station_id in GameManager.STATION_POSITIONS:
				var point := _world_to_map(floor_rect, GameManager.STATION_POSITIONS[station_id])
				if station_id == target_station:
					draw_arc(point, 11.0, 0.0, TAU, 28, ACCENT, 2.0)
				draw_circle(point, 5.5, ACCENT if station_id == target_station else EMERALD)
				if expanded:
					draw_string(
						ThemeDB.fallback_font,
						point + Vector2(8, 4),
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
			draw_colored_polygon(marker, ACCENT)
			if expanded:
				draw_string(
					ThemeDB.fallback_font,
					point + Vector2(9, 4),
					str(AREA_LABELS[area_id]),
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					10,
					TEXT_PRIMARY
				)
		var player_point := _world_to_map(floor_rect, player_position)
		if _floor_for_position(player_position) == map_floor:
			draw_circle(player_point, 6.0, Color(0.30, 0.74, 0.96))
			draw_arc(player_point, 9.5, 0.0, TAU, 24, Color.WHITE, 1.6)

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
		if not closest_id.is_empty() and closest_distance <= 36.0:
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
		# Coffee Academy & Self-Service Room (-19..-7)
		_draw_world_box(rect, Vector2(-19.0, -7.0), Vector2(-7.0, 5.0), Color(0.46, 0.45, 0.41, 0.96))
		_draw_world_box(rect, Vector2(-17.3, -6.4), Vector2(-8.9, -5.5), Color(0.28, 0.19, 0.12))
		_draw_world_box(rect, Vector2(-16.5, -4.0), Vector2(-9.7, -2.9), Color(0.36, 0.24, 0.15))
		_draw_world_box(rect, Vector2(-16.3, 1.0), Vector2(-10.3, 2.1), Color(0.20, 0.40, 0.28))
		# Main Hall (-7..+7)
		_draw_world_box(rect, Vector2(-7.0, -7.0), Vector2(7.0, 5.0), Color(0.64, 0.58, 0.46, 0.96))
		_draw_world_box(rect, Vector2(-4.6, -2.3), Vector2(5.2, -1.2), Color(0.26, 0.17, 0.10))
		# Symmetric East-wall L-shape staircase
		_draw_world_box(rect, Vector2(5.46, -2.76), Vector2(6.76, 1.06), Color(0.45, 0.31, 0.19))
		_draw_world_box(rect, Vector2(2.94, -2.76), Vector2(5.46, -1.46), Color(0.45, 0.31, 0.19))

	func _draw_mezzanine(rect: Rect2) -> void:
		_draw_world_box(rect, Vector2(-7.0, -7.0), Vector2(7.0, 5.0), Color(0.14, 0.22, 0.18))
		_draw_world_box(rect, Vector2(-6.76, -6.76), Vector2(6.76, -2.76), Color(0.72, 0.64, 0.50))
		_draw_world_box(rect, Vector2(-6.76, -2.76), Vector2(2.94, -1.46), Color(0.72, 0.64, 0.50))
		_draw_world_box(rect, Vector2(-6.76, -1.46), Vector2(-2.20, 3.60), Color(0.72, 0.64, 0.50))
		_draw_world_box(rect, Vector2(2.94, -2.76), Vector2(6.76, -1.46), Color(0.48, 0.34, 0.21))
		for x in [-5.0, -2.05, 0.9, 3.85]:
			_draw_world_box(rect, Vector2(x - 0.9, -6.2), Vector2(x + 0.9, -5.4), EMERALD)

	func _draw_garden(rect: Rect2) -> void:
		# Rear Parking Lot (-19..+11.5, -21..-7)
		_draw_world_box(rect, Vector2(-19.0, -21.0), Vector2(11.5, -7.0), Color(0.20, 0.22, 0.23))
		# Building footprint reference
		_draw_world_box(rect, Vector2(-19.0, -7.0), Vector2(7.0, 5.0), Color(0.38, 0.35, 0.30))
		# Covered East Walkway & Main Gate Plaza
		_draw_world_box(rect, Vector2(7.0, -7.0), Vector2(11.5, 12.0), Color(0.56, 0.53, 0.47))
		# Outdoor Patio (-19..+7, 5..12.5)
		_draw_world_box(rect, Vector2(-19.0, 5.0), Vector2(7.0, 12.5), Color(0.54, 0.51, 0.45))
		# Taman Hijau (-19..+7, 12.5..19.5)
		_draw_world_box(rect, Vector2(-19.0, 12.5), Vector2(7.0, 19.5), Color(0.22, 0.46, 0.23))
		# Jalan Utama Two-Way Asphalt Road (+13.3..+21.3)
		_draw_world_box(rect, Vector2(11.6, -21.0), Vector2(13.3, 21.0), Color(0.62, 0.60, 0.56))
		_draw_world_box(rect, Vector2(13.3, -21.0), Vector2(21.3, 21.0), Color(0.16, 0.18, 0.19))

	func _floor_for_area(area_id: String) -> String:
		match area_id:
			"mezzanine":
				return "mezzanine"
			"patio", "garden", "main_gate", "main_road", "parking":
				return "garden"
			_:
				return "ground_floor"

	func _floor_for_position(position: Vector3) -> String:
		if position.y > 1.0:
			return "mezzanine"
		if position.z > 5.0 or position.z < -7.0 or position.x > 7.0:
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
var _font_scale_applied := false
var _safe_area: Control
var _camera_touch_area: CameraTouchArea
var _header_label: Label
var _level_pill_label: Label
var _day_pill_label: Label
var _cash_pill_label: Label
var _business_label: Label
var _player_label: Label
var _time_weather_label: Label
var _weather_state := "Cerah"
var _shop_button: Button
var _order_name: Label
var _order_detail: Label
var _order_price_label: Label
var _order_icons_row: HBoxContainer
var _patience_bar: PatienceGradientBar
var _queue_list: VBoxContainer
var _queue_toggle: Button
var _pickup_list: VBoxContainer
var _station_label: Label
var _station_detail: Label
var _station_panel: PanelContainer
var _station_body: VBoxContainer
var _quick_zone_row: HBoxContainer
var _quick_zone_override := ""
var _utility_button: Button
var _auto_direction_button: Button

# Phase 1 Step 1.3: Large Center-Right Recipe Pop-up Modal with 64x64px Icons
var _recipe_modal_panel: PanelContainer
var _recipe_modal_title: Label
var _recipe_modal_icons: GridContainer
var _recipe_modal_bullets: Label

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
var _academy_hud_button: Button

# Phase 2 Step 2.3: Interactive 5-Step Coffee Brewing Modal (AKADEMI KOPI / SELF-SERVICE)
var _academy_modal: PanelContainer
var _academy_title_label: Label
var _academy_drink_label: Label
var _academy_progress_label: Label
var _academy_step_panels: Array[PanelContainer] = []
var _academy_brew_button: Button
var _academy_cancel_button: Button
var _academy_step_index := 0
var _academy_mode_title := "AKADEMI KOPI"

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
var _order_icon_signature := ""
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
	if is_instance_valid(_patience_bar):
		_patience_bar.ratio = GameManager.order_patience if not GameManager.current_order.is_empty() else 1.0
		_patience_bar.queue_redraw()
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
	_update_seat_button()
	_update_academy_proximity()
	_update_recipe_modal_visibility()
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

	# 1. Top Bar with Separate Pill Badges for Lv.1, Hari 1, and Rp 150.000
	var header := _panel(_safe_area, 0.012, 0.015, 0.988, 0.115)
	var header_margin := _margin(header, 14, 4, 14, 4)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header_margin.add_child(header_row)

	var brand_column := VBoxContainer.new()
	brand_column.add_theme_constant_override("separation", 0)
	brand_column.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_child(brand_column)
	_business_label = _label(GameManager.business_name, 17, ACCENT)
	brand_column.add_child(_business_label)
	var sub_brand := HBoxContainer.new()
	sub_brand.add_theme_constant_override("separation", 8)
	brand_column.add_child(sub_brand)
	_player_label = _label(GameManager.display_name, 11, TEXT_MUTED)
	sub_brand.add_child(_player_label)
	_time_weather_label = _label("", 11, TEXT_PRIMARY)
	sub_brand.add_child(_time_weather_label)

	_add_separator(header_row, true)
	_shop_button = _button("TUTUP TOKO", _on_toggle_open, false)
	_shop_button.custom_minimum_size = Vector2(118, 42)
	_shop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_shop_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_shop_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	# Hidden legacy summary label kept synced for compatibility + Crisp Separate Pill Badges!
	_header_label = _label("", 12, TEXT_PRIMARY)
	_header_label.visible = false
	header_row.add_child(_header_label)

	_level_pill_label = _make_pill_badge(header_row, "Lv.1", "")
	_day_pill_label = _make_pill_badge(header_row, "Hari 1", "")
	_cash_pill_label = _make_pill_badge(header_row, "Rp 150.000", ICON_PATHS["coin"])

	_settings_button = _button("⚙", _toggle_settings, false)
	_settings_button.custom_minimum_size = Vector2(46, 42)
	_settings_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_button.add_theme_font_size_override("font_size", 16)
	header_row.add_child(_settings_button)

	# 2. Enlarged PESANAN AKTIF Card (~400px width, Visual Ingredient Icons & Gradient Patience Bar)
	_order_panel = _panel(_safe_area, 0.012, 0.132, 0.272, 0.445)
	_order_panel.custom_minimum_size.x = 400
	var order_content := _margin(_order_panel, 14, 10, 14, 10)
	var order_column := VBoxContainer.new()
	order_column.add_theme_constant_override("separation", 6)
	order_content.add_child(order_column)

	var order_header := HBoxContainer.new()
	order_header.add_child(_label("PESANAN AKTIF", 12, ACCENT))
	var order_header_spacer := Control.new()
	order_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_header.add_child(order_header_spacer)
	_queue_toggle = _button("ANTREAN (0) ▾", _toggle_queue, false)
	_queue_toggle.custom_minimum_size = Vector2(114, 30)
	_queue_toggle.add_theme_font_size_override("font_size", 11)
	_queue_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	order_header.add_child(_queue_toggle)
	order_column.add_child(order_header)

	_order_name = _label("Menunggu pelanggan", 18, TEXT_PRIMARY)
	order_column.add_child(_order_name)
	_order_detail = _label("Pelanggan berikutnya.", 12, TEXT_MUTED)
	_order_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_column.add_child(_order_detail)
	_order_price_label = _label("", 14, ACCENT)
	order_column.add_child(_order_price_label)

	_order_icons_row = HBoxContainer.new()
	_order_icons_row.add_theme_constant_override("separation", 8)
	order_column.add_child(_order_icons_row)

	_patience_bar = PatienceGradientBar.new()
	_patience_bar.name = "CustomerPatienceBar"
	_patience_bar.custom_minimum_size = Vector2(0, 12)
	order_column.add_child(_patience_bar)

	var queue_scroll := ScrollContainer.new()
	queue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	queue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	queue_scroll.visible = _queue_expanded
	order_column.add_child(queue_scroll)
	_queue_list = VBoxContainer.new()
	_queue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_list.add_theme_constant_override("separation", 4)
	queue_scroll.add_child(_queue_list)

	# 3. Enlarged Bottom-Right DUDUK & PICKUP Buttons (220px x 64px with icons & Soft Gold border)
	_sit_button = _button("DUDUK", _on_sit_button_pressed, false)
	_sit_button.anchor_left = 0.835
	_sit_button.anchor_top = 0.805
	_sit_button.anchor_right = 0.988
	_sit_button.anchor_bottom = 0.885
	_sit_button.custom_minimum_size = Vector2(220, 64)
	_sit_button.add_theme_font_size_override("font_size", 16)
	_apply_button_icon(_sit_button, ICON_PATHS["chair"], Vector2(28, 28))
	_sit_button.visible = false
	_safe_area.add_child(_sit_button)

	_pickup_toggle = _button("PICKUP · 0  ▾", _toggle_pickup, false)
	_pickup_toggle.anchor_left = 0.835
	_pickup_toggle.anchor_top = 0.898
	_pickup_toggle.anchor_right = 0.988
	_pickup_toggle.anchor_bottom = 0.978
	_pickup_toggle.custom_minimum_size = Vector2(220, 64)
	_pickup_toggle.add_theme_font_size_override("font_size", 16)
	_apply_button_icon(_pickup_toggle, ICON_PATHS["pickup"], Vector2(28, 28))
	_safe_area.add_child(_pickup_toggle)

	_pickup_panel = _panel(_safe_area, 0.66, 0.64, 0.988, 0.88)
	_pickup_panel.visible = false
	var pickup_content := _margin(_pickup_panel, 10, 6, 10, 6)
	var pickup_column := VBoxContainer.new()
	pickup_column.add_theme_constant_override("separation", 4)
	pickup_content.add_child(pickup_column)
	var pickup_header := HBoxContainer.new()
	pickup_header.add_child(_label("PESANAN PICKUP", 11, ACCENT))
	var pickup_spacer := Control.new()
	pickup_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pickup_header.add_child(pickup_spacer)
	var close_pickup_button := _button("×", _toggle_pickup, false)
	close_pickup_button.custom_minimum_size = Vector2(28, 24)
	close_pickup_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pickup_header.add_child(close_pickup_button)
	pickup_column.add_child(pickup_header)
	_pickup_list = VBoxContainer.new()
	_pickup_list.add_theme_constant_override("separation", 3)
	pickup_column.add_child(_pickup_list)

	# 4. Bottom-Left HP Shortcut
	_phone_button = _button("▯\nHP", _toggle_phone, false)
	_phone_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_phone_button.offset_left = 18
	_phone_button.offset_top = -76
	_phone_button.offset_right = 80
	_phone_button.offset_bottom = -12
	_phone_button.custom_minimum_size = Vector2(56, 64)
	_phone_button.add_theme_font_size_override("font_size", 14)
	_safe_area.add_child(_phone_button)

	# 5. Phase 1 Step 1.3: Large Center-Right Recipe Pop-up Modal (with 64x64px Visual Ingredient Icons!)
	_build_large_recipe_modal()

	# 6. Station Action Card with 72px Gold-Bordered Primary Button & Quick Zone Selector
	_station_panel = _panel(_safe_area, 0.72, 0.38, 0.988, 0.68)
	var station_content := _margin(_station_panel, 14, 10, 14, 10)
	var station_column := VBoxContainer.new()
	station_column.add_theme_constant_override("separation", 6)
	station_content.add_child(station_column)

	var station_header := HBoxContainer.new()
	_station_label = _label("TUJUAN - KASIR", 14, ACCENT)
	station_header.add_child(_station_label)
	var station_spacer := Control.new()
	station_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_header.add_child(station_spacer)
	_auto_direction_button = _button("AUTO ARAH", _toggle_auto_direction, false)
	_auto_direction_button.custom_minimum_size = Vector2(108, 36)
	_auto_direction_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_auto_direction_button.add_theme_font_size_override("font_size", 11)
	station_header.add_child(_auto_direction_button)
	_utility_button = _button("⋯", _toggle_utility, false)
	_utility_button.custom_minimum_size = Vector2(40, 36)
	_utility_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	station_header.add_child(_utility_button)
	station_column.add_child(station_header)

	_station_body = VBoxContainer.new()
	_station_body.add_theme_constant_override("separation", 6)
	station_column.add_child(_station_body)

	_station_detail = _label("", 12, TEXT_PRIMARY)
	_station_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_body.add_child(_station_detail)

	# Quick Zone Navigation Strip (Patio, Taman, Bar Mandiri, Gerbang, Parkir)
	_quick_zone_row = HBoxContainer.new()
	_quick_zone_row.add_theme_constant_override("separation", 4)
	_station_body.add_child(_quick_zone_row)
	for qz in [
		["", "STASIUN"],
		["self_service", "BAR MANDIRI"],
		["patio", "PATIO"],
		["garden", "TAMAN"],
		["main_gate", "GERBANG"],
		["parking", "PARKIR"],
	]:
		var qz_id: String = qz[0]
		var qz_btn := _button(qz[1], Callable(self, "_select_quick_zone").bind(qz_id), false)
		qz_btn.custom_minimum_size = Vector2(0, 28)
		qz_btn.add_theme_font_size_override("font_size", 9)
		_quick_zone_row.add_child(qz_btn)

	_primary_button = _button("JALAN KE KASIR", _on_primary_action, true)
	_primary_button.custom_minimum_size.y = 72
	_primary_button.add_theme_font_size_override("font_size", 18)
	_station_body.add_child(_primary_button)

	_academy_hud_button = _button("RACIK 5 TAHAP • AKADEMI / MANDIRI", _open_academy_modal, true)
	_academy_hud_button.custom_minimum_size.y = 46
	_academy_hud_button.add_theme_font_size_override("font_size", 13)
	_academy_hud_button.visible = false
	_station_body.add_child(_academy_hud_button)

	# Choice Selector Card (docked cleanly below Recipe Modal / Station Panel during active step choice)
	_choice_card = _panel(_safe_area, 0.525, 0.695, 0.988, 0.79)
	_choice_card.name = "RecipeChoiceCard"
	_choice_card.visible = false
	var choice_content := _margin(_choice_card, 12, 7, 12, 7)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 8)
	choice_content.add_child(_choice_row)
	_choice_label = _label("", 12, ACCENT)
	_choice_label.custom_minimum_size.x = 92
	_choice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choice_row.add_child(_choice_label)
	_choice_options = HBoxContainer.new()
	_choice_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_options.add_theme_constant_override("separation", 6)
	_choice_row.add_child(_choice_options)

	# 7. Phase 2 Step 2.3: Interactive 5-Step Coffee Brewing Modal (AKADEMI KOPI / SELF-SERVICE)
	_build_academy_five_step_modal()

	# 8. Bottom-Center Feedback Toast Bar
	var feedback_panel := _panel(_safe_area, 0.30, 0.885, 0.69, 0.972)
	feedback_panel.name = "FeedbackPanel"
	var feedback_margin := _margin(feedback_panel, 12, 6, 12, 6)
	_feedback_label = _label("", 13, TEXT_PRIMARY)
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_margin.add_child(_feedback_label)

	_build_phone_overlay()
	_build_settings_overlay()
	_scale_font_overrides(_safe_area)
	_font_scale_applied = true


func _scale_font_overrides(parent: Node) -> void:
	for child in parent.get_children():
		if child is Control:
			var control := child as Control
			if control.has_theme_font_size_override("font_size"):
				var font_size := control.get_theme_font_size("font_size")
				control.add_theme_font_size_override("font_size", roundi(float(font_size) * UI_FONT_SCALE))
		_scale_font_overrides(child)


func _make_pill_badge(parent: HBoxContainer, initial_text: String, icon_path: String) -> Label:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(0, 42)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := _panel_style(Color(0.062, 0.118, 0.092, 0.94), PANEL_BORDER, 20, 1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(row)
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tex_rect := TextureRect.new()
		tex_rect.texture = load(icon_path) as Texture2D
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(22, 22)
		row.add_child(tex_rect)
	var lbl := _label(initial_text, 14, TEXT_PRIMARY)
	row.add_child(lbl)
	parent.add_child(pill)
	return lbl


func _build_large_recipe_modal() -> void:
	_recipe_modal_panel = _panel(_safe_area, 0.525, 0.38, 0.712, 0.68)
	_recipe_modal_panel.name = "LargeRecipeModal"
	_recipe_modal_panel.visible = false
	var margin := _margin(_recipe_modal_panel, 12, 10, 12, 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	_recipe_modal_title = _label("Resep Aktif", 15, ACCENT)
	_recipe_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_recipe_modal_title)
	_recipe_modal_icons = GridContainer.new()
	_recipe_modal_icons.columns = 3
	_recipe_modal_icons.add_theme_constant_override("h_separation", 8)
	_recipe_modal_icons.add_theme_constant_override("v_separation", 8)
	_recipe_modal_icons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_recipe_modal_icons)
	_recipe_modal_bullets = _label("", 11, TEXT_PRIMARY)
	_recipe_modal_bullets.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_recipe_modal_bullets)


func _build_academy_five_step_modal() -> void:
	_academy_modal = _panel(_safe_area, 0.48, 0.23, 0.985, 0.78)
	_academy_modal.name = "AcademyBrewingModal"
	_academy_modal.visible = false
	_academy_modal.add_theme_stylebox_override("panel", _panel_style(PANEL_SOLID, ACCENT, 16, 2))
	var margin := _margin(_academy_modal, 18, 14, 18, 14)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var top_row := HBoxContainer.new()
	_academy_title_label = _label("AKADEMI KOPI", 20, TEXT_PRIMARY)
	_academy_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_academy_title_label)
	var goal_lbl := _label("Tujuan: Selesaikan Pesanan", 12, ACCENT)
	top_row.add_child(goal_lbl)
	col.add_child(top_row)

	_add_separator(col, false)

	var sub_col := VBoxContainer.new()
	sub_col.add_theme_constant_override("separation", 2)
	var racik_hdr := _label("RACIK KOPI", 16, ACCENT)
	racik_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_col.add_child(racik_hdr)
	_academy_drink_label = _label("Kopi Gula Aren Signature", 14, TEXT_PRIMARY)
	_academy_drink_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_col.add_child(_academy_drink_label)
	col.add_child(sub_col)

	# 5 Step Visual Flow: 1. GILING -> 2. EKSTRAKSI -> 3. SUSU -> 4. PANAS -> 5. LATTE ART
	var steps_row := HBoxContainer.new()
	steps_row.alignment = BoxContainer.ALIGNMENT_CENTER
	steps_row.add_theme_constant_override("separation", 6)
	steps_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(steps_row)

	_academy_step_panels.clear()
	var step_defs := [
		["1", "GILING", ICON_PATHS["grinder"]],
		["2", "EKSTRAKSI", ICON_PATHS["espresso"]],
		["3", "SUSU", ICON_PATHS["pitcher"]],
		["4", "PANAS", ICON_PATHS["thermometer"]],
		["5", "LATTE ART", ICON_PATHS["latte_art"]],
	]
	for i in range(step_defs.size()):
		var step_col := VBoxContainer.new()
		step_col.alignment = BoxContainer.ALIGNMENT_CENTER
		step_col.add_theme_constant_override("separation", 4)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(96, 102)
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.09, 0.95), PANEL_BORDER, 12, 2))
		var card_m := _margin(card, 6, 4, 6, 6)
		var card_v := VBoxContainer.new()
		card_v.add_theme_constant_override("separation", 2)
		card_m.add_child(card_v)
		card_v.add_child(_label(step_defs[i][0], 12, ACCENT))
		var icon_rect := _icon_rect(step_defs[i][2], Vector2(64, 64))
		icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card_v.add_child(icon_rect)
		step_col.add_child(card)
		var cap := _label(step_defs[i][1], 12, TEXT_PRIMARY)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		step_col.add_child(cap)
		steps_row.add_child(step_col)
		_academy_step_panels.append(card)
		if i < step_defs.size() - 1:
			var arrow := _label("›", 22, ACCENT)
			steps_row.add_child(arrow)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	_academy_progress_label = _label("Progres: 0/5", 15, TEXT_PRIMARY)
	_academy_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(_academy_progress_label)

	_academy_cancel_button = _button("BATALKAN", _close_academy_modal, false)
	_academy_cancel_button.custom_minimum_size = Vector2(140, 56)
	_academy_cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	footer_row.add_child(_academy_cancel_button)

	_academy_brew_button = _button("MULAI MERACIK", _advance_academy_brew, true)
	_academy_brew_button.custom_minimum_size = Vector2(240, 56)
	_academy_brew_button.add_theme_font_size_override("font_size", 16)
	_academy_brew_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	footer_row.add_child(_academy_brew_button)
	col.add_child(footer_row)


func _open_academy_modal() -> void:
	_academy_step_index = 0
	var near_self := _is_near_station("self_service", 2.8)
	_academy_mode_title = "SELF-SERVICE BAR" if near_self else "AKADEMI KOPI"
	_academy_title_label.text = _academy_mode_title
	if not GameManager.current_order.is_empty():
		_academy_drink_label.text = "%s • %s" % [
			GameManager.current_order.get("customer_name", "Pelanggan"),
			GameManager.current_order.get("drink", "Kopi Gula Aren"),
		]
	else:
		_academy_drink_label.text = "Latihan Barista • Kopi Gula Aren"
	_refresh_academy_modal_steps()
	_academy_modal.visible = true


func _close_academy_modal() -> void:
	if is_instance_valid(_academy_modal):
		_academy_modal.visible = false


func _advance_academy_brew() -> void:
	if _academy_step_index < 5:
		_academy_step_index += 1
		_refresh_academy_modal_steps()
		var step_names := ["Giling biji kopi", "Ekstraksi espresso", "Steaming susu segar", "Kontrol suhu panas 60°C", "Tuang Latte Art"]
		_set_feedback("%s (%d/5): %s selesai." % [_academy_mode_title, _academy_step_index, step_names[_academy_step_index - 1]])
		if _academy_step_index >= 5:
			GameManager.complete_five_step_craft(_academy_mode_title)
			_academy_modal.visible = false


func _refresh_academy_modal_steps() -> void:
	_academy_progress_label.text = "Progres: %d/5" % _academy_step_index
	var step_verbs := ["MULAI MERACIK", "2. EKSTRAKSI SHOT", "3. TUANG SUSU", "4. PANASKAN 60°C", "5. BUAT LATTE ART", "SELESAI"]
	_academy_brew_button.text = step_verbs[mini(_academy_step_index, step_verbs.size() - 1)]
	for i in range(_academy_step_panels.size()):
		var done := i < _academy_step_index
		var current := i == _academy_step_index
		var bg := EMERALD if done else (Color(0.12, 0.24, 0.18, 0.98) if current else Color(0.05, 0.10, 0.08, 0.94))
		var border := ACCENT if (done or current) else Color(0.831, 0.686, 0.216, 0.45)
		_academy_step_panels[i].add_theme_stylebox_override("panel", _panel_style(bg, border, 12, 2 if (done or current) else 1))


func _update_academy_proximity() -> void:
	if not is_instance_valid(_barista) or not is_instance_valid(_academy_hud_button):
		return
	var in_academy_wing := _barista.global_position.x < -6.8 and _barista.global_position.z < 5.2
	var near_station := _is_near_station("academy", 2.8) or _is_near_station("self_service", 2.8)
	_academy_hud_button.visible = (in_academy_wing or near_station) and not _academy_modal.visible
	if _is_near_station("self_service", 2.8):
		_academy_hud_button.text = "RACIK MANDIRI (5 TAHAP)"
	else:
		_academy_hud_button.text = "AKADEMI KOPI (5 TAHAP)"


func _update_recipe_modal_visibility() -> void:
	if not is_instance_valid(_recipe_modal_panel):
		return
	if _academy_modal.visible or GameManager.current_order.is_empty():
		_recipe_modal_panel.visible = false
		return
	var near_any_bar: bool = (
		_is_near_station("cashier", 2.6)
		or _is_near_station("espresso", 2.6)
		or _is_near_station("milk", 2.6)
		or _is_near_station("syrup", 2.6)
		or _is_near_station("mixing", 2.6)
		or GameManager.stage in ["accepted", "brewing"]
	)
	_recipe_modal_panel.visible = near_any_bar


func _icon_rect(path: String, min_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	if ResourceLoader.exists(path):
		rect.texture = load(path) as Texture2D
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = min_size
	return rect


func _framed_icon_tile(path: String, icon_size: Vector2) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = icon_size + Vector2(8, 8)
	var st := _panel_style(Color(0.06, 0.12, 0.095, 0.95), Color(0.831, 0.686, 0.216, 0.65), 10, 1)
	st.content_margin_left = 4
	st.content_margin_right = 4
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", st)
	box.add_child(_icon_rect(path, icon_size))
	return box


func _apply_button_icon(button: Button, path: String, icon_size: Vector2) -> void:
	if not ResourceLoader.exists(path):
		return
	button.icon = load(path) as Texture2D
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", int(icon_size.x))
	button.add_theme_constant_override("h_separation", 10)


func _add_joystick() -> void:
	if not is_instance_valid(_barista) or _safe_area.has_node("MovementJoystick"):
		return
	var joystick := JOYSTICK_SCRIPT.new()
	joystick.name = "MovementJoystick"
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 18
	joystick.offset_top = -286
	joystick.offset_right = 214
	joystick.offset_bottom = -90
	joystick.input_changed.connect(_on_joystick_input_changed)
	joystick.sprint_changed.connect(_on_joystick_sprint_changed)
	_safe_area.add_child(joystick)
	_layout_ui()


func _layout_ui() -> void:
	if not is_instance_valid(_safe_area):
		return
	var screen_size := get_viewport().get_visible_rect().size
	_station_panel.anchor_top = 0.35 if screen_size.y < 440.0 else 0.38
	_station_panel.anchor_bottom = _station_panel.anchor_top + (0.31 if _utility_expanded else 0.16)
	if is_instance_valid(_recipe_modal_panel):
		_recipe_modal_panel.anchor_top = _station_panel.anchor_top
		_recipe_modal_panel.anchor_bottom = _station_panel.anchor_top + 0.31
	var joystick := _safe_area.get_node_or_null("MovementJoystick") as Control
	if is_instance_valid(joystick):
		# Outer radius 95px => diameter >= 190px (clamped 190..208px)
		var diameter := clampf(minf(screen_size.x, screen_size.y) * 0.38, 190.0, 208.0)
		joystick.offset_left = 18
		joystick.offset_top = -diameter - 84
		joystick.offset_right = diameter + 18
		joystick.offset_bottom = -84
		if screen_size.y < 440.0:
			joystick.offset_left = 12
			joystick.offset_right = diameter + 12
	_phone_button.offset_left = 18 if screen_size.y >= 440.0 else 12
	_phone_button.offset_right = _phone_button.offset_left + 62
	_phone_button.offset_top = -74
	_phone_button.offset_bottom = -10
	if screen_size.y < 440.0:
		_order_panel.anchor_bottom = 0.45
		_pickup_panel.anchor_top = 0.72
		_pickup_panel.anchor_bottom = 0.89
		_choice_card.anchor_top = 0.68
		_choice_card.anchor_bottom = 0.81
		feedback_panel_layout(0.30, 0.87, 0.69, 0.96)
	else:
		_pickup_panel.anchor_top = 0.76
		_pickup_panel.anchor_bottom = 0.89


func feedback_panel_layout(left: float, top: float, right: float, bottom: float) -> void:
	var panel := _safe_area.get_node_or_null("FeedbackPanel") as Control
	if not is_instance_valid(panel):
		return
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom


func _select_quick_zone(zone_id: String) -> void:
	_quick_zone_override = zone_id
	if not zone_id.is_empty() and is_instance_valid(_barista) and GameManager.ZONE_DESTINATIONS.has(zone_id):
		var target: Vector3 = GameManager.ZONE_DESTINATIONS[zone_id]
		_barista.call("set_move_target", target, 0.75)
		_set_feedback("Berjalan menuju %s." % GameManager.ZONE_LABELS.get(zone_id, zone_id))
	_update_action_state()


func _toggle_queue() -> void:
	_queue_expanded = not _queue_expanded
	_queue_list.get_parent().visible = _queue_expanded
	_queue_toggle.text = "ANTREAN (%d) %s" % [GameManager.queued_customers.size(), "▴" if _queue_expanded else "▾"]


func _toggle_utility() -> void:
	_utility_expanded = not _utility_expanded
	_station_body.visible = _utility_expanded
	_station_detail.visible = _utility_expanded
	_utility_button.text = "⋯" if _utility_expanded else "＋"
	var screen_size := get_viewport().get_visible_rect().size
	_station_panel.anchor_top = 0.35 if screen_size.y < 440.0 else 0.38
	_station_panel.anchor_bottom = _station_panel.anchor_top + (0.31 if _utility_expanded else 0.16)


func _toggle_pickup() -> void:
	_pickup_expanded = not _pickup_expanded
	_pickup_panel.visible = _pickup_expanded
	_pickup_toggle.text = "PICKUP · %d  %s" % [
		GameManager.pickup_orders.size(),
		"▴" if _pickup_expanded else "▾",
	]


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
	var minute: int = GameManager.world_time_minutes % 60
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
	_settings_frame = _panel(_settings_overlay, 0.35, 0.08, 0.65, 0.92)
	_settings_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(PANEL_SOLID, ACCENT, 16, 2)
	)
	var content_margin := _margin(_settings_frame, 16, 14, 16, 14)
	_settings_content = VBoxContainer.new()
	_settings_content.add_theme_constant_override("separation", 8)
	content_margin.add_child(_settings_content)


func _show_settings_menu() -> void:
	_clear_settings_content()
	var header := HBoxContainer.new()
	var heading := _label("PENGATURAN", 15, ACCENT)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close_button := _button("×", _close_settings, false)
	close_button.custom_minimum_size = Vector2(34, 32)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(close_button)
	_settings_content.add_child(header)
	_settings_content.add_child(_label("Menu kedai", 11, TEXT_MUTED))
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
	back_button.custom_minimum_size = Vector2(36, 32)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(back_button)
	header.add_child(_label(title, 14, ACCENT))
	_settings_content.add_child(header)
	var explanation := _label(description, 12, TEXT_PRIMARY)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_content.add_child(explanation)


func _show_help_page() -> void:
	_show_settings_page(
		"BANTUAN",
		"Terima pesanan di kasir, pilih setiap opsi racikan atau gunakan Akademi Kopi & Self-Service Bar (5 tahap). AUTO ARAH atau tombol zona cepat akan memandu barista ke seluruh 4 zona kompleks."
	)


func _show_control_settings() -> void:
	_show_settings_page("KONTROL", "Atur sensitivitas geser kamera over-the-shoulder.")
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
		"Terima kasih sudah memainkan Coffee Shop Simulator karya Ayub Tjan."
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

	_phone_frame = _panel(_phone_overlay, 0.28, 0.075, 0.72, 0.925)
	_phone_frame.add_theme_stylebox_override("panel", _panel_style(PANEL_SOLID, ACCENT, 24, 2))
	var phone_margin := _margin(_phone_frame, 14, 10, 14, 12)
	var phone_column := VBoxContainer.new()
	phone_column.add_theme_constant_override("separation", 8)
	phone_margin.add_child(phone_column)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 4)
	_phone_back_button = _button("‹", _show_phone_apps, false)
	_phone_back_button.custom_minimum_size = Vector2(32, 30)
	_phone_back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_phone_back_button.visible = false
	status_row.add_child(_phone_back_button)
	_phone_title = _label("Semua aplikasi", 15, TEXT_PRIMARY)
	_phone_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(_phone_title)
	_phone_time_label = _label("09:00", 11, TEXT_MUTED)
	_phone_time_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(_phone_time_label)
	var phone_signal := _label("● ▰", 9, ACCENT)
	phone_signal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(phone_signal)
	var close_phone_button := _button("×", _close_phone, false)
	close_phone_button.custom_minimum_size = Vector2(32, 30)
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
		_phone_frame.anchor_left = 0.35
		_phone_frame.anchor_top = 0.04
		_phone_frame.anchor_right = 0.65
		_phone_frame.anchor_bottom = 0.96
		_phone_frame.offset_left = 0
		_phone_frame.offset_top = 0
		_phone_frame.offset_right = 0
		_phone_frame.offset_bottom = 0
	if is_instance_valid(_settings_frame):
		_settings_frame.anchor_left = 0.35
		_settings_frame.anchor_right = 0.65


func _clear_phone_body() -> void:
	for child in _phone_body.get_children():
		_phone_body.remove_child(child)
		child.queue_free()


func _show_phone_apps() -> void:
	_phone_page = "apps"
	_layout_overlays()
	_phone_frame.add_theme_stylebox_override("panel", _panel_style(PANEL_SOLID, ACCENT, 24, 2))
	_phone_backdrop.color = Color(0.015, 0.025, 0.02, 0.78)
	_phone_back_button.visible = false
	_phone_title.text = "Semua aplikasi"
	_clear_phone_body()
	_phone_body.add_child(_label("RINGKASAN HARI INI", 10, ACCENT))
	var summary := PanelContainer.new()
	summary.custom_minimum_size.y = 68
	summary.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.18, 0.14), PANEL_BORDER, 12, 1))
	var summary_margin := _margin(summary, 10, 7, 10, 7)
	var summary_column := VBoxContainer.new()
	summary_column.add_theme_constant_override("separation", 2)
	summary_column.add_child(_label("%s  •  KEDAI AKTIF" % GameManager.business_name, 10, TEXT_MUTED))
	summary_column.add_child(_label("Rp %s     ★ %d" % [_format_money(GameManager.cash), GameManager.reputation], 16, TEXT_PRIMARY))
	summary_margin.add_child(summary_column)
	_phone_body.add_child(summary)
	_phone_body.add_child(_label("APLIKASI", 10, ACCENT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_phone_body.add_child(grid)
	_add_phone_app(grid, "Peta", "⌖", EMERALD, _show_full_map)
	_add_phone_app(grid, "Persediaan", "▦", Color(0.42, 0.33, 0.2), _open_stock_app)
	_add_phone_app(grid, "Kedai", "☕", Color(0.35, 0.25, 0.18), _open_shop_app)
	_add_phone_app(grid, "Antrean", "≡", Color(0.24, 0.34, 0.45), _open_queue_app)
	_add_phone_app(grid, "Ulasan", "★", Color(0.48, 0.34, 0.18), _open_reviews_app)
	_add_phone_app(grid, "Akademi", "🎓", Color(0.18, 0.38, 0.28), func(): _close_phone(); _open_academy_modal())
	_add_phone_app(grid, "Laporan", "▤", Color(0.25, 0.34, 0.32), _open_phone_report)
	var hint := _label("Pilih aplikasi untuk mengelola 4 zona kedai.", 10, TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_body.add_child(hint)


func _add_phone_app(grid: GridContainer, app_name: String, glyph: String, tile_color: Color, callback: Callable) -> void:
	var app_column := VBoxContainer.new()
	app_column.add_theme_constant_override("separation", 4)
	var icon := _button(glyph, callback, false)
	icon.custom_minimum_size = Vector2(64, 62)
	icon.add_theme_stylebox_override("normal", _panel_style(tile_color, PANEL_BORDER, 16, 1))
	icon.add_theme_stylebox_override("hover", _panel_style(tile_color.lightened(0.12), ACCENT, 16, 2))
	icon.add_theme_font_size_override("font_size", 21)
	app_column.add_child(icon)
	var caption := _label(app_name, 10, TEXT_PRIMARY)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app_column.add_child(caption)
	grid.add_child(app_column)


func _open_phone_report() -> void:
	_phone_page = "info"
	_phone_title.text = "Laporan kedai"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("CUP TERJUAL", 11, TEXT_MUTED))
	_phone_body.add_child(_label(str(GameManager.cups_sold), 24, ACCENT))
	_phone_body.add_child(_label("Level kedai  %d" % GameManager.business_level, 13, TEXT_PRIMARY))


func _show_full_map() -> void:
	_phone_page = "map"
	_layout_overlays()
	_phone_frame.add_theme_stylebox_override("panel", _panel_style(PANEL_SOLID, ACCENT, 14, 2))
	_phone_backdrop.color = Color(0.01, 0.02, 0.015, 0.96)
	_phone_back_button.visible = true
	_phone_title.text = "Peta Kompleks • 4 Zona Terpadu"
	_clear_phone_body()
	var map_layout := HBoxContainer.new()
	map_layout.add_theme_constant_override("separation", 12)
	map_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_body.add_child(map_layout)

	var destination_scroll := ScrollContainer.new()
	destination_scroll.custom_minimum_size.x = minf(210.0, maxf(110.0, get_viewport().get_visible_rect().size.x * 0.25))
	destination_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	destination_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	map_layout.add_child(destination_scroll)

	var destinations := VBoxContainer.new()
	destinations.add_theme_constant_override("separation", 5)
	destination_scroll.add_child(destinations)
	destinations.add_child(_label("4 ZONA KOMPLEKS", 10, ACCENT))
	for area_key in ["ground_floor", "mezzanine", "academy_zone", "patio", "garden", "main_gate", "main_road", "parking"]:
		destinations.add_child(
			_button(
				str(CafeMap.AREA_LABELS[area_key]),
				Callable(self, "_teleport_to_area").bind(area_key),
				false
			)
		)
	_add_separator(destinations, false)
	destinations.add_child(_label("TELEPORT STASIUN", 10, ACCENT))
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
	map_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.095, 0.075), PANEL_BORDER, 14, 1))
	map_layout.add_child(map_panel)
	var map_margin := _margin(map_panel, 10, 8, 10, 8)
	var map_content := VBoxContainer.new()
	map_content.add_theme_constant_override("separation", 6)
	map_margin.add_child(map_content)
	map_content.add_child(_label("PETA AREA • PILIH LANTAI / ZONA", 11, ACCENT))

	var floor_tabs := HBoxContainer.new()
	floor_tabs.add_theme_constant_override("separation", 6)
	map_content.add_child(floor_tabs)
	var floor_group := ButtonGroup.new()
	_map_floor_buttons.clear()
	for floor_info in [
		["ground_floor", "MAIN HALL & AKADEMI"],
		["mezzanine", "MEZZANINE LT.2"],
		["garden", "PATIO, TAMAN & LUAR"],
	]:
		var floor_id: String = floor_info[0]
		var floor_button := _button(
			floor_info[1],
			Callable(self, "_set_map_floor").bind(floor_id),
			floor_id == "ground_floor"
		)
		floor_button.toggle_mode = true
		floor_button.button_group = floor_group
		floor_button.custom_minimum_size = Vector2(130, 34)
		floor_button.add_theme_font_size_override("font_size", 10)
		floor_tabs.add_child(floor_button)
		_map_floor_buttons[floor_id] = floor_button

	map_content.add_child(_label("Sentuh penanda pada peta untuk berpindah langsung.", 10, TEXT_MUTED))
	_map_board = CafeMap.new()
	_map_board.expanded = true
	_map_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_board.custom_minimum_size = Vector2(220, 150)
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
	_phone_body.add_child(_label("Pelanggan memberi rating setelah menikmati kopi di 4 zona.", 12, TEXT_MUTED))


func _on_joystick_sprint_changed(pressed: bool) -> void:
	if is_instance_valid(_barista):
		_barista.call("set_sprint_input", pressed)


func _on_joystick_input_changed(value: Vector2) -> void:
	if value.length_squared() > 0.01:
		_quick_zone_override = ""
		if _auto_direction_enabled:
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
	var customer_name := str(customer.get("customer_name"))
	if customer_name.is_empty():
		customer_name = "Pelanggan"
	var order_summary := str(order.get("drink", "Menunggu pesanan"))
	_feedback_label.text = "ANTREAN • %s: %s" % [
		customer_name,
		order_summary,
	]


func _panel(parent: Control, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom
	panel.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, PANEL_BORDER, 14, 1))
	parent.add_child(panel)
	return panel


func _panel_style(color: Color, border: Color, radius: int, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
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
	var scaled_font_size := roundi(float(font_size) * UI_FONT_SCALE) if _font_scale_applied else font_size
	label.add_theme_font_size_override("font_size", scaled_font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	var normal_color := EMERALD if primary else Color(0.082, 0.149, 0.118, 0.94)
	var border_w := 2 if primary else 1
	button.add_theme_stylebox_override("normal", _panel_style(normal_color, PANEL_BORDER, 10, border_w))
	button.add_theme_stylebox_override("hover", _panel_style(normal_color.lightened(0.08), ACCENT, 10, 2))
	button.add_theme_stylebox_override("pressed", _panel_style(normal_color.darkened(0.12), ACCENT, 10, 2))
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.07, 0.11, 0.09, 0.86), Color(0.42, 0.45, 0.36, 0.55), 10, 1))
	button.add_theme_color_override("font_color", TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	var font_size := 14 if primary else 11
	if _font_scale_applied:
		font_size = roundi(float(font_size) * UI_FONT_SCALE)
	button.add_theme_font_size_override("font_size", font_size)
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
	if not _quick_zone_override.is_empty() and GameManager.ZONE_DESTINATIONS.has(_quick_zone_override):
		var ztarget: Vector3 = GameManager.ZONE_DESTINATIONS[_quick_zone_override]
		var zname: String = str(GameManager.ZONE_LABELS.get(_quick_zone_override, _quick_zone_override)).to_upper()
		var zdist := _barista.global_position.distance_to(ztarget) if is_instance_valid(_barista) else 0.0
		if zdist <= 1.25:
			_quick_zone_override = ""
		else:
			_station_label.text = "TUJUAN - %s" % zname
			_station_detail.text = "Berjalan ke area %s yang ditandai di peta - %.1f m" % [zname.to_lower(), zdist]
			_primary_button.text = "JALAN KE %s" % zname
			_primary_button.disabled = false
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
		_station_label.text = "TUJUAN - %s" % station_name.to_upper()
		_station_detail.text = "Berjalan ke stasiun yang ditandai di peta - %.1f m" % distance

	match GameManager.stage:
		"waiting":
			if not GameManager.shop_is_open:
				_primary_button.text = "TOKO TUTUP"
			elif GameManager.active_customer == null:
				_primary_button.text = "MENUNGGU PELANGGAN"
			else:
				_primary_button.text = "AMBIL PESANAN" if near else "JALAN KE KASIR"
		"accepted":
			_primary_button.text = "MULAI RACIKAN" if near else "JALAN KE MESIN ESPRESSO"
		"brewing":
			var steps: Array = GameManager.current_order.get("steps", [])
			var step_label := "LANGKAH RACIKAN"
			if GameManager.current_step < steps.size():
				step_label = str(steps[GameManager.current_step].get("label", step_label))
			_primary_button.text = "LANJUTKAN LANGKAH" if near else "JALAN KE %s" % station_name.to_upper()
			if near:
				_station_detail.text = "LANGKAH %d/%d • %s" % [
					GameManager.current_step + 1,
					steps.size(),
					step_label,
				]
		"ready":
			_primary_button.text = "PANGGIL PESANAN" if near else "JALAN KE MEJA PICKUP"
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
	if not _quick_zone_override.is_empty() and GameManager.ZONE_DESTINATIONS.has(_quick_zone_override):
		if is_instance_valid(_barista):
			var ztarget: Vector3 = GameManager.ZONE_DESTINATIONS[_quick_zone_override]
			_barista.call("set_move_target", ztarget, 0.75)
			_set_feedback("Berjalan menuju %s." % GameManager.ZONE_LABELS.get(_quick_zone_override, "area"))
		return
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
	_quick_zone_override = ""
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
		var customer: Node3D = GameManager.active_customer
		if (
			_is_near_station("cashier", AUTO_DIRECTION_STOP_DISTANCE)
			and customer.global_position.distance_to(GameManager.cashier_position) <= 0.95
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
	if is_instance_valid(_feedback_label):
		_feedback_label.text = message


func _refresh() -> void:
	if not is_instance_valid(_header_label):
		return
	_business_label.text = GameManager.business_name
	_player_label.text = GameManager.display_name
	_update_clock_labels()
	_shop_button.text = "TUTUP TOKO" if GameManager.shop_is_open else "BUKA TOKO"
	_header_label.text = "Lv.%d • Hari %d • Rp %s" % [
		GameManager.player_level,
		GameManager.day_count,
		_format_money(GameManager.cash),
	]
	if is_instance_valid(_level_pill_label):
		_level_pill_label.text = "Lv.%d" % GameManager.player_level
	if is_instance_valid(_day_pill_label):
		_day_pill_label.text = "Hari %d" % GameManager.day_count
	if is_instance_valid(_cash_pill_label):
		_cash_pill_label.text = "Rp %s" % _format_money(GameManager.cash)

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
		_order_price_label.text = ""
		_rebuild_order_visual_icons({})
	else:
		var order: Dictionary = GameManager.current_order
		_order_name.text = "%s • %s" % [
			order.get("customer_name", "Pelanggan"),
			order.get("drink", "Kopi"),
		]
		_order_detail.text = str(order.get("notes", ""))
		_order_price_label.text = "Rp %s" % _format_money(int(order.get("price", 0)))
		_rebuild_order_visual_icons(order)
		_refresh_large_recipe_modal(order)

	_configure_choice()
	_update_queue_list()
	_update_pickup_list()
	_update_action_state()
	_update_recipe_modal_visibility()


func _rebuild_order_visual_icons(order: Dictionary) -> void:
	if not is_instance_valid(_order_icons_row):
		return
	var sig := "%s_%s_%s_%s" % [
		order.get("drink", ""),
		str(order.get("syrup_pumps", 0)),
		str(order.get("milk_temp", 0)),
		str(order.get("ice_level", 0)),
	]
	if sig == _order_icon_signature:
		return
	_order_icon_signature = sig
	for child in _order_icons_row.get_children():
		child.queue_free()
	if order.is_empty():
		return
	_order_icons_row.add_child(_framed_icon_tile(ICON_PATHS["beans"], Vector2(38, 38)))
	if int(order.get("syrup_pumps", 0)) > 0:
		_order_icons_row.add_child(_framed_icon_tile(ICON_PATHS["syrup"], Vector2(38, 38)))
	if int(order.get("milk_temp", 0)) > 0:
		_order_icons_row.add_child(_framed_icon_tile(ICON_PATHS["milk"], Vector2(38, 38)))
	if int(order.get("sugar_level", 0)) > 0:
		_order_icons_row.add_child(_framed_icon_tile(ICON_PATHS["sugar"], Vector2(38, 38)))
	if int(order.get("ice_level", 0)) > 0:
		_order_icons_row.add_child(_framed_icon_tile(ICON_PATHS["ice"], Vector2(38, 38)))


func _refresh_large_recipe_modal(order: Dictionary) -> void:
	if not is_instance_valid(_recipe_modal_panel) or order.is_empty():
		return
	_recipe_modal_title.text = "%s • %s" % [
		order.get("customer_name", "Pelanggan"),
		order.get("drink", "Kopi"),
	]
	for child in _recipe_modal_icons.get_children():
		child.queue_free()
	# 64x64px ingredient icons inside crisp Gold-bordered frames!
	_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["beans"], Vector2(64, 64)))
	if int(order.get("syrup_pumps", 0)) > 0:
		_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["syrup"], Vector2(64, 64)))
	if int(order.get("milk_temp", 0)) > 0:
		_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["milk"], Vector2(64, 64)))
	_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["sugar"], Vector2(64, 64)))
	if int(order.get("ice_level", 0)) > 0:
		_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["ice"], Vector2(64, 64)))
	else:
		_recipe_modal_icons.add_child(_framed_icon_tile(ICON_PATHS["espresso"], Vector2(64, 64)))

	var lines: PackedStringArray = [
		"• %s, %d shot" % [order.get("coffee_bean", "House Blend"), int(order.get("shots", 1))],
	]
	if int(order.get("syrup_pumps", 0)) > 0 or int(order.get("milk_temp", 0)) > 0:
		lines.append("• %d pump sirup, %s %d°C" % [
			int(order.get("syrup_pumps", 0)),
			str(order.get("milk_type", "Full cream")),
			int(order.get("milk_temp", 60)),
		])
	lines.append("• Gula %d, Es %d • %s" % [
		int(order.get("sugar_level", 0)),
		int(order.get("ice_level", 0)),
		"Dine-in" if order.get("serving", "dine_in") == "dine_in" else "Take-away",
	])
	_recipe_modal_bullets.text = "\n".join(lines)


func _update_queue_list() -> void:
	if not is_instance_valid(_queue_list):
		return
	var signature_parts: PackedStringArray = []
	for customer in GameManager.queued_customers:
		if is_instance_valid(customer):
			var order: Dictionary = customer.get("order")
			var customer_name := str(customer.get("customer_name"))
			if customer_name.is_empty():
				customer_name = "Pelanggan"
			signature_parts.append("%d:%s:%s" % [
				customer.get_instance_id(),
				customer_name,
				order.get("drink", "Menunggu pesanan"),
			])
	var signature := "|".join(signature_parts)
	if signature == _queue_signature and _queue_list.get_child_count() > 0:
		return
	_queue_signature = signature
	for child in _queue_list.get_children():
		child.queue_free()
	if GameManager.queued_customers.is_empty():
		_queue_list.add_child(_label("Belum ada pesanan lain.", 11, TEXT_MUTED))
		return
	for customer in GameManager.queued_customers:
		if not is_instance_valid(customer):
			continue
		var order: Dictionary = customer.get("order")
		var customer_name := str(customer.get("customer_name"))
		if customer_name.is_empty():
			customer_name = "Pelanggan"
		var task_button := _button(
			"%s • %s" % [
				customer_name,
				order.get("drink", "Menunggu pesanan"),
			],
			Callable(self, "_show_queued_task").bind(customer),
			false
		)
		task_button.custom_minimum_size.y = 46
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
		option_button.custom_minimum_size = Vector2(0, 38)
		option_button.add_theme_font_size_override("font_size", 11)
		_choice_options.add_child(option_button)


func _select_choice(index: int) -> void:
	_selected_choice_index = index
	for option_index in range(_choice_options.get_child_count()):
		var option_button := _choice_options.get_child(option_index) as Button
		var selected := option_index == _selected_choice_index
		var fill := EMERALD if selected else Color(0.082, 0.149, 0.118, 0.94)
		option_button.add_theme_stylebox_override(
			"normal",
			_panel_style(fill, ACCENT if selected else PANEL_BORDER, 10, 2 if selected else 1)
		)
		option_button.add_theme_stylebox_override("hover", _panel_style(fill.lightened(0.10), ACCENT, 10, 2))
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
		var empty_label := _label("Belum ada minuman siap.", 12, TEXT_MUTED)
		_pickup_list.add_child(empty_label)
		return
	var visible_count := mini(GameManager.pickup_orders.size(), 2)
	for index in range(visible_count):
		var pickup: Dictionary = GameManager.pickup_orders[index]
		var order: Dictionary = pickup.get("order", {})
		var customer_name := str(order.get("customer_name", "Pelanggan"))
		var remaining := float(pickup.get("remaining", 0.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var status_text := "%s • %s" % [customer_name, _format_time(remaining)]
		if not bool(pickup.get("started", false)):
			status_text = "%s • menuju pickup" % customer_name
		var status := _label(status_text, 12, TEXT_PRIMARY)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
		if bool(pickup.get("started", false)) and not bool(pickup.get("recall_used", false)) and float(pickup.get("elapsed", 0.0)) >= 3.0:
			var pickup_index := index
			var recall_button := _button("PANGGIL", func(): GameManager.recall_pickup(pickup_index), false)
			recall_button.custom_minimum_size = Vector2(74, 28)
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
