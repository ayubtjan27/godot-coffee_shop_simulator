extends CanvasLayer

const JOYSTICK_SCRIPT = preload("res://scripts/virtual_joystick.gd")
const INTERACT_DISTANCE := 1.65
const PANEL_COLOR := Color(0.035, 0.075, 0.06, 0.93)
const PANEL_BORDER := Color(0.48, 0.63, 0.48, 0.82)
const TEXT_PRIMARY := Color(0.96, 0.94, 0.86)
const TEXT_MUTED := Color(0.66, 0.75, 0.68)
const ACCENT := Color(0.82, 0.69, 0.43)

class CafeMap extends Control:
	var player_position := Vector3.ZERO
	var target_station := ""
	var expanded := false

	func _draw() -> void:
		var map_rect := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		if map_rect.size.x <= 0.0 or map_rect.size.y <= 0.0:
			return
		draw_rect(map_rect, Color(0.08, 0.13, 0.105, 0.98), true)
		draw_rect(map_rect, Color(0.38, 0.49, 0.38, 0.75), false, 1.0)
		var floor_rect := Rect2(map_rect.position + Vector2(8, 8), map_rect.size - Vector2(16, 16))
		draw_rect(floor_rect, Color(0.61, 0.55, 0.42, 0.9), true)
		_draw_world_box(floor_rect, Vector2(-4.6, -1.36), Vector2(4.6, -0.14), Color(0.25, 0.16, 0.1))
		_draw_world_box(floor_rect, Vector2(-6.0, 1.8), Vector2(0.7, 3.25), Color(0.22, 0.31, 0.22))
		_draw_world_box(floor_rect, Vector2(4.1, 0.05), Vector2(6.2, 0.91), Color(0.56, 0.37, 0.22))
		_draw_world_box(floor_rect, Vector2(-0.9, -6.8), Vector2(2.2, -6.3), Color(0.18, 0.2, 0.17))
		_draw_world_box(floor_rect, Vector2(-0.85, 4.2), Vector2(0.85, 4.9), Color(0.32, 0.22, 0.13))
		var station_positions: Dictionary = GameManager.STATION_POSITIONS
		for station_id in station_positions:
			var point := _world_to_map(floor_rect, station_positions[station_id])
			if station_id == target_station:
				draw_arc(point, 8.0, 0.0, TAU, 28, ACCENT, 2.0)
			draw_circle(point, 3.5, ACCENT if station_id == target_station else Color(0.14, 0.35, 0.25))
			if expanded:
				draw_string(
					ThemeDB.fallback_font,
					point + Vector2(6, 4),
					str(GameManager.STATION_LABELS[station_id]),
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					10,
					TEXT_PRIMARY
				)
		var player_point := _world_to_map(floor_rect, player_position)
		draw_circle(player_point, 5.0, Color(0.32, 0.72, 0.94))
		draw_arc(player_point, 7.5, 0.0, TAU, 24, Color(0.06, 0.13, 0.18), 1.5)

	func _draw_world_box(rect: Rect2, top_left: Vector2, bottom_right: Vector2, color: Color) -> void:
		var first := _world_to_map(rect, Vector3(top_left.x, 0, top_left.y))
		var second := _world_to_map(rect, Vector3(bottom_right.x, 0, bottom_right.y))
		draw_rect(Rect2(first, second - first), color, true)

	func _world_to_map(rect: Rect2, world_position: Vector3) -> Vector2:
		return rect.position + Vector2(
			(world_position.x + 7.0) / 14.0 * rect.size.x,
			(world_position.z + 7.0) / 14.0 * rect.size.y
		)


var _barista: CharacterBody3D
var _safe_area: Control
var _header_label: Label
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
var _utility_button: Button
var _choice_label: Label
var _choice_selector: OptionButton
var _primary_button: Button
var _feedback_label: Label
var _order_panel: PanelContainer
var _pickup_panel: PanelContainer
var _map_panel: PanelContainer
var _map_board: CafeMap
var _map_button: Button
var _phone_button: Button
var _phone_panel: PanelContainer
var _settings_button: Button
var _map_expanded := false
var _queue_expanded := true
var _utility_expanded := true
var _phone_open := false
var _buy_button: Button
var _selector_key := ""
var _selector_values: Array = []
var _layout_clock := 0.0
var _choice_rebuild_key := ""
var _pickup_signature := ""
var _queue_signature := ""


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
	if is_instance_valid(_barista):
		_map_board.player_position = _barista.global_position
	_map_board.target_station = _required_station()
	_map_board.queue_redraw()
	_update_action_state()
	_update_pickup_list()


func set_barista(barista: CharacterBody3D) -> void:
	_barista = barista
	if is_instance_valid(_safe_area):
		_add_joystick()


