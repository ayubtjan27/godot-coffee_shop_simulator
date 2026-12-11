extends CanvasLayer

const JOYSTICK_SCRIPT = preload("res://modules/coffee_shop/scripts/virtual_joystick.gd")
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
	"beans": "res://modules/coffee_shop/assets/textures/ui_icons/beans.png",
	"syrup": "res://modules/coffee_shop/assets/textures/ui_icons/syrup.png",
	"milk": "res://modules/coffee_shop/assets/textures/ui_icons/milk.png",
	"sugar": "res://modules/coffee_shop/assets/textures/ui_icons/sugar.png",
	"ice": "res://modules/coffee_shop/assets/textures/ui_icons/ice.png",
	"grinder": "res://modules/coffee_shop/assets/textures/ui_icons/grinder.png",
	"espresso": "res://modules/coffee_shop/assets/textures/ui_icons/espresso.png",
	"pitcher": "res://modules/coffee_shop/assets/textures/ui_icons/pitcher.png",
	"thermometer": "res://modules/coffee_shop/assets/textures/ui_icons/thermometer.png",
	"latte_art": "res://modules/coffee_shop/assets/textures/ui_icons/latte_art.png",
	"chair": "res://modules/coffee_shop/assets/textures/ui_icons/chair.png",
	"pickup": "res://modules/coffee_shop/assets/textures/ui_icons/pickup.png",
	"coin": "res://modules/coffee_shop/assets/textures/ui_icons/coin.png",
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
	signal pinch_zoom_requested(pinch_delta: float)

	var _pointer_index := -1
	var _touches: Dictionary = {}
	var _last_pinch_distance := 0.0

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

	func _current_pinch_distance() -> float:
		var keys := _touches.keys()
		if keys.size() < 2:
			return 0.0
		var p0: Vector2 = _touches[keys[0]]
		var p1: Vector2 = _touches[keys[1]]
		return p0.distance_to(p1)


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
var _time_phase_label := "Pagi Hari"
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

# Large Center-Right Recipe Pop-up Modal with 64x64px Icons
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
var _settings_active_page := ""
var _settings_nav_busy := false
var _pending_camera_draft: Dictionary = {}
var _return_cashier_button: Button
var _queue_detail_modal: PanelContainer
var _queue_detail_title: Label
var _queue_detail_body: Label
var _queue_brew_next_button: Button
var _queue_return_cashier_button: Button
var _selected_queue_customer: Node3D
var _take_another_button: Button
var _mission_quick_button: Button
var _manager_talk_button: Button
var _pickup_callout_banner: PanelContainer
var _pickup_callout_label: Label
var _pickup_callout_timer := 0.0
var _top_clock_big_label: Label
var _top_reputation_stars_label: Label
var _top_energy_label: Label
var _top_energy_bar: PatienceGradientBar
var _top_vip_badge_label: Label
var _top_mission_progress_bar: PatienceGradientBar
var _top_qris_label: Label
var _station_auto_hidden := false
var _world_context_popup: PanelContainer
var _world_context_title: Label
var _world_context_buttons: HBoxContainer
var _world_popup_signature := ""
var _bottom_right_dock: HBoxContainer
var _dock_day_button: Button
var _dock_ledger_badge_label: Label
var _phone_badge_label: Label
var _phone_nav_bar: HBoxContainer
var _customer_chat_button: Button
var _queue_preview_customer: Node3D
var _queue_inline_actions: HBoxContainer
var _queue_inline_brew_button: Button
var _recipe_strip_row: HBoxContainer
var _dialogue_overlay: Control
var _dialogue_portrait_box: PanelContainer
var _dialogue_portrait_name: Label
var _dialogue_portrait_avatar: PanelContainer
var _dialogue_panel: PanelContainer
var _dialogue_speaker_label: Label
var _dialogue_text_label: Label
var _dialogue_choices_box: HBoxContainer
var _dialogue_active_customer: Node3D
var _dialogue_current_data: Dictionary = {}
var _dialogue_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_build_ui()
	get_viewport().size_changed.connect(_layout_ui)
	GameManager.state_changed.connect(_refresh)
	GameManager.order_changed.connect(_refresh)
	GameManager.feedback_changed.connect(_set_feedback)
	if GameManager.has_signal("missions_changed"):
		GameManager.missions_changed.connect(_refresh)
	if GameManager.has_signal("pickup_called"):
		GameManager.pickup_called.connect(_on_hud_pickup_called)
	if GameManager.has_signal("station_mechanic_triggered"):
		GameManager.station_mechanic_triggered.connect(_on_station_mechanic_triggered)
	_refresh()
	_layout_ui()


func _process(delta: float) -> void:
	if is_instance_valid(_patience_bar):
		_patience_bar.ratio = GameManager.order_patience if not GameManager.current_order.is_empty() else 1.0
		_patience_bar.queue_redraw()
	if _pickup_callout_timer > 0.0:
		_pickup_callout_timer = maxf(0.0, _pickup_callout_timer - delta)
		if _pickup_callout_timer <= 0.0 and is_instance_valid(_pickup_callout_banner):
			_pickup_callout_banner.visible = false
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
	_update_manager_button()
	_update_customer_chat_button()
	_update_academy_proximity()
	_update_recipe_modal_visibility()
	_update_world_station_popup()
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
	if is_instance_valid(_queue_detail_modal) and _queue_detail_modal.visible and not _queue_detail_modal.get_global_rect().has_point(tap_position):
		_queue_detail_modal.visible = false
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
	_camera_touch_area.pinch_zoom_requested.connect(_on_camera_pinch_zoom_requested)
	_safe_area.add_child(_camera_touch_area)

	# 1. Enhanced Top Navbar (Clock + Day/Weather, Shop Title + VIP Badge, Reputasi Stars, Energi Bar, Gold Level Box + Mission Progress, Green Cash + QRIS POS, Shop Toggle & Settings)
	var header := _panel(_safe_area, 0.008, 0.010, 0.992, 0.116)
	header.name = "TopNavBar"
	header.add_theme_stylebox_override("panel", _panel_style(Color(0.048, 0.092, 0.072, 0.92), PANEL_BORDER, 16, 1))
	var header_margin := _margin(header, 12, 4, 12, 4)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header_margin.add_child(header_row)

	var clock_column := VBoxContainer.new()
	clock_column.alignment = BoxContainer.ALIGNMENT_CENTER
	clock_column.add_theme_constant_override("separation", 0)
	header_row.add_child(clock_column)
	_top_clock_big_label = _label("09.00", 20, Color.WHITE)
	clock_column.add_child(_top_clock_big_label)
	_time_weather_label = _label("HARI 1 • PAGI HARI", 9, TEXT_MUTED)
	clock_column.add_child(_time_weather_label)

	_add_separator(header_row, true)

	var brand_column := VBoxContainer.new()
	brand_column.add_theme_constant_override("separation", 1)
	brand_column.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_child(brand_column)
	var title_badge_row := HBoxContainer.new()
	title_badge_row.add_theme_constant_override("separation", 6)
	brand_column.add_child(title_badge_row)
	_business_label = _label(GameManager.business_name, 17, ACCENT)
	title_badge_row.add_child(_business_label)
	var vip_pill := PanelContainer.new()
	vip_pill.name = "SupporterBadge"
	var vip_style := _panel_style(Color(0.32, 0.22, 0.04, 0.96), Color(0.98, 0.80, 0.24, 1.0), 10, 1)
	vip_style.content_margin_left = 7
	vip_style.content_margin_right = 7
	vip_style.content_margin_top = 1
	vip_style.content_margin_bottom = 1
	vip_pill.add_theme_stylebox_override("panel", vip_style)
	_top_vip_badge_label = _label("👑 VIP SUPPORTER", 8, Color(1.0, 0.88, 0.36))
	vip_pill.add_child(_top_vip_badge_label)
	title_badge_row.add_child(vip_pill)

	var sub_brand := HBoxContainer.new()
	sub_brand.add_theme_constant_override("separation", 8)
	brand_column.add_child(sub_brand)
	_player_label = _label(GameManager.display_name, 9, TEXT_MUTED)
	sub_brand.add_child(_player_label)
	_day_pill_label = _label("Hari 1", 9, ACCENT)
	sub_brand.add_child(_day_pill_label)

	var rep_col := VBoxContainer.new()
	rep_col.alignment = BoxContainer.ALIGNMENT_CENTER
	rep_col.add_theme_constant_override("separation", 1)
	header_row.add_child(rep_col)
	rep_col.add_child(_label("REPUTASI KEDAI", 8, TEXT_MUTED))
	_top_reputation_stars_label = _label("★★★★★", 12, Color(1.0, 0.82, 0.22))
	rep_col.add_child(_top_reputation_stars_label)

	var energy_col := VBoxContainer.new()
	energy_col.alignment = BoxContainer.ALIGNMENT_CENTER
	energy_col.custom_minimum_size.x = 82
	energy_col.add_theme_constant_override("separation", 2)
	header_row.add_child(energy_col)
	_top_energy_label = _label("ENERGI 100%", 8, TEXT_PRIMARY)
	energy_col.add_child(_top_energy_label)
	_top_energy_bar = PatienceGradientBar.new()
	_top_energy_bar.custom_minimum_size = Vector2(78, 8)
	energy_col.add_child(_top_energy_bar)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	_header_label = _label("", 11, TEXT_PRIMARY)
	_header_label.visible = false
	header_row.add_child(_header_label)

	var level_card := PanelContainer.new()
	level_card.name = "TopLevelMissionBox"
	var lvl_card_style := _panel_style(Color(0.06, 0.11, 0.088, 0.94), PANEL_BORDER, 12, 1)
	lvl_card_style.content_margin_left = 6
	lvl_card_style.content_margin_right = 8
	lvl_card_style.content_margin_top = 3
	lvl_card_style.content_margin_bottom = 3
	level_card.add_theme_stylebox_override("panel", lvl_card_style)
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 6)
	level_card.add_child(level_row)

	var gold_sq := PanelContainer.new()
	gold_sq.custom_minimum_size = Vector2(32, 34)
	gold_sq.add_theme_stylebox_override("panel", _panel_style(Color(0.88, 0.68, 0.18, 1.0), Color(1.0, 0.88, 0.42), 8, 1))
	_level_pill_label = _label("1", 14, Color(0.10, 0.08, 0.03))
	_level_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_pill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold_sq.add_child(_level_pill_label)
	level_row.add_child(gold_sq)

	var level_info_col := VBoxContainer.new()
	level_info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	level_info_col.add_theme_constant_override("separation", 1)
	level_row.add_child(level_info_col)
	_mission_quick_button = _button("LEVEL KEDAI • 0/5 MISI", _open_missions_from_hud, false)
	_mission_quick_button.custom_minimum_size = Vector2(118, 22)
	_mission_quick_button.add_theme_font_size_override("font_size", 8)
	level_info_col.add_child(_mission_quick_button)
	_top_mission_progress_bar = PatienceGradientBar.new()
	_top_mission_progress_bar.custom_minimum_size = Vector2(118, 6)
	level_info_col.add_child(_top_mission_progress_bar)
	header_row.add_child(level_card)

	var cash_col := VBoxContainer.new()
	cash_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cash_col.add_theme_constant_override("separation", 0)
	header_row.add_child(cash_col)
	_cash_pill_label = _label("Rp 150.000", 16, Color(0.32, 0.94, 0.44))
	_cash_pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cash_col.add_child(_cash_pill_label)
	_top_qris_label = _label("QRIS POS • AKTIF", 8, TEXT_MUTED)
	_top_qris_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cash_col.add_child(_top_qris_label)

	_shop_button = _button("TUTUP", _on_toggle_open, false)
	_shop_button.custom_minimum_size = Vector2(72, 38)
	_shop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_shop_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shop_button.add_theme_font_size_override("font_size", 9)
	header_row.add_child(_shop_button)

	_settings_button = _button("⚙", _toggle_settings, false)
	_settings_button.custom_minimum_size = Vector2(42, 38)
	_settings_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_settings_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_button.add_theme_font_size_override("font_size", 15)
	header_row.add_child(_settings_button)

	# 2. Dynamic Expandable PESANAN AKTIF & ANTREAN Card (Left Top, expands dynamically when ANTREAN toggled ON)
	_order_panel = _panel(_safe_area, 0.010, 0.126, 0.272, 0.375)
	_order_panel.custom_minimum_size.x = 240
	var order_content := _margin(_order_panel, 12, 8, 12, 8)
	var order_column := VBoxContainer.new()
	order_column.add_theme_constant_override("separation", 4)
	order_content.add_child(order_column)

	var order_header := HBoxContainer.new()
	order_header.add_child(_label("PESANAN AKTIF", 10, ACCENT))
	var order_header_spacer := Control.new()
	order_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_header.add_child(order_header_spacer)
	_queue_toggle = _button("ANTREAN (0) ▾", _toggle_queue, false)
	_queue_toggle.custom_minimum_size = Vector2(108, 28)
	_queue_toggle.add_theme_font_size_override("font_size", 10)
	_queue_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	order_header.add_child(_queue_toggle)
	order_column.add_child(order_header)

	_order_name = _label("Menunggu pelanggan", 14, TEXT_PRIMARY)
	order_column.add_child(_order_name)
	_order_detail = _label("Pelanggan berikutnya.", 10, TEXT_MUTED)
	_order_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_column.add_child(_order_detail)
	_order_price_label = _label("", 11, ACCENT)
	order_column.add_child(_order_price_label)

	_order_icons_row = HBoxContainer.new()
	_order_icons_row.add_theme_constant_override("separation", 6)
	order_column.add_child(_order_icons_row)

	_queue_inline_actions = HBoxContainer.new()
	_queue_inline_actions.name = "QueuePreviewActions"
	_queue_inline_actions.add_theme_constant_override("separation", 6)
	_queue_inline_actions.visible = false
	_queue_inline_brew_button = _button("RACIK INI", _on_queue_brew_next_pressed, true)
	_queue_inline_brew_button.custom_minimum_size = Vector2(0, 30)
	_queue_inline_brew_button.add_theme_font_size_override("font_size", 9)
	_queue_inline_actions.add_child(_queue_inline_brew_button)
	var reset_preview_btn := _button("RESET", _clear_queue_preview, false)
	reset_preview_btn.custom_minimum_size = Vector2(62, 30)
	reset_preview_btn.add_theme_font_size_override("font_size", 9)
	_queue_inline_actions.add_child(reset_preview_btn)
	order_column.add_child(_queue_inline_actions)

	_patience_bar = PatienceGradientBar.new()
	_patience_bar.name = "CustomerPatienceBar"
	_patience_bar.custom_minimum_size = Vector2(0, 8)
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

	# 3. Contextual Action Buttons (DUDUK, KEPALA TOKO, NGOBROL PELANGGAN) & Bottom-Right 5-Button Iconic Quick Menu Dock
	_sit_button = _button("DUDUK", _on_sit_button_pressed, false)
	_sit_button.anchor_left = 0.845
	_sit_button.anchor_top = 0.780
	_sit_button.anchor_right = 0.988
	_sit_button.anchor_bottom = 0.852
	_sit_button.custom_minimum_size = Vector2(150, 48)
	_sit_button.add_theme_font_size_override("font_size", 12)
	_apply_button_icon(_sit_button, ICON_PATHS["chair"], Vector2(22, 22))
	_sit_button.visible = false
	_safe_area.add_child(_sit_button)

	_manager_talk_button = _button("KEPALA TOKO", _open_missions_from_hud, true)
	_manager_talk_button.anchor_left = 0.695
	_manager_talk_button.anchor_top = 0.780
	_manager_talk_button.anchor_right = 0.838
	_manager_talk_button.anchor_bottom = 0.852
	_manager_talk_button.custom_minimum_size = Vector2(150, 48)
	_manager_talk_button.add_theme_font_size_override("font_size", 11)
	_manager_talk_button.visible = false
	_safe_area.add_child(_manager_talk_button)

	_customer_chat_button = _button("💬 Ajak Bicara", _on_customer_chat_pressed, true)
	_customer_chat_button.name = "CustomerChatButton"
	_customer_chat_button.custom_minimum_size = Vector2(132, 38)
	_customer_chat_button.size = Vector2(136, 38)
	_customer_chat_button.add_theme_font_size_override("font_size", 11)
	_customer_chat_button.visible = false
	_safe_area.add_child(_customer_chat_button)

	_pickup_callout_banner = _panel(_safe_area, 0.280, 0.204, 0.688, 0.276)
	_pickup_callout_banner.name = "PickupCalloutBannerHUD"
	_pickup_callout_banner.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.20, 0.14, 0.96), ACCENT, 14, 2))
	_pickup_callout_banner.visible = false
	var callout_margin := _margin(_pickup_callout_banner, 12, 4, 12, 4)
	_pickup_callout_label = _label("", 11, ACCENT)
	_pickup_callout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_callout_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pickup_callout_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	callout_margin.add_child(_pickup_callout_label)

	_build_bottom_right_quick_dock()

	_pickup_panel = _panel(_safe_area, 0.640, 0.625, 0.988, 0.855)
	_pickup_panel.visible = false
	var pickup_content := _margin(_pickup_panel, 10, 6, 10, 6)
	var pickup_column := VBoxContainer.new()
	pickup_column.add_theme_constant_override("separation", 4)
	pickup_content.add_child(pickup_column)
	var pickup_header := HBoxContainer.new()
	pickup_header.add_child(_label("BUKU ORDER & MEJA PICK-UP", 10, ACCENT))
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

	# 4. Samsung-Style Smartphone HUD Shortcut (aligned precisely below the Joystick)
	_build_samsung_hud_shortcut()

	# 5. Compact Always-Visible Recipe Task Strip (above top-right station box)
	_build_large_recipe_modal()

	# 6. Top-Right Station Action Card (directly under Top Navbar / Compact Recipe Strip) + Floating 3D World Context Popup
	_station_panel = _panel(_safe_area, 0.696, 0.126, 0.990, 0.426)
	var station_content := _margin(_station_panel, 12, 8, 12, 8)
	var station_column := VBoxContainer.new()
	station_column.add_theme_constant_override("separation", 5)
	station_content.add_child(station_column)

	var station_header := HBoxContainer.new()
	_station_label = _label("TUJUAN - KASIR", 12, ACCENT)
	station_header.add_child(_station_label)
	var station_spacer := Control.new()
	station_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_header.add_child(station_spacer)
	_auto_direction_button = _button("AUTO ARAH", _toggle_auto_direction, false)
	_auto_direction_button.custom_minimum_size = Vector2(96, 32)
	_auto_direction_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_auto_direction_button.add_theme_font_size_override("font_size", 10)
	station_header.add_child(_auto_direction_button)
	_utility_button = _button("⋯", _toggle_utility, false)
	_utility_button.custom_minimum_size = Vector2(36, 32)
	_utility_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	station_header.add_child(_utility_button)
	station_column.add_child(station_header)

	_station_body = VBoxContainer.new()
	_station_body.add_theme_constant_override("separation", 5)
	station_column.add_child(_station_body)

	_station_detail = _label("", 10, TEXT_PRIMARY)
	_station_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_body.add_child(_station_detail)

	_quick_zone_row = HBoxContainer.new()
	_quick_zone_row.add_theme_constant_override("separation", 3)
	_station_body.add_child(_quick_zone_row)
	for qz in [
		["", "STASIUN"],
		["store_manager", "KEPALA TOKO"],
		["patio", "PATIO"],
		["garden", "TAMAN"],
		["main_gate", "GERBANG"],
		["parking", "PARKIR"],
	]:
		var qz_id: String = qz[0]
		var qz_btn := _button(qz[1], Callable(self, "_select_quick_zone").bind(qz_id), false)
		qz_btn.custom_minimum_size = Vector2(0, 26)
		qz_btn.add_theme_font_size_override("font_size", 8)
		_quick_zone_row.add_child(qz_btn)

	_primary_button = _button("JALAN KE KASIR", _on_primary_action, true)
	_primary_button.custom_minimum_size.y = 54
	_primary_button.add_theme_font_size_override("font_size", 14)
	_station_body.add_child(_primary_button)

	_take_another_button = _button("+ AMBIL ORDER LAGI", _on_take_another_order_pressed, false)
	_take_another_button.custom_minimum_size.y = 38
	_take_another_button.add_theme_font_size_override("font_size", 10)
	_take_another_button.visible = false
	_station_body.add_child(_take_another_button)

	_return_cashier_button = _button("KEMBALI KE MESIN KASIR", _on_return_to_cashier_pressed, false)
	_return_cashier_button.name = "ReturnToCashierButton"
	_return_cashier_button.custom_minimum_size.y = 38
	_return_cashier_button.add_theme_font_size_override("font_size", 10)
	_return_cashier_button.visible = false
	_station_body.add_child(_return_cashier_button)

	_academy_hud_button = _button("RACIK 5 TAHAP • AKADEMI / MANDIRI", _open_academy_modal, true)
	_academy_hud_button.custom_minimum_size.y = 42
	_academy_hud_button.add_theme_font_size_override("font_size", 11)
	_academy_hud_button.visible = false
	_station_body.add_child(_academy_hud_button)

	_choice_card = _panel(_safe_area, 0.696, 0.436, 0.990, 0.516)
	_choice_card.name = "RecipeChoiceCard"
	_choice_card.visible = false
	var choice_content := _margin(_choice_card, 10, 5, 10, 5)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 6)
	choice_content.add_child(_choice_row)
	_choice_label = _label("", 10, ACCENT)
	_choice_label.custom_minimum_size.x = 76
	_choice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choice_row.add_child(_choice_label)
	_choice_options = HBoxContainer.new()
	_choice_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_options.add_theme_constant_override("separation", 5)
	_choice_row.add_child(_choice_options)

	_build_world_station_popup()

	# 7. Interactive 5-Step Coffee Brewing Modal (AKADEMI KOPI / SELF-SERVICE)
	_build_academy_five_step_modal()

	# 8. Top-Left Information Feedback Box (immediately to the right of _order_panel, aligned under Top Navbar)
	var feedback_panel := _panel(_safe_area, 0.280, 0.126, 0.688, 0.198)
	feedback_panel.name = "FeedbackPanel"
	var feedback_margin := _margin(feedback_panel, 12, 5, 12, 5)
	_feedback_label = _label("", 11, TEXT_PRIMARY)
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_margin.add_child(_feedback_label)

	_build_phone_overlay()
	_build_settings_overlay()
	_build_queue_detail_modal()
	_build_customer_dialogue_ui()
	_dialogue_rng.randomize()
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


