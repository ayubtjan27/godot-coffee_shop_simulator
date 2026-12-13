extends Node3D

const STAGE := preload("res://world/district_stage.gd")
const AVATAR := preload("res://avatar/avatar.tscn")
const CAFE := preload("res://modules/coffee_shop/scenes/main_cafe.tscn")
const ORIENTATION := preload("res://world/bartender_orientation.gd")
const PUBLIC_ACCESS := preload("res://modules/coffee_shop/scripts/public_access.gd")
const DISTRICT_MAP := preload("res://interface/district_map.gd")
const CONVERSATION := preload("res://interface/conversation_panel.gd")
const ARRIVALS := preload("res://world/coffee_arrivals.gd")
const SPECIAL_NPCS := preload("res://world/special_npc_director.gd")
const AVATAR_CREATOR := preload("res://interface/global_avatar_creator.gd")
const SHIFTS := preload("res://global/bartender_schedule.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")
const JOYSTICK := preload("res://interface/virtual_joystick.gd")
const NAV := preload("res://interface/gameplay_nav.gd")
const RPG := preload("res://interface/rpg_controls.gd")
const SETTINGS := preload("res://interface/global_settings.gd")
const CAMERA_TOUCH := preload("res://interface/camera_touch_area.gd")
const DIRECTIONS := [Vector3(0,2.22,-4.6), Vector3(9.8,2.15,-7.4),
	Vector3(18,2.13,-9.15), Vector3(28,2.13,-11.6)]
const LODGING := Vector3(3.7, 0.08, 2.7)
const MELATI_BOUNDARY := Rect2(8.0, 7.0, 51.0, 37.0)
const OPENING_GRACE_MINUTES := 10
const CITY_WALK_SPEED := 1.90
const CITY_RUN_SPEED := 4.70


var avatar: CharacterBody3D
var _cafe: Node3D
var _orientation: Node3D
var _public_access: Node3D
var _district_map: CanvasLayer
var _lodging_dialogue: CanvasLayer
var _arrivals: Node3D
var _dormitory: Node3D
var _special_npcs: Node3D
var _avatar_creator: CanvasLayer
var _nearby_special_npc: Dictionary = {}
var _navigation_layer: CanvasLayer
var _sign_board: Label3D
var _tutorial: Label
var _notice: Label
var _notice_timeout: Timer
var _duty: bool = false
var _work_mode: bool = false
var _opened_manually: int = -1
var _near_shop: bool = false
var _location: Label
var _clock: Label
var _profile: Label
var _objective: Label
var _interaction: Button
var _joystick: Control
var _action: String = ""
var _meters: int = -1
var _gamepad_moving: bool = false
var _touch_sprint: bool = false
var _nav_root: Control
var _settings: Control