func _build_ui() -> void:
	_safe_area = Control.new()
	_safe_area.name = "SafeArea"
	_safe_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_safe_area)

	var header := _panel(_safe_area, 0.02, 0.025, 0.98, 0.145)
	var header_margin := _margin(header, 12, 4, 12, 4)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	header_margin.add_child(header_row)
	var brand_column := VBoxContainer.new()
	brand_column.add_theme_constant_override("separation", 0)
	header_row.add_child(brand_column)
	var brand := _label("BEAN & BLOOM", 17, ACCENT)
	brand_column.add_child(brand)
	brand_column.add_child(_label("COFFEE HOUSE", 10, TEXT_MUTED))
	_add_separator(header_row, true)
	_shop_button = _button("BUKA TOKO", _on_toggle_open, false)
	_shop_button.custom_minimum_size.x = 110
	header_row.add_child(_shop_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)
	_header_label = _label("", 13, TEXT_PRIMARY)
	_header_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	header_row.add_child(_header_label)
	_buy_button = _button("RESTOCK", GameManager.buy_supplies, false)
	_buy_button.custom_minimum_size.x = 88
	header_row.add_child(_buy_button)
	_settings_button = _button("⚙", _toggle_phone, false)
	_settings_button.custom_minimum_size.x = 44
	header_row.add_child(_settings_button)

	_order_panel = _panel(_safe_area, 0.02, 0.17, 0.30, 0.56)
	var order_content := _margin(_order_panel, 14, 10, 14, 10)
	var order_column := VBoxContainer.new()
	order_column.add_theme_constant_override("separation", 3)
	order_content.add_child(order_column)
	var order_header := HBoxContainer.new()
	order_header.add_child(_label("PESANAN AKTIF", 10, ACCENT))
	var order_header_spacer := Control.new()
	order_header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_header.add_child(order_header_spacer)
	_queue_toggle = _button("ANTREAN (0) ▾", _toggle_queue, false)
	_queue_toggle.custom_minimum_size = Vector2(115, 30)
	order_header.add_child(_queue_toggle)
	order_column.add_child(order_header)
	_order_name = _label("Menunggu pelanggan", 15, TEXT_PRIMARY)
	order_column.add_child(_order_name)
	_order_detail = _label("Pesanan pelanggan akan muncul di sini.", 11, TEXT_MUTED)
	_order_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_column.add_child(_order_detail)
	var queue_scroll := ScrollContainer.new()
	queue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	queue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	order_column.add_child(queue_scroll)
	_queue_list = VBoxContainer.new()
	_queue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_queue_list.add_theme_constant_override("separation", 3)
	queue_scroll.add_child(_queue_list)

	_pickup_panel = _panel(_safe_area, 0.32, 0.17, 0.71, 0.43)
	var pickup_content := _margin(_pickup_panel, 12, 9, 12, 9)
	var pickup_column := VBoxContainer.new()
	pickup_column.add_theme_constant_override("separation", 5)
	pickup_content.add_child(pickup_column)
	pickup_column.add_child(_label("MEJA PICKUP", 10, ACCENT))
	_pickup_list = VBoxContainer.new()
	_pickup_list.add_theme_constant_override("separation", 4)
	pickup_column.add_child(_pickup_list)

	_map_panel = _panel(_safe_area, 0.78, 0.17, 0.98, 0.45)
	var map_content := _margin(_map_panel, 8, 6, 8, 8)
	var map_column := VBoxContainer.new()
	map_column.add_theme_constant_override("separation", 4)
	map_content.add_child(map_column)
	var map_header := HBoxContainer.new()
	map_column.add_child(map_header)
	map_header.add_child(_label("PETA • INTERIOR", 10, ACCENT))
	var map_spacer := Control.new()
	map_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_header.add_child(map_spacer)
	_map_button = _button("BESAR", _toggle_map, false)
	_map_button.custom_minimum_size = Vector2(66, 28)
	map_header.add_child(_map_button)
	_map_board = CafeMap.new()
	_map_board.custom_minimum_size = Vector2(130, 76)
	_map_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_column.add_child(_map_board)

	_phone_button = _button("HP", _toggle_phone, false)
	_phone_button.anchor_left = 0.19
	_phone_button.anchor_top = 0.82
	_phone_button.anchor_right = 0.27
	_phone_button.anchor_bottom = 0.98
	_phone_button.offset_left = 0
	_phone_button.offset_top = 0
	_phone_button.offset_right = 0
	_phone_button.offset_bottom = 0
	_phone_button.custom_minimum_size = Vector2(60, 48)
	_safe_area.add_child(_phone_button)

	_phone_panel = _panel(_safe_area, 0.18, 0.48, 0.43, 0.81)
	_phone_panel.visible = false
	var phone_content := _margin(_phone_panel, 10, 8, 10, 8)
	var phone_column := VBoxContainer.new()
	phone_column.add_theme_constant_override("separation", 5)
	phone_content.add_child(phone_column)
	phone_column.add_child(_label("APLIKASI KEDAI", 10, ACCENT))
	phone_column.add_child(_button("PETA INTERIOR", _toggle_map, false))
	phone_column.add_child(_button("BELI STOK", GameManager.buy_supplies, false))
	phone_column.add_child(_button("TUTUP TELEPON", _toggle_phone, false))

	_station_panel = _panel(_safe_area, 0.47, 0.63, 0.98, 0.98)
	var station_content := _margin(_station_panel, 14, 8, 14, 10)
	var station_column := VBoxContainer.new()
	station_column.add_theme_constant_override("separation", 4)
	station_content.add_child(station_column)
	var station_header := HBoxContainer.new()
	_station_label = _label("STASIUN", 10, ACCENT)
	station_header.add_child(_station_label)
	var station_spacer := Control.new()
	station_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_header.add_child(station_spacer)
	_utility_button = _button("MENU ▾", _toggle_utility, false)
	_utility_button.custom_minimum_size = Vector2(82, 30)
	station_header.add_child(_utility_button)
	station_column.add_child(station_header)
	_station_body = VBoxContainer.new()
	_station_body.add_theme_constant_override("separation", 4)
	station_column.add_child(_station_body)
	_station_detail = _label("", 12, TEXT_MUTED)
	_station_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_station_body.add_child(_station_detail)
	var choice_row := HBoxContainer.new()
	choice_row.add_theme_constant_override("separation", 8)
	_station_body.add_child(choice_row)
	_choice_label = _label("", 12, TEXT_PRIMARY)
	_choice_label.custom_minimum_size.x = 110
	choice_row.add_child(_choice_label)
	_choice_selector = OptionButton.new()
	_choice_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice_row.add_child(_choice_selector)
	_primary_button = _button("INTERAKSI", _on_primary_action, true)
	_primary_button.custom_minimum_size.y = 46
	_station_body.add_child(_primary_button)

	var feedback_panel := _panel(_safe_area, 0.32, 0.46, 0.71, 0.57)
	var feedback_margin := _margin(feedback_panel, 12, 4, 12, 4)
	_feedback_label = _label("", 12, Color(0.94, 0.84, 0.6))
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_margin.add_child(_feedback_label)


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
	joystick.input_changed.connect(Callable(_barista, "set_move_input"))
	_safe_area.add_child(joystick)
	_layout_ui()


