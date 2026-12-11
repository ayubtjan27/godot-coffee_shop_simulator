extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://modules/coffee_shop/scripts/character_visual.gd")
const AVATAR_APPEARANCE := preload("res://avatar/appearance.gd")
const MEZZANINE_FLOOR_Y := 3.2
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LANDING := Vector3(6.11, 1.6, -2.11)
const STAIR_TOP := Vector3(2.65, MEZZANINE_FLOOR_Y, -2.11)
const SERVICE_COUNTER_WEST_X := -5.65
const SERVICE_COUNTER_APPROACH_Z := -2.65
const ACADEMY_DOOR_EAST := Vector3(-6.35, 0.02, 2.0)
const ACADEMY_DOOR_WEST := Vector3(-7.65, 0.02, 2.0)
const EAST_WALKWAY_SOUTH := Vector3(8.3, 0.02, 5.4)
const EAST_WALKWAY_NORTH := Vector3(8.3, 0.02, -7.8)

const WALL_LAYER_BIT := 4
const CEILING_LAYER_BIT := 8
const FURNITURE_LAYER_BIT := 16
const CUSTOMER_ONLY_GATE_BIT := 32
const CAMERA_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT | FURNITURE_LAYER_BIT
const CEILING_COLLISION_MASK := WALL_LAYER_BIT | CEILING_LAYER_BIT

const DEFAULT_CAMERA_DISTANCE := 1.75
const DEFAULT_MIN_ZOOM := 0.60
const DEFAULT_MAX_ZOOM := 8.50
const SHOULDER_RIGHT_OFFSET := 0.45
const STANDING_PIVOT_HEIGHT := 1.56
const SITTING_PIVOT_HEIGHT := 1.24
const CAMERA_SPHERE_RADIUS := 0.25
const CEILING_CHECK_HEIGHT := 1.45

signal sat_down(seat_index: int)
signal stood_up(seat_index: int)

var city_mode: bool = false

@export var walk_speed := 3.3
@export var run_speed := 5.2
@export var movement_acceleration := 18.0
@export var movement_braking := 20.0
@export var look_sensitivity := 0.008
@export var min_camera_pitch := deg_to_rad(-28.0)
@export var max_camera_pitch := deg_to_rad(46.0)
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var _virtual_move := Vector2.ZERO
var _sprint_pressed := false
var _camera_view_mode := "first_person_hands"
var _camera_yaw := 0.0
var _movement_reference_yaw := 0.0
var _movement_input_active := false
var _camera_pitch := deg_to_rad(10.0)
var _effective_camera_pitch := deg_to_rad(10.0)
var _auto_tilt_down := 0.0
var _mouse_camera_drag := false
var _min_zoom := DEFAULT_MIN_ZOOM
var _max_zoom := DEFAULT_MAX_ZOOM
var _pinch_sensitivity := 1.0
var _wheel_sensitivity := 1.0

var _auto_move_target := Vector3.ZERO
var _auto_move_radius := 1.0
var _auto_move_active := false
var _auto_direct_waypoints := false
var _auto_waypoints: Array[Vector3] = []
var _auto_waypoint_index := 0
var _navigation_wait := 0.0
var _auto_stuck_timer := 0.0
var _auto_last_pos := Vector3.ZERO

var _pending_seat := false
var _seat_target := Vector3.ZERO
var _seat_stand_position := Vector3.ZERO
var _seat_facing_yaw := 0.0
var _seat_visual_offset := Vector3(0.0, 0.045, 0.055)
var _seat_marker: Marker3D
var _active_chair_bodies: Array = []
var _standing_collision_mask := 63
var _seat_index := -1
var _is_sitting := false
var _collision_shape: CollisionShape3D
var _camera_distance := DEFAULT_CAMERA_DISTANCE
var _effective_camera_distance := DEFAULT_CAMERA_DISTANCE
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera_shapecast: ShapeCast3D
var _ceiling_raycast: RayCast3D
var _camera: Camera3D
var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false

var _held_cup: Node3D
var _held_cup_clock := 0.0
var _fpp_hands_root: Node3D
var _fpp_left_hand: Node3D
var _fpp_right_hand: Node3D
var _fpp_held_cup: Node3D
var _fpp_sway_clock := 0.0
var _held_cup_mesh: MeshInstance3D
var _fpp_held_cup_mesh: MeshInstance3D
var _held_cup_handle: MeshInstance3D
var _fpp_cup_handle: MeshInstance3D
var _held_cup_sleeve: MeshInstance3D
var _fpp_cup_sleeve: MeshInstance3D
var _held_cup_liquid: MeshInstance3D
var _fpp_cup_liquid: MeshInstance3D
var _held_cup_milk_layer: MeshInstance3D
var _fpp_cup_milk_layer: MeshInstance3D
var _held_cup_ice_root: Node3D
var _fpp_cup_ice_root: Node3D
var _fpp_prop_root: Node3D
var _fpp_spoon: MeshInstance3D
var _fpp_sugar_prop: MeshInstance3D
var _fpp_milk_jug_prop: MeshInstance3D
var _fpp_ice_scoop: MeshInstance3D
var _fpp_brown_bag: Node3D
var _fpp_right_portafilter: Node3D
var _fpp_right_grip_fingers: Array[Node3D] = []
var _fpp_right_index_finger: Node3D
var _fpp_body_lean_offset := Vector3.ZERO
var _cup_appearance_key := ""
var _action_anim_kind := ""
var _action_anim_timer := 0.0
var _action_anim_duration := 0.0
var _action_anim_repeats := 1
var _door_gesture_timer := 0.0
var _door_gesture_use_left := false
var _skeleton_3d: Skeleton3D
var _palm_r_bone_idx := -1
var _active_tpp_pose := ""


func _build_held_cup() -> void:
	_held_cup = Node3D.new()
	_held_cup.name = "HeldCoffeeCup"
	_held_cup.position = Vector3(0.22, 0.96, 0.28)
	_held_cup.visible = false
	var cup := MeshInstance3D.new()
	_held_cup_mesh = cup
	cup.name = "CupBody"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.048
	mesh.bottom_radius = 0.038
	mesh.height = 0.12
	cup.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.93, 0.88)
	mat.roughness = 0.25
	cup.material_override = mat
	_held_cup.add_child(cup)
	_held_cup_handle = _make_cup_handle(_held_cup)
	_held_cup_sleeve = _make_cup_sleeve(_held_cup)
	var liquid := MeshInstance3D.new()
	_held_cup_liquid = liquid
	var lmesh := CylinderMesh.new()
	lmesh.top_radius = 0.042
	lmesh.bottom_radius = 0.035
	lmesh.height = 0.024
	liquid.mesh = lmesh
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.18, 0.08, 0.03)
	liquid.material_override = lmat
	liquid.position = Vector3(0, -0.043, 0)
	_held_cup.add_child(liquid)

	var milk_top := MeshInstance3D.new()
	_held_cup_milk_layer = milk_top
	milk_top.name = "MilkGradientLayer"
	var mmesh := CylinderMesh.new()
	mmesh.top_radius = 0.043
	mmesh.bottom_radius = 0.039
	mmesh.height = 0.042
	milk_top.mesh = mmesh
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.95, 0.93, 0.88)
	milk_top.material_override = mmat
	milk_top.position = Vector3(0, 0.015, 0)
	milk_top.visible = false
	_held_cup.add_child(milk_top)

	_held_cup_ice_root = _make_cup_ice_cubes(_held_cup, 1.0)
	_visual_root.add_child(_held_cup)
	_cache_arm_bones()


func _cache_arm_bones() -> void:
	if not is_instance_valid(_visual_root):
		return
	_skeleton_3d = _visual_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if not is_instance_valid(_skeleton_3d):
		return
	for i in range(_skeleton_3d.get_bone_count()):
		var bname := _skeleton_3d.get_bone_name(i).to_lower()
		if _palm_r_bone_idx < 0 and (bname == "palm.r" or bname.contains("hand.r") or bname.contains("righthand")):
			_palm_r_bone_idx = i


func face_station(station_pos: Vector3) -> void:
	var target_z := -1.75 if station_pos.z < -2.0 else station_pos.z
	var dx := station_pos.x - global_position.x
	var dz := target_z - global_position.z
	if absf(dx) < 0.05 and absf(dz) < 0.05:
		rotation.y = 0.0
	else:
		rotation.y = atan2(dx, dz)


