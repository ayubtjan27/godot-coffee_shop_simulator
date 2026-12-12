extends Node3D

const APPEARANCE := preload("res://avatar/appearance.gd")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")
const SHIFTS := preload("res://global/bartender_schedule.gd")
const SUITE := "res://world/assets/coffee_manager_suite.glb"
const RECEPTION := Vector3(-4.65, 0.02, 5.88)
const CASHIER := Vector3(-2.70, 0.02, -1.72)
const SECOND := 3.20
const THIRD := 6.42
const LIFT_X := -8.04
const LIFT_Z := -3.09
const LOWER_APPROACH := Vector3(-6.10, SECOND, LIFT_Z)
const LOUNGE_ENTRY := Vector3(-10.28, THIRD, LIFT_Z)
const MEETING_ENTRY := Vector3(-14.18, THIRD, LIFT_Z)
const CHAIR := Vector3(-15.14, THIRD, -2.945)
const TABLE := Vector3(-16.25, THIRD, -3.48)
const MEETING_HOST := Vector3(-14.40, THIRD, -4.22)
const STAIRS: Array[Vector3] = [
	Vector3(0, .02, 6.0), Vector3(0, .02, 4.25), Vector3(4.7, .02, 4.03),
	Vector3(4.7, .02, 1.18), Vector3(6.11, .02, 1.27),
	Vector3(6.11, 1.60, -2.11), Vector3(2.65, 3.20, -2.11),
	Vector3(-5.88, 3.20, -2.11), LOWER_APPROACH,
]
const COUNTER_PATH: Array[Vector3] = [
	Vector3(5.3,.02,.72), Vector3(2.15,.02,.60), Vector3(-5.7,.02,.60),
	Vector3(-5.7,.02,-2.50), Vector3(-3.1,.02,-2.55), CASHIER,
]
const RECEPTION_PATH: Array[Vector3] = [
	Vector3(-3.1,.02,-2.55), Vector3(-5.7,.02,-2.50), Vector3(-5.7,.02,.60),
	Vector3(-3.8,.02,2.9), Vector3(0,.02,3.40), Vector3(0,.02,6.0), RECEPTION,
]

signal orientation_completed

var avatar: CharacterBody3D
var busy: bool = false
var manager: Node3D
var _manager_returning: bool = false
var _animation: AnimationPlayer
var _suite: Node3D
var _cabin: Node3D
var _panel: CenterContainer
var _content: VBoxContainer
var _subtitle: Label
var _action_status: Label
var _saved_camera: String
var _lower_door: Node3D
var _upper_door: Node3D
var _meeting_door: Node3D
var _cabin_floor: AnimatableBody3D


func _ready() -> void:
	var asset: PackedScene = load(SUITE) as PackedScene
	_suite = asset.instantiate() as Node3D
	add_child(_suite)
	for node: Node in _suite.find_children("*", "StaticBody3D", true, false):
		(node as StaticBody3D).collision_layer = 4
	_lower_door = _install_door("ManagerLowerDoor", 1.64)
	_upper_door = _install_door("LiftUpperDoor", 1.64)
	_meeting_door = _install_door("MeetingDoor", 1.39)
	_install_door("PrivateDoor", 1.15)
	_install_door("OfficeDoor", 1.15)
	_cabin = _suite.find_child("Cabin", true, false) as Node3D
	_cabin_floor = AnimatableBody3D.new()
	_cabin_floor.sync_to_physics = false
	_cabin.add_child(_cabin_floor)
	_box_collision(_cabin_floor, Vector3(1.87,.13,1.78), Vector3(0,-.067,0))
	manager = Node3D.new()
	manager.name = "BuRatna"
	manager.position = RECEPTION
	add_child(manager)
	_animation = APPEARANCE.build_manager(manager)
	_label_3d(manager, "Bu Ratna  ·  Kepala Toko", Vector3(0,2.02,0), 0)
	_label_3d(self, "MANAGER", Vector3(-6.675,5.55,LIFT_Z), PI/2)
	_label_3d(self, "RUANG PERTEMUAN", Vector3(-13.34,8.69,-3.09), PI/2)
	_label_3d(self, "KAMAR PRIBADI", Vector3(-13.34,8.69,-5.80), PI/2)
	_label_3d(self, "RUANG KERJA", Vector3(-13.34,8.69,-.88), PI/2)
	_add_light(Vector3(-11.25,8.50,-2.45), 1.02, 5.5)
	_add_light(Vector3(-16.17,8.55,-3.32), 1.12, 5.3)
	_build_ui()


