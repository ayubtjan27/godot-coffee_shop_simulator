extends Node3D

const APPEARANCE := preload("res://avatar/appearance.gd")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")
const CONVERSATION := preload("res://interface/conversation_panel.gd")
const SHIFTS := preload("res://global/bartender_schedule.gd")
const SUITE := "res://world/assets/coffee_manager_suite.glb"
const RECEPTION := Vector3(-6.10, 0.02, -0.48)
const CASHIER := Vector3(-2.70, 0.02, -2.69)
const SECOND := 3.20
const THIRD := 6.42
const FOURTH := 9.72
const SUITE_OFFSET := -26.11
const ANNEX_OFFSET := -4.0
const LIFT_X := -8.04
const LIFT_Z := -3.09
const LOWER_APPROACH := Vector3(-6.10, SECOND, LIFT_Z)
const LOUNGE_ENTRY := Vector3(-10.28 + ANNEX_OFFSET, FOURTH, LIFT_Z + SUITE_OFFSET)
const MEETING_ENTRY := Vector3(-13.48 + ANNEX_OFFSET, FOURTH, LIFT_Z + SUITE_OFFSET)
const CHAIR := Vector3(-15.65 + ANNEX_OFFSET, FOURTH, -2.80 + SUITE_OFFSET)
const TABLE := Vector3(-16.94 + ANNEX_OFFSET, FOURTH, -3.42 + SUITE_OFFSET)
const MEETING_HOST := Vector3(-13.70 + ANNEX_OFFSET, FOURTH, -4.62 + SUITE_OFFSET)
const UPPER_APPROACH := Vector3(-5.56, FOURTH, LIFT_Z)
const GALLERY_TURN := Vector3(-5.56, FOURTH, LIFT_Z + SUITE_OFFSET)
const BRIDGE_APPROACH := Vector3(-8.61 + ANNEX_OFFSET, FOURTH, LIFT_Z + SUITE_OFFSET)
const STAIRS: Array[Vector3] = [
	Vector3(-5.75, .02, .56), Vector3(4.7, .02, .58), Vector3(4.7, .02, 1.18), Vector3(6.11, .02, 1.27),
	Vector3(6.11, 1.60, -2.11), Vector3(2.65, 3.20, -2.11),
	Vector3(-5.88, 3.20, -2.11), LOWER_APPROACH,
]
const COUNTER_PATH: Array[Vector3] = [
	Vector3(5.3,.02,.72), Vector3(2.15,.02,.60), Vector3(-5.7,.02,.60),
	Vector3(-5.7,.02,-2.50), Vector3(-3.1,.02,-2.55), CASHIER,
]
const RECEPTION_PATH: Array[Vector3] = [
	Vector3(-3.1,.02,-2.55), Vector3(-5.7,.02,-2.50), Vector3(-5.7,.02,.60),
	RECEPTION,
]
const ACADEMY_WALK: Array[Vector3] = [
	Vector3(-5.72,.027,-3.05), Vector3(-5.72,.027,-4.55), Vector3(3.29,.027,-4.60),
	Vector3(3.29,.027,-8.24), Vector3(0,.027,-8.83), Vector3(0,.027,-23.90),
	Vector3(-3.0,.027,-23.90),
]
const FORECOURT_WALK: Array[Vector3] = [Vector3(-5.65,.02,.51), Vector3(0,.02,.58), Vector3(0,.02,6.2),
	Vector3(7.65,.02,6.35), Vector3(8.14,.02,10.85), Vector3(12.2,.03,10.95)]
const STAFF_WALK: Array[Vector3] = [Vector3(-5.79,SECOND,-2.11), Vector3(-5.79,SECOND,-1.90),
	Vector3(-5.79,SECOND,-1.37), Vector3(-5.79,THIRD,3.69), Vector3(-5.79,THIRD,4.12),
	Vector3(-4.34,THIRD,4.12), Vector3(-4.34,THIRD,.23), Vector3(-4.86,THIRD,-1.51),
	Vector3(-4.86,THIRD,-2.54), Vector3(-3.71,THIRD,-3.24)]
const PATROL_START := 12 * 60

signal orientation_completed

var avatar: CharacterBody3D
var busy: bool = false
var manager: Node3D
var _manager_returning: bool = false
var _animation: AnimationPlayer
var _suite: Node3D
var _cabin: Node3D
var _conversation: CanvasLayer
var _subtitle: Label
var _saved_camera: String
var _lower_door: Node3D
var _upper_door: Node3D
var _suite_door: Node3D
var _meeting_door: Node3D
var _meeting_camera: Camera3D
var _cabin_floor: AnimatableBody3D
var _patrol_stop: int = 0
var _next_patrol_minute: int = 0