func _build_fpp_hands() -> void:
	_fpp_hands_root = Node3D.new()
	_fpp_hands_root.name = "FirstPersonHands"
	_fpp_hands_root.visible = false
	_camera.add_child(_fpp_hands_root)

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.80, 0.60, 0.45)
	skin_mat.roughness = 0.62

	var cuff_mat := StandardMaterial3D.new()
	cuff_mat.albedo_color = Color(0.04, 0.26, 0.17)
	cuff_mat.roughness = 0.78

	_fpp_left_hand = _create_single_fpp_arm("LeftBaristaHand", -1.0, skin_mat, cuff_mat)
	_fpp_right_hand = _create_single_fpp_arm("RightBaristaHand", 1.0, skin_mat, cuff_mat)
	_fpp_hands_root.add_child(_fpp_left_hand)
	_fpp_hands_root.add_child(_fpp_right_hand)

	_fpp_held_cup = Node3D.new()
	_fpp_held_cup.name = "FPPHeldCup"
	_fpp_held_cup.position = Vector3(-0.042, 0.048, -0.068)
	_fpp_held_cup.visible = false
	var cup_mesh := MeshInstance3D.new()
	_fpp_held_cup_mesh = cup_mesh
	cup_mesh.name = "CupBody"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.044
	cyl.bottom_radius = 0.034
	cyl.height = 0.11
	cup_mesh.mesh = cyl
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.96, 0.94, 0.90)
	cmat.roughness = 0.24
	cup_mesh.material_override = cmat
	_fpp_cup_handle = _make_cup_handle(_fpp_held_cup)
	_fpp_cup_sleeve = _make_cup_sleeve(_fpp_held_cup)
	_fpp_held_cup.add_child(cup_mesh)
	var crema := MeshInstance3D.new()
	_fpp_cup_liquid = crema
	var cr_cyl := CylinderMesh.new()
	cr_cyl.top_radius = 0.039
	cr_cyl.bottom_radius = 0.034
	cr_cyl.height = 0.022
	crema.mesh = cr_cyl
	var cr_mat := StandardMaterial3D.new()
	cr_mat.albedo_color = Color(0.18, 0.08, 0.03)
	crema.material_override = cr_mat
	crema.position = Vector3(0.0, -0.043, 0.0)
	_fpp_held_cup.add_child(crema)

	var fpp_milk := MeshInstance3D.new()
	_fpp_cup_milk_layer = fpp_milk
	fpp_milk.name = "FPPMilkGradientLayer"
	var fm_cyl := CylinderMesh.new()
	fm_cyl.top_radius = 0.040
	fm_cyl.bottom_radius = 0.037
	fm_cyl.height = 0.038
	fpp_milk.mesh = fm_cyl
	var fm_mat := StandardMaterial3D.new()
	fm_mat.albedo_color = Color(0.95, 0.93, 0.88)
	fpp_milk.material_override = fm_mat
	fpp_milk.position = Vector3(0.0, 0.012, 0.0)
	fpp_milk.visible = false
	_fpp_held_cup.add_child(fpp_milk)

	_fpp_cup_ice_root = _make_cup_ice_cubes(_fpp_held_cup, 0.90)
	_fpp_right_hand.add_child(_fpp_held_cup)
	_build_fpp_barista_tools()


func _make_cup_handle(parent: Node3D) -> MeshInstance3D:
	var handle := MeshInstance3D.new()
	handle.name = "CupHandle"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.018
	mesh.outer_radius = 0.036
	handle.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.83, 0.88, 0.84, 0.7)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	handle.material_override = material
	handle.position = Vector3(0.061, 0.0, 0.0)
	parent.add_child(handle)
	return handle


func _make_cup_sleeve(parent: Node3D) -> MeshInstance3D:
	var sleeve := MeshInstance3D.new()
	sleeve.name = "CupSleeve"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.050
	mesh.bottom_radius = 0.039
	mesh.height = 0.042
	sleeve.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.24, 0.12)
	material.roughness = 0.85
	sleeve.material_override = material
	sleeve.position = Vector3(0.0, -0.012, 0.0)
	parent.add_child(sleeve)
	return sleeve


func _make_cup_ice_cubes(parent: Node3D, scale_factor: float) -> Node3D:
	var root := Node3D.new()
	root.name = "CupIceCubes"
	root.visible = false
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.84, 0.94, 0.99, 0.72)
	ice_mat.roughness = 0.10
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for idx in range(3):
		var cube := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3.ONE * (0.021 * scale_factor)
		cube.mesh = bmesh
		cube.material_override = ice_mat
		var angle := float(idx) * TAU / 3.0
		cube.position = Vector3(cos(angle) * 0.014, 0.034 - float(idx % 2) * 0.008, sin(angle) * 0.014) * scale_factor
		cube.rotation_degrees = Vector3(18.0 * idx, 32.0 * idx, 14.0)
		root.add_child(cube)
	parent.add_child(root)
	return root


func _build_fpp_barista_tools() -> void:
	_fpp_prop_root = Node3D.new()
	_fpp_prop_root.name = "FPPLeftHandTools"
	_fpp_left_hand.add_child(_fpp_prop_root)

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.79, 0.81)
	steel_mat.metallic = 0.88
	steel_mat.roughness = 0.18

	_fpp_spoon = MeshInstance3D.new()
	_fpp_spoon.name = "BaristaLongSpoon"
	var sp_mesh := CylinderMesh.new()
	sp_mesh.top_radius = 0.0028
	sp_mesh.bottom_radius = 0.0024
	sp_mesh.height = 0.21
	_fpp_spoon.mesh = sp_mesh
	_fpp_spoon.material_override = steel_mat
	_fpp_spoon.position = Vector3(0.05, 0.08, -0.08)
	_fpp_spoon.visible = false
	_fpp_prop_root.add_child(_fpp_spoon)

	_fpp_sugar_prop = MeshInstance3D.new()
	_fpp_sugar_prop.name = "SugarToolProp"
	var sg_mesh := BoxMesh.new()
	sg_mesh.size = Vector3(0.022, 0.022, 0.022)
	_fpp_sugar_prop.mesh = sg_mesh
	var sg_mat := StandardMaterial3D.new()
	sg_mat.albedo_color = Color(0.95, 0.93, 0.88)
	_fpp_sugar_prop.material_override = sg_mat
	_fpp_sugar_prop.position = Vector3(0.03, 0.04, -0.07)
	_fpp_sugar_prop.visible = false
	_fpp_prop_root.add_child(_fpp_sugar_prop)

	_fpp_milk_jug_prop = MeshInstance3D.new()
	_fpp_milk_jug_prop.name = "MilkPitcherLeftProp"
	var mj_mesh := CylinderMesh.new()
	mj_mesh.top_radius = 0.038
	mj_mesh.bottom_radius = 0.044
	mj_mesh.height = 0.115
	_fpp_milk_jug_prop.mesh = mj_mesh
	_fpp_milk_jug_prop.material_override = steel_mat
	_fpp_milk_jug_prop.position = Vector3(0.04, 0.05, -0.08)
	_fpp_milk_jug_prop.visible = false
	_fpp_prop_root.add_child(_fpp_milk_jug_prop)

	_fpp_ice_scoop = MeshInstance3D.new()
	_fpp_ice_scoop.name = "IceScoopTool"
	var sc_mesh := BoxMesh.new()
	sc_mesh.size = Vector3(0.044, 0.028, 0.075)
	_fpp_ice_scoop.mesh = sc_mesh
	_fpp_ice_scoop.material_override = steel_mat
	_fpp_ice_scoop.position = Vector3(0.03, 0.04, -0.08)
	_fpp_ice_scoop.visible = false
	_fpp_prop_root.add_child(_fpp_ice_scoop)

	_fpp_brown_bag = Node3D.new()
	_fpp_brown_bag.name = "TakeawayBrownBagProp"
	_fpp_brown_bag.position = Vector3(0.06, -0.02, -0.10)
	_fpp_brown_bag.visible = false
	var bag_body := MeshInstance3D.new()
	var bb_mesh := BoxMesh.new()
	bb_mesh.size = Vector3(0.13, 0.18, 0.09)
	bag_body.mesh = bb_mesh
	var kraft_mat := StandardMaterial3D.new()
	kraft_mat.albedo_color = Color(0.55, 0.37, 0.21)
	kraft_mat.roughness = 0.82
	bag_body.material_override = kraft_mat
	_fpp_brown_bag.add_child(bag_body)
	_fpp_prop_root.add_child(_fpp_brown_bag)

	_fpp_right_portafilter = Node3D.new()
	_fpp_right_portafilter.name = "FPPRightPortafilter"
	_fpp_right_portafilter.position = Vector3(-0.02, 0.03, -0.09)
	_fpp_right_portafilter.visible = false
	var pf_basket := MeshInstance3D.new()
	var pfb_mesh := CylinderMesh.new()
	pfb_mesh.top_radius = 0.036
	pfb_mesh.bottom_radius = 0.032
	pfb_mesh.height = 0.034
	pf_basket.mesh = pfb_mesh
	pf_basket.material_override = steel_mat
	pf_basket.position = Vector3(0.0, 0.0, -0.08)
	_fpp_right_portafilter.add_child(pf_basket)
	var pf_handle := MeshInstance3D.new()
	var pfh_mesh := BoxMesh.new()
	pfh_mesh.size = Vector3(0.022, 0.022, 0.12)
	pf_handle.mesh = pfh_mesh
	var pf_dark := StandardMaterial3D.new()
	pf_dark.albedo_color = Color(0.10, 0.11, 0.12)
	pf_handle.material_override = pf_dark
	pf_handle.position = Vector3(0.0, 0.0, -0.01)
	_fpp_right_portafilter.add_child(pf_handle)
	_fpp_right_hand.add_child(_fpp_right_portafilter)


