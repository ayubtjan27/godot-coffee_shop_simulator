extends Node3D

const STAGE := preload("res://world/district_stage.gd")
const AVATAR := preload("res://avatar/avatar.tscn")
const APPEARANCE := preload("res://avatar/appearance.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")
const JOYSTICK := preload("res://modules/coffee_shop/scripts/virtual_joystick.gd")
const MANAGER_POSITION := Vector3(30.6, 0.085, -15.35)
const STAFF_DOOR := Vector3(28.0, 0.09, -19.05)
const DIRECTIONS := [
	Vector3(0, 2.22, -4.6), Vector3(9.8, 2.15, -7.4),
	Vector3(18, 2.13, -9.15), Vector3(27.96, 2.13, -11.6),
]

var avatar: CharacterBody3D
var _manager: Node3D
var _location: Label
var _profile: Label
var _objective: Label
var _interaction: Button
var _contract: CenterContainer
var _contract_status: Label
var _joystick: Control
var _action: String = ""
var _meters: int = -1
var _was_in_hub: bool = false
var _gamepad_moving: bool = false
var _touch_sprint: bool = false


func _ready() -> void:
	add_child(STAGE.new())
	avatar = AVATAR.instantiate()
	avatar.name = "Player"
	avatar.city_mode = true
	avatar.position = WorldManager.arrival_position
	avatar.walk_speed = 4.15
	avatar.run_speed = 7.4
	add_child(avatar)
	WorldManager.attach_avatar(avatar)
	_spawn_manager()
	_add_wayfinding()
	_build_hud()
	PlayerState.changed.connect(_refresh_profile)


