extends Node3D

const ACCESS := preload("res://world/assets/coffee_public_access.glb")
const CAMPUS := preload("res://world/assets/coffee_campus.glb")
const COURTYARD_WATER := preload("res://world/coffee_courtyard_water.gdshader")
const STYLE := preload("res://interface/roleplay_theme.gd")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const FLOORS: Array[float] = [-3.18, 0.0, 3.20, 6.42, 9.72, 13.05]
const TITLES: Array[String] = ["B1  ·  Parkir", "1  ·  Lobi", "2  ·  Galeri Pengunjung",
	"3  ·  Ruang Staf", "4  ·  Galeri Inspeksi", "5  ·  Rooftop"]
const LOBBY := 1
const STAFF := 3
const INSPECTION := 4
const ROOFTOP := 5
const PUBLIC_GALLERY := 2
const HALL := Rect2(-7.05, -31.03, 14.10, 35.99)
const BASEMENT_TUNNEL := Rect2(-12.53, -41.05, 5.91, 45.80)
const CALL_POINT := Vector3(3.83, 0.0, 3.66)
const CABIN_POINT := Vector3(5.62, 0.0, 3.66)
const STAFF_STAIR := Vector3(-5.79, 3.20, -1.53)
const STAFF_ROOM := Vector3(-4.88, 6.42, -1.93)
const VISITOR_APPROACH: Array[Vector3] = [
	Vector3(0,.03,12.86), Vector3(0,.03,6.13), Vector3(0,.03,3.90),
	Vector3(.82,.03,2.22), Vector3(3.80,.03,2.23), CALL_POINT,
]

var avatar: CharacterBody3D
var manager: Node3D
var busy: bool = false
var floor_index: int = LOBBY
var _cabin: Node3D
var _landings: Array[Array] = []
var _staff_doors: Array[Node3D] = []
var _call_button: Button
var _panel: Control
var _floor_buttons: Array[Button] = []
var _visitor: CharacterBody3D
var _visitor_animation: AnimationPlayer
var _visitor_in_lift: bool = false


