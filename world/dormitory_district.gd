extends Node3D
class_name DormitoryDistrict

const VIADUCT_SCENE := preload("res://assets/dormitory/viaduct_corridor.glb")
const DORMITORY_SCENE := preload("res://assets/dormitory/dormitory_building.glb")
const DOOR_SCENE := preload("res://assets/dormitory/dormitory_room_door.glb")
const HOUSES_SCENE := preload("res://assets/dormitory/house_variants.glb")
const STYLE := preload("res://interface/roleplay_theme.gd")

const DORM_SITE := Vector3(-96.0, 0.0, -198.0)
const FLOOR_HEIGHT := 3.20
const BASE_FLOOR_Y := 0.15

# Room 101 interaction anchors in city-local coordinates (DORM_SITE + local offset)
const ROOM_101_DOOR_HINGE_LOCAL := Vector3(1.42, 0.15, 11.66)
const ROOM_101_DOOR_SPOT := DORM_SITE + Vector3(1.42, 0.15, 12.20)
const ROOM_101_BED_SPOT := DORM_SITE + Vector3(4.10, 0.15, 11.05)
const ROOM_101_WARDROBE_SPOT := DORM_SITE + Vector3(4.65, 0.15, 13.40)
const ROOM_101_BOUNDS := Rect2(-94.6, -187.8, 4.2, 4.1)
const DORM_BUILDING_BOUNDS := Rect2(-102.2, -219.0, 12.4, 38.5)
const COMPLEX_BOUNDS := Rect2(-236.0, -314.0, 182.0, 190.0)
const KALIMALANG_BOUNDS := Rect2(-57.0, -316.0, 38.0, 224.0)
const LAGOON_BOUNDS := Rect2(-19.0, -220.0, 40.0, 52.0)
const FLYOVER_BOUNDS := Rect2(-20.0, -153.0, 94.0, 62.0)

var dorm_root: Node3D
var corridor_root: Node3D
var housing_root: Node3D
var room_101_door_pivot: Node3D
var room_101_door_body: StaticBody3D
var room_101_door_open: bool = true
var total_spawned_houses: int = 0
var total_room_signs: int = 0
var _door_target_yaw: float = -1.48


func _ready() -> void:
	name = "DormitoryDistrict"
	_mount_viaduct_and_roads()
	_mount_housing_multimesh()
	_mount_dormitory_building()
	_mount_wayfinding_signs()


func _process(delta: float) -> void:
	if is_instance_valid(room_101_door_pivot):
		room_101_door_pivot.rotation.y = lerpf(room_101_door_pivot.rotation.y, _door_target_yaw, 1.0 - exp(-9.0 * delta))


func toggle_room_101_door() -> bool:
	room_101_door_open = not room_101_door_open
	_door_target_yaw = -1.48 if room_101_door_open else 0.0
	if is_instance_valid(room_101_door_body):
		room_101_door_body.collision_layer = 0 if room_101_door_open else 4
	return room_101_door_open


func set_room_101_door_open(opened: bool) -> void:
	room_101_door_open = opened
	_door_target_yaw = -1.48 if opened else 0.0
	if is_instance_valid(room_101_door_pivot):
		room_101_door_pivot.rotation.y = _door_target_yaw
	if is_instance_valid(room_101_door_body):
		room_101_door_body.collision_layer = 0 if opened else 4


func nearest_dorm_action(city_pos: Vector3) -> String:
	if absf(city_pos.y - BASE_FLOOR_Y) < 1.35:
		if city_pos.distance_to(ROOM_101_BED_SPOT) < 1.95:
			return "dorm_sleep"
		if city_pos.distance_to(ROOM_101_WARDROBE_SPOT) < 1.75:
			return "dorm_wardrobe"
		if city_pos.distance_to(ROOM_101_DOOR_SPOT) < 1.65:
			return "dorm_door"
	return ""


func location_label_for(city_pos: Vector3) -> String:
	var pt := Vector2(city_pos.x, city_pos.z)
	if DORM_BUILDING_BOUNDS.has_point(pt):
		if city_pos.y >= 8.8:
			return "Kosan Griya Galaxy  ·  Lt. 4 Rooftop & Jemuran"
		if city_pos.y >= 5.6:
			return "Kosan Griya Galaxy  ·  Lantai 3 (Kamar 301–320)"
		if city_pos.y >= 2.4:
			return "Kosan Griya Galaxy  ·  Lantai 2 (Kamar 201–220)"
		if ROOM_101_BOUNDS.has_point(pt):
			return "Kosan Griya Galaxy  ·  Kamar 101 Ayub Tjan"
		return "Kosan Griya Galaxy  ·  Lantai 1 (Kamar 101–120)"
	if COMPLEX_BOUNDS.has_point(pt):
		return "Komplek Perumahan Griya Galaxy"
	if LAGOON_BOUNDS.has_point(pt):
		return "Lagoon"
	if FLYOVER_BOUNDS.has_point(pt):
		return "Flyover Galaxy" if city_pos.y >= 0.40 else "Akses Taman Galaxy"
	if KALIMALANG_BOUNDS.has_point(pt):
		return "Putaran Lagoon" if pt.y <= -272.0 else "Jalan Kalimalang"
	return ""