func is_holding_cup() -> bool:
	if is_instance_valid(_fpp_held_cup) and _fpp_held_cup.visible:
		return true
	if is_instance_valid(_held_cup) and _held_cup.visible:
		return true
	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if manager != null:
		var st := str(manager.get("stage"))
		if st == "ready":
			return true
		if st == "brewing":
			var ord: Dictionary = manager.get("current_order") if manager.get("current_order") is Dictionary else {}
			return bool(ord.get("cup_collected", false))
	return false


func trigger_door_hand_gesture() -> void:
	if _door_gesture_timer > 0.15:
		return
	_door_gesture_use_left = is_holding_cup()
	_door_gesture_timer = 0.55


func play_barista_station_gesture(action_kind: String, duration: float = 0.75, repeats: int = 1) -> void:
	_action_anim_kind = action_kind
	_action_anim_repeats = maxi(1, repeats)
	_action_anim_duration = maxf(0.25, duration)
	_action_anim_timer = _action_anim_duration


func _create_single_fpp_arm(node_name: String, side_sign: float, skin_mat: StandardMaterial3D, cuff_mat: StandardMaterial3D) -> Node3D:
	var arm_root := Node3D.new()
	arm_root.name = node_name
	arm_root.position = Vector3(side_sign * 0.21, -0.22, -0.34)

	var sleeve := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.080, 0.076, 0.23)
	sleeve.mesh = smesh
	sleeve.material_override = cuff_mat
	sleeve.position = Vector3(side_sign * 0.03, -0.048, 0.125)
	sleeve.rotation_degrees = Vector3(15.0, -side_sign * 10.0, 0.0)
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(sleeve)

	var wrist := MeshInstance3D.new()
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(0.066, 0.044, 0.055)
	wrist.mesh = wmesh
	wrist.material_override = skin_mat
	wrist.position = Vector3(side_sign * 0.008, -0.012, 0.015)
	wrist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(wrist)

	var palm := MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.074, 0.036, 0.088)
	palm.mesh = pmesh
	palm.material_override = skin_mat
	palm.position = Vector3(0.0, 0.0, -0.025)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(palm)

	var thumb := MeshInstance3D.new()
	thumb.name = "ThumbFinger"
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(0.022, 0.022, 0.052)
	thumb.mesh = tmesh
	thumb.material_override = skin_mat
	thumb.position = Vector3(-side_sign * 0.044, 0.012, -0.035)
	thumb.rotation_degrees = Vector3(0.0, side_sign * 28.0, 0.0)
	thumb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(thumb)

	for f_idx in range(4):
		var finger_pivot := Node3D.new()
		finger_pivot.name = "FingerPivot_%d" % f_idx
		var fx := (-0.026 + float(f_idx) * 0.0175) * (-side_sign)
		finger_pivot.position = Vector3(fx, 0.004, -0.068)
		var fmesh_inst := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		var flen := 0.046 if f_idx in [1, 2] else 0.040
		fbox.size = Vector3(0.015, 0.016, flen)
		fmesh_inst.mesh = fbox
		fmesh_inst.material_override = skin_mat
		fmesh_inst.position = Vector3(0.0, 0.0, -flen * 0.5)
		fmesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		finger_pivot.add_child(fmesh_inst)
		arm_root.add_child(finger_pivot)
		if side_sign > 0.0:
			_fpp_right_grip_fingers.append(finger_pivot)
			if f_idx == 0:
				_fpp_right_index_finger = finger_pivot
	return arm_root