func _build_samsung_hud_shortcut() -> void:
	_phone_button = Button.new()
	_phone_button.name = "SamsungPhoneButton"
	_phone_button.text = ""
	_phone_button.focus_mode = Control.FOCUS_NONE
	_phone_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_phone_button.offset_left = 104
	_phone_button.offset_top = -78
	_phone_button.offset_right = 158
	_phone_button.offset_bottom = -8
	_phone_button.custom_minimum_size = Vector2(54, 70)
	_phone_button.add_theme_stylebox_override("normal", _panel_style(Color(0.06, 0.08, 0.09, 0.96), Color(0.86, 0.74, 0.30, 0.95), 11, 2))
	_phone_button.add_theme_stylebox_override("hover", _panel_style(Color(0.11, 0.16, 0.17, 0.98), ACCENT, 11, 2))
	_phone_button.add_theme_stylebox_override("pressed", _panel_style(Color(0.15, 0.24, 0.20, 0.98), ACCENT, 11, 2))
	_phone_button.pressed.connect(_toggle_phone)

	var screen_inset := PanelContainer.new()
	screen_inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_inset.offset_left = 4
	screen_inset.offset_top = 4
	screen_inset.offset_right = -4
	screen_inset.offset_bottom = -4
	screen_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_inset.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.27, 0.21, 0.98), Color(0.24, 0.56, 0.42, 0.8), 8, 1))
	_phone_button.add_child(screen_inset)

	var screen_vbox := VBoxContainer.new()
	screen_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	screen_vbox.add_theme_constant_override("separation", 2)
	screen_inset.add_child(screen_vbox)

	var cam_dot := _label("●", 6, Color(0.03, 0.04, 0.05))
	cam_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cam_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_vbox.add_child(cam_dot)

	var mini_icons := _label("⊞ ✦\n☕ ★", 8, Color(0.95, 0.98, 0.92))
	mini_icons.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mini_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_vbox.add_child(mini_icons)

	var hp_lbl := _label("HP", 8, ACCENT)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_vbox.add_child(hp_lbl)

	var badge_box := PanelContainer.new()
	badge_box.name = "PhoneNotifBadge"
	badge_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge_box.offset_left = -16
	badge_box.offset_top = -6
	badge_box.offset_right = 6
	badge_box.offset_bottom = 16
	badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_box.add_theme_stylebox_override("panel", _panel_style(Color(0.88, 0.18, 0.18, 1.0), Color.WHITE, 11, 1))
	_phone_badge_label = _label("3", 8, Color.WHITE)
	_phone_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_phone_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_box.add_child(_phone_badge_label)
	_phone_button.add_child(badge_box)

	_safe_area.add_child(_phone_button)


func _build_bottom_right_quick_dock() -> void:
	_bottom_right_dock = HBoxContainer.new()
	_bottom_right_dock.name = "BottomRightMenuDock"
	_bottom_right_dock.anchor_left = 0.575
	_bottom_right_dock.anchor_top = 0.865
	_bottom_right_dock.anchor_right = 0.990
	_bottom_right_dock.anchor_bottom = 0.988
	_bottom_right_dock.alignment = BoxContainer.ALIGNMENT_END
	_bottom_right_dock.add_theme_constant_override("separation", 6)
	_safe_area.add_child(_bottom_right_dock)

	_add_dock_icon_button(
		_bottom_right_dock,
		"DockExitShopButton",
		"🗺",
		"KELUAR KEDAI",
		Color(0.16, 0.36, 0.24, 0.96),
		_on_dock_keluar_kedai_pressed
	)
	_dock_day_button = _add_dock_icon_button(
		_bottom_right_dock,
		"DockDayPromoButton",
		"📣",
		"1 HARI",
		Color(0.46, 0.18, 0.16, 0.96),
		_on_dock_day_promo_pressed
	)
	_add_dock_icon_button(
		_bottom_right_dock,
		"DockStockButton",
		"📦",
		"STOK",
		Color(0.44, 0.30, 0.14, 0.96),
		func(): GameManager.buy_supplies()
	)
	_add_dock_icon_button(
		_bottom_right_dock,
		"DockUpgradeButton",
		"🏪⬆",
		"UPGRADE",
		Color(0.18, 0.34, 0.20, 0.96),
		func(): GameManager.upgrade_coffee_shop()
	)
	_pickup_toggle = _add_dock_icon_button(
		_bottom_right_dock,
		"DockOrderBookButton",
		"📒",
		"BUKU ORDER",
		Color(0.36, 0.28, 0.14, 0.96),
		_toggle_pickup,
		true
	)


func _add_dock_icon_button(
	parent: HBoxContainer,
	btn_name: String,
	glyph: String,
	caption_text: String,
	bg_col: Color,
	callback: Callable,
	with_badge: bool = false
) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = "%s\n%s" % [glyph, caption_text]
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(72, 58)
	btn.add_theme_stylebox_override("normal", _panel_style(bg_col, PANEL_BORDER, 14, 2))
	btn.add_theme_stylebox_override("hover", _panel_style(bg_col.lightened(0.12), ACCENT, 14, 2))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg_col.darkened(0.12), ACCENT, 14, 2))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.95))
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_font_size_override("font_size", 9)
	if callback.is_valid():
		btn.pressed.connect(callback)
	if with_badge:
		var badge := PanelContainer.new()
		badge.name = "LedgerCountBadge"
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -20
		badge.offset_top = -6
		badge.offset_right = 4
		badge.offset_bottom = 18
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", _panel_style(Color(0.86, 0.20, 0.20, 1.0), Color.WHITE, 12, 2))
		_dock_ledger_badge_label = _label("0", 8, Color.WHITE)
		_dock_ledger_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dock_ledger_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_dock_ledger_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(_dock_ledger_badge_label)
		btn.add_child(badge)
	parent.add_child(btn)
	return btn