func start_interview() -> void:
	if busy or _manager_returning or PlayerState.bartender_employed or not is_instance_valid(avatar):
		return
	var returning: bool = PlayerState.is_bartender_contract_signed
	var intro: String = "Selamat datang kembali. Kita bisa memperbarui kontrak kerja Anda di ruang pertemuan." if returning else "Selamat datang. Kalau Anda ingin melamar sebagai bartender, mari bicara di ruang pertemuan saya di lantai tiga."
	_dialog("Lamaran Bartender", intro, "Ikuti Bu Ratna", _walk_to_office, true)


func ask_shift() -> void:
	if busy or not PlayerState.bartender_employed:
		return
	_show_shift_options()


func ask_resign() -> void:
	if busy or _manager_returning or not PlayerState.bartender_employed:
		return
	_dialog("Akhiri kontrak", "Level dan XP Bartender Anda tetap tersimpan. Anda dapat kembali bekerja dengan menandatangani kontrak baru bersama Bu Ratna.", "Akhiri kontrak", _resign, true)


func _resign() -> void:
	if PlayerState.end_bartender_contract() == OK:
		avatar.set_work_uniform(false)
		_finish()
	else:
		_action_status.text = "Perubahan kontrak belum tersimpan."


func _walk_to_office() -> void:
	busy = true
	_panel.hide()
	_saved_camera = PlayerState.camera_mode
	avatar.apply_camera_settings({"view_mode": "third_person_follow", "zoom_distance": 3.0})
	avatar.force_stand_for_escort()
	avatar.set_controls_blocked(true)
	avatar.set_physics_process(false)
	_subtitle.text = "Ikuti Bu Ratna ke pintu Manager di lantai dua."
	var route: Array[Vector3] = []
	route.append_array(STAIRS)
	await _walk(route)
	await _slide(_lower_door, true)
	await _walk([Vector3(LIFT_X, SECOND, LIFT_Z)])
	await _slide(_lower_door, false)
	await _ride(true)
	await _slide(_upper_door, true)
	await _walk([LOUNGE_ENTRY])
	await _slide(_upper_door, false)
	_subtitle.text = "Bu Ratna mengantar Anda ke ruang pertemuan."
	await _slide(_meeting_door, true)
	await _walk([MEETING_ENTRY, CHAIR])
	await _slide(_meeting_door, false)
	var to_table: Vector3 = TABLE - CHAIR
	var to_player: Vector3 = CHAIR - manager.global_position
	avatar.rotation.y = atan2(to_table.x, to_table.z)
	manager.rotation.y = atan2(to_player.x, to_player.z)
	avatar._visual_root.position.y = .12
	CHARACTER.set_sitting(avatar._animation_player, true, avatar._visual_root)
	avatar._update_camera()
	_subtitle.text = ""
	_dialog("Kontrak Bartender", "Silakan duduk. Kontrak ini memberi Anda akses ke bar, mesin kopi, dan kasir. Setelah ditandatangani, saya akan menjelaskan misi kerja dan pilihan shift di bawah.", "Tanda tangani kontrak", _sign_contract, true)


func _sign_contract() -> void:
	var safe_location: Vector3 = Vector3(0, .04, 6.08) + WorldManager.CAFE_SITE
	var result: Error = PlayerState.sign_bartender_contract(PlayerState.CITY_ZONE, safe_location, PI)
	if result != OK:
		_action_status.text = "Kontrak belum tersimpan. Coba lagi."
		return
	avatar.set_work_uniform(true)
	await _return_downstairs(true)