func _physics_process(delta: float) -> void:
	if avatar.position.y < -5 and not WorldManager.changing_zone:
		WorldManager.respawn()
		return
	if _contract.visible or WorldManager.changing_zone:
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
	avatar.set_sprint_input(_touch_sprint or Input.is_key_pressed(KEY_SHIFT))
	var in_hub: bool = absf(avatar.position.x) < 6.0 and absf(avatar.position.z) < 5.0
	if in_hub != _was_in_hub:
		_was_in_hub = in_hub
		WorldManager.save_checkpoint()
		var district: String = "Central Hall" if in_hub else "Distrik Pusat"
		_location.text = district
	var target: Vector3 = STAFF_DOOR if PlayerState.is_bartender_contract_signed else MANAGER_POSITION
	var distance: int = ceili(Vector2(avatar.position.x, avatar.position.z).distance_to(Vector2(target.x, target.z)))
	if distance != _meters:
		_meters = distance
		var verb: String = "Masuk ke Coffee Shop" if PlayerState.is_bartender_contract_signed else "Temui Kepala Toko"
		_objective.text = "%s   •   %d m" % [verb, distance]
	var next_action: String = ""
	if PlayerState.is_bartender_contract_signed:
		if avatar.position.distance_to(STAFF_DOOR) < 2.1:
			next_action = "enter"
	elif avatar.position.distance_to(MANAGER_POSITION) < 2.3:
		next_action = "speak"
	if _action != next_action:
		_action = next_action
		_interaction.visible = not _action.is_empty()
		_interaction.text = "MASUK KE COFFEE SHOP" if _action == "enter" else "BICARA DENGAN KEPALA TOKO"

	var face: Vector3 = avatar.position - _manager.position
	if face.length_squared() > 0.02 and face.length_squared() < 36.0:
		_manager.rotation.y = lerp_angle(_manager.rotation.y, atan2(face.x, face.z), delta * 4.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event is InputEventKey:
		match event.physical_keycode:
			KEY_E:
				_interact()
			KEY_C:
				WorldManager.cycle_camera()
			KEY_ESCAPE:
				if _contract.visible:
					_close_contract()
				else:
					WorldManager.return_to_menu()
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_A:
			_interact()
		elif event.button_index == JOY_BUTTON_Y:
			WorldManager.cycle_camera()
		elif event.button_index == JOY_BUTTON_START:
			WorldManager.return_to_menu()


func _spawn_manager() -> void:
	_manager = Node3D.new()
	_manager.name = "StoreManager"
	_manager.position = MANAGER_POSITION
	add_child(_manager)
	APPEARANCE.build_manager(_manager)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.68
	shape.shape = capsule
	shape.position.y = 0.84
	body.add_child(shape)
	_manager.add_child(body)
	_marker(_manager, "Bu Ratna  •  Kepala Toko", Vector3(0, 2.02, 0), 26)


func _add_wayfinding() -> void:
	_marker(self, "CENTRAL HALL", Vector3(0, 3.0, 0.7), 34)
	for index: int in range(DIRECTIONS.size()):
		var text: String = "↑  COFFEE SHOP" if index != 1 else "→  COFFEE SHOP"
		_marker(self, text, DIRECTIONS[index], 30)


func _marker(parent: Node3D, text: String, at: Vector3, font_size: int) -> void:
	var marker := Label3D.new()
	marker.text = text
	marker.position = at
	marker.font = STYLE.display_font()
	marker.font_size = font_size
	marker.outline_size = 8
	marker.pixel_size = 0.005
	marker.modulate = STYLE.PAPER
	marker.outline_modulate = Color("#142021")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.visibility_range_end = 41.0
	parent.add_child(marker)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RoleplayNavigation"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var upper := HBoxContainer.new()
	upper.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	upper.offset_left = 34
	upper.offset_right = -34
	upper.offset_top = 32
	upper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upper.add_theme_constant_override("separation", 10)
	root.add_child(upper)
	var area := PanelContainer.new()
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_theme_stylebox_override("panel", STYLE.panel())
	upper.add_child(area)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(lines)
	_location = STYLE.label("Central Hall" if absf(avatar.position.x) < 6.0 and absf(avatar.position.z) < 5.0 else "Distrik Pusat", 22, STYLE.PAPER, true)
	_was_in_hub = _location.text == "Central Hall"
	lines.add_child(_location)
	_objective = STYLE.label("", 18, STYLE.GOLD)
	lines.add_child(_objective)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upper.add_child(space)
	var levels := PanelContainer.new()
	levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	levels.add_theme_stylebox_override("panel", STYLE.panel())
	_profile = STYLE.label("", 19, STYLE.PAPER, true)
	levels.add_child(_profile)
	upper.add_child(levels)
	upper.add_child(STYLE.button("MENU", WorldManager.return_to_menu))

	var corner := VBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.offset_right = -34
	corner.offset_bottom = -37
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_constant_override("separation", 10)
	root.add_child(corner)
	_interaction = STYLE.button("", _interact, true)
	_interaction.hide()
	corner.add_child(_interaction)
	var view: Button = STYLE.button("KAMERA   /   C", WorldManager.cycle_camera)
	view.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.add_child(view)

	_joystick = JOYSTICK.new()
	_joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 28
	_joystick.offset_right = 346
	_joystick.offset_top = -290
	_joystick.offset_bottom = -27
	_joystick.input_changed.connect(avatar.set_move_input)
	_joystick.sprint_changed.connect(func(pressed: bool) -> void: _touch_sprint = pressed)
	root.add_child(_joystick)
	_build_contract(root)
	_refresh_profile()


func _build_contract(root: Control) -> void:
	_contract = CenterContainer.new()
	_contract.name = "BartenderContract"
	_contract.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_contract.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_contract)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("081216a8")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contract.add_child(shade)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", STYLE.panel(Color("#172327"), STYLE.GOLD, 12))
	card.custom_minimum_size.x = 574
	_contract.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)
	body.add_child(STYLE.label("BU RATNA WIJAYA   /   KEPALA TOKO", 19, STYLE.GOLD, true))
	body.add_child(STYLE.label("Kontrak Bartender", 46, STYLE.PAPER, true))
	var message: Label = STYLE.label("Selamat datang. Kami sedang mencari barista. Dengan kontrak ini, kamu mendapat seragam kerja dan akses ke bar, mesin kopi, dan kasir.", 22, STYLE.MUTED)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(message)
	_contract_status = STYLE.label("", 18, STYLE.GOLD)
	body.add_child(_contract_status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	body.add_child(actions)
	var sign: Button = STYLE.button("TANDA TANGANI KONTRAK", _sign_contract, true)
	sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(sign)
	actions.add_child(STYLE.button("NANTI", _close_contract))
	_contract.hide()


func _refresh_profile() -> void:
	_profile.text = STYLE.readout()
	_meters = -1


func _interact() -> void:
	if WorldManager.changing_zone or _contract.visible:
		return
	match _action:
		"speak":
			avatar.velocity = Vector3.ZERO
			avatar.set_move_input(Vector2.ZERO)
			avatar.set_physics_process(false)
			_contract_status.text = ""
			_contract.show()
		"enter":
			WorldManager.enter_cafe()


func _sign_contract() -> void:
	var result: Error = PlayerState.sign_bartender_contract(PlayerState.CITY_ZONE, avatar.position, avatar.rotation.y)
	if result != OK:
		_contract_status.text = "Kontrak belum tersimpan. Coba lagi."
		return
	avatar.set_work_uniform(true)
	_close_contract()


func _close_contract() -> void:
	_contract.hide()
	avatar.set_physics_process(true)