func _mount_viaduct_and_roads() -> void:
	corridor_root = VIADUCT_SCENE.instantiate() as Node3D
	corridor_root.name = "ViaductAndComplexRoads"
	add_child(corridor_root)
	_configure_static_bodies(corridor_root)


func _mount_housing_multimesh() -> void:
	housing_root = Node3D.new()
	housing_root.name = "IndonesianHousingComplex"
	add_child(housing_root)

	var proto_scene: Node3D = HOUSES_SCENE.instantiate() as Node3D
	var variant_meshes: Array[Mesh] = []
	for idx: int in range(8):
		var node := proto_scene.find_child("HouseVariant_%d" % idx, true, false) as MeshInstance3D
		if is_instance_valid(node) and node.mesh != null:
			variant_meshes.append(node.mesh)
	proto_scene.free()
	if variant_meshes.is_empty():
		return

	var east_xs: Array[float] = [-80.5, -91.0, -101.5, -112.0]
	var mid_xs: Array[float] = [-136.5, -146.0, -155.5, -165.0]
	var west_xs: Array[float] = [-186.0, -195.0, -204.0, -213.0]

	# 8 residential rows across the 3 blocks -> 76 realistic Indonesian houses (strictly clear of Dormitory & Park)
	var rows: Array[Dictionary] = [
		{"z": -146.5, "yaw": 0.0, "blocks": [mid_xs, west_xs]},
		{"z": -163.5, "yaw": PI, "blocks": [mid_xs, west_xs]},
		{"z": -187.5, "yaw": 0.0, "blocks": [mid_xs, west_xs]},
		{"z": -213.5, "yaw": PI, "blocks": [mid_xs, west_xs]},
		{"z": -236.5, "yaw": 0.0, "blocks": [east_xs, mid_xs, west_xs]},
		{"z": -253.5, "yaw": PI, "blocks": [east_xs, mid_xs, west_xs]},
		{"z": -276.5, "yaw": 0.0, "blocks": [east_xs, mid_xs, west_xs]},
		{"z": -290.5, "yaw": PI, "blocks": [east_xs, mid_xs]},
	]

	var buckets: Array = []
	for _i: int in range(variant_meshes.size()):
		buckets.append([])

	var house_counter: int = 0
	var collision_body := StaticBody3D.new()
	collision_body.name = "HousingBlockColliders"
	collision_body.collision_layer = 4
	collision_body.collision_mask = 0
	housing_root.add_child(collision_body)

	for r_idx: int in range(rows.size()):
		var row: Dictionary = rows[r_idx]
		var rz: float = float(row["z"])
		var yaw: float = float(row["yaw"])
		var basis := Basis(Vector3.UP, yaw)
		for block_xs: Array in row["blocks"]:
			var min_x: float = INF
			var max_x: float = -INF
			for hx_var: Variant in block_xs:
				var hx: float = float(hx_var)
				min_x = minf(min_x, hx)
				max_x = maxf(max_x, hx)
				var v_id: int = (house_counter * 3 + r_idx) % variant_meshes.size()
				buckets[v_id].append(Transform3D(basis, Vector3(hx, 0.02, rz)))
				house_counter += 1
			# Lightweight merged row-block collider for mobile physics efficiency
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3((max_x - min_x) + 8.4, 6.2, 9.6)
			col.shape = box
			col.position = Vector3((min_x + max_x) * 0.5, 3.1, rz)
			collision_body.add_child(col)

	total_spawned_houses = house_counter

	for v_idx: int in range(variant_meshes.size()):
		var xforms: Array = buckets[v_idx]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variant_meshes[v_idx]
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "HouseMultiMesh_%d" % v_idx
		mmi.multimesh = mm
		mmi.visibility_range_end = 260.0
		housing_root.add_child(mmi)