func _ready() -> void:
	position = -WorldManager.CAFE_SITE
	WorldManager.district = self
	var stage: Node3D = STAGE.new()
	stage.unified_district = true
	add_child(stage)
	_dormitory = stage.get_node_or_null("DormitoryDistrict") as Node3D
	_cafe = CAFE.instantiate() as Node3D
	_cafe.top_level = true
	_cafe.district_embedded = true
	add_child(_cafe)
	_cafe.global_position = Vector3.ZERO
	avatar = AVATAR.instantiate()
	avatar.name = "Player"
	avatar.city_mode = true
	avatar.unified_district = true
	var local_arrival: Vector3 = WorldManager.arrival_position + WorldManager.CAFE_SITE if WorldManager.active_zone == PlayerState.CAFE_ZONE else WorldManager.arrival_position
	var old_cafe_point: Vector3 = local_arrival - WorldManager.CAFE_SITE
	var in_hall: bool = PUBLIC_ACCESS.HALL.has_point(Vector2(old_cafe_point.x, old_cafe_point.z))
	var old_suite_bounds := Rect2(-21, -7.4, 14, 8.8)
	var old_manager_suite: bool = old_cafe_point.y >= 6.25 and old_cafe_point.y < 7.0 and old_suite_bounds.has_point(Vector2(old_cafe_point.x, old_cafe_point.z))
	if old_manager_suite or (in_hall and old_cafe_point.y >= 6.25 and old_cafe_point.y < 12.90 and not PlayerState.bartender_employed):
		local_arrival = WorldManager.CAFE_SITE + WorldManager.CAFE_ARRIVAL
	avatar.position = local_arrival
	avatar.walk_speed = CITY_WALK_SPEED
	avatar.run_speed = CITY_RUN_SPEED
	add_child(avatar)
	WorldManager.attach_avatar(avatar)
	_cafe.attach_district_player(avatar)
	_orientation = ORIENTATION.new()
	_orientation.avatar = avatar
	_cafe.add_child(_orientation)
	_orientation.orientation_completed.connect(_on_shift_selected)
	_cafe.environment_builder.district_manager = _orientation.manager
	_public_access = PUBLIC_ACCESS.new()
	_public_access.name = "PublicAccess"
	_public_access.avatar = avatar
	_public_access.manager = _orientation.manager
	_cafe.add_child(_public_access)
	_arrivals = ARRIVALS.new()
	_arrivals.cafe = _cafe
	_cafe.add_child(_arrivals)
	_special_npcs = SPECIAL_NPCS.new()
	_special_npcs.cafe = _cafe
	add_child(_special_npcs)
	_marker(_cafe, "COFFEE SHOP", Vector3(0, 5.77, 5.06), 88, false)
	_sign_board = _marker(_cafe, "", Vector3(0, 2.52, 4.98), 40, false)
	_add_wayfinding()
	_build_hud()
	_district_map = DISTRICT_MAP.new()
	_district_map.avatar = avatar
	_district_map.can_open = func() -> bool: return not avatar._block_manual_movement and not escort_in_progress()
	add_child(_district_map)
	_lodging_dialogue = CONVERSATION.new()
	add_child(_lodging_dialogue)
	_avatar_creator = AVATAR_CREATOR.new()
	_avatar_creator.avatar_node = avatar
	add_child(_avatar_creator)
	PlayerState.avatar_creator_requested.connect(_on_avatar_creator_requested)
	PlayerState.changed.connect(_refresh_profile)
	PlayerState.minute_advanced.connect(_on_minute_advanced)
	GameManager.order_changed.connect(_refresh_tutorial)
	GameManager.customer_served.connect(_tutorial_order_served)
	_update_shift()
	_sync_district_location()
	if PlayerState.avatar_creator_pending and not PlayerState.is_legacy_verification_mode():
		call_deferred("_on_avatar_creator_requested")


func _on_minute_advanced(_value: int) -> void:
	_update_shift()


func _exit_tree() -> void:
	if WorldManager.district == self:
		WorldManager.district = null


func _physics_process(delta: float) -> void:
	if avatar.position.y < -5 and not WorldManager.changing_zone:
		WorldManager.respawn()
		return
	if _public_access.busy:
		_location.text = "Coffee Shop  ·  Lift"
		return
	if _orientation.busy:
		var floor_number: int = clampi(1 + floori((avatar.global_position.y + .13) / 3.23), 1, 4)
		_location.text = "Coffee Shop  ·  Lantai %d" % floor_number
		return
	if WorldManager.changing_zone or _orientation.dialog_visible():
		return
	_sync_district_location()
	if _settings.visible or avatar._block_manual_movement:
		return
	var sticks: PackedInt32Array = Input.get_connected_joypads()
	if not sticks.is_empty():
		var pad: int = sticks[0]
		var move: Vector2 = Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if move.length() > 0.2 or _gamepad_moving:
			_gamepad_moving = move.length() > 0.2
			avatar.set_move_input(move if _gamepad_moving else Vector2.ZERO)
		var right_stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if right_stick.length() > 0.21:
			avatar.orbit_camera(right_stick * delta * 180.0)
	if not _work_mode:
		avatar.set_sprint_input(_touch_sprint or Input.is_key_pressed(KEY_SHIFT))
	_update_objective()