func _ready() -> void:
	var asset: PackedScene = load(SUITE) as PackedScene
	_suite = asset.instantiate() as Node3D
	add_child(_suite)
	for node: Node in _suite.find_children("*", "StaticBody3D", true, false):
		(node as StaticBody3D).collision_layer = 4
	_lower_door = _install_door("ManagerLowerDoor", 1.64)
	_upper_door = _install_door("LiftUpperDoor", 1.64)
	_suite_door = _install_door("ManagerSuiteDoor", 1.75)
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
	manager.rotation.y = PI / 2
	add_child(manager)
	_animation = APPEARANCE.build_manager(manager)
	_label_3d(manager, "Bu Ratna  ·  Kepala Toko", Vector3(0,2.02,0), 0)
	_label_3d(self, "MANAGER", Vector3(-6.675,5.55,LIFT_Z), PI/2)
	_label_3d(self, "RESIDENCE MANAGER", Vector3(-8.88+ANNEX_OFFSET,FOURTH+2.28,LIFT_Z+SUITE_OFFSET), PI/2)
	_label_3d(self, "RUANG PERTEMUAN", Vector3(-12.56+ANNEX_OFFSET,FOURTH+2.27,-3.09+SUITE_OFFSET), PI/2)
	_label_3d(self, "KAMAR PRIBADI", Vector3(-12.56+ANNEX_OFFSET,FOURTH+2.27,-6.52+SUITE_OFFSET), PI/2)
	_label_3d(self, "RUANG KERJA", Vector3(-12.56+ANNEX_OFFSET,FOURTH+2.27,.12+SUITE_OFFSET), PI/2)
	_add_light(Vector3(-11.25+ANNEX_OFFSET,FOURTH+2.08,-2.45+SUITE_OFFSET), 1.02, 5.5)
	_add_light(Vector3(-16.17+ANNEX_OFFSET,FOURTH+2.13,-3.32+SUITE_OFFSET), 1.12, 5.3)
	_add_light(Vector3(-15.79+ANNEX_OFFSET,FOURTH+2.63,-10.12+SUITE_OFFSET), 1.12, 6.3)
	_meeting_camera = Camera3D.new()
	_meeting_camera.position = Vector3(-19.74+ANNEX_OFFSET,FOURTH+1.76,-5.19+SUITE_OFFSET)
	_meeting_camera.fov = 67.0
	add_child(_meeting_camera)
	_meeting_camera.look_at(Vector3(-15.91+ANNEX_OFFSET,FOURTH+.85,-2.97+SUITE_OFFSET))
	_build_ui()
	PlayerState.minute_advanced.connect(_patrol_tick)


func start_interview() -> void:
	if busy or _manager_returning or PlayerState.bartender_employed or not is_instance_valid(avatar):
		return
	var returning: bool = PlayerState.is_bartender_contract_signed
	var intro: String = "Selamat datang kembali. Kita bisa memperbarui kontrak kerja Anda di ruang pertemuan." if returning else "Selamat datang. Kalau Anda ingin melamar sebagai bartender, mari bicara di ruang pertemuan saya di lantai empat."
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
		_conversation.show_error("Perubahan kontrak belum tersimpan.")


func _walk_to_office() -> void:
	busy = true
	_conversation.close()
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
	await _walk([UPPER_APPROACH])
	await _slide(_upper_door, false)
	_subtitle.text = "Ikuti Bu Ratna melalui galeri dan jembatan menuju ruang pertemuan."
	await _walk([GALLERY_TURN, BRIDGE_APPROACH])
	await _slide(_suite_door, true)
	await _walk([LOUNGE_ENTRY])
	await _slide(_suite_door, false)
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
	if is_instance_valid(avatar._pack):
		avatar._pack.hide()
	_meeting_camera.make_current()
	_subtitle.text = ""
	_dialog("Kontrak Bartender", "Silakan duduk. Ini kontrak untuk Anda bergabung sebagai bartender. Mari kita baca dulu sebelum memutuskan.", "Baca kontrak", _review_contract, true)


func _review_contract() -> void:
	_dialog("Tanda tangan kontrak?", "Setelah Anda tanda tangan, kita turun ke lobi untuk memilih shift. Anda bisa mengakhiri kontrak nanti tanpa kehilangan level atau XP bartender.", "Tanda tangani", _sign_contract, true)