func _update_held_cup(delta: float) -> void:
	var is_fpp := _camera_view_mode == "first_person_hands"
	var holding := false
	var is_brewing := false
	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	var order: Dictionary = {}
	if manager != null:
		var st := str(manager.get("stage"))
		is_brewing = st == "brewing"
		order = manager.get("current_order") if manager.get("current_order") is Dictionary else {}
		holding = st == "ready"
		if is_brewing and bool(order.get("cup_collected", false)):
			var recipe_steps: Array = order.get("steps", [])
			var current_step := int(manager.get("current_step"))
			var current_kind := ""
			if current_step < recipe_steps.size():
				current_kind = str(recipe_steps[current_step].get("kind", ""))
			holding = not ["espresso"].has(current_kind)
			if _action_anim_kind == "beans" and _action_anim_timer < _action_anim_duration * 0.52:
				holding = false
			elif _action_anim_kind == "espresso" and _action_anim_timer > _action_anim_duration * 0.24:
				holding = false
	_update_cup_appearance(order, manager)

	if is_instance_valid(_held_cup):
		_held_cup.visible = holding and not is_fpp
		if is_brewing and not is_fpp:
			_held_cup_clock += delta * 5.5
			_held_cup.position = Vector3(
				0.22 + cos(_held_cup_clock) * 0.03,
				0.96 + sin(_held_cup_clock * 2.0) * 0.02,
				0.28 + sin(_held_cup_clock) * 0.03
			)
		elif holding:
			_held_cup.position = Vector3(0.22, 0.96, 0.28)

	if _door_gesture_timer > 0.0:
		_door_gesture_timer = maxf(0.0, _door_gesture_timer - delta)
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer <= 0.0:
			_action_anim_kind = ""

	if not is_fpp and not _is_sitting and is_instance_valid(_animation_player):
		var desired_pose := ""
		var loop_pose := true
		if _action_anim_timer > 0.0:
			match _action_anim_kind:
				"pos_accept":
					desired_pose = "Cashier_Action"
				"sugar_liquid", "sugar_cube", "syrup", "milk_type", "milk", "ice":
					desired_pose = "Pour_Action"
				"mix":
					desired_pose = "Mix_Action"
				_:
					desired_pose = "Brew_Action"
			loop_pose = true
		elif holding:
			desired_pose = "HoldCup_Walk" if _is_walking else "HoldCup_Idle"
			loop_pose = true
		else:
			desired_pose = "Walk" if _is_walking else "Idle"
			loop_pose = true
		if desired_pose != _active_tpp_pose:
			_active_tpp_pose = desired_pose
			CHARACTER_VISUAL.play_barista_pose(_animation_player, desired_pose, loop_pose)

	if is_instance_valid(_held_cup) and _held_cup.visible and not is_fpp and is_instance_valid(_skeleton_3d) and _palm_r_bone_idx >= 0:
		var bone_pose := _skeleton_3d.get_bone_global_pose(_palm_r_bone_idx)
		var world_hand_pos := _skeleton_3d.global_transform * bone_pose.origin
		if is_inside_tree():
			_held_cup.global_position = world_hand_pos + global_transform.basis.z * 0.05 + Vector3(0.0, 0.04, 0.0)

	if is_instance_valid(_fpp_hands_root):
		_fpp_hands_root.visible = is_fpp
		_fpp_body_lean_offset = Vector3.ZERO
		if is_fpp:
			var speed_ratio := clampf(Vector2(velocity.x, velocity.z).length() / maxf(0.1, walk_speed), 0.0, 1.2)
			_fpp_sway_clock += delta * (7.5 if speed_ratio > 0.1 else 2.2)
			var sway_amp := 0.012 * speed_ratio + (0.008 if is_brewing else 0.003)
			var door_phase := sin((1.0 - _door_gesture_timer / 0.55) * PI) if _door_gesture_timer > 0.0 else 0.0
			var raw_act_phase := (1.0 - _action_anim_timer / maxf(0.01, _action_anim_duration)) if _action_anim_timer > 0.0 else 0.0
			var act_phase := fmod(raw_act_phase * float(maxi(1, _action_anim_repeats)), 1.0) if _action_anim_timer > 0.0 else 0.0
			var act_arc := sin(act_phase * PI)

			if is_instance_valid(_fpp_spoon):
				_fpp_spoon.visible = _action_anim_kind == "mix"
			if is_instance_valid(_fpp_sugar_prop):
				_fpp_sugar_prop.visible = _action_anim_kind in ["sugar_liquid", "sugar_cube", "syrup"]
				if _fpp_sugar_prop.visible:
					var sm := _fpp_sugar_prop.material_override as StandardMaterial3D
					if _action_anim_kind in ["sugar_liquid", "syrup"]:
						(_fpp_sugar_prop.mesh as BoxMesh).size = Vector3(0.032, 0.078, 0.032)
						sm.albedo_color = Color(0.52, 0.30, 0.12)
					else:
						(_fpp_sugar_prop.mesh as BoxMesh).size = Vector3(0.024, 0.024, 0.024)
						sm.albedo_color = Color(0.96, 0.94, 0.89)
			if is_instance_valid(_fpp_milk_jug_prop):
				_fpp_milk_jug_prop.visible = _action_anim_kind in ["milk_type", "milk"]
			if is_instance_valid(_fpp_ice_scoop):
				_fpp_ice_scoop.visible = _action_anim_kind == "ice"
			if is_instance_valid(_fpp_brown_bag):
				_fpp_brown_bag.visible = _action_anim_kind == "pack_takeaway"
			if is_instance_valid(_fpp_right_portafilter):
				_fpp_right_portafilter.visible = (
					(_action_anim_kind == "beans" and act_phase >= 0.48 and act_phase <= 0.92)
					or (_action_anim_kind == "espresso" and act_phase <= 0.36)
				)

			var left_offset := Vector3.ZERO
			var right_offset := Vector3.ZERO
			var left_rot := Vector3.ZERO
			var right_rot := Vector3.ZERO
			var pointing_touch := false
			var releasing_cup := false

			if door_phase > 0.0:
				if _door_gesture_use_left:
					left_offset = Vector3(0.06, 0.10, -0.18) * door_phase
					left_rot = Vector3(-18.0, -12.0, 0.0) * door_phase
				else:
					right_offset = Vector3(-0.06, 0.10, -0.18) * door_phase
					right_rot = Vector3(-18.0, 12.0, 0.0) * door_phase

			var forward_flat := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, _camera_yaw)
			match _action_anim_kind:
				"pos_accept":
					pointing_touch = true
					_fpp_body_lean_offset = forward_flat * (0.06 * act_arc)
					right_offset += Vector3(-0.11 * act_arc, 0.16 * act_arc, -0.24 * act_arc)
					right_rot += Vector3(-22.0 * act_arc, 14.0 * act_arc, 0.0)
				"cup_pickup":
					_fpp_body_lean_offset = forward_flat * (0.14 * act_arc) + Vector3(0.0, -0.025 * act_arc, 0.0)
					var reach_t := sin(minf(1.0, act_phase * 1.35) * PI)
					right_offset += Vector3(-0.04 * reach_t, 0.08 * reach_t, -0.25 * reach_t)
					right_rot += Vector3(-16.0 * reach_t, 12.0 * reach_t, -18.0 * reach_t)
				"beans":
					if act_phase < 0.48:
						var slow_t := act_phase / 0.48
						var place_curve := sin(slow_t * PI * 0.5)
						_fpp_body_lean_offset = forward_flat * (0.11 * place_curve)
						right_offset += Vector3(-0.05 * place_curve, -0.03 * place_curve, -0.22 * place_curve)
						right_rot += Vector3(10.0 * place_curve, 0.0, 26.0 * slow_t)
						releasing_cup = slow_t > 0.68
					else:
						var pf_t := (act_phase - 0.48) / 0.52
						var pf_arc := sin(pf_t * PI)
						right_offset += Vector3(0.07 * pf_arc, 0.07 * pf_arc, -0.19 * pf_arc)
						right_rot += Vector3(-18.0 * pf_arc, -14.0 * pf_arc, 0.0)
						left_offset += Vector3(0.09 * pf_arc, 0.08 * pf_arc, -0.16 * pf_arc)
				"espresso":
					if act_phase < 0.36:
						var lock_t := sin((act_phase / 0.36) * PI)
						right_offset += Vector3(-0.06 * lock_t, 0.06 * lock_t, -0.20 * lock_t)
						right_rot += Vector3(-14.0 * lock_t, 22.0 * lock_t, 0.0)
					elif act_phase < 0.74:
						var press_t := sin(((act_phase - 0.36) / 0.38) * PI)
						pointing_touch = true
						_fpp_body_lean_offset = forward_flat * (0.08 * press_t)
						left_offset += Vector3(0.08 * press_t, 0.15 * press_t, -0.21 * press_t)
						right_offset += Vector3(-0.08 * press_t, 0.15 * press_t, -0.21 * press_t)
						left_rot += Vector3(-20.0 * press_t, -10.0 * press_t, 0.0)
						right_rot += Vector3(-20.0 * press_t, 10.0 * press_t, 0.0)
					else:
						var pickup_t := sin(((act_phase - 0.74) / 0.26) * PI)
						right_offset += Vector3(-0.05 * pickup_t, -0.02 * pickup_t, -0.19 * pickup_t)
				"sugar_liquid", "sugar_cube", "syrup", "milk_type", "milk", "ice":
					var hold_fwd := clampf(act_arc * 1.25, 0.0, 1.0)
					right_offset += Vector3(-0.06 * hold_fwd, 0.04 * hold_fwd, -0.13 * hold_fwd)
					left_offset += Vector3(0.20 * act_arc, 0.13 * act_arc, -0.16 * act_arc)
					left_rot += Vector3(-20.0 * act_arc, 0.0, -42.0 * act_arc)
				"mix":
					var stir_angle := act_phase * TAU * 2.5
					right_offset += Vector3(-0.05, 0.03, -0.11)
					left_offset += Vector3(0.18 + cos(stir_angle) * 0.018, 0.12, -0.12 + sin(stir_angle) * 0.018)
				"pack_takeaway", "place_dinein":
					_fpp_body_lean_offset = forward_flat * (0.10 * act_arc)
					left_offset += Vector3(0.10 * act_arc, 0.03 * act_arc, -0.12 * act_arc)
					right_offset += Vector3(-0.08 * act_arc, 0.06 * act_arc, -0.16 * act_arc)

			for f_idx in range(_fpp_right_grip_fingers.size()):
				var fpivot := _fpp_right_grip_fingers[f_idx]
				if not is_instance_valid(fpivot):
					continue
				if pointing_touch:
					fpivot.rotation_degrees = Vector3(-4.0, 0.0, 0.0) if f_idx == 0 else Vector3(68.0, 0.0, 0.0)
				elif releasing_cup:
					fpivot.rotation_degrees = Vector3(8.0, -6.0, 0.0)
				elif holding:
					fpivot.rotation_degrees = Vector3(54.0 + float(f_idx) * 4.0, 18.0, 12.0)
				else:
					fpivot.rotation_degrees = Vector3(16.0 + float(f_idx) * 3.0, 0.0, 0.0)

			if is_instance_valid(_fpp_left_hand):
				var reach := sin(_fpp_sway_clock * 1.6) * (0.025 if is_brewing and _action_anim_kind.is_empty() else 0.0)
				_fpp_left_hand.position = Vector3(
					-0.21 + sin(_fpp_sway_clock) * sway_amp * 0.5,
					-0.22 + absf(cos(_fpp_sway_clock)) * sway_amp,
					-0.34 - (0.03 if is_brewing else 0.0) - reach
				) + left_offset
				_fpp_left_hand.rotation_degrees = left_rot
			if is_instance_valid(_fpp_right_hand):
				var cup_hold_rot := Vector3(6.0, 14.0, -62.0) if (holding and not pointing_touch and not releasing_cup) else Vector3.ZERO
				_fpp_right_hand.position = Vector3(
					0.21 - sin(_fpp_sway_clock) * sway_amp * 0.5,
					-0.21 + absf(sin(_fpp_sway_clock)) * sway_amp,
					-0.34 - (0.06 if holding else 0.0)
				) + right_offset
				_fpp_right_hand.rotation_degrees = cup_hold_rot + right_rot
				if is_instance_valid(_fpp_held_cup):
					_fpp_held_cup.visible = holding
					_fpp_held_cup.rotation_degrees = Vector3(-6.0, -14.0, 62.0)
					_fpp_held_cup.position = Vector3(-0.045, 0.045, -0.055)
			_update_camera()