func _mount_dormitory_building() -> void:
	dorm_root = DORMITORY_SCENE.instantiate() as Node3D
	dorm_root.name = "DormitoryBuilding4F"
	dorm_root.position = DORM_SITE
	add_child(dorm_root)
	_configure_static_bodies(dorm_root)

	# Interactive hinged door for Ayub Tjan's Room 101
	room_101_door_pivot = Node3D.new()
	room_101_door_pivot.name = "Room101DoorPivot"
	room_101_door_pivot.position = ROOM_101_DOOR_HINGE_LOCAL
	room_101_door_pivot.rotation.y = _door_target_yaw
	dorm_root.add_child(room_101_door_pivot)

	var door_visual: Node3D = DOOR_SCENE.instantiate() as Node3D
	room_101_door_pivot.add_child(door_visual)

	room_101_door_body = StaticBody3D.new()
	room_101_door_body.name = "Room101DoorCollider"
	room_101_door_body.collision_layer = 0
	room_101_door_body.collision_mask = 0
	var dshape := CollisionShape3D.new()
	var dbox := BoxShape3D.new()
	dbox.size = Vector3(0.10, 2.20, 1.08)
	dshape.shape = dbox
	dshape.position = Vector3(0.0, 1.10, 0.54)
	room_101_door_body.add_child(dshape)
	room_101_door_pivot.add_child(room_101_door_body)

	# Mount crisp 3D door numbers on all 60 rooms (20 per floor x Floors 1..3)
	var sign_count: int = 0
	for fl: int in range(3):
		var fy: float = BASE_FLOOR_Y + fl * FLOOR_HEIGHT
		var prefix_num: int = (fl + 1) * 100
		# East Wing: X01..X10
		for e_idx: int in range(10):
			var rz: float = 12.15 - e_idx * 2.70
			if fl == 0:
				rz = 13.02 if e_idx == 0 else (8.88 - (e_idx - 1) * 2.63)
			var label_text: String = "%d" % (prefix_num + e_idx + 1)
			_door_number_label(dorm_root, label_text, Vector3(1.22, fy + 1.63, rz), -PI * 0.5)
			sign_count += 1
		# West Wing: X11..X20
		for w_idx: int in range(10):
			var wz: float = 12.15 - w_idx * 2.70
			var label_text: String = "%d" % (prefix_num + 11 + w_idx)
			_door_number_label(dorm_root, label_text, Vector3(-1.22, fy + 1.63, wz), PI * 0.5)
			sign_count += 1
	total_room_signs = sign_count


func _door_number_label(parent: Node3D, text: String, at: Vector3, yaw: float) -> void:
	var lbl := Label3D.new()
	lbl.name = "RoomNumber_" + text
	lbl.text = text
	lbl.position = at
	lbl.rotation.y = yaw
	lbl.font = STYLE.display_font()
	lbl.font_size = 26
	lbl.pixel_size = 0.0032
	lbl.modulate = Color("#18130d")
	lbl.outline_size = 2
	lbl.outline_modulate = Color("#f3dfb4")
	lbl.visibility_range_end = 18.0
	parent.add_child(lbl)


func _mount_wayfinding_signs() -> void:
	_sign("KOMPLEK GRIYA GALAXY", Vector3(-57.5, 5.3, -175.0), 42)
	_sign("←  PUTARAN LAGOON", Vector3(-55.0, 2.5, -179.0), 32)
	_sign("PUTAR BALIK  ·  LAGOON", Vector3(-54.5, 2.5, -270.0), 40)
	_sign("LAGOON", Vector3(-6.0, 3.7, -182.8), 46)
	_sign("JALAN KALIMALANG  ·  GALAXY", Vector3(-20.0, 2.9, -216.0), 35)
	_sign("←  GALAXY  ·  FLYOVER", Vector3(-20.0, 3.1, -159.5), 35)
	_sign("FLYOVER GALAXY  ·  COFFEE SHOP", Vector3(7.0, 5.4, -151.5), 34)
	_sign("↑  TAMAN GALAXY  ·  COFFEE SHOP", Vector3(50.0, 2.7, -101.0), 34)
	_sign("KOSAN GRIYA GALAXY  ·  4 LANTAI (60 KAMAR)", DORM_SITE + Vector3(0.0, 4.1, 18.2), 34)
	_sign("KAMAR 101  ·  AYUB TJAN", DORM_SITE + Vector3(1.12, 2.45, 12.20), 22)
	_sign("LT. 4  ·  ROOFTOP & AREA JEMURAN", DORM_SITE + Vector3(0.0, 11.4, -12.8), 28)


func _sign(text: String, at: Vector3, size: int) -> void:
	var marker := Label3D.new()
	marker.text = text
	marker.position = at
	marker.font = STYLE.display_font()
	marker.font_size = size
	marker.outline_size = 7
	marker.pixel_size = 0.005
	marker.modulate = STYLE.PAPER
	marker.outline_modulate = Color("#121d1f")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.visibility_range_end = 56.0
	add_child(marker)


func _configure_static_bodies(root_node: Node3D) -> void:
	for body: StaticBody3D in root_node.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 4
		body.collision_mask = 0