func _on_dock_keluar_kedai_pressed() -> void:
	if not is_instance_valid(_barista):
		return
	var is_outdoor := _barista.global_position.z > 5.0 or _barista.global_position.z < -7.0 or _barista.global_position.x > 7.0
	if is_outdoor:
		_select_quick_zone("main_hall")
	else:
		_select_quick_zone("patio")


func _on_dock_day_promo_pressed() -> void:
	if bool(GameManager.get("awaiting_pickup_call")) and GameManager.has_method("announce_ready_pickup_names"):
		GameManager.call("announce_ready_pickup_names")
		return
	_set_feedback("Hari ke-%d (%s • %s) • Terjual %d cup • Stok Kopi %d, Susu %d, Gula %d, Es %d." % [
		GameManager.day_count,
		_current_time_phase_name(),
		_weather_state,
		GameManager.cups_sold,
		GameManager.coffee_stock,
		GameManager.milk_stock,
		GameManager.sugar_stock,
		GameManager.ice_stock,
	])


func _build_large_recipe_modal() -> void:
	_recipe_modal_panel = _panel(_safe_area, 0.696, 0.126, 0.990, 0.198)
	_recipe_modal_panel.name = "CompactRecipeStrip"
	_recipe_modal_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.115, 0.088, 0.94), ACCENT, 11, 1))
	_recipe_modal_panel.visible = false
	var margin := _margin(_recipe_modal_panel, 8, 4, 8, 4)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	margin.add_child(col)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 5)
	top_line.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_line.add_child(_icon_rect(ICON_PATHS["beans"], Vector2(18, 18)))
	_recipe_modal_title = _label("Resep Aktif", 9, ACCENT)
	_recipe_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_modal_title.clip_text = true
	top_line.add_child(_recipe_modal_title)
	col.add_child(top_line)

	_recipe_strip_row = HBoxContainer.new()
	_recipe_strip_row.add_theme_constant_override("separation", 6)
	col.add_child(_recipe_strip_row)

	_recipe_modal_icons = GridContainer.new()
	_recipe_modal_icons.columns = 6
	_recipe_modal_icons.visible = false
	col.add_child(_recipe_modal_icons)
	_recipe_modal_bullets = _label("", 8, TEXT_MUTED)
	_recipe_modal_bullets.visible = false
	col.add_child(_recipe_modal_bullets)


func _build_world_station_popup() -> void:
	_world_context_popup = PanelContainer.new()
	_world_context_popup.name = "WorldStationPopup"
	_world_context_popup.visible = false
	_world_context_popup.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.12, 0.09, 0.95), ACCENT, 12, 2))
	var wm := _margin(_world_context_popup, 8, 5, 8, 5)
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 4)
	wm.add_child(wcol)
	_world_context_title = _label("AKSI STASIUN", 8, ACCENT)
	_world_context_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wcol.add_child(_world_context_title)
	_world_context_buttons = HBoxContainer.new()
	_world_context_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_world_context_buttons.add_theme_constant_override("separation", 5)
	wcol.add_child(_world_context_buttons)
	_safe_area.add_child(_world_context_popup)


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
	if is_instance_valid(_academy_modal):
		_academy_modal.visible = false
	_set_feedback("Zona Coffee Academy & Bar Mandiri khusus untuk pelanggan.")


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
	if is_instance_valid(_academy_hud_button):
		_academy_hud_button.visible = false


func _update_recipe_modal_visibility() -> void:
	if not is_instance_valid(_recipe_modal_panel):
		return
	var should_show := not _academy_modal.visible and not GameManager.current_order.is_empty()
	if _recipe_modal_panel.visible != should_show:
		_recipe_modal_panel.visible = should_show
		_layout_ui()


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
	var has_recipe_strip := is_instance_valid(_recipe_modal_panel) and _recipe_modal_panel.visible
	if is_instance_valid(_recipe_modal_panel):
		_recipe_modal_panel.anchor_left = 0.696
		_recipe_modal_panel.anchor_right = 0.990
		_recipe_modal_panel.anchor_top = 0.126
		_recipe_modal_panel.anchor_bottom = 0.198
	var station_top := 0.204 if has_recipe_strip else 0.126
	_station_panel.anchor_left = 0.696
	_station_panel.anchor_right = 0.990
	_station_panel.anchor_top = station_top
	_station_panel.anchor_bottom = station_top + (0.295 if _utility_expanded else 0.085)

	if is_instance_valid(_choice_card):
		_choice_card.anchor_left = 0.696
		_choice_card.anchor_right = 0.990
		_choice_card.anchor_top = _station_panel.anchor_bottom + 0.010
		_choice_card.anchor_bottom = _choice_card.anchor_top + 0.085

	var base_order_bottom := 0.425 if screen_size.y < 440.0 else 0.375
	if _queue_expanded:
		var q_rows := maxi(1, GameManager.queued_customers.size())
		_order_panel.anchor_bottom = clampf(0.425 + float(q_rows) * 0.068, 0.480, 0.720)
	else:
		_order_panel.anchor_bottom = base_order_bottom

	var joystick := _safe_area.get_node_or_null("MovementJoystick") as Control
	var joy_left := 52.0 if screen_size.y >= 440.0 else 36.0
	var diameter := clampf(minf(screen_size.x, screen_size.y) * 0.36, 184.0, 204.0)
	var joy_bottom := -82.0 if screen_size.y >= 440.0 else -74.0
	if is_instance_valid(joystick):
		joystick.offset_left = joy_left
		joystick.offset_top = joy_bottom - diameter
		joystick.offset_right = joy_left + diameter
		joystick.offset_bottom = joy_bottom

	if is_instance_valid(_phone_button):
		var phone_w := 54.0
		var joy_visual_center_x := joy_left + diameter * 0.42
		_phone_button.offset_left = roundf(joy_visual_center_x - phone_w * 0.5)
		_phone_button.offset_right = _phone_button.offset_left + phone_w
		_phone_button.offset_top = joy_bottom + 4.0
		_phone_button.offset_bottom = -8.0

	feedback_panel_layout(0.280, 0.126, 0.688, 0.198)
	_pickup_panel.anchor_top = 0.625
	_pickup_panel.anchor_bottom = 0.855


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
	if not _queue_expanded:
		_clear_queue_preview()
	_layout_ui()


func _set_station_expanded(expanded: bool, auto_triggered: bool = false) -> void:
	_utility_expanded = expanded
	_station_auto_hidden = (not expanded) and auto_triggered
	if is_instance_valid(_station_body):
		_station_body.visible = _utility_expanded
	if is_instance_valid(_station_detail):
		_station_detail.visible = _utility_expanded
	if is_instance_valid(_utility_button):
		_utility_button.text = "⋯" if _utility_expanded else "＋"
	_layout_ui()


func _toggle_utility() -> void:
	_set_station_expanded(not _utility_expanded, false)


func _toggle_pickup() -> void:
	_pickup_expanded = not _pickup_expanded
	_pickup_panel.visible = _pickup_expanded
	_update_dock_badges()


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


func set_environment_status(weather: String, time_phase: String = "") -> void:
	_weather_state = weather
	if not time_phase.is_empty():
		_time_phase_label = time_phase
	_update_clock_labels()


func _current_time_phase_name() -> String:
	var hour := float(GameManager.world_time_minutes % 1440) / 60.0
	if hour >= 4.0 and hour < 6.0:
		return "Subuh"
	elif hour >= 6.0 and hour < 11.0:
		return "Pagi Hari"
	elif hour >= 11.0 and hour < 15.0:
		return "Siang Hari"
	elif hour >= 15.0 and hour < 18.5:
		return "Sore Hari"
	return "Malam Hari"


func _update_clock_labels() -> void:
	var clock_str := _format_game_time()
	if is_instance_valid(_top_clock_big_label):
		_top_clock_big_label.text = clock_str.replace(":", ".")
	if is_instance_valid(_time_weather_label):
		var phase_txt := _current_time_phase_name()
		_time_weather_label.text = "HARI %d • %s • %s" % [
			GameManager.day_count,
			phase_txt.to_upper(),
			_weather_state.to_upper(),
		]


func _format_game_time() -> String:
	var hour := int(GameManager.world_time_minutes / 60) % 24
	var minute: int = GameManager.world_time_minutes % 60
	return "%02d:%02d" % [hour, minute]


func _toggle_settings() -> void:
	if _phone_overlay.visible:
		_close_phone()
	if _settings_overlay.visible:
		_close_settings()
	else:
		_settings_overlay.visible = true
		_settings_active_page = ""
		_show_settings_menu()


func _close_settings() -> void:
	_settings_overlay.visible = false
	_settings_active_page = ""
	_settings_nav_busy = false


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.visible = false
	add_child(_settings_overlay)
	var backdrop := ColorRect.new()
	backdrop.name = "SettingsBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.022, 0.018, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(backdrop)
	_settings_frame = _panel(_settings_overlay, 0.22, 0.06, 0.78, 0.94)
	_settings_frame.clip_contents = true
	_settings_frame.add_theme_stylebox_override(
		"panel",
		_panel_style(PANEL_SOLID, ACCENT, 18, 2)
	)
	var content_margin := _margin(_settings_frame, 20, 16, 20, 16)
	_settings_content = VBoxContainer.new()
	_settings_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_content.add_theme_constant_override("separation", 10)
	content_margin.add_child(_settings_content)


func _navigate_settings_to(page_id: String) -> void:
	if _settings_nav_busy:
		return
	if _settings_active_page == page_id and _settings_content.get_child_count() > 0:
		return
	_settings_nav_busy = true
	call_deferred("_apply_settings_page_navigation", page_id)


func _apply_settings_page_navigation(page_id: String) -> void:
	_settings_nav_busy = false
	if not is_instance_valid(_settings_content):
		return
	match page_id:
		"menu":
			_show_settings_menu()
		"camera":
			_show_camera_settings()
		"controls":
			_show_control_settings()
		"help":
			_show_help_page()
		"support":
			_show_support_page()


func _show_settings_menu() -> void:
	_settings_active_page = "menu"
	_clear_settings_content()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var heading := _label("PENGATURAN", 16, ACCENT)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close_button := _button("✕ Close", _close_settings, false)
	close_button.name = "SettingsCloseButton"
	close_button.custom_minimum_size = Vector2(96, 38)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(close_button)
	_settings_content.add_child(header)
	_add_separator(_settings_content, false)

	var menu_scroll := ScrollContainer.new()
	menu_scroll.name = "SettingsMainScroll"
	menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_content.add_child(menu_scroll)

	var menu_list := VBoxContainer.new()
	menu_list.name = "SettingsMainList"
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_list.add_theme_constant_override("separation", 8)
	menu_scroll.add_child(menu_list)

	menu_list.add_child(_label("PILIH KATEGORI PENGATURAN", 10, TEXT_MUTED))
	menu_list.add_child(_button("Simpan", _save_game, false))
	menu_list.add_child(_button("Kamera & Sudut Pandang", func(): _navigate_settings_to("camera"), false))
	menu_list.add_child(_button("Pengaturan kontrol", func(): _navigate_settings_to("controls"), false))
	menu_list.add_child(_button("Bantuan", func(): _navigate_settings_to("help"), false))
	menu_list.add_child(_button("Dukung pengembangan", func(): _navigate_settings_to("support"), false))

	_add_separator(_settings_content, false)
	_settings_content.add_child(_button("Simpan & Keluar", _save_and_exit, true))


func _clear_settings_content() -> void:
	for child in _settings_content.get_children():
		_settings_content.remove_child(child)
		child.free()


func _build_exclusive_settings_subpage(page_id: String, title: String, show_save_footer: bool, save_callback: Callable = Callable()) -> VBoxContainer:
	_settings_active_page = page_id
	_clear_settings_content()

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var back_button := _button("‹ Back", func(): _navigate_settings_to("menu"), false)
	back_button.name = "SettingsBackButton"
	back_button.custom_minimum_size = Vector2(98, 38)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(back_button)
	var title_lbl := _label(title, 15, ACCENT)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)
	_settings_content.add_child(header)
	_add_separator(_settings_content, false)

	var page_scroll := ScrollContainer.new()
	page_scroll.name = "SettingsSubpageScroll"
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_content.add_child(page_scroll)

	var page_body := VBoxContainer.new()
	page_body.name = "SettingsSubpageBody"
	page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_body.add_theme_constant_override("separation", 10)
	page_scroll.add_child(page_body)

	if show_save_footer:
		_add_separator(_settings_content, false)
		var save_row := HBoxContainer.new()
		var save_spacer := Control.new()
		save_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_row.add_child(save_spacer)
		var save_button := _button("Simpan Perubahan", save_callback, true)
		save_button.name = "SaveCameraChangesButton"
		save_button.custom_minimum_size = Vector2(204, 46)
		save_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		save_row.add_child(save_button)
		_settings_content.add_child(save_row)

	return page_body


func _show_settings_page(title: String, description: String) -> void:
	var body := _build_exclusive_settings_subpage(title.to_lower(), title, false)
	if not description.is_empty():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
		var cm := _margin(card, 14, 12, 14, 12)
		var explanation := _label(description, 12, TEXT_PRIMARY)
		explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cm.add_child(explanation)
		body.add_child(card)