func _update_cup_appearance(order: Dictionary, manager: Node) -> void:
	var dine_in := str(order.get("serving", "dine_in")) == "dine_in"
	var hot_drink := int(order.get("ice_level", 0)) == 0
	var espresso_added := false
	var milk_added := false
	var ice_added := false
	var mixed_done := false
	var shots_done := int(manager.get("current_espresso_shot")) if manager != null else 0
	var steps: Array = order.get("steps", [])
	if manager != null:
		var st := str(manager.get("stage"))
		var current_step := int(manager.get("current_step"))
		if st == "ready":
			espresso_added = true
			milk_added = not str(order.get("milk_type", "")).is_empty()
			ice_added = int(order.get("ice_level", 0)) > 0
			mixed_done = true
		else:
			for index in range(steps.size()):
				var step_kind := str(steps[index].get("kind", ""))
				if step_kind == "espresso" and (current_step > index or shots_done > 0):
					espresso_added = true
				elif step_kind == "milk" and current_step > index:
					milk_added = true
				elif step_kind == "ice" and (current_step > index or (current_step == index and int(manager.get("current_recipe_action_progress")) > 0)):
					ice_added = true
				elif step_kind == "mix" and current_step > index:
					mixed_done = true
	var appearance_key := "%s_%s_%s_%s_%s_%s_%s_%d" % [
		str(dine_in),
		str(hot_drink),
		str(order.get("milk_type", "")),
		str(espresso_added),
		str(milk_added),
		str(ice_added),
		str(mixed_done),
		shots_done,
	]
	if appearance_key == _cup_appearance_key:
		return
	_cup_appearance_key = appearance_key

	for handle in [_held_cup_handle, _fpp_cup_handle]:
		if is_instance_valid(handle):
			handle.visible = hot_drink
			var hmat := handle.material_override as StandardMaterial3D
			if dine_in:
				hmat.albedo_color = Color(0.95, 0.94, 0.90, 0.92)
				hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			else:
				hmat.albedo_color = Color(0.32, 0.22, 0.14, 1.0)
				hmat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED

	for sleeve in [_held_cup_sleeve, _fpp_cup_sleeve]:
		if is_instance_valid(sleeve):
			sleeve.visible = not dine_in and hot_drink

	var cup_color := Color(0.95, 0.94, 0.90, 1.0)
	var cup_rough := 0.22
	var use_alpha := false
	if dine_in and hot_drink:
		cup_color = Color(0.96, 0.95, 0.91, 0.94)
		cup_rough = 0.18
		use_alpha = true
	elif dine_in and not hot_drink:
		cup_color = Color(0.84, 0.93, 0.97, 0.38)
		cup_rough = 0.08
		use_alpha = true
	elif not dine_in and not hot_drink:
		cup_color = Color(0.90, 0.95, 0.98, 0.44)
		cup_rough = 0.16
		use_alpha = true
	else:
		cup_color = Color(0.89, 0.85, 0.78, 1.0)
		cup_rough = 0.68
		use_alpha = false

	for idx in range(2):
		var cup_mesh: MeshInstance3D = [_held_cup_mesh, _fpp_held_cup_mesh][idx]
		if not is_instance_valid(cup_mesh):
			continue
		var cyl := cup_mesh.mesh as CylinderMesh
		var s := 1.0 if idx == 0 else 0.92
		if dine_in and hot_drink:
			cyl.top_radius = 0.048 * s
			cyl.bottom_radius = 0.039 * s
			cyl.height = 0.105 * s
		elif dine_in and not hot_drink:
			cyl.top_radius = 0.045 * s
			cyl.bottom_radius = 0.041 * s
			cyl.height = 0.130 * s
		elif not dine_in and not hot_drink:
			cyl.top_radius = 0.049 * s
			cyl.bottom_radius = 0.036 * s
			cyl.height = 0.135 * s
		else:
			cyl.top_radius = 0.048 * s
			cyl.bottom_radius = 0.037 * s
			cyl.height = 0.122 * s
		var material := StandardMaterial3D.new()
		material.albedo_color = cup_color
		material.roughness = cup_rough
		if use_alpha:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cup_mesh.material_override = material

	var dark_espresso := Color(0.15, 0.07, 0.025)
	var milk_tone := Color(0.95, 0.93, 0.88)
	match str(order.get("milk_type", "Full cream")):
		"Oat":
			milk_tone = Color(0.84, 0.75, 0.59)
		"Soy":
			milk_tone = Color(0.92, 0.88, 0.74)

	var base_color := dark_espresso
	if milk_added and mixed_done:
		base_color = dark_espresso.lerp(milk_tone, 0.62)
	elif milk_added:
		base_color = dark_espresso.lerp(milk_tone, 0.18)

	var shot_ratio := 0.20 if int(order.get("shots", 1)) <= 1 or shots_done == 1 else 0.34
	for idx in range(2):
		var liquid: MeshInstance3D = [_held_cup_liquid, _fpp_cup_liquid][idx]
		var milk_layer: MeshInstance3D = [_held_cup_milk_layer, _fpp_cup_milk_layer][idx]
		var ice_node: Node3D = [_held_cup_ice_root, _fpp_cup_ice_root][idx]
		var cup_h := 0.12 if idx == 0 else 0.11
		if is_instance_valid(liquid):
			liquid.visible = espresso_added
			var liquid_material := StandardMaterial3D.new()
			liquid_material.albedo_color = base_color
			liquid_material.roughness = 0.24
			liquid.material_override = liquid_material
			var base_fill := shot_ratio
			if milk_added and mixed_done:
				base_fill = 0.76 if not ice_added else 0.84
			elif milk_added:
				base_fill = 0.34
			var lmesh := liquid.mesh as CylinderMesh
			lmesh.height = cup_h * base_fill
			liquid.position.y = -cup_h * 0.48 + lmesh.height * 0.5
		if is_instance_valid(milk_layer):
			milk_layer.visible = milk_added and not mixed_done
			if milk_layer.visible:
				var mmat := StandardMaterial3D.new()
				mmat.albedo_color = milk_tone
				mmat.roughness = 0.28
				milk_layer.material_override = mmat
				var mmesh := milk_layer.mesh as CylinderMesh
				mmesh.height = cup_h * 0.42
				milk_layer.position.y = -cup_h * 0.48 + cup_h * 0.34 + mmesh.height * 0.5
		if is_instance_valid(ice_node):
			ice_node.visible = ice_added


func _sync_avatar_visibility_for_camera() -> void:
	var show_body := _camera_view_mode != "first_person_hands"
	if is_instance_valid(_visual_root):
		var human := _visual_root.get_node_or_null("HumanModel") as Node3D
		if is_instance_valid(human):
			human.visible = show_body
		var apron := _visual_root.get_node_or_null("GreenApron") as Node3D
		if is_instance_valid(apron):
			apron.visible = show_body
	if is_instance_valid(_fpp_hands_root):
		_fpp_hands_root.visible = not show_body


func _ready() -> void:
	floor_snap_length = 0.22
	_standing_collision_mask = collision_mask
	navigation_agent.path_desired_distance = 0.24
	navigation_agent.target_desired_distance = 0.3
	_collision_shape = $CollisionShape3D
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	set_work_uniform(not city_mode or PlayerState.is_bartender_contract_signed)
	rotation.y = 0.0
	if not city_mode:
		_build_held_cup()

	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(-SHOULDER_RIGHT_OFFSET, STANDING_PIVOT_HEIGHT, 0.0)
	add_child(_camera_pivot)

	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = CAMERA_SPHERE_RADIUS

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpringArm"
	_spring_arm.shape = sphere_shape
	_spring_arm.collision_mask = CAMERA_COLLISION_MASK
	_spring_arm.spring_length = _camera_distance
	_spring_arm.margin = 0.04
	_spring_arm.rotation.y = PI
	_camera_pivot.add_child(_spring_arm)

	_camera_shapecast = ShapeCast3D.new()
	_camera_shapecast.name = "CameraShapeCast"
	_camera_shapecast.shape = sphere_shape
	_camera_shapecast.collision_mask = CAMERA_COLLISION_MASK
	_camera_shapecast.target_position = Vector3(0.0, 0.0, -_camera_distance)
	_camera_shapecast.max_results = 4
	_camera_shapecast.enabled = true
	_camera_pivot.add_child(_camera_shapecast)

	_ceiling_raycast = RayCast3D.new()
	_ceiling_raycast.name = "CeilingRayCast"
	_ceiling_raycast.collision_mask = CEILING_COLLISION_MASK
	_ceiling_raycast.target_position = Vector3(0.0, CEILING_CHECK_HEIGHT, 0.0)
	_ceiling_raycast.enabled = true
	_camera_pivot.add_child(_ceiling_raycast)

	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.current = true
	_camera.fov = 66.0
	_camera.near = 0.06
	_camera_pivot.add_child(_camera)
	if not city_mode:
		_build_fpp_hands()

	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if manager != null and manager.has_signal("camera_settings_changed"):
		manager.connect("camera_settings_changed", _on_manager_camera_settings_changed)
	_sync_avatar_visibility_for_camera()
	_update_camera()


