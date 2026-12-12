extends Control

const NAV := preload("res://interface/gameplay_nav.gd")
const EQUIPMENT := preload("res://avatar/equipment_data.gd")

var avatar: CharacterBody3D
var cafe: bool = false
var _crouch: Button
var _prone: Button
var _pick: Button
var _use: Button
var _put: Button
var _throw: Button
var _context_row: HBoxContainer
var _inventory: PopupPanel
var _inventory_items: VBoxContainer
var _phone: PopupPanel
var _status: Label
var _message_timer: Timer


func _ready() -> void:
	name = "RoleplayControls"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var posture := HBoxContainer.new()
	posture.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	posture.offset_left = 180
	posture.offset_bottom = -24
	posture.grow_vertical = Control.GROW_DIRECTION_BEGIN
	posture.add_theme_constant_override("separation", 7)
	add_child(posture)
	_crouch = NAV.button("Nunduk", _toggle_stance.bind("crouch"), "crouch")
	_prone = NAV.button("Tiarap", _toggle_stance.bind("prone"), "prone")
	_crouch.toggle_mode = true
	_prone.toggle_mode = true
	posture.add_child(_crouch)
	posture.add_child(_prone)

	var base_row := HBoxContainer.new()
	base_row.alignment = BoxContainer.ALIGNMENT_END
	base_row.add_theme_constant_override("separation", 7)
	_context_row = base_row
	if cafe:
		var dock := VBoxContainer.new()
		dock.name = "RoleplayActionDock"
		dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		dock.anchor_left = 0.575
		dock.anchor_right = 0.575
		dock.offset_right = -10
		dock.offset_bottom = -24
		dock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
		dock.add_theme_constant_override("separation", 7)
		add_child(dock)
		_context_row = HBoxContainer.new()
		_context_row.alignment = BoxContainer.ALIGNMENT_END
		_context_row.add_theme_constant_override("separation", 7)
		dock.add_child(_context_row)
		dock.add_child(base_row)
	else:
		base_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		base_row.offset_right = -20
		base_row.offset_bottom = -24
		base_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		base_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
		add_child(base_row)
	_pick = NAV.button("Ambil", avatar.pickup, "action")
	_use = NAV.button("Action", avatar.perform.bind("Use"), "action")
	_put = NAV.button("Put", avatar.perform.bind("Put"), "put")
	_throw = NAV.button("Throw", avatar.perform.bind("Throw"), "throw")
	base_row.add_child(_pick)
	_context_row.add_child(_use)
	_context_row.add_child(_put)
	_context_row.add_child(_throw)
	base_row.add_child(NAV.button("Lompat", avatar.jump, "jump"))
	base_row.add_child(NAV.button("Inventaris", open_inventory, "inventory"))

	_status = NAV.label("", 18, NAV.PAPER)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_status.offset_left = -260
	_status.offset_right = 260
	_status.offset_top = -150
	_status.offset_bottom = -110
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_shadow_color", Color.BLACK)
	_status.add_theme_constant_override("shadow_offset_y", 2)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	_message_timer = Timer.new()
	_message_timer.one_shot = true
	_message_timer.timeout.connect(func() -> void: _status.text = "")
	add_child(_message_timer)
	avatar.actions_changed.connect(_refresh)
	avatar.item_feedback.connect(_show_message)
	_refresh()


func _toggle_stance(posture: String) -> void:
	avatar.cycle_stance(posture)
	_refresh()


func _show_message(message: String) -> void:
	_status.text = message
	_message_timer.start(2.5)


func _refresh() -> void:
	var equipped: String = avatar.held_item()
	var nearest: String = avatar.nearest_item_name()
	_pick.visible = not nearest.is_empty()
	_pick.tooltip_text = nearest
	_use.visible = not equipped.is_empty()
	_use.disabled = not EQUIPMENT.can_use(equipped)
	_put.visible = not equipped.is_empty()
	_throw.visible = not equipped.is_empty()
	if cafe:
		_context_row.visible = not equipped.is_empty()
	_crouch.set_pressed_no_signal(avatar.stance == "crouch")
	_prone.set_pressed_no_signal(avatar.stance == "prone")
	if is_instance_valid(_inventory) and _inventory.visible:
		_fill_inventory()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not avatar._block_manual_movement:
		if event.physical_keycode == KEY_I:
			open_inventory()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_E and _pick.visible:
			avatar.pickup()
			get_viewport().set_input_as_handled()


func open_inventory() -> void:
	if WorldManager.changing_zone:
		return
	if not is_instance_valid(_inventory):
		_inventory = _new_popup()
		_inventory.popup_hide.connect(avatar.set_controls_blocked.bind(false))
		var column: VBoxContainer = _popup_layout(_inventory, "Inventaris")
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(scroll)
		_inventory_items = VBoxContainer.new()
		_inventory_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_inventory_items.add_theme_constant_override("separation", 8)
		scroll.add_child(_inventory_items)
	_fill_inventory()
	avatar.set_controls_blocked(true)
	_inventory.popup_centered(Vector2i(630, 405))


func _fill_inventory() -> void:
	for node: Node in _inventory_items.get_children():
		_inventory_items.remove_child(node)
		node.queue_free()
	var held: String = avatar.held_item()
	if not held.is_empty():
		var row: HBoxContainer = _item_row("Tangan kanan   •   " + EQUIPMENT.NAMES[held])
		row.add_child(NAV.button("Simpan ke tas", func() -> void:
			_inventory.hide()
			avatar.set_controls_blocked(false)
			avatar.store_held()
		))
	var items: Dictionary = PlayerState.equipment["inventory"]
	if held.is_empty() and items.is_empty():
		_inventory_items.add_child(NAV.label("Tas kosong.", 19, NAV.MUTED))
	for kind: String in items:
		var row: HBoxContainer = _item_row("%s   ×%d" % [EQUIPMENT.NAMES[kind], int(items[kind])])
		if EQUIPMENT.can_use(kind):
			row.add_child(NAV.button("Use", _inventory_action.bind(kind, true), "action"))
		row.add_child(NAV.button("Drop / Buang", _inventory_action.bind(kind, false), "put"))


func _inventory_action(kind: String, use: bool) -> void:
	_inventory.hide()
	avatar.set_controls_blocked(false)
	if use:
		avatar.use_from_inventory(kind)
	else:
		avatar.drop_from_inventory(kind)


func _item_row(caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label: Label = NAV.label(caption, 18)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_inventory_items.add_child(row)
	return row


func open_phone() -> void:
	if not is_instance_valid(_phone):
		_phone = _new_popup()
		_phone.popup_hide.connect(avatar.set_controls_blocked.bind(false))
		var column: VBoxContainer = _popup_layout(_phone, "Smartphone")
		column.add_child(NAV.label("Roleplay Warga Indo", 20, NAV.MUTED))
		column.add_child(NAV.button("Inventaris", func() -> void:
			_phone.hide()
			open_inventory()
		, "inventory"))
		column.add_child(NAV.button("Cloud", func() -> void:
			_phone.hide()
			RoleplayCloud.open_panel(self)
		, "cloud"))
	avatar.set_controls_blocked(true)
	_phone.popup_centered(Vector2i(380, 330))


func _new_popup() -> PopupPanel:
	var window := PopupPanel.new()
	window.add_theme_stylebox_override("panel", NAV.style(NAV.SOLID, NAV.GOLD, 15, 2))
	add_child(window)
	return window


func _popup_layout(window: PopupPanel, title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	window.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var heading: Label = NAV.label(title, 26, NAV.GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	header.add_child(NAV.button("Tutup", window.hide))
	return column