func _layout_ui() -> void:
	if not is_instance_valid(_safe_area):
		return
	var screen_size := get_viewport().get_visible_rect().size
	if screen_size.y < 440.0:
		_order_panel.anchor_bottom = 0.56
		_pickup_panel.anchor_bottom = 0.5
	else:
		_order_panel.anchor_bottom = 0.56
		_pickup_panel.anchor_bottom = 0.43
	var joystick := _safe_area.get_node_or_null("MovementJoystick") as Control
	if is_instance_valid(joystick):
		var diameter := clampf(minf(screen_size.x, screen_size.y) * 0.31, 126.0, 154.0)
		joystick.offset_left = 18
		joystick.offset_top = -diameter - 18
		joystick.offset_right = diameter + 18
		joystick.offset_bottom = -18
	if _map_expanded:
		_map_panel.anchor_left = 0.74
		_map_panel.anchor_top = 0.17
		_map_panel.anchor_right = 0.98
		_map_panel.anchor_bottom = 0.51 if screen_size.y < 440.0 else 0.59
	else:
		_map_panel.anchor_left = 0.78
		_map_panel.anchor_top = 0.17
		_map_panel.anchor_right = 0.98
		_map_panel.anchor_bottom = 0.45
	_map_board.custom_minimum_size.y = 50 if screen_size.y < 440.0 else 76
	_station_panel.anchor_top = (
		0.82 if screen_size.y < 440.0 else 0.86
	) if not _utility_expanded else (
		0.55 if screen_size.y < 440.0 else 0.63
	)
	_map_board.expanded = _map_expanded
	_map_board.queue_redraw()


func _toggle_map() -> void:
	_map_expanded = not _map_expanded
	_map_button.text = "KECIL" if _map_expanded else "BESAR"
	_layout_ui()


func _toggle_queue() -> void:
	_queue_expanded = not _queue_expanded
	_queue_list.visible = _queue_expanded
	_queue_toggle.text = "ANTREAN (%d) %s" % [
		GameManager.queued_customers.size(),
		"▴" if _queue_expanded else "▾",
	]
	_layout_ui()


func _toggle_utility() -> void:
	_utility_expanded = not _utility_expanded
	_station_body.visible = _utility_expanded
	_utility_button.text = "MENU ▾" if _utility_expanded else "MENU ▴"
	_layout_ui()