func _update_objective() -> void:
	var at: Vector3 = avatar.global_position
	var manager_at: Vector3 = _orientation.manager.global_position
	var target: Vector3 = manager_at
	var verb: String = "Temui Bu Ratna"
	var next: String = ""
	if not PlayerState.bartender_employed:
		if not _orientation._manager_returning and at.distance_to(manager_at) < 2.15:
			next = "interview"
	elif PlayerState.bartender_shift == 0:
		verb = "Temui Bu Ratna untuk memilih shift"
		if at.distance_to(manager_at) < 2.15 or at.distance_to(ORIENTATION.CASHIER) < 2.10:
			next = "shift"
	else:
		target = Vector3(0, .02, 5.75)
		verb = SHIFTS.LABELS[PlayerState.bartender_shift - 1]
		if _duty and not GameManager.shop_is_open and at.distance_to(target) < 2.40:
			next = "open"
		elif not _orientation._manager_returning and at.distance_to(manager_at) < 1.7:
			next = "contract"
	if not _duty and avatar.position.distance_to(LODGING) < 1.8:
		next = "rest"
	_nearby_special_npc = {}
	if next.is_empty() and is_instance_valid(_dormitory):
		next = str(_dormitory.call("nearest_dorm_action", avatar.position))
	if next.is_empty() and is_instance_valid(_special_npcs):
		var found_npc: Dictionary = _special_npcs.call("nearest_interactable_special_npc", avatar.position)
		if not found_npc.is_empty():
			_nearby_special_npc = found_npc
			next = "special_npc"
	var distance: int = ceili(Vector2(at.x, at.z).distance_to(Vector2(target.x, target.z)))
	if distance != _meters:
		_meters = distance
		_objective.text = "%s   •   %d m" % [verb, distance]
	if next != _action or next == "special_npc":
		_action = next
		_interaction.visible = not next.is_empty()
		var captions := {
			"interview": "BICARA DENGAN BU RATNA",
			"shift": "PILIH SHIFT",
			"open": "BUKA KEDAI",
			"contract": "AKHIRI KONTRAK",
			"rest": "PENGINAPAN",
			"dorm_sleep": "KASUR KAMAR 101  ·  TIDUR",
			"dorm_wardrobe": "LEMARI PAKAIAN",
			"dorm_door": "PINTU KAMAR 101",
		}
		if next == "special_npc":
			_interaction.text = "SAPA %s" % str(_nearby_special_npc.get("name", "WARGA")).to_upper()
		else:
			_interaction.text = str(captions.get(next, ""))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed() or _orientation.busy or _orientation.dialog_visible() or _public_access.busy or _public_access.selecting_floor() or _district_map.is_open() or _lodging_dialogue.is_conversation_open() or (is_instance_valid(_avatar_creator) and _avatar_creator.call("is_open")):
		return
	if event is InputEventKey:
		match event.physical_keycode:
			KEY_E:
				if _public_access.request():
					return
				if not _action.is_empty():
					_interact()
				else:
					avatar.pickup()
			KEY_C:
				WorldManager.cycle_camera()
			KEY_ESCAPE:
				WorldManager.return_to_menu()
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_A:
			if not _public_access.request():
				_interact()
		elif event.button_index == JOY_BUTTON_Y:
			WorldManager.cycle_camera()
		elif event.button_index == JOY_BUTTON_START:
			WorldManager.return_to_menu()


func _add_wayfinding() -> void:
	_marker(self, "CENTRAL HALL", Vector3(0, 3.0, 0.7), 34)
	_marker(self, "PENGINAPAN", LODGING + Vector3.UP * 1.9, 36)
	_marker(self, "JALAN MELATI", Vector3(13.3, 2.0, 8.35), 30)
	_marker(self, "TAMAN MELATI", Vector3(24.5, 2.05, 19.85), 32)
	for index: int in range(DIRECTIONS.size()):
		var text: String = "↑  COFFEE SHOP" if index != 1 else "→  COFFEE SHOP"
		_marker(self, text, DIRECTIONS[index], 30)