func set_work_uniform(uniform: bool) -> void:
	for child: Node in _visual_root.get_children():
		_visual_root.remove_child(child)
		child.queue_free()
	if city_mode:
		_animation_player = AVATAR_APPEARANCE.build(_visual_root, uniform)
	else:
		_animation_player = CHARACTER_VISUAL.build(_visual_root, true, 101, uniform)
	_sync_avatar_visibility_for_camera()


func restore_heading(yaw: float) -> void:
	rotation.y = yaw
	_camera_yaw = yaw
	_movement_reference_yaw = yaw
	_update_camera()


func _on_manager_camera_settings_changed() -> void:
	if city_mode:
		return
	var manager := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if manager != null and manager.get("camera_settings") is Dictionary:
		apply_camera_settings(manager.get("camera_settings"))


func apply_camera_settings(settings: Dictionary) -> void:
	_min_zoom = clampf(float(settings.get("min_zoom", DEFAULT_MIN_ZOOM)), 0.45, 2.0)
	_max_zoom = clampf(float(settings.get("max_zoom", DEFAULT_MAX_ZOOM)), 2.4, 12.0)
	_pinch_sensitivity = clampf(float(settings.get("pinch_sensitivity", 1.0)), 0.25, 3.0)
	_wheel_sensitivity = clampf(float(settings.get("wheel_sensitivity", 1.0)), 0.25, 3.0)
	look_sensitivity = clampf(float(settings.get("look_sensitivity", look_sensitivity)), 0.003, 0.02)
	var next_mode := _normalize_camera_view_mode(str(settings.get("view_mode", _camera_view_mode)))
	if not next_mode.is_empty():
		_camera_view_mode = next_mode
	var target_zoom := float(settings.get("zoom_distance", _camera_distance))
	if _camera_view_mode == "third_person_follow" and target_zoom < 2.4:
		target_zoom = 3.0
	_camera_distance = clampf(target_zoom, _min_zoom, _max_zoom)
	_sync_avatar_visibility_for_camera()
	_update_camera()


func set_camera_view_mode(view_mode: String) -> void:
	var normalized_mode := _normalize_camera_view_mode(view_mode)
	if normalized_mode.is_empty():
		return
	_camera_view_mode = normalized_mode
	if normalized_mode == "second_person_back":
		_camera_distance = clampf(1.75, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	elif normalized_mode == "third_person_follow":
		_camera_distance = clampf(2.45, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	else:
		_camera_distance = clampf(1.20, _min_zoom, _max_zoom)
		_camera_pitch = deg_to_rad(0.0)
	_sync_avatar_visibility_for_camera()
	_persist_zoom_to_manager()
	_update_camera()


func get_camera_view_mode() -> String:
	return _camera_view_mode


func _normalize_camera_view_mode(view_mode: String) -> String:
	match view_mode:
		"first_person_hands":
			return "first_person_hands"
		"second_person_back", "third_person_back":
			return "second_person_back"
		"third_person_follow", "five_person_wide":
			return "third_person_follow"
	return ""


func zoom_camera(distance_delta: float) -> void:
	_camera_distance = clampf(_camera_distance + distance_delta, _min_zoom, _max_zoom)
	_persist_zoom_to_manager()
	_update_camera()


func apply_pinch_zoom(pinch_pixel_delta: float) -> void:
	if absf(pinch_pixel_delta) < 0.25:
		return
	zoom_camera(-pinch_pixel_delta * 0.014 * _pinch_sensitivity)


func _persist_zoom_to_manager() -> void:
	if not is_inside_tree():
		return
	var manager := get_tree().root.get_node_or_null("GameManager")
	if manager != null and manager.get("camera_settings") is Dictionary:
		var cs: Dictionary = manager.get("camera_settings")
		cs["view_mode"] = _camera_view_mode
		cs["zoom_distance"] = snappedf(_camera_distance, 0.01)
		if manager.has_method("record_mission_progress"):
			manager.call("record_mission_progress", "zoom_view_check", 1)


func set_move_input(input: Vector2) -> void:
	_virtual_move = input.limit_length(1.0)
	if _virtual_move.length_squared() > 0.01:
		if _is_sitting:
			_stand_up()
		_auto_move_active = false
		_auto_direct_waypoints = false
		_pending_seat = false


func set_sprint_input(pressed: bool) -> void:
	_sprint_pressed = pressed


func orbit_camera(relative: Vector2) -> void:
	_orbit_camera(relative)


func set_move_target(target: Vector3, stop_distance: float = 1.0) -> void:
	if _is_sitting:
		_stand_up()
	_auto_move_target = target
	_auto_move_radius = maxf(0.35, stop_distance)
	_auto_waypoints = _route_to_target(target)
	_auto_direct_waypoints = _auto_waypoints.size() > 1
	_auto_waypoint_index = 0
	_navigation_wait = 0.0
	_auto_stuck_timer = 0.0
	_auto_last_pos = global_position
	_auto_move_active = true
	_virtual_move = Vector2.ZERO
	if not _auto_waypoints.is_empty():
		navigation_agent.target_position = _auto_waypoints[0]


func sit_at(seat: Dictionary) -> void:
	if _is_sitting:
		_stand_up()
		return
	_pending_seat = true
	_seat_target = seat.get("position", global_position)
	_seat_stand_position = seat.get("stand_position", _seat_target + Vector3(0, 0, -0.8))
	_seat_facing_yaw = float(seat.get("facing_yaw", rotation.y))
	_seat_visual_offset = seat.get("visual_offset", Vector3(0.0, 0.045, 0.055))
	_seat_marker = seat.get("marker", null) as Marker3D
	_active_chair_bodies = seat.get("chair_bodies", [])
	_seat_index = int(seat.get("index", -1))
	set_move_target(_seat_stand_position, 0.55)
	_auto_direct_waypoints = true
	_pending_seat = true


func stand_up() -> void:
	_stand_up()


func is_sitting() -> bool:
	return _is_sitting


func _route_to_target(target: Vector3) -> Array[Vector3]:
	var waypoints: Array[Vector3] = []
	var route_origin := global_position

	# 1. Descending from Mezzanine Floor 2 if target is on Ground Floor
	if target.y < 1.0 and route_origin.y > 1.0:
		waypoints.append(STAIR_TOP)
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		route_origin = waypoints[-1]

	# 2. Routing from Rear Parking Area (Z < -7.1) to South / Indoor areas
	if route_origin.z < -7.1 and target.z >= -7.0:
		waypoints.append(EAST_WALKWAY_NORTH)
		waypoints.append(EAST_WALKWAY_SOUTH)
		route_origin = waypoints[-1]

	# 3. Routing from West Wing to Main Hall / Exterior
	if route_origin.x < -7.0 and target.x >= -7.0:
		if route_origin.z < 5.0:
			waypoints.append(ACADEMY_DOOR_WEST)
			waypoints.append(ACADEMY_DOOR_EAST)
			route_origin = waypoints[-1]

	# 4. Climbing to Mezzanine Floor 2
	if target.y > 1.0 and route_origin.y < 1.0:
		if route_origin.z > 4.6:
			waypoints.append(Vector3(0.0, 0.02, 4.2))
		waypoints.append(STAIR_BOTTOM + Vector3(0, 0.02, 0))
		waypoints.append(STAIR_LANDING)
		waypoints.append(STAIR_TOP)
		waypoints.append(target)
		return waypoints

	# 5. Routing into Rear Parking Area
	if target.z < -7.1 and route_origin.z >= -7.1:
		if route_origin.z < 4.6 and route_origin.x < 7.0:
			waypoints.append(Vector3(0.0, 0.02, 5.4))
		waypoints.append(EAST_WALKWAY_SOUTH)
		waypoints.append(EAST_WALKWAY_NORTH)
		waypoints.append(target)
		return waypoints

	# 6. Routing into West Coffee Academy Wing (freely walkable for player exploration)
	if target.x < -7.0 and target.z < 5.0 and route_origin.x >= -7.0:
		if route_origin.z < 1.05:
			waypoints.append(Vector3(1.45, 0.02, clampf(route_origin.z, -0.75, 0.45)))
			waypoints.append(Vector3(1.45, 0.02, 3.95))
		waypoints.append(ACADEMY_DOOR_EAST)
		waypoints.append(ACADEMY_DOOR_WEST)
		waypoints.append(target)
		return waypoints

	# 7. Routing behind Main Hall Service Counter (safe aisle routing, avoiding all lounge chairs & tables)
	if _needs_service_counter_entry(target, route_origin):
		if route_origin.z > 4.5:
			route_origin = Vector3(0.0, 0.02, 4.0)
			waypoints.append(route_origin)
		if route_origin.z >= 1.05 and route_origin.z <= 3.75 and route_origin.x > -4.6 and route_origin.x < 4.5:
			var clear_lanes := [-5.65, 1.45, 4.2]
			var best_lane := -5.65
			var best_dist := INF
			for lane_x in clear_lanes:
				var d := absf(route_origin.x - lane_x)
				if d < best_dist:
					best_dist = d
					best_lane = lane_x
			route_origin = Vector3(best_lane, 0.02, route_origin.z)
			waypoints.append(route_origin)
			route_origin = Vector3(best_lane, 0.02, 0.20)
			waypoints.append(route_origin)
		elif route_origin.z > 3.75:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, 4.0)
			waypoints.append(route_origin)
		if route_origin.x > SERVICE_COUNTER_WEST_X:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, minf(route_origin.z, 0.20) if route_origin.z < 3.75 else route_origin.z)
			waypoints.append(route_origin)
		if route_origin.z > SERVICE_COUNTER_APPROACH_Z:
			route_origin = Vector3(SERVICE_COUNTER_WEST_X, 0.02, SERVICE_COUNTER_APPROACH_Z)
			waypoints.append(route_origin)
		waypoints.append(Vector3(target.x, 0.02, SERVICE_COUNTER_APPROACH_Z))

	waypoints.append(target)
	return waypoints