func _return_downstairs(briefing: bool) -> void:
	_panel.hide()
	avatar._visual_root.position.y = 0.0
	CHARACTER.set_sitting(avatar._animation_player, false, avatar._visual_root)
	_subtitle.text = "Bu Ratna mengantar Anda kembali ke kasir."
	await _slide(_meeting_door, true)
	await _walk([MEETING_ENTRY, LOUNGE_ENTRY])
	await _slide(_meeting_door, false)
	await _slide(_upper_door, true)
	await _walk([Vector3(LIFT_X, THIRD, LIFT_Z)])
	await _slide(_upper_door, false)
	await _ride(false)
	await _slide(_lower_door, true)
	await _walk([LOWER_APPROACH])
	await _slide(_lower_door, false)
	var route: Array[Vector3] = []
	for index: int in range(STAIRS.size() - 2, 3, -1):
		route.append(STAIRS[index])
	route.append_array(COUNTER_PATH)
	await _walk(route)
	_subtitle.text = ""
	if briefing:
		_show_shift_options()
	else:
		_finish()
		_return_manager_to_reception()


func _show_shift_options() -> void:
	_prepare_dialog("Pembekalan & Shift Bartender",
		"Terima pesanan di kasir, ikuti resep dan urutan stasiun, lalu serahkan minuman di meja pickup. Periksa pilihan racikan dan stok sebelum melayani. Panduan mendampingi tiga pesanan pertama. Setelah shift selesai Anda bebas keluar lewat pintu utama.")
	for index: int in range(SHIFTS.LABELS.size()):
		_content.add_child(STYLE.button(SHIFTS.LABELS[index], _choose_shift.bind(index + 1), true))
	if not busy:
		_content.add_child(STYLE.button("Nanti", _cancel_dialog))
	_panel.show()


func _choose_shift(shift: int) -> void:
	if PlayerState.set_bartender_shift(shift) != OK:
		_action_status.text = "Pilihan shift belum tersimpan."
		return
	_finish()
	orientation_completed.emit()
	if manager.global_position.distance_to(RECEPTION) > 1.0:
		_return_manager_to_reception()


func _return_manager_to_reception() -> void:
	_manager_returning = true
	CHARACTER.set_walking(_animation, true)
	for point: Vector3 in RECEPTION_PATH:
		var direction: Vector3 = point - manager.global_position
		var duration: float = maxf(.05, direction.length() / 2.3)
		var yaw: float = atan2(direction.x, direction.z)
		var movement: Tween = create_tween().set_parallel()
		movement.tween_property(manager, "global_position", point, duration)
		movement.tween_property(manager, "rotation:y", manager.rotation.y + angle_difference(manager.rotation.y, yaw), minf(.3, duration))
		await movement.finished
	CHARACTER.set_walking(_animation, false)
	_manager_returning = false


func _finish() -> void:
	_panel.hide()
	_subtitle.text = ""
	busy = false
	avatar.set_physics_process(true)
	avatar.set_controls_blocked(false)
	if not _saved_camera.is_empty():
		WorldManager.set_camera_mode(_saved_camera)
		_saved_camera = ""
	WorldManager.save_checkpoint()


func _walk(points: Array[Vector3]) -> void:
	avatar._set_walking(true)
	CHARACTER.set_walking(_animation, true)
	for point: Vector3 in points:
		var origin: Vector3 = avatar.global_position
		var direction: Vector3 = point - origin
		if direction.length() < 0.04:
			continue
		var prior_manager: Vector3 = manager.global_position
		var ahead: Vector3 = Vector3(direction.x, 0, direction.z).normalized() * 0.42
		if absf(direction.y) > 0.20:
			ahead = Vector3.ZERO
		var manager_target: Vector3 = MEETING_HOST if point == CHAIR else point + ahead
		var old_yaw: float = avatar.rotation.y
		var yaw: float = atan2(direction.x, direction.z)
		var motion: Tween = create_tween()
		motion.set_trans(Tween.TRANS_SINE)
		motion.set_ease(Tween.EASE_IN_OUT)
		motion.tween_method(func(t: float) -> void:
			avatar.global_position = origin.lerp(point, t)
			manager.global_position = prior_manager.lerp(manager_target, t)
			avatar.rotation.y = lerp_angle(old_yaw, yaw, t)
			manager.rotation.y = avatar.rotation.y
			avatar._camera_yaw = lerp_angle(avatar._camera_yaw, yaw, 0.14)
			avatar._update_camera()
		, 0.0, 1.0, maxf(0.16, direction.length() / 2.8))
		await motion.finished
	avatar._set_walking(false)
	CHARACTER.set_walking(_animation, false)