func _show_help_page() -> void:
	var body := _build_exclusive_settings_subpage("help", "BANTUAN", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 12, 14, 12)
	var explanation := _label(
		"Urutan Meracik Kopi Standar Barista:\n1. Terima pesanan di Mesin Kasir POS 2026.\n2. Ambil Gelas di Rak Gelas tepat setelah kasir.\n3. Ekstraksi Biji Kopi & Shot Espresso di Mesin Kopi.\n4. Takar Gula / Sirup Pemanis.\n5. Steam Susu sesuai varian & suhu.\n6. Tambahkan Es Batu / Stasiun Gula Batu.\n7. Aduk & Proses Finishing.\n8. Pindah ke Meja Pick-Up untuk memilih Dine-in atau Takeaway, meletakkan kopi jadi, lalu memanggil nama pelanggan beserta jenis kopi yang dipesan.",
		12,
		TEXT_PRIMARY
	)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(explanation)
	body.add_child(card)


func _show_camera_settings() -> void:
	var cs: Dictionary = GameManager.camera_settings if GameManager.get("camera_settings") is Dictionary else {}
	var active_mode := "first_person_hands"
	if is_instance_valid(_barista) and _barista.has_method("get_camera_view_mode"):
		active_mode = str(_barista.call("get_camera_view_mode"))
	else:
		active_mode = str(cs.get("view_mode", active_mode))
	_pending_camera_draft = {
		"view_mode": active_mode,
		"zoom_distance": float(_barista.get("_camera_distance")) if is_instance_valid(_barista) else float(cs.get("zoom_distance", 1.75)),
		"look_sensitivity": float(cs.get("look_sensitivity", 0.008)),
	}
	var controls := _build_exclusive_settings_subpage("camera", "KAMERA & SUDUT PANDANG", true, _save_camera_settings)
	_append_camera_mode_controls(controls)


func _append_camera_mode_controls(container: VBoxContainer) -> void:
	for existing in container.get_children():
		container.remove_child(existing)
		existing.free()

	var active_mode := str(_pending_camera_draft.get("view_mode", "first_person_hands"))
	var modes := [
		["first_person_hands", "First Person Perspective (FPP)"],
		["second_person_back", "Second Person Perspective (SPP)"],
		["third_person_follow", "Third Person Perspective (TPP)"],
	]
	var mode_descriptions := {
		"first_person_hands": "Kedua tangan terlihat di depan kamera. Tangan kanan memegang gelas, dan pintu dibuka dengan tangan yang bebas.",
		"second_person_back": "Kamera sejajar di belakang punggung menghadap ke depan, menampilkan karakter dari pinggang ke atas.",
		"third_person_follow": "Kamera berada tetap di belakang punggung dengan tampilan karakter utuh hingga kaki dan gerakan vertikal bergaya tripod sejajar.",
	}

	var mode_card := PanelContainer.new()
	mode_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var mode_margin := _margin(mode_card, 14, 12, 14, 12)
	var mode_box := VBoxContainer.new()
	mode_box.add_theme_constant_override("separation", 6)
	mode_margin.add_child(mode_box)
	mode_box.add_child(_label("Sudut Pandang Kamera", 12, ACCENT))

	var mode_picker := OptionButton.new()
	mode_picker.name = "CameraModePicker"
	mode_picker.custom_minimum_size = Vector2(0, 46)
	mode_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_picker.add_theme_font_size_override("font_size", 13)
	for item in modes:
		mode_picker.add_item(str(item[1]))
		mode_picker.set_item_metadata(mode_picker.item_count - 1, str(item[0]))
		if str(item[0]) == active_mode:
			mode_picker.select(mode_picker.item_count - 1)
	var mode_desc_lbl := _label(str(mode_descriptions.get(active_mode, "")), 11, TEXT_MUTED)
	mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var slider_refs := {}
	mode_picker.item_selected.connect(
		func(index: int) -> void:
			var chosen_code := str(mode_picker.get_item_metadata(index))
			_pending_camera_draft["view_mode"] = chosen_code
			mode_desc_lbl.text = str(mode_descriptions.get(chosen_code, ""))
			_select_camera_view_mode(chosen_code, false)
			if is_instance_valid(_barista) and slider_refs.has("zoom_slider"):
				var new_z := float(_barista.get("_camera_distance"))
				_pending_camera_draft["zoom_distance"] = new_z
				(slider_refs["zoom_slider"] as HSlider).set_value_no_signal(new_z)
				(slider_refs["zoom_lbl"] as Label).text = "Jarak Zoom: %.2f m" % new_z
	)
	mode_picker.add_theme_stylebox_override("normal", _panel_style(PANEL_COLOR, PANEL_BORDER, 10, 1))
	mode_picker.add_theme_stylebox_override("hover", _panel_style(PANEL_COLOR.lightened(0.08), ACCENT, 10, 1))
	mode_picker.add_theme_stylebox_override("pressed", _panel_style(EMERALD, ACCENT, 10, 2))
	mode_box.add_child(mode_picker)
	mode_box.add_child(mode_desc_lbl)
	container.add_child(mode_card)

	var cs: Dictionary = GameManager.camera_settings if GameManager.get("camera_settings") is Dictionary else {}
	var min_z := float(cs.get("min_zoom", 0.60))
	var max_z := float(cs.get("max_zoom", 8.50))
	var cur_z := float(_pending_camera_draft.get("zoom_distance", 1.75))

	var slider_card := PanelContainer.new()
	slider_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var slider_margin := _margin(slider_card, 14, 12, 14, 12)
	var slider_box := VBoxContainer.new()
	slider_box.add_theme_constant_override("separation", 8)
	slider_margin.add_child(slider_box)

	var zoom_lbl := _label("Jarak Zoom: %.2f m" % cur_z, 12, TEXT_PRIMARY)
	slider_box.add_child(zoom_lbl)
	var zoom_slider := HSlider.new()
	zoom_slider.name = "CameraZoomSlider"
	zoom_slider.min_value = min_z
	zoom_slider.max_value = max_z
	zoom_slider.step = 0.05
	zoom_slider.value = clampf(cur_z, min_z, max_z)
	slider_refs["zoom_slider"] = zoom_slider
	slider_refs["zoom_lbl"] = zoom_lbl
	zoom_slider.value_changed.connect(
		func(val: float) -> void:
			_pending_camera_draft["zoom_distance"] = val
			zoom_lbl.text = "Jarak Zoom: %.2f m" % val
			if GameManager.has_method("update_camera_zoom_settings"):
				GameManager.call("update_camera_zoom_settings", {"zoom_distance": val})
			if is_instance_valid(_barista) and _barista.has_method("apply_camera_settings"):
				_barista.call("apply_camera_settings", GameManager.camera_settings)
	)
	slider_box.add_child(zoom_slider)

	var look_sensitivity := float(_pending_camera_draft.get("look_sensitivity", 0.008))
	var look_lbl := _label("Sensitivitas Kamera: %.3f" % look_sensitivity, 12, TEXT_PRIMARY)
	slider_box.add_child(look_lbl)
	var look_slider := HSlider.new()
	look_slider.name = "CameraSensitivitySlider"
	look_slider.min_value = 0.003
	look_slider.max_value = 0.02
	look_slider.step = 0.001
	look_slider.value = look_sensitivity
	look_slider.value_changed.connect(
		func(value: float) -> void:
			_pending_camera_draft["look_sensitivity"] = value
			look_lbl.text = "Sensitivitas Kamera: %.3f" % value
			if GameManager.has_method("update_camera_zoom_settings"):
				GameManager.call("update_camera_zoom_settings", {"look_sensitivity": value})
			if is_instance_valid(_barista):
				_barista.set("look_sensitivity", value)
	)
	slider_box.add_child(look_slider)
	container.add_child(slider_card)


func _select_camera_view_mode(mode_code: String, refresh_page: bool = false) -> void:
	if GameManager.has_method("set_camera_view_mode"):
		GameManager.call("set_camera_view_mode", mode_code)
	if is_instance_valid(_barista) and _barista.has_method("set_camera_view_mode"):
		_barista.call("set_camera_view_mode", mode_code)
	var labels := {
		"first_person_hands": "First Person Perspective (FPP)",
		"second_person_back": "Second Person Perspective (SPP)",
		"third_person_follow": "Third Person Perspective (TPP)",
		"third_person_back": "Second Person Perspective (SPP)",
		"five_person_wide": "Third Person Perspective (TPP)",
	}
	_set_feedback("Mode kamera diubah ke %s." % labels.get(mode_code, mode_code))
	if refresh_page and _settings_overlay.visible and _settings_active_page == "camera":
		_navigate_settings_to("camera")


func _show_control_settings() -> void:
	var body := _build_exclusive_settings_subpage("controls", "PENGATURAN KONTROL", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 14, 14, 14)
	var lbl := _label("Coming Soon", 13, TEXT_PRIMARY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(lbl)
	body.add_child(card)


func _show_support_page() -> void:
	var body := _build_exclusive_settings_subpage("support", "DUKUNG PENGEMBANGAN", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 14, 14, 14)
	var lbl := _label("Terima kasih sudah memainkan Coffee Shop Simulator karya Ayub Tjan.", 12, TEXT_PRIMARY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(lbl)
	body.add_child(card)


func _save_game() -> void:
	await GameManager.save_progress()


func _save_camera_settings() -> void:
	if not _pending_camera_draft.is_empty() and GameManager.has_method("update_camera_zoom_settings"):
		GameManager.call("update_camera_zoom_settings", _pending_camera_draft)
		if is_instance_valid(_barista) and _barista.has_method("apply_camera_settings"):
			_barista.call("apply_camera_settings", GameManager.camera_settings)
	if _settings_overlay.visible:
		_show_settings_menu()
	var saved := await GameManager.save_progress()
	if saved:
		_set_feedback("Perubahan kamera & sudut pandang berhasil disimpan.")
	else:
		_set_feedback("Perubahan kamera & sudut pandang diterapkan.")


func _save_and_exit() -> void:
	_close_settings()
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		WorldManager.save_checkpoint()
	await GameManager.save_progress()
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		WorldManager.return_to_menu()
		return
	var error := get_tree().change_scene_to_file("res://modules/coffee_shop/ui/start_screen.tscn")
	if error != OK:
		push_error("Could not return to the main menu: %s" % error_string(error))
		_set_feedback("Menu utama gagal dibuka: %s" % error_string(error))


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

	_phone_frame = _panel(_phone_overlay, 0.28, 0.035, 0.72, 0.965)
	_phone_frame.add_theme_stylebox_override("panel", _panel_style(Color(0.045, 0.060, 0.055, 0.98), Color(0.18, 0.22, 0.20, 1.0), 30, 4))
	var phone_margin := _margin(_phone_frame, 14, 8, 14, 10)
	var phone_column := VBoxContainer.new()
	phone_column.add_theme_constant_override("separation", 6)
	phone_margin.add_child(phone_column)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 6)
	_phone_back_button = _button("‹", _show_phone_apps, false)
	_phone_back_button.custom_minimum_size = Vector2(28, 24)
	_phone_back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_phone_back_button.visible = false
	status_row.add_child(_phone_back_button)
	_phone_time_label = _label("09.00", 10, Color.WHITE)
	_phone_time_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(_phone_time_label)
	var left_sp := Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(left_sp)
	var punch_hole := _label("●", 13, Color(0.01, 0.01, 0.01))
	punch_hole.name = "SamsungPunchHoleCamera"
	punch_hole.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_row.add_child(punch_hole)
	var right_sp := Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(right_sp)
	_phone_title = _label("Semua aplikasi", 9, TEXT_MUTED)
	_phone_title.visible = false
	status_row.add_child(_phone_title)
	var phone_signal := _label("5G ▰", 9, Color.WHITE)
	phone_signal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(phone_signal)
	phone_column.add_child(status_row)

	_phone_body = VBoxContainer.new()
	_phone_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_body.add_theme_constant_override("separation", 6)
	phone_column.add_child(_phone_body)

	_phone_nav_bar = HBoxContainer.new()
	_phone_nav_bar.name = "SamsungBottomNavBar"
	_phone_nav_bar.add_theme_constant_override("separation", 6)
	var nav_back := _button("KEMBALI", func():
		if _phone_page != "apps":
			_show_phone_apps()
		else:
			_close_phone(), false)
	nav_back.custom_minimum_size.y = 36
	nav_back.add_theme_font_size_override("font_size", 9)
	_phone_nav_bar.add_child(nav_back)

	var nav_home := _button("BERANDA", _show_phone_apps, false)
	nav_home.custom_minimum_size.y = 36
	nav_home.add_theme_font_size_override("font_size", 9)
	_phone_nav_bar.add_child(nav_home)

	var nav_close := _button("TUTUP HP", _close_phone, false)
	nav_close.custom_minimum_size.y = 36
	nav_close.add_theme_font_size_override("font_size", 9)
	_phone_nav_bar.add_child(nav_close)
	phone_column.add_child(_phone_nav_bar)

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
		_phone_frame.anchor_top = 0.03
		_phone_frame.anchor_right = 0.70
		_phone_frame.anchor_bottom = 0.97
		_phone_frame.offset_left = 0
		_phone_frame.offset_top = 0
		_phone_frame.offset_right = 0
		_phone_frame.offset_bottom = 0
	if is_instance_valid(_settings_frame):
		_settings_frame.anchor_left = 0.22
		_settings_frame.anchor_right = 0.78


func _clear_phone_body() -> void:
	for child in _phone_body.get_children():
		_phone_body.remove_child(child)
		child.queue_free()


func _show_phone_apps() -> void:
	_phone_page = "apps"
	_layout_overlays()
	_phone_frame.add_theme_stylebox_override("panel", _panel_style(Color(0.045, 0.060, 0.055, 0.98), Color(0.22, 0.28, 0.24, 1.0), 30, 4))
	_phone_backdrop.color = Color(0.015, 0.025, 0.02, 0.78)
	_phone_back_button.visible = false
	_phone_title.text = "Semua aplikasi"
	_clear_phone_body()

	# Child 0: Samsung OneUI Top Subtitle
	var top_tag := _label("%s • SAMSUNG ONE UI" % GameManager.business_name.to_upper(), 8, TEXT_MUTED)
	top_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_body.add_child(top_tag)

	# Child 1: Scenic Hero Banner Card (Date/Time, Large Green Balance, Shop Level)
	var summary := PanelContainer.new()
	summary.name = "SamsungHeroSummaryCard"
	summary.custom_minimum_size.y = 74
	summary.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.24, 0.16, 0.96), Color(0.38, 0.72, 0.46, 0.85), 16, 1))
	var summary_margin := _margin(summary, 12, 7, 12, 7)
	var summary_column := VBoxContainer.new()
	summary_column.add_theme_constant_override("separation", 1)
	summary_column.add_child(_label("HARI KE-%d • %s • %s" % [
		GameManager.day_count,
		_format_game_time().replace(":", "."),
		_current_time_phase_name().to_upper(),
	], 8, Color(0.90, 0.96, 0.92)))
	summary_column.add_child(_label("RP %s" % _format_money(GameManager.cash), 18, Color(0.34, 0.98, 0.46)))
	summary_column.add_child(_label("LEVEL KEDAI %d  •  ★ %d REPUTASI" % [
		GameManager.business_level,
		GameManager.reputation,
	], 9, Color(1.0, 0.84, 0.28)))
	summary_margin.add_child(summary_column)
	_phone_body.add_child(summary)

	# Child 2: All Applications Section Header
	_phone_body.add_child(_label("SEMUA APLIKASI COFFEE SHOP", 8, ACCENT))

	# Child 3: 4-Column All Applications Grid (Slot 0 = Peta Kedai for full-screen map compatibility)
	var grid := GridContainer.new()
	grid.name = "PhoneAppGrid"
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_phone_body.add_child(grid)

	var claimable_cnt := 1 if (GameManager.has_method("has_unclaimed_completed_mission") and bool(GameManager.call("has_unclaimed_completed_mission"))) else 0
	var queue_cnt := GameManager.queued_customers.size()
	var pickup_cnt := GameManager.pickup_orders.size()

	_add_phone_app(grid, "Peta Kedai", "🗺", Color(0.24, 0.64, 0.34), _show_full_map)
	_add_phone_app(grid, "Chat Tamu", "💬", Color(0.18, 0.72, 0.38), _open_customer_messages_app, maxi(1, queue_cnt))
	_add_phone_app(grid, "Belanja Stok", "🧺", Color(0.90, 0.52, 0.16), _open_stock_app)
	_add_phone_app(grid, "Menu Kopi", "🏷", Color(0.84, 0.38, 0.34), _open_menu_prices_app)
	_add_phone_app(grid, "Upgrade", "🏪", Color(0.54, 0.34, 0.18), func(): GameManager.upgrade_coffee_shop(); _show_phone_apps(), 1)
	_add_phone_app(grid, "Dompet POS", "👛", Color(0.58, 0.40, 0.18), _open_pos_2026_app, pickup_cnt)
	_add_phone_app(grid, "Buku Kas", "📊", Color(0.24, 0.62, 0.44), _open_phone_report)
	_add_phone_app(grid, "Misi Harian", "🚩", Color(0.82, 0.28, 0.28), _open_missions_app, claimable_cnt)
	_add_phone_app(grid, "Antrean", "👥", Color(0.20, 0.58, 0.58), _open_queue_app, queue_cnt)
	_add_phone_app(grid, "Ulasan", "⭐", Color(0.86, 0.64, 0.18), _open_reviews_app)
	_add_phone_app(grid, "Kalender", "📅", Color(0.84, 0.38, 0.26), _open_calendar_weather_app)
	_add_phone_app(grid, "Panduan", "📖", Color(0.24, 0.48, 0.76), func(): _close_phone(); _settings_overlay.visible = true; _show_help_page())