func _toggle_phone() -> void:
	_phone_open = not _phone_open
	_phone_panel.visible = _phone_open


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
	button.add_theme_font_size_override("font_size", 12 if primary else 10)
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
				"espresso":
					return "espresso"
				"milk":
					return "milk"
				"syrup":
					return "syrup"
				_:
					return "mixing"
		"ready":
			return "pickup"
	return "cashier"


func _is_near_station(station_id: String) -> bool:
	if not is_instance_valid(_barista):
		return false
	var target: Vector3 = GameManager.STATION_POSITIONS.get(station_id, Vector3.ZERO)
	var player_position := _barista.global_position
	player_position.y = 0
	target.y = 0
	return player_position.distance_to(target) <= INTERACT_DISTANCE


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
				_station_detail.text = step_label
		"ready":
			_primary_button.text = "PANGGIL PESANAN" if near else "KE MEJA PICKUP"
	_primary_button.disabled = not near or not _has_action()


func _has_action() -> bool:
	match GameManager.stage:
		"waiting":
			return GameManager.shop_is_open and GameManager.active_customer != null
		"accepted", "brewing", "ready":
			return true
	return false


func _on_primary_action() -> void:
	match GameManager.stage:
		"waiting":
			GameManager.accept_customer()
		"accepted":
			GameManager.start_brewing()
		"brewing":
			var choices: Dictionary = {}
			if not _selector_key.is_empty() and not _selector_values.is_empty():
				choices[_selector_key] = _selector_values[_choice_selector.selected]
			GameManager.perform_next_step(choices)
		"ready":
			if not _selector_key.is_empty() and not _selector_values.is_empty():
				GameManager.serve_order(str(_selector_values[_choice_selector.selected]))


func _on_toggle_open() -> void:
	GameManager.set_shop_open(not GameManager.shop_is_open)


func _set_feedback(message: String) -> void:
	_feedback_label.text = message


func _refresh() -> void:
	if not is_instance_valid(_header_label):
		return
	_shop_button.text = "TUTUP TOKO" if GameManager.shop_is_open else "BUKA TOKO"
	_header_label.text = "Lv %d • Hari %d • Rp %s • ⭐ %d • Biji %d • Susu %d" % [
		GameManager.player_level,
		GameManager.day_count,
		_format_money(GameManager.cash),
		GameManager.reputation,
		GameManager.coffee_stock,
		GameManager.milk_stock,
	]
	_queue_toggle.text = "ANTREAN (%d) %s" % [
		GameManager.queued_customers.size(),
		"▴" if _queue_expanded else "▾",
	]
	_buy_button.disabled = GameManager.cash < 8000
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
		_queue_list.add_child(_label("Belum ada pesanan lain.", 10, TEXT_MUTED))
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
		task_button.custom_minimum_size.y = 32
		_queue_list.add_child(task_button)


func _configure_choice() -> void:
	var option_data: Dictionary = {}
	if GameManager.stage == "brewing":
		var steps: Array = GameManager.current_order.get("steps", [])
		if GameManager.current_step < steps.size():
			var step: Dictionary = steps[GameManager.current_step]
			var kind := str(step.get("kind", ""))
			match kind:
				"espresso":
					option_data = {"key": "shots", "label": "Shot", "options": ["Single", "Double"], "values": [1, 2]}
				"syrup":
					option_data = {"key": "syrup_pumps", "label": "Pump sirup", "options": ["0", "1", "2", "3"], "values": [0, 1, 2, 3]}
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
	_choice_label.text = str(option_data.get("label", ""))
	_choice_selector.clear()
	_choice_selector.visible = not config_key.is_empty()
	_choice_label.visible = not config_key.is_empty()
	for index in range(option_data.get("options", []).size()):
		_choice_selector.add_item(str(option_data["options"][index]))
		_choice_selector.set_item_metadata(index, _selector_values[index])
	if _choice_selector.item_count > 0:
		_choice_selector.select(0)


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
		var empty_label := _label("Belum ada minuman siap.", 11, TEXT_MUTED)
		_pickup_list.add_child(empty_label)
		return
	var visible_count := mini(GameManager.pickup_orders.size(), 2)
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
		var status := _label(status_text, 11, TEXT_PRIMARY)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(status)
		if bool(pickup.get("started", false)) and not bool(pickup.get("recall_used", false)) and float(pickup.get("elapsed", 0.0)) >= 3.0:
			var pickup_index := index
			var recall_button := _button("PANGGIL", func(): GameManager.recall_pickup(pickup_index), false)
			recall_button.custom_minimum_size = Vector2(76, 30)
			row.add_child(recall_button)
		_pickup_list.add_child(row)
	if GameManager.pickup_orders.size() > visible_count:
		_pickup_list.add_child(_label("+%d pesanan menunggu" % (GameManager.pickup_orders.size() - visible_count), 10, TEXT_MUTED))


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