func _ready() -> void:
	var campus: Node3D = CAMPUS.instantiate()
	campus.name = "CoffeeCampus"
	add_child(campus)
	for prefix: String in ["CourtyardWater", "CourtyardFalls"]:
		var water := ShaderMaterial.new()
		water.shader = COURTYARD_WATER
		water.set_shader_parameter("falling", prefix == "CourtyardFalls")
		for surface: MeshInstance3D in campus.find_children(prefix + "*", "MeshInstance3D", true, false):
			surface.material_override = water
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var build: Node3D = ACCESS.instantiate()
	add_child(build)
	for object: Node in find_children("*", "StaticBody3D", true, false):
		(object as StaticBody3D).collision_layer = 4
		(object as StaticBody3D).collision_mask = 0
	_cabin = build.get_node("PublicCabin") as Node3D
	for index: int in range(FLOORS.size()):
		var leaves: Array[Node3D] = []
		for label: String in ["A", "B"]:
			var leaf: Node3D = build.get_node("Landing%d%s" % [index, label])
			_install_blocker(leaf, Vector3(.10, 2.18, .706), Vector3(0, 1.09, -.354 if label == "A" else .354))
			leaves.append(leaf)
		_landings.append(leaves)
		_sign(TITLES[index], Vector3(4.60, FLOORS[index] + 2.39, CALL_POINT.z), -PI / 2)
	for node_name: String in ["StaffStairDoor", "StaffRoomDoor"]:
		var leaf: Node3D = build.get_node(node_name) as Node3D
		_install_blocker(leaf, Vector3(1.43 if node_name == "StaffStairDoor" else 1.20, 2.20, .105), Vector3(0, 1.10, 0))
		_staff_doors.append(leaf)
	_sign("LIFT COFFEE SHOP", Vector3(4.59, 2.75, CALL_POINT.z), -PI / 2)
	_sign("TANGGA STAF  ↑", STAFF_STAIR + Vector3(0, 2.38, -.09), PI)
	_sign("RUANG STAF", STAFF_ROOM + Vector3(0, 2.39, .12), 0.0)
	_sign("ROOFTOP", Vector3(3.58, 15.33, 2.66), 0.0)
	_sign("PARKIR B1", Vector3(.60, -1.60, -6.60), 0.0)
	_sign("GERBANG KENDARAAN", Vector3(9.57, 4.08, 11.88), 0.0)
	_sign("LOBI  ·  DROP-OFF   ↑", Vector3(7.59, 2.48, -7.23), 0.0)
	_sign("PINTU LOBI", Vector3(4.50, 2.43, -11.70), PI / 2)
	_sign("AKSES PEJALAN KAKI", Vector3(0, 1.65, 15.35), 0.0)
	_sign("TAMAN AIR", Vector3(0, 2.72, -30.79), 0.0)
	_sign("KELAS COFFEE ACADEMY", Vector3(-1.60, 2.54, -23.93), PI / 2)
	_sign("BAR MANDIRI", Vector3(1.58, 2.54, -23.93), -PI / 2)
	for lesson: Array in [[-5.37,"ASAL"],[-4.34,"CUPPING"],[-3.32,"RACIK"]]:
		_sign(lesson[1], Vector3(lesson[0], 1.86, -29.96), 0.0)
	_sign("KOLEKSI TUMBLER", Vector3(-6.26, 2.57, -10.92), PI / 2)
	_sign("PARKIR MOBIL  ·  MOTOR", Vector3(9.72, 2.41, -37.73), 0.0)
	var ramp_sign: Label3D = _sign("↓  RAMP PARKIR B1", Vector3(-9.78, 2.58, -41.17), deg_to_rad(75.0))
	ramp_sign.name = "BasementRampSign"
	ramp_sign.double_sided = false
	_sign("LIFT  →", Vector3(-5.94, -1.04, -2.13), 0.0)
	_sign("GALERI INSPEKSI  ·  JEMBATAN MANAGER", Vector3(-4.52, 12.45, -7.27), 0.0)
	for at: Vector3 in [Vector3(-3.8, -1.08, -.4), Vector3(3.0, -1.08, -.4), Vector3(3.61, 15.33, 3.72),
			Vector3(-3.9, 8.45, -4.11), Vector3(0, 5.97, -13.25), Vector3(0, 2.73, -22.0),
			Vector3(0, 5.93, -25.1), Vector3(-3.81, 12.42, -14.0), Vector3(-3.81, 12.42, -26.7),
			Vector3(-9.76,-.82,-11.9), Vector3(-9.76,-.83,-2.58), Vector3(0,5.01,-13.70)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.omni_range = 8.8 if at.y < 0.0 else 4.8
		lamp.light_energy = 1.35
		lamp.light_color = Color("#fff0d6")
		add_child(lamp)
	_build_panel()
	var visits := Timer.new()
	visits.wait_time = 23.0
	visits.autostart = true
	visits.timeout.connect(_dispatch_visitor)
	add_child(visits)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(avatar):
		return
	var position_now: Vector3 = avatar.global_position
	avatar.tpp_wall_avoidance = position_now.y < -.6 and covers(position_now)
	var at: int = landing_near(position_now)
	_call_button.visible = not busy and not _panel.visible and at >= 0 and not avatar._block_manual_movement
	_call_button.disabled = _visitor_in_lift
	_call_button.text = "Lift digunakan" if _visitor_in_lift else "Panggil lift"
	for index: int in range(_staff_doors.size()):
		var door: Node3D = _staff_doors[index]
		var origin: Vector3 = STAFF_STAIR if index == 0 else STAFF_ROOM
		var staff_near: bool = PlayerState.bartender_employed and avatar.global_position.distance_to(origin) < 1.35
		var manager_near: bool = is_instance_valid(manager) and manager.global_position.distance_to(origin) < 1.55
		var crossing: bool = door.position.y > origin.y + 2.20 and avatar.global_position.distance_to(origin) < .72
		var open: bool = staff_near or manager_near or crossing
		door.position.y = move_toward(door.position.y, origin.y + (2.31 if open else 0.0), delta * 4.9)


func landing_near(point: Vector3) -> int:
	for index: int in range(FLOORS.size()):
		if absf(point.y - FLOORS[index]) < .48 and Vector2(point.x - CALL_POINT.x, point.z - CALL_POINT.z).length() < .86:
			return index
	return -1


func covers(point: Vector3) -> bool:
	var plan := Vector2(point.x, point.z)
	if point.y < -.6 and BASEMENT_TUNNEL.has_point(plan):
		return true
	if absf(point.y - FLOORS[INSPECTION]) < .28 and Rect2(-13.08,-30.30,6.09,2.20).has_point(plan):
		return true
	return HALL.has_point(plan) and (point.y >= 2.93 or (point.y >= -3.31 and point.y < -.6))


func room_label(point: Vector3) -> String:
	if point.y < -.6:
		return "Coffee Shop  ·  Parkir B1"
	if point.y >= 12.90:
		return "Coffee Shop  ·  Rooftop"
	if point.y >= 9.56:
		return "Coffee Shop  ·  Jembatan Manager" if point.x < -7.0 else "Coffee Shop  ·  Galeri Inspeksi"
	if point.y >= 6.26:
		return "Coffee Shop  ·  Lantai Staf"
	return "Coffee Shop  ·  Galeri Pengunjung"


func can_travel(from: int, to: int) -> bool:
	if from == to or to < 0 or to >= FLOORS.size():
		return false
	return to not in [STAFF, INSPECTION] or PlayerState.bartender_employed


func request() -> bool:
	var from: int = landing_near(avatar.global_position)
	if busy or _panel.visible or from < 0 or avatar._block_manual_movement or _visitor_in_lift:
		return false
	for index: int in range(_floor_buttons.size()):
		_floor_buttons[index].disabled = not can_travel(from, index)
	avatar.set_controls_blocked(true)
	_panel.show()
	return true


func selecting_floor() -> bool:
	return _panel.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _cancel() -> void:
	_panel.hide()
	avatar.set_controls_blocked(false)


func travel(to: int) -> void:
	var from: int = landing_near(avatar.global_position)
	if busy or _visitor_in_lift or from < 0 or to < 0 or to >= FLOORS.size() or not can_travel(from, to):
		return
	_panel.hide()
	WorldManager.save_checkpoint()
	busy = true
	avatar.force_stand_for_escort()
	avatar.set_controls_blocked(true)
	avatar.set_physics_process(false)
	var saved_mode: String = PlayerState.camera_mode
	await _move_cabin(from)
	await _doors(from, true)
	avatar.apply_camera_settings({"view_mode": "first_person_hands", "zoom_distance": 1.2})
	await _walk_to(CABIN_POINT + Vector3.UP * FLOORS[from])
	avatar.restore_heading(-PI / 2)
	await _doors(from, false)
	await _move_cabin(to, avatar)
	await _doors(to, true)
	await _walk_to(CALL_POINT + Vector3.UP * FLOORS[to])
	await _doors(to, false)
	avatar.teleport_to(CALL_POINT + Vector3.UP * (FLOORS[to] + .03))
	avatar.set_physics_process(true)
	avatar.set_controls_blocked(false)
	WorldManager.set_camera_mode(saved_mode)
	busy = false
	WorldManager.save_checkpoint()


func _move_cabin(destination: int, passenger: Node3D = null) -> void:
	if destination == floor_index:
		return
	var from: float = _cabin.position.y
	var to: float = FLOORS[destination]
	var ride := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ride.tween_method(func(height: float) -> void:
		_cabin.position.y = height
		if is_instance_valid(passenger):
			passenger.global_position.y = height
			if passenger == avatar:
				avatar._update_camera()
	, from, to, maxf(.65, absf(to - from) * .36))
	await ride.finished
	floor_index = destination


func _dispatch_visitor() -> void:
	if is_instance_valid(_visitor) or not GameManager.shop_is_open:
		return
	_visitor = CharacterBody3D.new()
	_visitor.name = "LiftVisitor"
	_visitor.collision_layer = 0
	_visitor.collision_mask = 0
	_visitor.position = VISITOR_APPROACH.front()
	get_parent().add_child(_visitor)
	_visitor_animation = CHARACTER.build(_visitor, false, randi())
	await _walk_visitor(VISITOR_APPROACH)
	if GameManager.shop_is_open:
		var destination: int = PUBLIC_GALLERY if randf() < .6 else ROOFTOP
		await _carry_visitor(LOBBY, destination)
		var landing: Vector3 = CALL_POINT + Vector3.UP * FLOORS[destination]
		var tour: Array[Vector3] = [Vector3(3.72, 3.20, 3.22), Vector3(.85, 3.20, 3.22)]
		if destination == ROOFTOP:
			tour = [Vector3(3.73, 13.05, .81), Vector3(5.72, 13.05, -.61)]
		await _walk_visitor(tour)
		await get_tree().create_timer(randf_range(8.0, 17.0)).timeout
		tour.reverse()
		tour.append(landing)
		await _walk_visitor(tour)
		await _carry_visitor(destination, LOBBY)
	var leave: Array[Vector3] = VISITOR_APPROACH.duplicate()
	leave.reverse()
	await _walk_visitor(leave)
	_visitor.queue_free()


func _carry_visitor(from: int, to: int) -> void:
	while busy or _panel.visible:
		await get_tree().create_timer(.30).timeout
	_visitor_in_lift = true
	await _move_cabin(from)
	await _doors(from, true)
	await _walk_visitor([CABIN_POINT + Vector3.UP * FLOORS[from]])
	await _doors(from, false)
	await _move_cabin(to, _visitor)
	await _doors(to, true)
	await _walk_visitor([CALL_POINT + Vector3.UP * FLOORS[to]])
	await _doors(to, false)
	_visitor_in_lift = false


func _walk_visitor(points: Array[Vector3]) -> void:
	CHARACTER.set_walking(_visitor_animation, true)
	for point: Vector3 in points:
		var offset: Vector3 = point - _visitor.global_position
		if offset.length_squared() < .001:
			continue
		var duration: float = offset.length() / 1.72
		var heading: float = atan2(offset.x, offset.z)
		var walk := create_tween().set_parallel()
		walk.tween_property(_visitor, "global_position", point, duration)
		walk.tween_property(_visitor, "rotation:y", _visitor.rotation.y + angle_difference(_visitor.rotation.y, heading), minf(.32, duration))
		await walk.finished
	CHARACTER.set_walking(_visitor_animation, false)


func _walk_to(point: Vector3) -> void:
	var from: Vector3 = avatar.global_position
	var horizontal: Vector3 = point - from
	if horizontal.length_squared() < .001:
		return
	avatar.restore_heading(atan2(horizontal.x, horizontal.z))
	avatar._set_walking(true)
	var walk := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	walk.tween_method(func(weight: float) -> void:
		avatar.global_position = from.lerp(point, weight)
		avatar._update_camera()
	, 0.0, 1.0, maxf(.24, horizontal.length() / 2.05))
	await walk.finished
	avatar._set_walking(false)


func _doors(index: int, open: bool) -> void:
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	slide.tween_property(_landings[index][0], "position:z", CALL_POINT.z - (.73 if open else 0.0), .52)
	slide.tween_property(_landings[index][1], "position:z", CALL_POINT.z + (.73 if open else 0.0), .52)
	await slide.finished


func _install_blocker(owner_node: Node3D, size: Vector3, center: Vector3) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 4
	body.collision_mask = 0
	owner_node.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = size
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shape
	hitbox.position = center
	body.add_child(hitbox)


func _sign(mark: String, point: Vector3, yaw: float) -> Label3D:
	var label := Label3D.new()
	label.text = mark
	label.position = point
	label.rotation.y = yaw
	label.font_size = 29
	label.pixel_size = .005
	label.outline_size = 6
	label.modulate = STYLE.GOLD
	add_child(label)
	return label


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_call_button = STYLE.button("Panggil lift", request, true)
	_call_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_call_button.offset_left = -268
	_call_button.offset_right = -105
	_call_button.offset_top = 32
	_call_button.offset_bottom = 83
	_call_button.hide()
	layer.add_child(_call_button)
	var backdrop := Control.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(backdrop)
	_panel = backdrop
	var card := PanelContainer.new()
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = .13
	card.anchor_bottom = .13
	card.offset_left = -388
	card.offset_right = -29
	card.add_theme_stylebox_override("panel", STYLE.panel(Color("#172327"), STYLE.GOLD, 14))
	_panel.add_child(card)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	card.add_child(controls)
	controls.add_child(STYLE.label("Lift Coffee Shop", 22, STYLE.PAPER, true))
	controls.add_child(STYLE.label("Lantai 3 dan 4 khusus staf.", 16, STYLE.PAPER))
	for index: int in range(TITLES.size()):
		var button: Button = STYLE.button(TITLES[index], travel.bind(index), true)
		button.custom_minimum_size.y = 42
		_floor_buttons.append(button)
		controls.add_child(button)
	controls.add_child(STYLE.button("Tutup", _cancel))
	_panel.hide()