func _add_phone_app(grid: GridContainer, app_name: String, glyph: String, tile_color: Color, callback: Callable, badge_count: int = 0) -> void:
	var app_column := VBoxContainer.new()
	app_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app_column.alignment = BoxContainer.ALIGNMENT_CENTER
	app_column.add_theme_constant_override("separation", 3)
	var icon := _button(glyph, callback, false)
	icon.custom_minimum_size = Vector2(66, 62)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.add_theme_stylebox_override("normal", _panel_style(tile_color, Color(1.0, 1.0, 1.0, 0.28), 16, 1))
	icon.add_theme_stylebox_override("hover", _panel_style(tile_color.lightened(0.14), ACCENT, 16, 2))
	icon.add_theme_stylebox_override("pressed", _panel_style(tile_color.darkened(0.10), ACCENT, 16, 2))
	icon.add_theme_font_size_override("font_size", 22)
	if badge_count > 0:
		var b_pill := PanelContainer.new()
		b_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		b_pill.offset_left = -18
		b_pill.offset_top = -5
		b_pill.offset_right = 5
		b_pill.offset_bottom = 17
		b_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.88, 0.18, 0.18, 1.0), Color.WHITE, 11, 2))
		var b_lbl := _label(str(badge_count), 8, Color.WHITE)
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pill.add_child(b_lbl)
		icon.add_child(b_pill)
	app_column.add_child(icon)
	var caption := _label(app_name, 8, Color.WHITE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app_column.add_child(caption)
	grid.add_child(app_column)


func _open_customer_messages_app() -> void:
	_phone_page = "chat"
	_phone_title.text = "Pesan & Komentar Pelanggan"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("PESAN PELANGGAN HARI INI", 10, ACCENT))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bank := load("res://modules/coffee_shop/scripts/customer_dialogue_bank.gd")
	if bank != null:
		for _i in range(4):
			var msg_card := PanelContainer.new()
			msg_card.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.16, 0.12, 0.95), PANEL_BORDER, 10, 1))
			var mm := _margin(msg_card, 10, 6, 10, 6)
			var ml := _label("💬 \"%s\"" % str(bank.call("pick_dine_in_review", rng, "Kopi Signature")), 9, TEXT_PRIMARY)
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mm.add_child(ml)
			_phone_body.add_child(msg_card)


func _open_menu_prices_app() -> void:
	_phone_page = "menu_prices"
	_phone_title.text = "Daftar Menu & Harga Kopi"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("DAFTAR RESEP KOPI AKTIF", 10, ACCENT))
	for recipe in GameManager.DRINKS:
		if recipe is Dictionary:
			_phone_body.add_child(_label("• %s — Rp %s" % [
				str(recipe.get("name", "Kopi")),
				_format_money(int(recipe.get("base_price", 25000))),
			], 10, TEXT_PRIMARY))


func _open_calendar_weather_app() -> void:
	_phone_page = "calendar"
	_phone_title.text = "Waktu, Siklus & Cuaca"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("HARI KE-%d • %s" % [GameManager.day_count, _format_game_time()], 14, ACCENT))
	_phone_body.add_child(_label("Fase Waktu: %s\nCuaca Luar Ruangan: %s\nSiklus Aktif: Subuh • Pagi Hari • Siang Hari • Sore Hari • Malam Hari" % [
		_current_time_phase_name(),
		_weather_state,
	], 10, TEXT_PRIMARY))


func _open_phone_report() -> void:
	_phone_page = "info"
	_phone_title.text = "Laporan kedai"
	_phone_back_button.visible = true
	_clear_phone_body()
	_phone_body.add_child(_label("CUP TERJUAL", 11, TEXT_MUTED))
	_phone_body.add_child(_label(str(GameManager.cups_sold), 24, ACCENT))
	_phone_body.add_child(_label("Level kedai  %d  •  Level barista  %d (%d EXP)" % [
		GameManager.business_level,
		GameManager.player_level,
		int(GameManager.get("player_exp")),
	], 12, TEXT_PRIMARY))


func _open_pos_2026_app() -> void:
	_phone_page = "pos"
	_layout_overlays()
	_phone_title.text = "Mesin Kasir POS 2026"
	_phone_back_button.visible = true
	_clear_phone_body()

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_phone_body.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)

	var pos_sys: Variant = GameManager.get("pos_system")
	col.add_child(_label("TIKET & STRUK AKTIF", 11, ACCENT))
	var active_code := str(GameManager.current_order.get("order_code", ""))
	if not active_code.is_empty() and pos_sys != null:
		var tx: Dictionary = pos_sys.call("get_transaction", active_code)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.09, 0.96), PANEL_BORDER, 10, 1))
		var cm := _margin(card, 10, 8, 10, 8)
		var receipt_lbl := _label(str(pos_sys.call("format_receipt", tx)), 10, TEXT_PRIMARY)
		receipt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cm.add_child(receipt_lbl)
		col.add_child(card)
	else:
		col.add_child(_label("Belum ada transaksi aktif di layar kasir.", 11, TEXT_MUTED))

	if GameManager.batch_orders.size() > 1:
		col.add_child(_label("DAFTAR BATCH AKTIF (%d TIKET)" % GameManager.batch_orders.size(), 11, ACCENT))
		for entry in GameManager.batch_orders:
			var eo: Dictionary = entry.get("order", {})
			col.add_child(_label("• %s — %s (%s • %s)" % [
				eo.get("order_code", "POS"),
				eo.get("customer_name", "Tamu"),
				eo.get("drink", "Kopi"),
				eo.get("payment_status", "AUTHORIZED"),
			], 10, TEXT_PRIMARY))

	col.add_child(_label("SINKRONISASI MEJA PICK-UP (%d SLOT)" % GameManager.pickup_orders.size(), 11, ACCENT))
	if GameManager.pickup_orders.is_empty():
		col.add_child(_label("Meja Pick-Up kosong.", 10, TEXT_MUTED))
	else:
		for idx in range(GameManager.pickup_orders.size()):
			var po: Dictionary = GameManager.pickup_orders[idx].get("order", {})
			col.add_child(_label("Slot #%d • %s — %s [%s]" % [
				idx + 1,
				po.get("customer_name", "Pelanggan"),
				po.get("drink", "Kopi"),
				po.get("payment_status", "READY_AT_PICKUP"),
			], 10, TEXT_PRIMARY))

	if pos_sys != null and not (pos_sys.get("recent_receipts") as Array).is_empty():
		col.add_child(_label("RIWAYAT STRUK LUNAS", 11, ACCENT))
		for r_tx in pos_sys.get("recent_receipts"):
			col.add_child(_label("✓ %s • %s — %s (Rp %s • %s)" % [
				r_tx.get("order_code", ""),
				r_tx.get("customer_name", ""),
				r_tx.get("drink", ""),
				_format_money(int(r_tx.get("total_amount", 0))),
				r_tx.get("payment_status", "SETTLED_PAID"),
			], 10, TEXT_MUTED))


func _open_missions_from_hud() -> void:
	if _settings_overlay.visible:
		_close_settings()
	_phone_overlay.visible = true
	_open_missions_app()


func _open_missions_app() -> void:
	_phone_page = "missions"
	_layout_overlays()
	_phone_title.text = "Kepala Toko & Misi Harian"
	_phone_back_button.visible = true
	_clear_phone_body()

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_phone_body.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)

	var mgr: Dictionary = GameManager.get("store_manager") if GameManager.get("store_manager") is Dictionary else {}
	var mgr_card := PanelContainer.new()
	mgr_card.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.18, 0.14, 0.96), ACCENT, 12, 1))
	var mgr_m := _margin(mgr_card, 10, 8, 10, 8)
	var mgr_v := VBoxContainer.new()
	mgr_v.add_theme_constant_override("separation", 3)
	mgr_v.add_child(_label("%s  •  %s" % [
		mgr.get("manager_name", "Bu Ratna Wijaya"),
		mgr.get("title", "Kepala Toko"),
	], 13, ACCENT))
	var quote_lbl := _label("\"%s\"" % mgr.get("greeting_quote", "Pastikan layanan kasir, bar, dan pick-up rapi!"), 10, TEXT_PRIMARY)
	quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mgr_v.add_child(quote_lbl)
	mgr_m.add_child(mgr_v)
	col.add_child(mgr_card)

	col.add_child(_label("MISI HARIAN HARI KE-%d" % GameManager.day_count, 11, ACCENT))
	var missions: Array = GameManager.get("daily_missions") if GameManager.get("daily_missions") is Array else []
	for mission in missions:
		if not (mission is Dictionary):
			continue
		var m_card := PanelContainer.new()
		var done := bool(mission.get("is_completed", false))
		var claimed := not str(mission.get("claimed_at", "")).is_empty()
		m_card.add_theme_stylebox_override(
			"panel",
			_panel_style(
				Color(0.07, 0.15, 0.11, 0.96),
				ACCENT if (done and not claimed) else PANEL_BORDER,
				10,
				2 if (done and not claimed) else 1
			)
		)
		var mm := _margin(m_card, 10, 8, 10, 8)
		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 4)
		mv.add_child(_label("%s  (%d/%d)" % [
			mission.get("title", "Misi"),
			int(mission.get("current_count", 0)),
			int(mission.get("target_count", 1)),
		], 12, TEXT_PRIMARY))
		var desc_l := _label(str(mission.get("description", "")), 10, TEXT_MUTED)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mv.add_child(desc_l)
		mv.add_child(_label("Hadiah: Rp %s  •  +%d EXP  •  +%d Reputasi" % [
			_format_money(int(mission.get("reward_cash", 0))),
			int(mission.get("reward_exp", 0)),
			int(mission.get("reward_reputation", 0)),
		], 10, ACCENT))
		var m_code := str(mission.get("mission_code", ""))
		if claimed:
			mv.add_child(_label("✓ HADIAH SUDAH DIKLAIM", 10, EMERALD.lightened(0.35)))
		elif done:
			var claim_btn := _button("KLAIM HADIAH SEKARANG", Callable(self, "_on_claim_mission_pressed").bind(m_code), true)
			claim_btn.custom_minimum_size.y = 38
			mv.add_child(claim_btn)
		mm.add_child(mv)
		col.add_child(m_card)