func _marker(parent: Node3D, text: String, at: Vector3, font_size: int, billboard: bool = true) -> Label3D:
	var marker := Label3D.new()
	marker.text = text
	marker.position = at
	marker.font = STYLE.display_font()
	marker.font_size = font_size
	marker.outline_size = 8
	marker.pixel_size = 0.005
	marker.modulate = STYLE.PAPER
	marker.outline_modulate = Color("#142021")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	marker.visibility_range_end = 41.0
	parent.add_child(marker)
	return marker


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RoleplayNavigation"
	_navigation_layer = layer
	add_child(layer)
	_nav_root = Control.new()
	_nav_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_nav_root)
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)

	var camera_touch: Control = CAMERA_TOUCH.new()
	camera_touch.mouse_filter = Control.MOUSE_FILTER_PASS
	camera_touch.anchor_left = 0.52
	camera_touch.anchor_top = 0.16
	camera_touch.anchor_right = 1.0
	camera_touch.anchor_bottom = 0.78
	camera_touch.orbit_requested.connect(avatar.orbit_camera)
	camera_touch.pinch_zoom_requested.connect(avatar.apply_pinch_zoom)
	_nav_root.add_child(camera_touch)

	var upper: HBoxContainer = NAV.top_row(_nav_root)
	_clock = NAV.label(PlayerState.formatted_time(), 26)
	upper.add_child(_clock)
	PlayerState.minute_advanced.connect(_update_clock)
	upper.add_child(VSeparator.new())
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	upper.add_child(lines)
	_location = NAV.label("Central Hall" if absf(avatar.position.x) < 6.0 and absf(avatar.position.z) < 5.0 else "Distrik Pusat", 23, NAV.GOLD)
	lines.add_child(_location)
	_objective = NAV.label("", 17, NAV.MUTED)
	lines.add_child(_objective)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper.add_child(space)
	_profile = NAV.label("", 19)
	upper.add_child(_profile)
	upper.add_child(NAV.button("Kamera", WorldManager.cycle_camera, "camera"))
	_settings = SETTINGS.new()
	_settings.avatar = avatar
	var gear: Button = NAV.button("", _settings._toggle_settings, "settings")
	gear.tooltip_text = "Pengaturan"
	upper.add_child(gear)

	var dock: HBoxContainer = NAV.bottom_dock(_nav_root)
	dock.anchor_top = 0.755
	dock.anchor_bottom = 0.835
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction = NAV.button("", _interact, "", true)
	_interaction.hide()
	dock.add_child(_interaction)

	_joystick = JOYSTICK.new()
	_joystick.name = "MovementJoystick"
	_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 52
	_joystick.offset_right = 256
	_joystick.offset_top = -308
	_joystick.offset_bottom = -104
	_joystick.input_changed.connect(avatar.set_move_input)
	_joystick.sprint_changed.connect(func(pressed: bool) -> void: _touch_sprint = pressed)
	_nav_root.add_child(_joystick)
	var controls: Control = RPG.new()
	controls.avatar = avatar
	_nav_root.add_child(controls)
	var phone: Button = NAV.phone_button(controls.open_phone)
	_nav_root.add_child(phone)
	NAV.position_phone(phone)
	_nav_root.add_child(_settings)
	_settings.visibility_changed.connect(func() -> void: avatar.set_controls_blocked(_settings.visible))
	var info := CanvasLayer.new()
	info.layer = 5
	add_child(info)
	_notice = _status_line(info, -273.0)
	_tutorial = _status_line(info, -220.0)
	_notice_timeout = Timer.new()
	_notice_timeout.one_shot = true
	_notice_timeout.timeout.connect(func() -> void: _notice.text = "")
	add_child(_notice_timeout)
	_refresh_profile()


func _update_clock(_minute: int) -> void:
	_clock.text = PlayerState.formatted_time()


func _fit_safe_area() -> void:
	_nav_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var insets: Vector4 = NAV.safe_insets(get_viewport())
	_nav_root.offset_left = insets.x
	_nav_root.offset_top = insets.y
	_nav_root.offset_right = -insets.z
	_nav_root.offset_bottom = -insets.w


func _status_line(layer: CanvasLayer, top: float) -> Label:
	var status: Label = STYLE.label("", 18, STYLE.PAPER, true)
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	status.offset_left = -395
	status.offset_right = 395
	status.offset_top = top
	status.offset_bottom = top + 62
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_outline_color", Color("#090c0b"))
	status.add_theme_constant_override("outline_size", 9)
	layer.add_child(status)
	return status


func _refresh_profile() -> void:
	_profile.text = STYLE.readout()
	_meters = -1