func _needs_service_counter_entry(target: Vector3, route_origin: Vector3) -> bool:
	return (
		target.y < 1.0
		and target.x >= -6.8
		and target.x <= 5.5
		and target.z < -2.0
		and target.z >= -6.9
		and route_origin.y < 1.0
		and route_origin.z > -2.0
	)


func _set_next_auto_waypoint() -> void:
	_auto_waypoint_index += 1
	if _auto_waypoint_index >= _auto_waypoints.size():
		_auto_move_active = false
		if _auto_move_target.z < -2.0 and _auto_move_target.y < 1.0:
			face_station(_auto_move_target)
		_finish_pending_seat()
		return
	navigation_agent.target_position = _auto_waypoints[_auto_waypoint_index]
	_navigation_wait = 0.0


func _set_chair_collision_disabled(disabled: bool) -> void:
	if disabled:
		collision_mask = _standing_collision_mask & (~FURNITURE_LAYER_BIT)
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				add_collision_exception_with(body)
	else:
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				remove_collision_exception_with(body)
		_active_chair_bodies.clear()
		collision_mask = _standing_collision_mask


func _finish_pending_seat() -> void:
	if not _pending_seat:
		return
	global_position = _seat_target
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_auto_move_active = false
	_is_sitting = true
	_pending_seat = false
	_set_chair_collision_disabled(true)
	_collision_shape.set_deferred("disabled", true)
	if is_instance_valid(_seat_marker) and _seat_marker.has_meta("visual_offset"):
		_seat_visual_offset = _seat_marker.get_meta("visual_offset")
	_visual_root.position = _seat_visual_offset
	sat_down.emit(_seat_index)
	_is_walking = false
	CHARACTER_VISUAL.set_sitting(_animation_player, true, _visual_root)
	_sync_avatar_visibility_for_camera()
	if is_instance_valid(_animation_player):
		_animation_player.speed_scale = 1.0
	_update_camera()


func _stand_up() -> void:
	if not _is_sitting:
		return
	global_position = _seat_stand_position
	rotation.y = _seat_facing_yaw
	velocity = Vector3.ZERO
	_is_sitting = false
	_visual_root.position = Vector3.ZERO
	CHARACTER_VISUAL.set_sitting(_animation_player, false, _visual_root)
	_sync_avatar_visibility_for_camera()
	_collision_shape.set_deferred("disabled", false)
	_set_chair_collision_disabled(false)
	_seat_marker = null
	stood_up.emit(_seat_index)
	_seat_index = -1
	_update_camera()


func cancel_auto_move() -> void:
	_auto_move_active = false
	_auto_direct_waypoints = false


func teleport_to(target: Vector3) -> void:
	if _is_sitting:
		_stand_up()
	global_position = target
	velocity = Vector3.ZERO
	_auto_move_active = false
	_auto_direct_waypoints = false
	_virtual_move = Vector2.ZERO
	_pending_seat = false
	_update_camera()


func _physics_process(delta: float) -> void:
	if not city_mode:
		_update_held_cup(delta)
	if _is_sitting:
		global_position = _seat_target
		velocity = Vector3.ZERO
		_update_camera()
		return
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	var input_vector := _virtual_move if _virtual_move.length_squared() > 0.001 else keyboard.limit_length(1.0)
	var movement_strength := 0.0
	var direction := Vector3.ZERO
	if input_vector.length_squared() > 0.01:
		if not _movement_input_active or _camera_view_mode == "first_person_hands":
			_movement_reference_yaw = _camera_yaw
		_movement_input_active = true
		_auto_move_active = false
		_auto_direct_waypoints = false
		movement_strength = minf(input_vector.length(), 1.0)
		direction = _movement_direction(input_vector, _movement_reference_yaw)
	elif _auto_move_active:
		_movement_input_active = false
		_auto_stuck_timer += delta
		if _auto_stuck_timer >= 0.65:
			if global_position.distance_to(_auto_last_pos) < 0.10 and not _pending_seat:
				_auto_waypoints = _route_to_target(_auto_move_target)
				_auto_waypoint_index = 0
				_auto_direct_waypoints = _auto_waypoints.size() > 1
				if not _auto_waypoints.is_empty():
					navigation_agent.target_position = _auto_waypoints[0]
			_auto_stuck_timer = 0.0
			_auto_last_pos = global_position

		var to_target := _auto_move_target - global_position
		var vertical_gap := absf(_auto_move_target.y - global_position.y)
		to_target.y = 0.0
		var arrival_radius := _auto_move_radius + (0.05 if _pending_seat else 0.0)
		if to_target.length() <= arrival_radius and vertical_gap < 0.75:
			_auto_move_active = false
			_finish_pending_seat()
		elif _auto_direct_waypoints:
			var to_waypoint := _auto_waypoints[_auto_waypoint_index] - global_position
			to_waypoint.y = 0.0
			if to_waypoint.length() <= navigation_agent.path_desired_distance:
				_set_next_auto_waypoint()
				if _auto_move_active:
					to_waypoint = _auto_waypoints[_auto_waypoint_index] - global_position
					to_waypoint.y = 0.0
			if _auto_move_active:
				direction = to_waypoint.normalized()
				movement_strength = clampf((to_target.length() + vertical_gap - _auto_move_radius) / 0.7, 0.35, 1.0)
		elif navigation_agent.is_navigation_finished():
			var waypoint := _auto_waypoints[_auto_waypoint_index]
			var to_waypoint := waypoint - global_position
			to_waypoint.y = 0.0
			if to_waypoint.length() <= navigation_agent.target_desired_distance:
				_set_next_auto_waypoint()
				if _auto_move_active:
					direction = (navigation_agent.get_next_path_position() - global_position)
					direction.y = 0.0
					direction = direction.normalized()
					movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
			else:
				_navigation_wait += delta
				direction = to_waypoint.normalized()
				movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
		else:
			direction = navigation_agent.get_next_path_position() - global_position
			direction.y = 0.0
			direction = direction.normalized()
			movement_strength = minf(1.0, (to_target.length() - _auto_move_radius) / 0.7)
	else:
		_movement_input_active = false

	if _is_sitting:
		_update_camera()
		return

	var current_speed := run_speed if _sprint_pressed and movement_strength > 0.0 else walk_speed
	if movement_strength > 0.0 and is_on_floor():
		var floor_normal := get_floor_normal()
		if floor_normal.y > 0.01:
			direction = direction.slide(floor_normal).normalized()
	var target_velocity := direction * current_speed * movement_strength
	var horizontal_velocity := Vector2(velocity.x, velocity.z)
	var change_rate := movement_acceleration if movement_strength > 0.0 else movement_braking
	horizontal_velocity = horizontal_velocity.move_toward(
		Vector2(target_velocity.x, target_velocity.z),
		change_rate * delta
	)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.y
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		var floor_normal := get_floor_normal()
		velocity.y = (
			-(velocity.x * floor_normal.x + velocity.z * floor_normal.z) / floor_normal.y
			if floor_normal.y > 0.01
			else 0.0
		)
	var horizontal_speed := horizontal_velocity.length()
	if horizontal_speed > 0.12:
		_set_walking(true)
		if is_instance_valid(_animation_player):
			_animation_player.speed_scale = clampf(horizontal_speed / current_speed, 0.15, 1.0)
		var turn_weight := 1.0 - exp(-12.0 * delta)
		var facing_direction := direction if movement_strength > 0.01 else Vector3(
			horizontal_velocity.x, 0.0, horizontal_velocity.y
		).normalized()
		rotation.y = lerp_angle(rotation.y, _facing_yaw(Vector2(facing_direction.x, facing_direction.z)), turn_weight)
	else:
		_set_walking(false)
		if is_instance_valid(_animation_player):
			_animation_player.speed_scale = 1.0
	if _camera_view_mode == "first_person_hands" and horizontal_speed <= 0.12:
		rotation.y = _camera_yaw
	move_and_slide()
	if (
		_pending_seat
		and _auto_move_active
		and absf(_seat_target.y - global_position.y) < 0.75
		and Vector2(_seat_target.x - global_position.x, _seat_target.z - global_position.z).length() <= _auto_move_radius
	):
		_auto_move_active = false
		_finish_pending_seat()
	_update_camera()