func _on_claim_mission_pressed(mission_code: String) -> void:
	if GameManager.has_method("claim_daily_mission"):
		GameManager.call("claim_daily_mission", mission_code)
	_open_missions_app()
	_refresh()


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
	if GameManager.has_method("can_bartender_use_station") and not bool(GameManager.call("can_bartender_use_station", station_id)):
		_close_phone()
		_set_feedback("Zona Coffee Academy & Self-Service khusus diakses oleh pelanggan.")
		return
	var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
	_barista.call("teleport_to", target)
	_close_phone()
	_set_feedback("Berpindah ke %s." % GameManager.STATION_LABELS.get(station_id, "stasiun"))


func _teleport_to_area(area_id: String) -> void:
	if not is_instance_valid(_barista) or not CafeMap.AREA_POSITIONS.has(area_id):
		return
	if GameManager.has_method("can_bartender_enter_zone") and not bool(GameManager.call("can_bartender_enter_zone", area_id)):
		_close_phone()
		_set_feedback("Area Coffee Academy & Self-Service khusus untuk pelanggan.")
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
		if _station_auto_hidden and not _is_near_station(_required_station(), INTERACT_DISTANCE + 0.50):
			_set_station_expanded(true, false)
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


func _on_camera_pinch_zoom_requested(pinch_delta: float) -> void:
	if is_instance_valid(_barista) and _barista.has_method("apply_pinch_zoom"):
		_barista.call("apply_pinch_zoom", pinch_delta)


func _on_hud_pickup_called(customer_names: PackedStringArray, drink_name: String) -> void:
	if is_instance_valid(_pickup_callout_banner) and is_instance_valid(_pickup_callout_label):
		_pickup_callout_label.text = "🔔 PANGGILAN PICK-UP: Atas nama %s — %s siap di Meja Pick-Up!" % [
			", ".join(customer_names),
			drink_name,
		]
		_pickup_callout_banner.visible = true
		_pickup_callout_timer = 5.5


func _update_manager_button() -> void:
	if not is_instance_valid(_manager_talk_button) or not is_instance_valid(_barista):
		return
	var mgr_pos: Vector3 = GameManager.get("store_manager_position") if GameManager.get("store_manager_position") is Vector3 else Vector3(-5.25, 0.0, -0.95)
	var dist := Vector2(_barista.global_position.x - mgr_pos.x, _barista.global_position.z - mgr_pos.z).length()
	var near_mgr := absf(_barista.global_position.y - mgr_pos.y) < 1.0 and dist <= 2.35
	var claimable := GameManager.has_method("has_unclaimed_completed_mission") and bool(GameManager.call("has_unclaimed_completed_mission"))
	_manager_talk_button.visible = near_mgr or claimable
	_manager_talk_button.text = "★ KLAIM MISI!" if claimable else "KEPALA TOKO"


func _find_nearest_customer(max_dist: float = 2.45) -> Node3D:
	if not is_instance_valid(_barista) or not is_inside_tree():
		return null
	var scene_root := get_tree().current_scene
	if not is_instance_valid(scene_root):
		return null
	var best: Node3D = null
	var best_dist := max_dist
	for child in scene_root.get_children():
		if not (child is Node3D) or not child.has_method("interact_with_barista"):
			continue
		var cnode := child as Node3D
		if absf(cnode.global_position.y - _barista.global_position.y) > 1.15:
			continue
		var d := Vector2(
			cnode.global_position.x - _barista.global_position.x,
			cnode.global_position.z - _barista.global_position.z
		).length()
		if d <= best_dist:
			best_dist = d
			best = cnode
	return best


func _update_customer_chat_button() -> void:
	if not is_instance_valid(_customer_chat_button):
		return
	if _phone_overlay.visible or _settings_overlay.visible or _academy_modal.visible:
		_customer_chat_button.visible = false
		return
	var nearest := _find_nearest_customer(2.65)
	if not is_instance_valid(nearest):
		_customer_chat_button.visible = false
		return
	var viewport := get_viewport()
	var cam := viewport.get_camera_3d() if viewport != null else null
	var screen_size := viewport.get_visible_rect().size if viewport != null else Vector2(1280, 720)
	var world_anchor := nearest.global_position + Vector3(0.0, 1.55, 0.0)
	if is_instance_valid(cam):
		if cam.is_position_behind(world_anchor):
			_customer_chat_button.visible = false
			return
		var screen_pt := cam.unproject_position(world_anchor)
		_customer_chat_button.reset_size()
		var btn_size := _customer_chat_button.size
		_customer_chat_button.position = Vector2(
			clampf(screen_pt.x - btn_size.x * 0.5, 16.0, maxf(16.0, screen_size.x - btn_size.x - 16.0)),
			clampf(screen_pt.y - btn_size.y * 0.5, screen_size.y * 0.14, screen_size.y * 0.82)
		)
	_customer_chat_button.text = "💬 Ajak Bicara"
	_customer_chat_button.visible = true


func _build_customer_dialogue_ui() -> void:
	_dialogue_overlay = Control.new()
	_dialogue_overlay.name = "CustomerDialogueOverlay"
	_dialogue_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_overlay.visible = false
	add_child(_dialogue_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.25)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_overlay.add_child(dim)

	# Customer Portrait Box positioned at bottom-left right above the full-width dialogue box
	_dialogue_portrait_box = _panel(_dialogue_overlay, 0.012, 0.545, 0.145, 0.728)
	_dialogue_portrait_box.name = "CustomerPortraitBox"
	_dialogue_portrait_box.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.14, 0.11, 0.96), ACCENT, 14, 2))
	var pm := _margin(_dialogue_portrait_box, 8, 8, 8, 6)
	var pcol := VBoxContainer.new()
	pcol.alignment = BoxContainer.ALIGNMENT_CENTER
	pcol.add_theme_constant_override("separation", 4)
	pm.add_child(pcol)

	_dialogue_portrait_avatar = PanelContainer.new()
	_dialogue_portrait_avatar.custom_minimum_size = Vector2(68, 68)
	_dialogue_portrait_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dialogue_portrait_avatar.add_theme_stylebox_override("panel", _panel_style(Color(0.18, 0.36, 0.28, 1.0), ACCENT, 34, 2))
	var avatar_emoji := _label("🧑", 26, Color.WHITE)
	avatar_emoji.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_emoji.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dialogue_portrait_avatar.add_child(avatar_emoji)
	pcol.add_child(_dialogue_portrait_avatar)

	_dialogue_portrait_name = _label("Pelanggan", 11, ACCENT)
	_dialogue_portrait_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pcol.add_child(_dialogue_portrait_name)

	# Full-Width Horizontal Bottom Dialogue Box (left edge to right edge)
	_dialogue_panel = _panel(_dialogue_overlay, 0.010, 0.735, 0.990, 0.985)
	_dialogue_panel.name = "CustomerDialoguePanel"
	_dialogue_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.110, 0.085, 0.97), ACCENT, 16, 2))
	var dm := _margin(_dialogue_panel, 18, 10, 18, 10)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 8)
	dm.add_child(dcol)

	var dheader := HBoxContainer.new()
	_dialogue_speaker_label = _label("PELANGGAN", 13, ACCENT)
	_dialogue_speaker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dheader.add_child(_dialogue_speaker_label)
	var dclose := _button("✕ Tutup", _close_customer_dialogue, false)
	dclose.custom_minimum_size = Vector2(88, 30)
	dclose.size_flags_horizontal = Control.SIZE_SHRINK_END
	dclose.add_theme_font_size_override("font_size", 10)
	dheader.add_child(dclose)
	dcol.add_child(dheader)

	_dialogue_text_label = _label("", 14, Color.WHITE)
	_dialogue_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_child(_dialogue_text_label)

	_dialogue_choices_box = HBoxContainer.new()
	_dialogue_choices_box.name = "DialogueChoicesBox"
	_dialogue_choices_box.add_theme_constant_override("separation", 8)
	dcol.add_child(_dialogue_choices_box)


func _close_customer_dialogue() -> void:
	if is_instance_valid(_dialogue_overlay):
		_dialogue_overlay.visible = false
	_dialogue_active_customer = null
	_dialogue_current_data.clear()


func _on_customer_chat_pressed() -> void:
	var nearest := _find_nearest_customer(2.65)
	if not is_instance_valid(nearest):
		return
	_open_customer_dialogue(nearest)


func _open_customer_dialogue(customer: Node3D) -> void:
	if not is_instance_valid(_dialogue_overlay) or not is_instance_valid(customer):
		return
	_dialogue_active_customer = customer
	var cname := str(customer.get("customer_name"))
	if cname.is_empty():
		cname = "Pelanggan"
	var cstate := str(customer.call("get_customer_state")) if customer.has_method("get_customer_state") else "santai"
	var bank := load("res://modules/coffee_shop/scripts/customer_dialogue_bank.gd")
	var dlg: Dictionary = {}
	if bank != null:
		dlg = bank.call("pick_interactive_dialogue", _dialogue_rng, _current_time_phase_name(), cstate, _weather_state)
	_dialogue_current_data = dlg
	_dialogue_portrait_name.text = cname
	_dialogue_speaker_label.text = "%s  •  %s" % [cname.to_upper(), _current_time_phase_name().to_upper()]
	var opening_text := str(dlg.get("opening", "Halo Kak Barista!"))
	_dialogue_text_label.text = "\"%s\"" % opening_text
	if customer.has_method("trigger_passing_greeting"):
		customer.call("trigger_passing_greeting", opening_text, 4.5)

	for child in _dialogue_choices_box.get_children():
		child.queue_free()
	var choices: Array = dlg.get("choices", [])
	for idx in range(choices.size()):
		var ch: Dictionary = choices[idx]
		var btn := _button(str(ch.get("player", "Lanjutkan")), Callable(self, "_on_dialogue_choice_selected").bind(idx), true)
		btn.custom_minimum_size.y = 42
		btn.add_theme_font_size_override("font_size", 11)
		_dialogue_choices_box.add_child(btn)
	_dialogue_overlay.visible = true


func _on_dialogue_choice_selected(choice_idx: int) -> void:
	var choices: Array = _dialogue_current_data.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		_close_customer_dialogue()
		return
	var chosen: Dictionary = choices[choice_idx]
	var reply_text := str(chosen.get("reply", "Terima kasih Kak Barista!"))
	var closing_btn_text := str(chosen.get("closing", "Sama-sama, selamat menikmati!"))
	_dialogue_text_label.text = "\"%s\"" % reply_text
	if is_instance_valid(_dialogue_active_customer) and _dialogue_active_customer.has_method("trigger_passing_greeting"):
		_dialogue_active_customer.call("trigger_passing_greeting", reply_text, 4.0)
	for child in _dialogue_choices_box.get_children():
		child.queue_free()
	var finish_btn := _button("✓ %s" % closing_btn_text, _close_customer_dialogue, true)
	finish_btn.custom_minimum_size.y = 42
	finish_btn.add_theme_font_size_override("font_size", 11)
	_dialogue_choices_box.add_child(finish_btn)
	var another_btn := _button("💬 Tanya Topik Lain", func():
		if is_instance_valid(_dialogue_active_customer):
			_open_customer_dialogue(_dialogue_active_customer)
		else:
			_close_customer_dialogue(), false)
	another_btn.custom_minimum_size = Vector2(180, 42)
	another_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	another_btn.add_theme_font_size_override("font_size", 11)
	_dialogue_choices_box.add_child(another_btn)


func _clear_queue_preview() -> void:
	_queue_preview_customer = null
	if is_instance_valid(_queue_inline_actions):
		_queue_inline_actions.visible = false
	_refresh_active_order_card_header()


func _refresh_active_order_card_header() -> void:
	if is_instance_valid(_queue_preview_customer) and _queue_expanded:
		var q_order: Dictionary = GameManager.call("get_customer_preview_order", _queue_preview_customer) if GameManager.has_method("get_customer_preview_order") else _queue_preview_customer.get("order")
		var q_name := str(_queue_preview_customer.get("customer_name"))
		if q_name.is_empty():
			q_name = "Pelanggan"
		_order_name.text = "[ANTREAN] %s • %s" % [q_name, q_order.get("drink", "Kopi")]
		_order_detail.text = "%s • %d Shot • Gula %d • Es %d • %s" % [
			str(q_order.get("coffee_bean", "House Blend")),
			int(q_order.get("shots", 1)),
			int(q_order.get("sugar_level", 0)),
			int(q_order.get("ice_level", 0)),
			"Dine-in" if str(q_order.get("serving", "dine_in")) == "dine_in" else "Takeaway",
		]
		_order_price_label.text = "Rp %s" % _format_money(int(q_order.get("price", 28000)))
		_rebuild_order_visual_icons(q_order)
		if is_instance_valid(_queue_inline_actions):
			_queue_inline_actions.visible = true
			if is_instance_valid(_queue_inline_brew_button):
				var busy := GameManager.stage in ["brewing", "ready"]
				_queue_inline_brew_button.disabled = busy
				_queue_inline_brew_button.text = "TUNGGU RACIKAN" if busy else "LANGSUNG RACIK"
		return

	if is_instance_valid(_queue_inline_actions):
		_queue_inline_actions.visible = false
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