func _sync_district_location() -> void:
	var previous: String = WorldManager.active_zone
	var zone: String = PlayerState.CITY_ZONE
	var at: Vector3 = avatar.global_position
	var public_floor: bool = _public_access.covers(at)
	var cafe_interior: bool = PUBLIC_ACCESS.HALL.has_point(Vector2(at.x, at.z)) or (at.z < 4.85 and at.z > -7.0 and at.x > -19.0 and at.x < -7.0)
	var near_shop: bool = cafe_interior or at.distance_to(Vector3(0, .02, 5.75)) < 4.0
	if near_shop != _near_shop:
		_near_shop = near_shop
		_update_shift()
	if cafe_interior and PlayerState.is_bartender_contract_signed:
		zone = PlayerState.CAFE_ZONE
	elif absf(avatar.position.x) < 6.0 and absf(avatar.position.z) < 5.0:
		zone = PlayerState.HUB_ZONE
	if previous != zone:
		WorldManager.active_zone = zone
		WorldManager.save_checkpoint()
		_meters = -1
	_location.text = "Central Hall" if zone == PlayerState.HUB_ZONE else ("Coffee Shop" if cafe_interior else "Distrik Pusat")
	if public_floor:
		_location.text = _public_access.room_label(at)
	elif Rect2(-8.88, -48.7, 21.01, 12.18).has_point(Vector2(at.x, at.z)):
		_location.text = "Coffee Shop  ·  Parkir Belakang"
	elif Rect2(-7.28, -36.52, 14.30, 5.52).has_point(Vector2(at.x, at.z)):
		_location.text = "Coffee Shop  ·  Taman Air"
	elif cafe_interior and at.z < -20.55 and at.y < 1.0:
		_location.text = "Coffee Shop  ·  Academy & Bar Mandiri"
	if zone == PlayerState.CITY_ZONE and MELATI_BOUNDARY.has_point(Vector2(avatar.position.x, avatar.position.z)):
		_location.text = "Jalan Melati"
	if zone == PlayerState.CITY_ZONE and is_instance_valid(_dormitory):
		var dorm_loc: String = str(_dormitory.call("location_label_for", avatar.position))
		if not dorm_loc.is_empty():
			_location.text = dorm_loc
	var carrying_order: bool = GameManager.stage != "waiting" or not GameManager.pickup_orders.is_empty()
	var in_work_mode: bool = cafe_interior and not public_floor and PlayerState.bartender_employed and (_duty or carrying_order)
	if in_work_mode != _work_mode:
		_work_mode = in_work_mode
		avatar.city_mode = not _work_mode
		avatar.set_work_uniform(_work_mode)
		if _work_mode:
			avatar.setup_cafe_hands()
			RoleplayCloud.sync_now()
		_cafe.set_work_hud(_work_mode)
		_navigation_layer.visible = not _work_mode
		_meters = -1
	var coffee_shop_access: bool = cafe_interior or public_floor
	avatar.walk_speed = 3.3 if _work_mode else (4.15 if coffee_shop_access else CITY_WALK_SPEED)
	avatar.run_speed = 5.2 if _work_mode else (7.4 if coffee_shop_access else CITY_RUN_SPEED)
	_refresh_tutorial()


func _update_shift() -> void:
	var now: int = PlayerState.absolute_world_minute()
	var current_shift: int = PlayerState.bartender_shift
	var scheduled: Vector2i = SHIFTS.regular_window(current_shift, now)
	var on_duty: bool = PlayerState.bartender_employed and SHIFTS.is_on_duty(current_shift, now, PlayerState.bartender_first_shift)
	if _near_shop and not on_duty and current_shift > 0 and PlayerState.bartender_employed:
		PlayerState.reopen_missed_bartender_shift(now, scheduled)
		on_duty = SHIFTS.is_on_duty(current_shift, now, PlayerState.bartender_first_shift)
	if _duty and not on_duty:
		_notice.text = "Shift selesai. Keluar lewat pintu utama. Penginapan tersedia di Central Hall."
		_notice_timeout.start(6)
	_duty = on_duty
	var opened: bool = false
	if _duty:
		var window: Vector2i = SHIFTS.current_window(current_shift, now, PlayerState.bartender_first_shift)
		var first_shift_late: bool = window == PlayerState.bartender_first_shift and PlayerState.bartender_chosen_at > scheduled.x
		var late: bool = first_shift_late or now >= window.x + OPENING_GRACE_MINUTES
		var already_opened: bool = PlayerState.bartender_last_opened_shift == scheduled.x
		opened = _opened_manually == window.x or (_near_shop and (late or already_opened)) or _sign_board.text == "OPEN"
	if opened != GameManager.shop_is_open or _sign_board.text.is_empty():
		if opened:
			PlayerState.record_bartender_shift_opening(scheduled.x)
		GameManager.shop_is_open = opened
		_sign_board.text = "OPEN" if opened else "CLOSED"
		_sign_board.modulate = Color("#9be4ab") if opened else Color("#f0c18e")
		_cafe.environment_builder.main_door_held_open = opened
		_arrivals.set_accepting(opened)
		GameManager.state_changed.emit()