func _movement_direction(input_vector: Vector2, camera_yaw: float) -> Vector3:
	var local_direction := Vector3(-input_vector.x, 0.0, -input_vector.y)
	return local_direction.rotated(Vector3.UP, camera_yaw).normalized()


func _facing_yaw(horizontal_velocity: Vector2) -> float:
	return atan2(horizontal_velocity.x, horizontal_velocity.y)


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	if _action_anim_timer <= 0.0 and not is_holding_cup():
		_active_tpp_pose = "Walk" if walking else "Idle"
		CHARACTER_VISUAL.set_walking(_animation_player, walking)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and OS.get_name() != "Android":
			_mouse_camera_drag = event.pressed and _is_camera_drag_position(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_camera(-0.22 * _wheel_sensitivity)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_camera(0.22 * _wheel_sensitivity)
	elif event is InputEventMagnifyGesture:
		zoom_camera((1.0 - event.factor) * 2.4 * _pinch_sensitivity)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_EQUAL, KEY_KP_ADD]:
			zoom_camera(-0.25 * _wheel_sensitivity)
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			zoom_camera(0.25 * _wheel_sensitivity)
	elif (
		event is InputEventMouseMotion
		and OS.get_name() != "Android"
		and _mouse_camera_drag
		and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	):
		_orbit_camera(event.relative)
	_update_camera()


func _is_camera_drag_position(position: Vector2) -> bool:
	var viewport_size := get_viewport().get_visible_rect().size
	return (
		position.x >= viewport_size.x * 0.52
		and position.y >= viewport_size.y * 0.16
		and position.y <= viewport_size.y * 0.78
	)


func _orbit_camera(delta: Vector2) -> void:
	_camera_yaw -= delta.x * look_sensitivity
	var pitch_low := deg_to_rad(-48.0) if _camera_view_mode == "first_person_hands" else min_camera_pitch
	var pitch_high := deg_to_rad(52.0) if _camera_view_mode != "second_person_back" else max_camera_pitch
	if _camera_view_mode == "third_person_follow":
		pitch_low = deg_to_rad(-36.0)
		pitch_high = deg_to_rad(36.0)
	_camera_pitch = clampf(_camera_pitch + delta.y * look_sensitivity, pitch_low, pitch_high)
	_update_camera()


func _update_camera() -> void:
	if not is_instance_valid(_camera_pivot) or not is_instance_valid(_camera):
		return
	_sync_avatar_visibility_for_camera()

	# Mode 1: First Person (Hands / Eyes)
	if _camera_view_mode == "first_person_hands":
		var eye_h := SITTING_PIVOT_HEIGHT if _is_sitting else 1.58
		var forward_flat := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, _camera_yaw)
		var eye_pos := global_position + Vector3(0.0, eye_h, 0.0) + forward_flat * 0.10 + _fpp_body_lean_offset
		if is_inside_tree():
			_camera_pivot.global_position = eye_pos
			_camera_pivot.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
		else:
			_camera_pivot.position = Vector3(0.0, eye_h, 0.0)
		_camera.position = Vector3.ZERO
		var zoom_t := inverse_lerp(_min_zoom, _max_zoom, clampf(_camera_distance, _min_zoom, _max_zoom))
		_camera.fov = lerpf(44.0, 76.0, zoom_t)
		_effective_camera_distance = 0.0
		var fpp_pitch := clampf(_camera_pitch, deg_to_rad(-48.0), deg_to_rad(48.0))
		var look_dir := Vector3(0.0, -sin(fpp_pitch), cos(fpp_pitch)).rotated(Vector3.UP, _camera_yaw)
		if is_inside_tree():
			_camera.look_at(_camera_pivot.global_position + look_dir * 2.5, Vector3.UP)
		return

	# SPP & TPP: Monster Hunter Outlanders style orbit camera locked to the character's face at screen center
	var is_tpp := _camera_view_mode == "third_person_follow"
	_camera.fov = 60.0 if is_tpp else 38.0
	var face_height := SITTING_PIVOT_HEIGHT if _is_sitting else STANDING_PIVOT_HEIGHT
	var face_pivot := global_position + Vector3(0.0, face_height, 0.0)
	if is_inside_tree():
		_camera_pivot.global_position = face_pivot
		_camera_pivot.global_rotation = Vector3(0.0, _camera_yaw, 0.0)
	else:
		_camera_pivot.position = Vector3(0.0, face_height, 0.0)
		_camera_pivot.rotation = Vector3(0.0, _camera_yaw, 0.0)

	_auto_tilt_down = 0.0
	_effective_camera_pitch = clampf(_camera_pitch, min_camera_pitch, deg_to_rad(44.0))
	var orbit_dir_local := Vector3(0.0, sin(_effective_camera_pitch), -cos(_effective_camera_pitch)).normalized()
	var desired_distance := _camera_distance
	if is_instance_valid(_spring_arm):
		_spring_arm.spring_length = desired_distance
	var safe_distance := desired_distance
	if is_inside_tree() and is_instance_valid(_camera_shapecast) and get_world_3d() != null:
		_camera_shapecast.target_position = orbit_dir_local * desired_distance
		_camera_shapecast.force_shapecast_update()
		if _camera_shapecast.is_colliding():
			var safe_fraction := _camera_shapecast.get_closest_collision_safe_fraction()
			safe_distance = maxf(0.38, desired_distance * safe_fraction - 0.05)
	_effective_camera_distance = safe_distance
	var cam_local := orbit_dir_local * safe_distance
	var min_local_y := (global_position.y + 0.25) - face_pivot.y
	if cam_local.y < min_local_y:
		cam_local.y = min_local_y
	_camera.position = cam_local

	if is_inside_tree() and is_instance_valid(_ceiling_raycast) and get_world_3d() != null:
		_ceiling_raycast.global_position = _camera.global_position
		_ceiling_raycast.global_rotation = Vector3.ZERO
		_ceiling_raycast.target_position = Vector3(0.0, CEILING_CHECK_HEIGHT, 0.0)
		_ceiling_raycast.force_raycast_update()
		if _ceiling_raycast.is_colliding():
			var hit_point := _ceiling_raycast.get_collision_point()
			var clearance := hit_point.y - _camera.global_position.y
			if clearance < 0.30:
				_camera.global_position.y = hit_point.y - 0.30

	if is_inside_tree():
		_camera.look_at(_camera_pivot.global_position, Vector3.UP)