func _show_queued_task(customer: Node3D) -> void:
	if not is_instance_valid(customer):
		return
	_selected_queue_customer = customer
	_queue_preview_customer = customer
	_refresh_active_order_card_header()
	var order: Dictionary = GameManager.call("get_customer_preview_order", customer) if GameManager.has_method("get_customer_preview_order") else customer.get("order")
	var customer_name := str(customer.get("customer_name"))
	if customer_name.is_empty():
		customer_name = "Pelanggan"
	var order_summary := str(order.get("drink", "Menunggu pesanan"))
	_feedback_label.text = "ANTREAN • %s: %s" % [
		customer_name,
		order_summary,
	]
	if is_instance_valid(_queue_detail_modal):
		_queue_detail_title.text = "DETAIL ANTREAN • %s" % customer_name.to_upper()
		var detail_lines := PackedStringArray([
			"Minuman : %s (Rp %s)" % [order_summary, _format_money(int(order.get("price", 28000)))],
			"Biji & Shot : %s • %d Shot" % [str(order.get("coffee_bean", "House Blend")), int(order.get("shots", 1))],
		])
		if not str(order.get("milk_type", "")).is_empty():
			detail_lines.append("Susu & Suhu : %s • %d°C" % [str(order.get("milk_type", "Full cream")), int(order.get("milk_temp", 60))])
		if int(order.get("syrup_pumps", 0)) > 0:
			detail_lines.append("Sirup : %d pump" % int(order.get("syrup_pumps", 0)))
		detail_lines.append("Gula & Es : Gula %d • Es Batu %d" % [int(order.get("sugar_level", 0)), int(order.get("ice_level", 0))])
		detail_lines.append("Sajian : %s" % ("Dine-in" if str(order.get("serving", "dine_in")) == "dine_in" else "Takeaway (Kantong Coklat)"))
		_queue_detail_body.text = "\n".join(detail_lines)
		var busy := GameManager.stage in ["brewing", "ready"]
		_queue_brew_next_button.disabled = busy
		_queue_brew_next_button.text = "SELESAIKAN RACIKAN AKTIF" if busy else "LANGSUNG RACIK PESANAN INI"
		_queue_detail_modal.visible = true


func _build_queue_detail_modal() -> void:
	_queue_detail_modal = _panel(_safe_area, 0.30, 0.24, 0.70, 0.64)
	_queue_detail_modal.name = "QueueOrderDetailModal"
	_queue_detail_modal.add_theme_stylebox_override("panel", _panel_style(PANEL_SOLID, ACCENT, 16, 2))
	_queue_detail_modal.visible = false
	var qm := _margin(_queue_detail_modal, 14, 12, 14, 12)
	var qcol := VBoxContainer.new()
	qcol.add_theme_constant_override("separation", 6)
	qm.add_child(qcol)

	var qhdr := HBoxContainer.new()
	_queue_detail_title = _label("DETAIL ANTREAN", 16, ACCENT)
	_queue_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qhdr.add_child(_queue_detail_title)
	var qclose := _button("×", func(): _queue_detail_modal.visible = false, false)
	qclose.custom_minimum_size = Vector2(34, 32)
	qclose.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	qhdr.add_child(qclose)
	qcol.add_child(qhdr)
	_add_separator(qcol, false)

	_queue_detail_body = _label("", 15, TEXT_PRIMARY)
	_queue_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_queue_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qcol.add_child(_queue_detail_body)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	_queue_return_cashier_button = _button("KEMBALI KE KASIR", _on_queue_return_cashier_pressed, false)
	_queue_return_cashier_button.name = "QueueReturnCashierButton"
	_queue_return_cashier_button.custom_minimum_size.y = 44
	_queue_return_cashier_button.add_theme_font_size_override("font_size", 13)
	action_row.add_child(_queue_return_cashier_button)
	_queue_brew_next_button = _button("LANGSUNG RACIK", _on_queue_brew_next_pressed, true)
	_queue_brew_next_button.name = "QueueDirectBrewButton"
	_queue_brew_next_button.custom_minimum_size.y = 44
	_queue_brew_next_button.add_theme_font_size_override("font_size", 13)
	action_row.add_child(_queue_brew_next_button)
	qcol.add_child(action_row)


func _on_queue_return_cashier_pressed() -> void:
	if is_instance_valid(_queue_detail_modal):
		_queue_detail_modal.visible = false
	_on_return_to_cashier_pressed()


func _on_queue_brew_next_pressed() -> void:
	if not is_instance_valid(_selected_queue_customer):
		if is_instance_valid(_queue_detail_modal):
			_queue_detail_modal.visible = false
		return
	var started := false
	if GameManager.has_method("start_brewing_queued_customer"):
		started = bool(GameManager.call("start_brewing_queued_customer", _selected_queue_customer))
	if is_instance_valid(_queue_detail_modal):
		_queue_detail_modal.visible = false
	if started and is_instance_valid(_barista):
		var first_station := _required_station()
		var target: Vector3 = GameManager.STATION_POSITIONS.get(first_station, Vector3.ZERO)
		_barista.call("set_move_target", target, AUTO_DIRECTION_STOP_DISTANCE)
		_set_feedback("Langsung meracik pesanan berikutnya! Berjalan ke %s." % GameManager.STATION_LABELS.get(first_station, "stasiun"))


func _on_return_to_cashier_pressed() -> void:
	_quick_zone_override = ""
	if bool(GameManager.get("awaiting_pickup_call")) and GameManager.has_method("announce_ready_pickup_names"):
		GameManager.call("announce_ready_pickup_names")
	GameManager.set("last_served_ready_for_cashier", false)
	if is_instance_valid(_barista):
		var cashier_pos: Vector3 = GameManager.STATION_POSITIONS.get("cashier", Vector3.ZERO)
		_barista.call("set_move_target", cashier_pos, AUTO_DIRECTION_STOP_DISTANCE)
		_set_feedback("Berjalan kembali ke Mesin Kasir.")
	_update_action_state()


func _on_station_mechanic_triggered(kind: String, payload: Dictionary) -> void:
	if is_instance_valid(_barista) and _barista.has_method("play_barista_station_gesture"):
		var anim_key := kind
		if kind == "sugar":
			var ord: Dictionary = payload.get("order", {})
			anim_key = "sugar_liquid" if int(ord.get("ice_level", 0)) > 0 else "sugar_cube"
		elif kind == "serve_pack":
			anim_key = "pack_takeaway" if str(payload.get("serving", "")) == "takeaway" else "place_dinein"
		var repeat_count := maxi(1, int(payload.get("repeat_count", 1)))
		_barista.call("play_barista_station_gesture", anim_key, 0.85 * float(repeat_count), repeat_count)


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
			var ord_steps: Array = GameManager.current_order.get("steps", [])
			if not ord_steps.is_empty() and str(ord_steps[0].get("kind", "")) == "cup_pickup":
				return "cup_rack"
			return "espresso"
		"brewing":
			var steps: Array = GameManager.current_order.get("steps", [])
			if GameManager.current_step >= steps.size():
				return "mixing"
			var step: Dictionary = steps[GameManager.current_step]
			match str(step.get("kind", "")):
				"cup_pickup":
					return "cup_rack"
				"beans", "espresso":
					return "espresso"
				"milk_type", "milk":
					return "milk"
				"syrup":
					return "syrup"
				"sugar":
					return "sugar"
				"ice":
					return "ice"
				_:
					return "mixing"
		"ready", "pickup_call":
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
		_station_auto_hidden = true
	elif _station_auto_hidden and is_instance_valid(_barista) and not bool(_barista.get("_auto_move_active")) and _has_action():
		_set_station_expanded(true, false)
	if near:
		_station_label.text = "ANDA DI • %s" % station_name.to_upper()
	else:
		var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
		var distance := 0.0
		if is_instance_valid(_barista):
			distance = _barista.global_position.distance_to(target)
		_station_label.text = "TUJUAN - %s" % station_name.to_upper()
		_station_detail.text = "Berjalan ke stasiun yang ditandai di peta - %.1f m" % distance

	if is_instance_valid(_return_cashier_button):
		var near_cashier_now := _is_near_station("cashier", INTERACT_DISTANCE + 0.35)
		var show_return_cashier := (
			not near_cashier_now
			and (
				bool(GameManager.get("last_served_ready_for_cashier"))
				or (GameManager.stage == "waiting" and not GameManager.pickup_orders.is_empty())
			)
		)
		_return_cashier_button.visible = show_return_cashier
		if show_return_cashier:
			var near_pickup_now := _is_near_station("pickup", INTERACT_DISTANCE + 0.45)
			if bool(GameManager.get("awaiting_pickup_call")) and near_pickup_now:
				_return_cashier_button.text = "PANGGIL NAMA & KEMBALI KE KASIR"
			else:
				_return_cashier_button.text = "KEMBALI KE MESIN KASIR"

	if is_instance_valid(_take_another_button):
		var show_take_more := GameManager.stage == "accepted" and not GameManager.queued_customers.is_empty() and GameManager.batch_orders.size() < 4
		_take_another_button.visible = show_take_more
		if show_take_more:
			var next_cust: Node3D = GameManager.queued_customers[0]
			var next_preview: Dictionary = GameManager.call("get_customer_preview_order", next_cust) if GameManager.has_method("get_customer_preview_order") else {}
			var next_drink := str(next_preview.get("drink", "Order"))
			var same_tag := " [BATCH SAMA!]" if next_drink == str(GameManager.current_order.get("drink", "")) else ""
			_take_another_button.text = "+ AMBIL ORDER LAGI (%s%s)" % [next_drink, same_tag]

	var batch_cnt := int(GameManager.call("get_same_drink_batch_count")) if GameManager.has_method("get_same_drink_batch_count") else 1
	match GameManager.stage:
		"waiting":
			if not GameManager.shop_is_open:
				_primary_button.text = "TOKO TUTUP"
			elif GameManager.active_customer == null:
				_primary_button.text = "MENUNGGU PELANGGAN"
			else:
				_primary_button.text = "AMBIL PESANAN" if near else "JALAN KE KASIR"
		"accepted":
			var target_st_lbl := station_name.to_upper()
			if batch_cnt >= 2:
				_primary_button.text = ("MULAI & AMBIL GELAS (BATCH x%d)" % batch_cnt) if near else ("JALAN KE %s (BATCH x%d)" % [target_st_lbl, batch_cnt])
			else:
				_primary_button.text = "MULAI & AMBIL GELAS" if near else ("JALAN KE %s" % target_st_lbl)
		"brewing":
			var steps: Array = GameManager.current_order.get("steps", [])
			var step_label := "LANGKAH RACIKAN"
			if GameManager.current_step < steps.size():
				step_label = str(steps[GameManager.current_step].get("label", step_label))
			_primary_button.text = "LANJUTKAN LANGKAH" if near else "JALAN KE %s" % station_name.to_upper()
			if near:
				var batch_prefix := "[BATCH x%d] " % batch_cnt if batch_cnt >= 2 else ""
				_station_detail.text = "%sLANGKAH %d/%d • %s" % [
					batch_prefix,
					GameManager.current_step + 1,
					steps.size(),
					step_label,
				]
		"ready":
			_primary_button.text = ("TARUH %d KOPI DI MEJA PICK-UP" % batch_cnt if batch_cnt >= 2 else "TARUH KOPI DI MEJA PICK-UP") if near else "JALAN KE MEJA PICKUP"
		"pickup_call":
			var pending_entries: Array = GameManager.get("_pending_pickup_call_entries") if GameManager.get("_pending_pickup_call_entries") is Array else []
			var call_drink := str(GameManager.get("_pending_pickup_call_drink"))
			var call_names := PackedStringArray()
			for pe in pending_entries:
				if pe is Dictionary and not str(pe.get("name", "")).is_empty():
					call_names.append(str(pe["name"]))
			var who_lbl := ", ".join(call_names) if not call_names.is_empty() else "PELANGGAN"
			_station_detail.text = "Kopi sudah diletakkan di Meja Pick-Up. Panggil %s untuk pesanan %s." % [who_lbl, call_drink if not call_drink.is_empty() else "Kopi"]
			_primary_button.text = ("PANGGIL %s • %s" % [who_lbl.to_upper(), call_drink.to_upper()]) if near else "JALAN KE MEJA PICKUP"
	if not near and _has_action():
		_primary_button.text = "JALAN KE %s" % station_name.to_upper()
	var needs_choice := near and not _selector_key.is_empty()
	if is_instance_valid(_choice_card):
		_choice_card.visible = (not _selector_key.is_empty()) and _utility_expanded
	if needs_choice:
		if _selected_choice_index < 0:
			_primary_button.text = "PILIH %s DULU" % _choice_label.text.to_upper()
		else:
			var selected_button := _choice_options.get_child(_selected_choice_index) as Button
			var selected_option := selected_button.text
			_primary_button.text = "KONFIRMASI • %s" % selected_option.to_upper()
	_primary_button.disabled = not _has_action() or (needs_choice and _selected_choice_index < 0)
	_update_auto_direction_button()
	_update_world_station_popup()


func _station_world_popup_anchor(station_id: String) -> Vector3:
	match station_id:
		"cashier":
			return Vector3(-2.20, 1.46, -1.80)
		"cup_rack":
			return Vector3(-1.32, 1.32, -1.80)
		"espresso":
			return Vector3(-0.35, 1.44, -1.82)
		"syrup":
			return Vector3(0.58, 1.38, -1.80)
		"sugar":
			return Vector3(1.22, 1.32, -1.80)
		"milk":
			return Vector3(1.98, 1.38, -1.82)
		"ice":
			return Vector3(2.74, 1.32, -1.80)
		"mixing":
			return Vector3(3.45, 1.32, -1.80)
		"pickup":
			return Vector3(4.55, 1.28, -1.78)
	return Vector3.ZERO


func _on_world_choice_and_execute(choice_idx: int) -> void:
	var prev_station := _required_station()
	_select_choice(choice_idx)
	_execute_current_station_step(prev_station)