func request_shop_open() -> void:
	if not _duty or GameManager.shop_is_open:
		return
	var window: Vector2i = SHIFTS.current_window(PlayerState.bartender_shift, PlayerState.absolute_world_minute(), PlayerState.bartender_first_shift)
	_opened_manually = window.x
	_update_shift()
	_notice.text = "Pintu utama dibuka. Pelanggan sedang menuju kedai."
	_notice_timeout.start(4)


func _on_shift_selected() -> void:
	_update_shift()
	_sync_district_location()
	if _duty and not GameManager.shop_is_open:
		_notice.text = "Buka kedai melalui tombol OPEN di HUD atau papan di pintu utama."
		_notice_timeout.start(7)


func _refresh_tutorial() -> void:
	if not is_instance_valid(_tutorial):
		return
	var lesson: int = PlayerState.bartender_tutorial_orders
	_tutorial.visible = _work_mode and lesson < 3
	if not _tutorial.visible:
		return
	var tip: String = "Dekati kasir atau gunakan Auto Arah, lalu terima pesanan pelanggan."
	match GameManager.stage:
		"accepted":
			tip = "Ambil gelas dari rak. Gunakan panel Tujuan untuk menuju stasiun berikutnya."
		"brewing":
			tip = "Ikuti urutan stasiun. Gunakan opsi racikan yang diminta sebelum menekan tombol aksi."
		"ready":
			tip = "Bawa minuman jadi ke meja pickup dan pilih penyajian sesuai tiket."
	if not GameManager.pickup_orders.is_empty():
		tip = "Panggil pelanggan ke meja pickup. Transaksi selesai ketika minuman diambil."
	_tutorial.text = "Panduan pesanan %d/3  ·  %s" % [lesson + 1, tip]


func _tutorial_order_served(_customer: Node3D) -> void:
	if PlayerState.bartender_employed and not _orientation.busy:
		PlayerState.complete_bartender_tutorial_order()
	_refresh_tutorial()


func walk_out_of_cafe() -> void:
	if not _orientation.busy:
		avatar.set_move_target(Vector3(0.0, 0.02, 7.05), 0.45)


func escort_in_progress() -> bool:
	return (is_instance_valid(_orientation) and _orientation.busy) or (is_instance_valid(_public_access) and _public_access.busy)


func _interact() -> void:
	if WorldManager.changing_zone or _orientation.busy or _orientation.dialog_visible():
		return
	match _action:
		"interview":
			_orientation.start_interview()
		"shift":
			_orientation.ask_shift()
		"contract":
			_orientation.ask_resign()
		"open":
			request_shop_open()
		"rest":
			_open_lodging()
		"dorm_sleep":
			_open_dorm_bed()
		"dorm_wardrobe":
			_open_dorm_wardrobe()
		"dorm_door":
			if is_instance_valid(_dormitory):
				var opened: bool = bool(_dormitory.call("toggle_room_101_door"))
				_notice.text = "Pintu Kamar 101 dibuka." if opened else "Pintu Kamar 101 ditutup."
				_notice_timeout.start(2.5)
		"special_npc":
			_open_special_npc_dialogue()


func _open_lodging() -> void:
	avatar.set_controls_blocked(true)
	var answers: Array[Dictionary] = []
	if PlayerState.bartender_shift > 0 and not _duty:
		answers.append({"text": "Istirahat sampai shift", "action": _rest_from_lodging, "primary": true})
	answers.append({"text": "Kembali", "action": _close_lodging})
	_lodging_dialogue.present("Penginapan Central Hall", "Anda bisa beristirahat di sini dan kembali ke kota kapan saja.", "Istirahat?", answers)