func _sign_contract() -> void:
	var safe_location: Vector3 = Vector3(0, .04, 6.08) + WorldManager.CAFE_SITE
	var result: Error = PlayerState.sign_bartender_contract(PlayerState.CITY_ZONE, safe_location, PI)
	if result != OK:
		_conversation.show_error("Kontrak belum tersimpan. Coba lagi.")
		return
	await _return_downstairs(true)


func _return_downstairs(briefing: bool) -> void:
	_conversation.close()
	avatar.get_node("CameraPivot/ThirdPersonCamera").make_current()
	if is_instance_valid(avatar._pack):
		avatar._pack.show()
	avatar._visual_root.position.y = 0.0
	CHARACTER.set_sitting(avatar._animation_player, false, avatar._visual_root)
	_subtitle.text = "Bu Ratna mengantar Anda kembali ke kasir."
	await _slide(_meeting_door, true)
	await _walk([MEETING_ENTRY, LOUNGE_ENTRY])
	await _slide(_meeting_door, false)
	await _slide(_suite_door, true)
	await _walk([BRIDGE_APPROACH])
	await _slide(_suite_door, false)
	await _walk([GALLERY_TURN, UPPER_APPROACH])
	await _slide(_upper_door, true)
	await _walk([Vector3(LIFT_X, FOURTH, LIFT_Z)])
	await _slide(_upper_door, false)
	await _ride(false)
	await _slide(_lower_door, true)
	await _walk([LOWER_APPROACH])
	await _slide(_lower_door, false)
	var route: Array[Vector3] = []
	for index: int in range(STAIRS.size() - 2, 2, -1):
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
	var answers: Array[Dictionary] = []
	for index: int in range(SHIFTS.LABELS.size()):
		answers.append({"text": SHIFTS.LABELS[index], "action": _choose_shift.bind(index + 1), "primary": true})
	if not busy:
		answers.append({"text": "Nanti", "action": _cancel_dialog})
	_talk("Pilih shift", "Pilih jam kerja yang cocok untuk Anda. Setelah memilih, Anda bisa membuka detail akses dan panduan kerja.", answers)


func _choose_shift(shift: int) -> void:
	if PlayerState.set_bartender_shift(shift) != OK:
		_conversation.show_error("Pilihan shift belum tersimpan.")
		return
	_finish()
	orientation_completed.emit()
	_conversation.offer_details("Shift tersimpan", "Akses bartender",
		"Terima pesanan di kasir, ikuti resep di bar, lalu serahkan minuman di meja pickup.\n\nPanduan menemani tiga pesanan pertama. Setelah shift selesai, Anda bisa keluar lewat pintu utama.")
	if manager.global_position.distance_to(RECEPTION) > 1.0:
		_return_manager_to_reception()


func _return_manager_to_reception() -> void:
	_manager_returning = true
	await _move_manager(RECEPTION_PATH)
	manager.rotation.y = PI / 2
	_manager_returning = false


func _patrol_tick(_minute: int) -> void:
	if busy or _manager_returning or dialog_visible() or not PlayerState.bartender_employed or PlayerState.bartender_shift == 0:
		return
	if PlayerState.world_minute < PATROL_START or PlayerState.absolute_world_minute() < _next_patrol_minute:
		return
	_patrol()


func _patrol() -> void:
	_manager_returning = true
	match _patrol_stop:
		0:
			await _visit(ACADEMY_WALK, "Memeriksa area Coffee Academy")
		1:
			await _visit(FORECOURT_WALK, "Memeriksa halaman dan pintu masuk")
		2:
			var seats: Array[Vector3] = [Vector3(-5.70,.02,.55), Vector3(-3.74,.02,.58), Vector3(-3.60,.02,1.74)]
			await _visit(seats, "Bagaimana kopinya? Terima kasih sudah mampir.")
		3:
			var mezzanine: Array[Vector3] = STAIRS.slice(0, STAIRS.size() - 1)
			await _visit(mezzanine, "Memeriksa kebersihan lantai dua")
		4:
			var staff: Array[Vector3] = STAIRS.slice(0, STAIRS.size() - 2)
			staff.append_array(STAFF_WALK)
			await _visit(staff, "Memeriksa ruang staf")
		5:
			await _inspect_manager_suite()
	_patrol_stop = (_patrol_stop + 1) % 6
	_next_patrol_minute = PlayerState.absolute_world_minute() + 8
	manager.rotation.y = PI / 2
	_manager_returning = false