func _ride(up: bool) -> void:
	_subtitle.text = "Lift menuju lantai %d." % (3 if up else 2)
	var start: float = _cabin.position.y
	var stop: float = THIRD if up else SECOND
	var avatar_start: Vector3 = avatar.global_position
	var npc_start: Vector3 = manager.global_position
	var motion: Tween = create_tween()
	motion.set_trans(Tween.TRANS_SINE)
	motion.tween_method(func(y: float) -> void:
		_cabin.position.y = y
		avatar.global_position = avatar_start + Vector3.UP * (y - start)
		manager.global_position = npc_start + Vector3.UP * (y - start)
		avatar._update_camera()
	, start, stop, 2.0)
	await motion.finished


func _slide(door: Node3D, open: bool) -> void:
	var closed: float = float(door.get_meta("closed_y"))
	var motion: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(door, "position:y", closed + (2.34 if open else 0.0), 0.64)
	await motion.finished


func _install_door(name_id: String, width: float) -> Node3D:
	var door: Node3D = _suite.find_child(name_id, true, false) as Node3D
	door.set_meta("closed_y", door.position.y)
	var body := AnimatableBody3D.new()
	door.add_child(body)
	_box_collision(body, Vector3(.13,2.22,width), Vector3(0,1.11,0))
	return door


func _box_collision(body: CollisionObject3D, size: Vector3, offset: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = offset
	body.collision_layer = 4
	body.add_child(collider)


func _label_3d(parent: Node3D, caption: String, at: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = at
	label.rotation.y = yaw
	label.font_size = 34
	label.pixel_size = .0041
	label.outline_size = 6
	label.modulate = STYLE.GOLD
	if parent == manager:
		label.pixel_size = .0025
		label.visibility_range_end = 9.0
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)


func _add_light(at: Vector3, energy: float, radius: float) -> void:
	var ceiling := OmniLight3D.new()
	ceiling.position = at
	ceiling.light_color = Color("#ffe6c1")
	ceiling.light_energy = energy
	ceiling.omni_range = radius
	add_child(ceiling)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_subtitle = STYLE.label("", 22, STYLE.PAPER, true)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.offset_left = -400
	_subtitle.offset_right = 400
	_subtitle.offset_top = -158
	_subtitle.offset_bottom = -110
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_color_override("font_outline_color", Color("#111916"))
	_subtitle.add_theme_constant_override("outline_size", 10)
	layer.add_child(_subtitle)
	_panel = CenterContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(_panel)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("#030b14a8")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 630
	panel.add_theme_stylebox_override("panel", STYLE.panel(Color("#172327"), STYLE.GOLD, 14))
	_panel.add_child(panel)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	panel.add_child(_content)
	_panel.hide()


func _prepare_dialog(title: String, text: String) -> void:
	avatar.set_controls_blocked(true)
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_content.add_child(STYLE.label("BU RATNA  ·  KEPALA TOKO", 18, STYLE.GOLD, true))
	_content.add_child(STYLE.label(title, 35, STYLE.PAPER, true))
	var details: Label = STYLE.label(text, 21, STYLE.PAPER)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(details)
	_action_status = STYLE.label("", 18, STYLE.GOLD)
	_content.add_child(_action_status)


func _dialog(title: String, text: String, caption: String, action: Callable, allow_cancel: bool) -> void:
	_prepare_dialog(title, text)
	_content.add_child(STYLE.button(caption, action, true))
	if allow_cancel:
		var cancel := STYLE.button("Nanti", _cancel_dialog)
		_content.add_child(cancel)
	_panel.show()


func _cancel_dialog() -> void:
	if busy:
		await _return_downstairs(false)
	else:
		_panel.hide()
		avatar.set_controls_blocked(false)


func dialog_visible() -> bool:
	return _panel.visible