func _rest_from_lodging() -> void:
	_close_lodging()
	_rest_until_shift()


func _close_lodging() -> void:
	_lodging_dialogue.close()
	avatar.set_controls_blocked(false)


func _rest_until_shift() -> void:
	if not PlayerState.bartender_employed or PlayerState.bartender_shift == 0 or _duty:
		return
	var now: int = PlayerState.absolute_world_minute()
	var next: Vector2i = SHIFTS.current_window(PlayerState.bartender_shift, now, PlayerState.bartender_first_shift)
	PlayerState.skip_to_world_minute(next.x)
	WorldManager.save_checkpoint()


func _on_avatar_creator_requested() -> void:
	if is_instance_valid(_avatar_creator) and not _avatar_creator.call("is_open"):
		_avatar_creator.call("open_creator", PlayerState.story_phase == PlayerState.PHASE_CUSTOM)


func _open_dorm_bed() -> void:
	avatar.set_controls_blocked(true)
	var answers: Array[Dictionary] = [
		{"text": "Tidur sampai pagi (+1 Hari)", "action": _sleep_one_day, "primary": true},
	]
	if PlayerState.bartender_employed and PlayerState.bartender_shift > 0 and not _duty:
		answers.append({"text": "Istirahat sampai jadwal shift", "action": _rest_from_lodging})
	answers.append({"text": "Kembali", "action": _close_lodging})
	var subtitle: String = "Kamar 101 Kosan Griya Galaxy  ·  Prolog Hari %d/%d sebagai Ayub Tjan." % [PlayerState.prologue_day_count, PlayerState.PROLOGUE_TOTAL_DAYS]
	if PlayerState.story_phase == PlayerState.PHASE_CUSTOM:
		subtitle = "Kamar 101 Kosan Griya Galaxy  ·  Beristirahat untuk memulihkan tenaga ke pagi berikutnya."
	_lodging_dialogue.present("Kasur Kamar 101", subtitle, "Tidur dan lanjut ke hari berikutnya?", answers)


func _sleep_one_day() -> void:
	_close_lodging()
	PlayerState.rest_advance_day(1, 420)
	WorldManager.save_checkpoint()
	if is_instance_valid(_special_npcs):
		_special_npcs.call("refresh_for_current_time")
	if not PlayerState.avatar_creator_pending:
		_notice.text = "Selamat pagi! Hari ke-%d dimulai pukul 07:00." % (PlayerState.world_day + 1)
		_notice_timeout.start(4.5)


func _open_dorm_wardrobe() -> void:
	if PlayerState.avatar_creator_unlocked and is_instance_valid(_avatar_creator):
		_avatar_creator.call("open_creator", true)
		return
	avatar.set_controls_blocked(true)
	var remaining: int = maxi(0, PlayerState.PROLOGUE_TOTAL_DAYS - PlayerState.prologue_day_count + 1)
	var body: String = "Selama Prolog 1 Bulan (Hari %d/%d), kamu bermain sebagai Ayub Tjan. Selesaikan %d hari lagi untuk membuka pembuatan karakter pribadimu." % [PlayerState.prologue_day_count, PlayerState.PROLOGUE_TOTAL_DAYS, remaining]
	_lodging_dialogue.present("Lemari Pakaian Kamar 101", body, "Tutup lemari?", [{"text": "Mengerti", "action": _close_lodging, "primary": true}])


func _open_special_npc_dialogue() -> void:
	if _nearby_special_npc.is_empty() or not is_instance_valid(_special_npcs):
		return
	var slug: String = str(_nearby_special_npc.get("slug", ""))
	var ctx: String = str(_nearby_special_npc.get("context", "park"))
	PlayerState.record_prologue_interaction(slug)
	var data: Dictionary = _special_npcs.call("build_prologue_dialogue", slug, ctx)
	avatar.set_controls_blocked(true)
	_lodging_dialogue.present(
		str(data.get("speaker", "Warga")),
		str(data.get("body", "")),
		str(data.get("prompt", "Selesai")),
		[{"text": "Senang bertemu!", "action": _close_lodging, "primary": true}],
	)