func _execute_current_station_step(prev_station: String) -> void:
	if is_instance_valid(_barista) and GameManager.STATION_POSITIONS.has(prev_station):
		if _barista.has_method("face_station"):
			_barista.call("face_station", GameManager.STATION_POSITIONS[prev_station])
	match GameManager.stage:
		"waiting":
			GameManager.accept_customer()
			_set_station_expanded(false, true)
		"accepted":
			GameManager.start_brewing()
			_set_station_expanded(false, true)
		"brewing":
			var choices: Dictionary = {}
			if not _selector_key.is_empty() and not _selector_values.is_empty() and _selected_choice_index >= 0:
				choices[_selector_key] = _selector_values[_selected_choice_index]
			GameManager.perform_next_step(choices)
			_set_station_expanded(false, true)
		"ready":
			if not _selector_key.is_empty() and not _selector_values.is_empty() and _selected_choice_index >= 0:
				GameManager.serve_order(str(_selector_values[_selected_choice_index]), true)
				_set_station_expanded(false, true)
		"pickup_call":
			GameManager.announce_ready_pickup_names()
			_set_station_expanded(true, false)

	var next_station := _required_station()
	if (
		GameManager.stage in ["accepted", "brewing", "ready"]
		and next_station != prev_station
		and is_instance_valid(_barista)
		and GameManager.STATION_POSITIONS.has(next_station)
		and not _is_near_station(next_station, 0.75)
	):
		_barista.call("set_move_target", GameManager.STATION_POSITIONS[next_station], AUTO_DIRECTION_STOP_DISTANCE)
		_set_feedback("Berjalan otomatis ke %s." % GameManager.STATION_LABELS.get(next_station, "stasiun berikutnya"))


func _update_world_station_popup() -> void:
	if not is_instance_valid(_world_context_popup) or not is_instance_valid(_barista):
		return
	if _phone_overlay.visible or _settings_overlay.visible or _academy_modal.visible:
		_world_context_popup.visible = false
		return
	var station_id := _required_station()
	var near := _is_near_station(station_id)
	if not near or not _has_action():
		_world_context_popup.visible = false
		return

	var sig := "%s|%s|%d|%s|%d" % [
		GameManager.stage,
		station_id,
		GameManager.current_step,
		_selector_key,
		_choice_options.get_child_count(),
	]
	if sig != _world_popup_signature:
		_world_popup_signature = sig
		for child in _world_context_buttons.get_children():
			child.queue_free()

		if not _selector_key.is_empty() and _choice_options.get_child_count() > 0:
			_world_context_title.text = _choice_label.text
			for idx in range(_choice_options.get_child_count()):
				var src_btn := _choice_options.get_child(idx) as Button
				var opt_btn := _button(src_btn.text, Callable(self, "_on_world_choice_and_execute").bind(idx), true)
				opt_btn.custom_minimum_size = Vector2(76, 34)
				opt_btn.add_theme_font_size_override("font_size", 10)
				_world_context_buttons.add_child(opt_btn)
		else:
			var btn_caption := "Lanjutkan"
			match GameManager.stage:
				"waiting":
					_world_context_title.text = "LAYAR KASIR"
					btn_caption = "✓ Ambil Pesanan"
				"accepted":
					_world_context_title.text = "TEMPAT GELAS"
					btn_caption = "☕ Ambil Gelas"
				"brewing":
					if station_id == "cup_rack":
						_world_context_title.text = "TEMPAT GELAS"
						btn_caption = "☕ Ambil Gelas"
					elif station_id == "mixing":
						_world_context_title.text = "FINISHING BAR"
						btn_caption = "🥄 Aduk & Selesai"
					else:
						_world_context_title.text = str(GameManager.STATION_LABELS.get(station_id, "STASIUN")).to_upper()
						btn_caption = "✓ Proses"
				"pickup_call":
					_world_context_title.text = "MEJA PICK-UP"
					btn_caption = "🔔 Panggil Pelanggan"
			var act_btn := _button(btn_caption, func(): _execute_current_station_step(station_id), true)
			act_btn.custom_minimum_size = Vector2(124, 34)
			act_btn.add_theme_font_size_override("font_size", 10)
			_world_context_buttons.add_child(act_btn)

	_world_context_popup.visible = true
	_world_context_popup.reset_size()
	var viewport := get_viewport()
	var cam := viewport.get_camera_3d() if viewport != null else null
	var screen_size := viewport.get_visible_rect().size if viewport != null else Vector2(1280, 720)
	var popup_size := _world_context_popup.size
	var screen_pt := screen_size * Vector2(0.48, 0.50)
	if is_instance_valid(cam):
		var anchor_3d := _station_world_popup_anchor(station_id)
		if not cam.is_position_behind(anchor_3d):
			screen_pt = cam.unproject_position(anchor_3d)
	_world_context_popup.position = Vector2(
		clampf(screen_pt.x - popup_size.x * 0.5, screen_size.x * 0.28, maxf(screen_size.x * 0.29, screen_size.x * 0.68 - popup_size.x)),
		clampf(screen_pt.y - popup_size.y - 12.0, screen_size.y * 0.22, screen_size.y * 0.72)
	)


func _has_action() -> bool:
	match GameManager.stage:
		"waiting":
			return GameManager.shop_is_open and GameManager.active_customer != null
		"accepted", "brewing", "ready", "pickup_call":
			return true
	return false


func _on_primary_action() -> void:
	if not _quick_zone_override.is_empty() and GameManager.ZONE_DESTINATIONS.has(_quick_zone_override):
		if is_instance_valid(_barista):
			var ztarget: Vector3 = GameManager.ZONE_DESTINATIONS[_quick_zone_override]
			_barista.call("set_move_target", ztarget, 0.75)
			_set_station_expanded(false, true)
			_set_feedback("Berjalan menuju %s." % GameManager.ZONE_LABELS.get(_quick_zone_override, "area"))
		return
	var station_id := _required_station()
	if not _is_near_station(station_id):
		if is_instance_valid(_barista):
			var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
			_barista.call("set_move_target", target, AUTO_DIRECTION_STOP_DISTANCE)
			_set_station_expanded(false, true)
			_set_feedback("Berjalan otomatis ke %s." % GameManager.STATION_LABELS.get(station_id, "stasiun"))
		return
	if not _selector_key.is_empty() and _selected_choice_index < 0:
		_set_feedback("Pilih opsi racikan sebelum melanjutkan.")
		return
	_execute_current_station_step(station_id)


func _on_take_another_order_pressed() -> void:
	if not _is_near_station("cashier", INTERACT_DISTANCE + 0.35):
		if is_instance_valid(_barista):
			var cashier_pos: Vector3 = GameManager.STATION_POSITIONS.get("cashier", Vector3.ZERO)
			_barista.call("set_move_target", cashier_pos, AUTO_DIRECTION_STOP_DISTANCE)
			_set_feedback("Kembali ke Kasir untuk mengambil pesanan berikutnya.")
		return
	if GameManager.has_method("take_another_order"):
		GameManager.call("take_another_order")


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


func _update_dock_badges() -> void:
	if is_instance_valid(_dock_day_button):
		_dock_day_button.text = "📣\n%d HARI" % maxi(1, GameManager.day_count)
	var active_orders_cnt := GameManager.pickup_orders.size() + (1 if not GameManager.current_order.is_empty() else 0) + GameManager.queued_customers.size()
	if is_instance_valid(_dock_ledger_badge_label):
		_dock_ledger_badge_label.text = str(active_orders_cnt)
		(_dock_ledger_badge_label.get_parent() as Control).visible = active_orders_cnt > 0
	if is_instance_valid(_pickup_toggle):
		_pickup_toggle.text = "📒\nBUKU ORDER"
	if is_instance_valid(_phone_badge_label):
		var claim_n := 1 if (GameManager.has_method("has_unclaimed_completed_mission") and bool(GameManager.call("has_unclaimed_completed_mission"))) else 0
		var p_cnt := maxi(1, claim_n + GameManager.queued_customers.size())
		_phone_badge_label.text = str(p_cnt)


func _refresh() -> void:
	if not is_instance_valid(_header_label):
		return
	_business_label.text = GameManager.business_name
	_player_label.text = GameManager.display_name
	_update_clock_labels()
	_shop_button.text = "TUTUP" if GameManager.shop_is_open else "BUKA"
	_header_label.text = "Lv.%d • Hari %d • Rp %s" % [
		GameManager.player_level,
		GameManager.day_count,
		_format_money(GameManager.cash),
	]
	if is_instance_valid(_top_vip_badge_label):
		var tier_txt := str(GameManager.get("supporter_tier_label"))
		if tier_txt.is_empty():
			tier_txt = "VIP SUPPORTER"
		_top_vip_badge_label.text = "👑 %s" % tier_txt
	if is_instance_valid(_top_reputation_stars_label):
		var filled_stars := clampi(int(round(float(GameManager.reputation) / 20.0)), 1, 5)
		var star_txt := ""
		for s_idx in range(5):
			star_txt += "★" if s_idx < filled_stars else "☆"
		_top_reputation_stars_label.text = "%s %d" % [star_txt, GameManager.reputation]
	if is_instance_valid(_top_energy_label) and is_instance_valid(_top_energy_bar):
		var max_st := maxi(1, GameManager.max_stamina)
		var pct := clampi(roundi(float(GameManager.stamina) * 100.0 / float(max_st)), 0, 100)
		_top_energy_label.text = "ENERGI %d%%" % pct
		_top_energy_bar.ratio = float(pct) / 100.0
		_top_energy_bar.queue_redraw()
	if is_instance_valid(_level_pill_label):
		_level_pill_label.text = str(maxi(GameManager.business_level, GameManager.player_level))
	if is_instance_valid(_day_pill_label):
		_day_pill_label.text = "Hari %d" % GameManager.day_count
	if is_instance_valid(_cash_pill_label):
		_cash_pill_label.text = "Rp%s" % _format_money(GameManager.cash)
	if is_instance_valid(_top_qris_label):
		_top_qris_label.text = "QRIS Rp%s" % _format_money(int(GameManager.gross_revenue))
	if is_instance_valid(_mission_quick_button):
		var claim_ready := GameManager.has_method("has_unclaimed_completed_mission") and bool(GameManager.call("has_unclaimed_completed_mission"))
		var m_prog := int(GameManager.get("mission_progress"))
		var m_targ := maxi(1, int(GameManager.get("mission_target")))
		if claim_ready:
			_mission_quick_button.text = "★ KLAIM MISI!"
		else:
			_mission_quick_button.text = "LEVEL KEDAI • %d/%d MISI" % [m_prog, m_targ]
		if is_instance_valid(_top_mission_progress_bar):
			_top_mission_progress_bar.ratio = clampf(float(m_prog) / float(m_targ), 0.0, 1.0)
			_top_mission_progress_bar.queue_redraw()

	var accepted_queue_cnt := GameManager.batch_orders.size()
	_queue_toggle.text = "ANTREAN (%d) %s" % [
		accepted_queue_cnt,
		"▴" if _queue_expanded else "▾",
	]
	_update_dock_badges()
	_refresh_active_order_card_header()
	if not GameManager.current_order.is_empty():
		_refresh_large_recipe_modal(GameManager.current_order)

	_configure_choice()
	_update_queue_list()
	_update_pickup_list()
	_update_action_state()
	_update_recipe_modal_visibility()
	_layout_ui()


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


func _make_compact_task_chip(icon_path: String, text_str: String) -> HBoxContainer:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 3)
	item.alignment = BoxContainer.ALIGNMENT_CENTER
	item.add_child(_icon_rect(icon_path, Vector2(14, 14)))
	var lbl := _label(text_str, 7, TEXT_PRIMARY)
	item.add_child(lbl)
	return item


func _refresh_large_recipe_modal(order: Dictionary) -> void:
	if not is_instance_valid(_recipe_modal_panel) or order.is_empty():
		return
	var serving_short := "Dine-in" if str(order.get("serving", "dine_in")) == "dine_in" else "Takeaway"
	_recipe_modal_title.text = "%s • %s (%s)" % [
		order.get("drink", "Kopi"),
		order.get("customer_name", "Tamu"),
		serving_short,
	]
	if is_instance_valid(_recipe_strip_row):
		for child in _recipe_strip_row.get_children():
			child.queue_free()
		_recipe_strip_row.add_child(_make_compact_task_chip(
			ICON_PATHS["espresso"],
			"%s %dx" % ["SO" if str(order.get("coffee_bean", "")).contains("Single") else "HB", int(order.get("shots", 1))]
		))
		if int(order.get("syrup_pumps", 0)) > 0:
			_recipe_strip_row.add_child(_make_compact_task_chip(ICON_PATHS["syrup"], "Syr %d" % int(order.get("syrup_pumps", 0))))
		_recipe_strip_row.add_child(_make_compact_task_chip(ICON_PATHS["sugar"], "Gula %d" % int(order.get("sugar_level", 0))))
		if int(order.get("milk_temp", 0)) > 0:
			_recipe_strip_row.add_child(_make_compact_task_chip(
				ICON_PATHS["milk"],
				"%s %d°" % [str(order.get("milk_type", "FC")).substr(0, 3), int(order.get("milk_temp", 60))]
			))
		_recipe_strip_row.add_child(_make_compact_task_chip(ICON_PATHS["ice"], "Es %d" % int(order.get("ice_level", 0))))


func _update_queue_list() -> void:
	if not is_instance_valid(_queue_list):
		return
	var signature_parts: PackedStringArray = []
	for entry in GameManager.batch_orders:
		var order: Dictionary = entry.get("order", {})
		var customer_name := str(order.get("customer_name", "Pelanggan"))
		signature_parts.append("B:%s:%s" % [customer_name, order.get("drink", "Kopi")])
	var signature := "|".join(signature_parts)
	if signature == _queue_signature and _queue_list.get_child_count() > 0:
		return
	_queue_signature = signature
	for child in _queue_list.get_children():
		child.queue_free()
	if GameManager.batch_orders.is_empty():
		_queue_list.add_child(_label("Belum ada pesanan diterima. Klik Ambil Pesanan di kasir.", 11, TEXT_MUTED))
		return
	for entry in GameManager.batch_orders:
		var order: Dictionary = entry.get("order", {})
		var customer: Node3D = entry.get("customer", null)
		var customer_name := str(order.get("customer_name", "Pelanggan"))
		var task_button := _button(
			"%s • %s" % [customer_name, order.get("drink", "Kopi")],
			Callable(self, "_show_queued_task").bind(customer) if is_instance_valid(customer) else Callable(),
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
	_choice_card.visible = (not config_key.is_empty()) and _utility_expanded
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