func _visit(path: Array[Vector3], note: String) -> void:
	await _move_manager(path)
	await _pause_patrol(note)
	var back: Array[Vector3] = path.duplicate()
	back.reverse()
	back.append(RECEPTION)
	await _move_manager(back)


func _inspect_manager_suite() -> void:
	await _move_manager(STAIRS)
	await _slide(_lower_door, true)
	await _move_manager([Vector3(LIFT_X, SECOND, LIFT_Z)])
	await _slide(_lower_door, false)
	await _ride(true, false)
	await _slide(_upper_door, true)
	await _move_manager([UPPER_APPROACH])
	await _slide(_upper_door, false)
	await _move_manager([GALLERY_TURN, BRIDGE_APPROACH])
	await _slide(_suite_door, true)
	await _move_manager([LOUNGE_ENTRY])
	await _slide(_suite_door, false)
	await _pause_patrol("Meninjau ruang Kepala Toko")
	await _slide(_suite_door, true)
	await _move_manager([BRIDGE_APPROACH])
	await _slide(_suite_door, false)
	await _move_manager([GALLERY_TURN, UPPER_APPROACH])
	await _slide(_upper_door, true)
	await _move_manager([Vector3(LIFT_X, FOURTH, LIFT_Z)])
	await _slide(_upper_door, false)
	await _ride(false, false)
	await _slide(_lower_door, true)
	await _move_manager([LOWER_APPROACH])
	await _slide(_lower_door, false)
	var back: Array[Vector3] = STAIRS.duplicate()
	back.reverse()
	back.append(RECEPTION)
	await _move_manager(back)


func _pause_patrol(note: String) -> void:
	var badge: Label3D = manager.get_node("ManagerBadge")
	badge.text = note
	if is_instance_valid(GameManager.active_customer) and manager.global_position.distance_to(GameManager.active_customer.global_position) < 4.0:
		var customer: Vector3 = GameManager.active_customer.global_position - manager.global_position
		manager.rotation.y = atan2(customer.x, customer.z)
	await get_tree().create_timer(4.0).timeout
	badge.text = "Bu Ratna  ·  Kepala Toko"


func _move_manager(points: Array[Vector3]) -> void:
	CHARACTER.set_walking(_animation, true)
	for point: Vector3 in points:
		var travel: Vector3 = point - manager.global_position
		if travel.length_squared() < .001:
			continue
		var duration: float = travel.length() / 2.15
		var yaw: float = atan2(travel.x, travel.z)
		var movement: Tween = create_tween().set_parallel()
		movement.tween_property(manager, "global_position", point, duration)
		movement.tween_property(manager, "rotation:y", manager.rotation.y + angle_difference(manager.rotation.y, yaw), minf(.34, duration))
		await movement.finished
	CHARACTER.set_walking(_animation, false)


func _finish() -> void:
	_conversation.close()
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


func _ride(up: bool, escort: bool = true) -> void:
	if escort:
		_subtitle.text = "Lift menuju lantai %d." % (4 if up else 2)
	var start: float = _cabin.position.y
	var stop: float = FOURTH if up else SECOND
	var avatar_start: Vector3 = avatar.global_position
	var npc_start: Vector3 = manager.global_position
	var motion: Tween = create_tween()
	motion.set_trans(Tween.TRANS_SINE)
	motion.tween_method(func(y: float) -> void:
		_cabin.position.y = y
		manager.global_position = npc_start + Vector3.UP * (y - start)
		if escort:
			avatar.global_position = avatar_start + Vector3.UP * (y - start)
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
		label.name = "ManagerBadge"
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
	_conversation = CONVERSATION.new()
	add_child(_conversation)


func _talk(title: String, text: String, answers: Array[Dictionary]) -> void:
	avatar.set_controls_blocked(true)
	_conversation.present("Bu Ratna  ·  Kepala Toko", text, title, answers, "Ratna")


func _dialog(title: String, text: String, caption: String, action: Callable, allow_cancel: bool) -> void:
	var answers: Array[Dictionary] = [{"text": caption, "action": action, "primary": true}]
	if allow_cancel:
		answers.append({"text": "Nanti", "action": _cancel_dialog})
	_talk(title, text, answers)


func _cancel_dialog() -> void:
	if busy:
		await _return_downstairs(false)
	else:
		_conversation.close()
		avatar.set_controls_blocked(false)


func dialog_visible() -> bool:
	return _conversation.is_conversation_open()
