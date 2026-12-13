extends CharacterBody3D

const CHARACTER_VISUAL = preload("res://modules/coffee_shop/scripts/character_visual.gd")
const DIALOGUE_BANK = preload("res://modules/coffee_shop/scripts/customer_dialogue_bank.gd")
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LANDING := Vector3(6.11, 1.6, -2.11)
const STAIR_TOP := Vector3(2.65, 3.2, -2.11)
const ROOFTOP_STAIR_BOTTOM := Vector3(8.5, 3.2, -4.5)
const ROOFTOP_STAIR_LANDING := Vector3(8.5, 4.2, -1.2)
const ROOFTOP_STAIR_TOP := Vector3(4.5, 7.19, -1.2)

const MAIN_ENTRANCE_OUTSIDE := Vector3(0.0, 0.02, 5.45)
const MAIN_ENTRANCE_INSIDE := Vector3(0.0, 0.02, 4.00)
const MAIN_AISLE_SOUTH := Vector3(1.45, 0.02, 3.95)
const MAIN_AISLE_NORTH := Vector3(1.45, 0.02, -0.48)
const WEST_PORTAL_EAST := Vector3(-6.10, 0.02, 2.00)
const WEST_PORTAL_WEST := Vector3(-7.85, 0.02, 2.00)
const EAST_WALKWAY_SOUTH := Vector3(8.30, 0.02, 5.60)
const EAST_WALKWAY_NORTH := Vector3(8.30, 0.02, -6.80)

const OBSTACLE_AVOID_MASK := 4 | 16
const CLEARANCE_RAY_LENGTH := 0.85

@export var walk_speed := 2.05
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

var customer_name := "Guest"
var order: Dictionary = {}
var _seat_position := Vector3.ZERO
var _exit_position := Vector3.ZERO
var _pickup_position := Vector3.ZERO
var _cafe: CafeEnvironment
var _seat_record: Dictionary = {}
var _state := "idle"
var _idle_time := 0.0
var _seat_wait_time := 16.0
var _random := RandomNumberGenerator.new()
var _visual_root: Node3D
var _held_cup: Node3D
var _animation_player: AnimationPlayer
var _is_walking := false
var _walk_clock := 0.0
var _collision_shape: CollisionShape3D
var _order_bubble: Label3D
var _final_destination := Vector3.ZERO
var _move_target := Vector3.ZERO
var _route_waypoints: Array[Vector3] = []
var _route_waypoint_index := 0
var _direct_stair_route := false
var _campus_workshop_walk := false
var _remaining_wait_minutes := 200
var _self_service_duration := 0.0
var _self_service_visits := 0
var _self_service_repeat := false
var _is_academy_visitor := false
const CAMPUS_CLASSROOM := Vector3(-3.47, .027, -23.91)
const CAMPUS_SELF_SERVICE := Vector3(4.35, .027, -23.91)
var _active_chair_bodies: Array = []

var _stuck_check_timer := 0.0
var _last_progress_pos := Vector3.ZERO
var _reroute_attempts := 0
var _idle_variation_clock := 0.0
var _idle_phase_offset := 0.0
var _has_rain_gear := false
var _umbrella_root: Node3D
var _umbrella_open_ratio := 1.0
var _umbrella_folding_state := "open"
var _customer_seed := 0
var _greeting_wave_arm: Node3D
var _wave_timer := 0.0
var _wave_clock := 0.0
var _greeting_cooldown := 0.0
var _greeting_bubble_timer := 0.0
var _base_bubble_text := ""
var _ambient_comment_timer := 6.5


func _ready() -> void:
	_random.randomize()
	_customer_seed = _random.randi()
	_idle_phase_offset = _random.randf_range(0.0, TAU)
	_visual_root = Node3D.new()
	_visual_root.name = "CharacterVisual"
	add_child(_visual_root)
	_collision_shape = $CollisionShape3D
	if is_instance_valid(navigation_agent):
		navigation_agent.path_desired_distance = 0.34
		navigation_agent.target_desired_distance = 0.44
		navigation_agent.radius = 0.40
	_animation_player = CHARACTER_VISUAL.build(_visual_root, false, _customer_seed)
	if is_instance_valid(_animation_player):
		_animation_player.speed_scale = _random.randf_range(0.92, 1.08)
	_build_customer_held_cup()
	_build_greeting_wave_arm()
	_ambient_comment_timer = _random.randf_range(4.5, 9.0)
	_last_progress_pos = global_position
	GameManager.customer_served.connect(_on_customer_served)


func set_weather_arrival_gear(weather_name: String) -> void:
	var w := weather_name.to_lower()
	var is_rain_or_cold := (
		w.contains("hujan")
		or w.contains("gerimis")
		or w.contains("badai")
		or w.contains("dingin")
	)
	if not is_rain_or_cold or _has_rain_gear:
		return
	_has_rain_gear = true
	_umbrella_root = CHARACTER_VISUAL.apply_cold_rain_gear(_visual_root, _customer_seed)
	var starts_indoors := _is_indoor_position(global_position)
	_umbrella_open_ratio = 0.0 if starts_indoors else 1.0
	_umbrella_folding_state = "folded" if starts_indoors else "open"
	_apply_umbrella_pose()


func _is_indoor_position(pos: Vector3) -> bool:
	if is_instance_valid(_cafe) and _cafe.district_shared and pos.z >= -30.95 and pos.z < -6.88:
		return absf(pos.x) < 6.9
	return pos.x >= -18.9 and pos.x <= 6.88 and pos.z >= -6.88 and pos.z <= 4.78


func _update_umbrella_transition(delta: float) -> void:
	if not _has_rain_gear or not is_instance_valid(_umbrella_root):
		return
	var indoors := _is_indoor_position(global_position)
	var target_ratio := 0.0 if indoors else 1.0
	if absf(_umbrella_open_ratio - target_ratio) > 0.005:
		_umbrella_open_ratio = move_toward(_umbrella_open_ratio, target_ratio, delta * 1.85)
		_umbrella_folding_state = "folding" if indoors else "opening"
		_apply_umbrella_pose()
	else:
		var settled := "folded" if indoors else "open"
		if _umbrella_folding_state != settled:
			_umbrella_folding_state = settled
			_apply_umbrella_pose()


func _apply_umbrella_pose() -> void:
	if not is_instance_valid(_umbrella_root):
		return
	var open_canopy := _umbrella_root.get_node_or_null("OpenCanopy") as Node3D
	var folded_stick := _umbrella_root.get_node_or_null("FoldedCanopyStick") as MeshInstance3D
	var shaft := _umbrella_root.get_node_or_null("UmbrellaShaft") as Node3D
	var r := clampf(_umbrella_open_ratio, 0.0, 1.0)
	if is_instance_valid(open_canopy):
		open_canopy.visible = r > 0.08
		open_canopy.scale = Vector3(lerpf(0.08, 1.0, r), lerpf(1.35, 1.0, r), lerpf(0.08, 1.0, r))
	if is_instance_valid(folded_stick):
		folded_stick.visible = r < 0.35
	if is_instance_valid(shaft):
		shaft.scale.y = lerpf(0.76, 1.0, r)
	_umbrella_root.position = Vector3(-0.23, lerpf(0.74, 0.96, r), lerpf(0.14, 0.18, r))
	_umbrella_root.rotation_degrees = Vector3(lerpf(168.0, 6.0, r), 0.0, lerpf(-8.0, 4.0, r))


func _build_customer_held_cup() -> void:
	_held_cup = Node3D.new()
	_held_cup.name = "CustomerHeldCup"
	_held_cup.position = Vector3(0.18, 0.96, 0.26)
	_held_cup.visible = false
	var cup := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.044
	cmesh.bottom_radius = 0.034
	cmesh.height = 0.12
	cup.mesh = cmesh
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.93, 0.88)
	cmat.roughness = 0.30
	cup.material_override = cmat
	_held_cup.add_child(cup)
	_visual_root.add_child(_held_cup)


func _build_greeting_wave_arm() -> void:
	_greeting_wave_arm = Node3D.new()
	_greeting_wave_arm.name = "GreetingWaveArm"
	_greeting_wave_arm.position = Vector3(0.20, 1.24, 0.06)
	_greeting_wave_arm.visible = false

	var sleeve_mat := StandardMaterial3D.new()
	var sleeve_palette := [
		Color(0.22, 0.34, 0.48),
		Color(0.42, 0.24, 0.20),
		Color(0.18, 0.36, 0.28),
		Color(0.38, 0.32, 0.24),
	]
	sleeve_mat.albedo_color = sleeve_palette[absi(_customer_seed) % sleeve_palette.size()]
	sleeve_mat.roughness = 0.68

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.65, 0.50)
	skin_mat.roughness = 0.55

	var arm_mesh_inst := MeshInstance3D.new()
	arm_mesh_inst.name = "WaveForearm"
	var arm_cyl := CylinderMesh.new()
	arm_cyl.top_radius = 0.030
	arm_cyl.bottom_radius = 0.036
	arm_cyl.height = 0.28
	arm_mesh_inst.mesh = arm_cyl
	arm_mesh_inst.material_override = sleeve_mat
	arm_mesh_inst.position = Vector3(0.06, 0.14, 0.08)
	arm_mesh_inst.rotation_degrees = Vector3(-18.0, 0.0, -20.0)
	_greeting_wave_arm.add_child(arm_mesh_inst)

	var palm_inst := MeshInstance3D.new()
	palm_inst.name = "WaveOpenHand"
	var palm_box := BoxMesh.new()
	palm_box.size = Vector3(0.072, 0.095, 0.026)
	palm_inst.mesh = palm_box
	palm_inst.material_override = skin_mat
	palm_inst.position = Vector3(0.11, 0.29, 0.12)
	palm_inst.rotation_degrees = Vector3(-12.0, 8.0, -16.0)
	_greeting_wave_arm.add_child(palm_inst)

	_visual_root.add_child(_greeting_wave_arm)


func trigger_passing_greeting(custom_greeting: String = "", duration_sec: float = 1.45) -> void:
	var short_greetings: Array[String] = ["Hai! 👋", "Halo! 👋", "Hii! 👋"]
	var line: String = custom_greeting if not custom_greeting.is_empty() else short_greetings[_random.randi_range(0, short_greetings.size() - 1)]
	_wave_timer = 1.35
	_wave_clock = 0.0
	_greeting_cooldown = 22.0
	_greeting_bubble_timer = duration_sec
	if is_instance_valid(_greeting_wave_arm):
		_greeting_wave_arm.visible = true
	_show_temporary_greeting_bubble("%s\n%s" % [customer_name, line])


func interact_with_barista(time_phase: String) -> String:
	var drink_name := str(order.get("drink", ""))
	var reply := DIALOGUE_BANK.build_contextual_chat(_random, time_phase, _state, drink_name, customer_name)
	var bubble_line := reply
	var colon_idx := reply.find(": ")
	if colon_idx >= 0:
		bubble_line = reply.substr(colon_idx + 2)
	trigger_passing_greeting(bubble_line, 4.2)
	return reply


func get_customer_state() -> String:
	return _state


func _show_temporary_greeting_bubble(greeting_text: String) -> void:
	if not is_instance_valid(_order_bubble):
		set_order_bubble(greeting_text)
		_base_bubble_text = customer_name
	else:
		if _greeting_bubble_timer <= 0.01 or _base_bubble_text.is_empty():
			_base_bubble_text = _order_bubble.text
		_order_bubble.text = greeting_text
	if is_instance_valid(_order_bubble):
		_order_bubble.modulate = Color(0.72, 0.98, 0.84)


func _update_social_and_dialogue(delta: float) -> void:
	if _greeting_cooldown > 0.0:
		_greeting_cooldown = maxf(0.0, _greeting_cooldown - delta)

	if _wave_timer > 0.0:
		_wave_timer = maxf(0.0, _wave_timer - delta)
		_wave_clock += delta * 11.5
		if is_instance_valid(_greeting_wave_arm):
			_greeting_wave_arm.visible = true
			_greeting_wave_arm.rotation_degrees = Vector3(
				-12.0 + sin(_wave_clock * 0.5) * 6.0,
				10.0,
				sin(_wave_clock) * 24.0 - 12.0
			)
		if _wave_timer <= 0.0 and is_instance_valid(_greeting_wave_arm):
			_greeting_wave_arm.visible = false
			_greeting_wave_arm.rotation_degrees = Vector3.ZERO

	if _greeting_bubble_timer > 0.0:
		_greeting_bubble_timer = maxf(0.0, _greeting_bubble_timer - delta)
		if _greeting_bubble_timer <= 0.0:
			set_order_bubble(customer_name)

	if _greeting_cooldown <= 0.0 and _state != "leaving" and is_inside_tree():
		var scene_root := get_tree().current_scene
		if is_instance_valid(scene_root):
			var player := scene_root.get_node_or_null("PlayerBarista") as Node3D
			if is_instance_valid(player):
				var vert_gap := absf(player.global_position.y - global_position.y)
				var flat_gap := Vector2(
					player.global_position.x - global_position.x,
					player.global_position.z - global_position.z
				).length()
				if vert_gap < 1.15 and flat_gap <= 2.35:
					trigger_passing_greeting()


func _refresh_stage_informative_bubble() -> void:
	set_order_bubble(customer_name)


func _exit_tree() -> void:
	if GameManager.customer_served.is_connected(_on_customer_served):
		GameManager.customer_served.disconnect(_on_customer_served)
	if is_instance_valid(_cafe):
		_cafe.release_customer_seat(self)


func configure(
	seat_position: Vector3,
	exit_position: Vector3,
	pickup_position: Vector3,
	cafe: CafeEnvironment = null
) -> void:
	_seat_position = seat_position
	_exit_position = exit_position
	_pickup_position = pickup_position
	_cafe = cafe


func assign_order(next_order: Dictionary, target: Vector3, next_state: String = "counter") -> void:
	order = next_order
	customer_name = str(order.get("customer_name", "Guest"))
	set_guest_name(customer_name)
	if target.distance_to(global_position) > 0.25:
		move_to(target, next_state)
	else:
		_state = next_state


func set_guest_name(next_name: String) -> void:
	customer_name = next_name
	set_order_bubble(customer_name)


func set_order_bubble(text: String) -> void:
	if not is_instance_valid(_order_bubble):
		_order_bubble = Label3D.new()
		_order_bubble.name = "OrderBubble"
		_order_bubble.position = Vector3(0, 2.25, 0)
		_order_bubble.font_size = 30
		_order_bubble.pixel_size = 0.0026
		_order_bubble.outline_size = 8
		_order_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_order_bubble.no_depth_test = false
		add_child(_order_bubble)
	_order_bubble.text = text
	_base_bubble_text = text
	if text.contains("PICK-UP") or text.contains("PICKUP"):
		_order_bubble.modulate = Color(1.0, 0.92, 0.50)
	else:
		_order_bubble.modulate = Color(0.97, 0.97, 0.94)


func begin_waiting(maximum_minutes: int) -> void:
	_remaining_wait_minutes = clampi(maximum_minutes, 20, 600)


func advance_wait_minute() -> bool:
	if not ["queue", "counter", "waiting"].has(_state):
		return false
	_remaining_wait_minutes -= 1
	if _remaining_wait_minutes > 0:
		return false
	set_order_bubble("%s\nMENINGGALKAN ANTREAN" % customer_name)
	move_to(_exit_position, "leaving")
	return true


func start_self_service(target: Vector3) -> void:
	if _self_service_visits >= 2:
		move_to(_exit_position, "leaving")
		return
	_is_academy_visitor = false
	order = {
		"customer_name": customer_name,
		"drink": "Self-service",
		"price": 22000,
		"serving": "dine_in",
	}
	_self_service_repeat = _self_service_visits > 0
	set_order_bubble("%s\nSELF-SERVICE" % customer_name)
	move_to(CAMPUS_SELF_SERVICE if is_instance_valid(_cafe) and _cafe.district_shared else target, "self_service_travel")


func start_academy_workshop(target: Vector3) -> void:
	_is_academy_visitor = true
	order = {
		"customer_name": customer_name,
		"drink": "Coffee Academy",
		"price": 35000,
		"serving": "dine_in",
	}
	set_order_bubble("%s\nCOFFEE ACADEMY" % customer_name)
	move_to(CAMPUS_CLASSROOM if is_instance_valid(_cafe) and _cafe.district_shared else target, "self_service_travel")


func _finish_self_service() -> void:
	_self_service_visits += 1
	if _is_academy_visitor:
		GameManager.complete_customer_academy_workshop(self)
		set_order_bubble("%s\nLULUS CUPPING" % customer_name)
	else:
		GameManager.complete_customer_self_service(self)
		set_order_bubble("%s\nKOPI SIAP" % customer_name)
	if is_instance_valid(_held_cup):
		_held_cup.visible = true
	if not _is_academy_visitor and _self_service_visits < 2 and _random.randf() < 0.08:
		_state = "self_service_pause"
		_idle_time = 0.0
		_self_service_duration = _random.randf_range(8.0, 18.0)
		return
	if _random.randf() < 0.7 and is_instance_valid(_cafe) and not _cafe.district_shared:
		_seat_record = _cafe.claim_customer_seat(self)
		if not _seat_record.is_empty():
			_seat_position = _seat_record.get("position", _seat_position)
			_seat_wait_time = _random.randf_range(14.0, 26.0)
			move_to(_seat_record.get("stand_position", _seat_position), "seat")
			return
	move_to(_exit_position, "leaving")


func move_to(target: Vector3, next_state: String) -> void:
	_state = next_state
	_final_destination = target
	_campus_workshop_walk = is_instance_valid(_cafe) and _cafe.district_shared and (
		target in [CAMPUS_CLASSROOM, CAMPUS_SELF_SERVICE] or global_position.z < -20.50)
	_route_waypoints.clear()
	_route_waypoint_index = 0
	_stuck_check_timer = 0.0
	_reroute_attempts = 0
	_last_progress_pos = global_position

	if target.y > 6.5:
		if global_position.y < 1.0:
			if global_position.z > 4.5:
				_route_waypoints.append(Vector3(0.0, 0.02, 4.2))
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
			_route_waypoints.append(STAIR_BOTTOM)
			_route_waypoints.append(STAIR_LANDING)
			_route_waypoints.append(STAIR_TOP)
		if global_position.y < 3.5:
			_route_waypoints.append(Vector3(2.8, 3.2, -3.4))
			_route_waypoints.append(Vector3(6.0, 3.2, -4.6))
			_route_waypoints.append(Vector3(8.5, 3.2, -5.3))
			_route_waypoints.append(ROOFTOP_STAIR_BOTTOM)
			_route_waypoints.append(ROOFTOP_STAIR_LANDING)
			_route_waypoints.append(ROOFTOP_STAIR_TOP)
		elif global_position.y < 6.5:
			_route_waypoints.append(ROOFTOP_STAIR_LANDING)
			_route_waypoints.append(ROOFTOP_STAIR_TOP)
	elif global_position.y > 6.5:
		_route_waypoints.append(ROOFTOP_STAIR_TOP)
		_route_waypoints.append(ROOFTOP_STAIR_LANDING)
		_route_waypoints.append(ROOFTOP_STAIR_BOTTOM)
		_route_waypoints.append(Vector3(8.5, 3.2, -5.3))
		_route_waypoints.append(Vector3(6.0, 3.2, -4.6))
		_route_waypoints.append(Vector3(2.8, 3.2, -3.4))
		if target.y < 1.0:
			_route_waypoints.append(STAIR_TOP)
			_route_waypoints.append(STAIR_LANDING)
			_route_waypoints.append(STAIR_BOTTOM)
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
			_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 5.4))
			_route_waypoints.append(Vector3(2.4, 0.02, 5.4))
			_route_waypoints.append(Vector3(2.4, 0.02, 4.2))
		_route_waypoints.append(target)
	elif target.y > 1.0 and global_position.y < 1.0:
		if global_position.z > 4.5:
			_route_waypoints.append(Vector3(0.0, 0.02, 4.2))
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
		_route_waypoints.append(STAIR_BOTTOM)
		_route_waypoints.append(STAIR_LANDING)
		_route_waypoints.append(STAIR_TOP)
		if target.z < -2.7:
			_route_waypoints.append(Vector3(1.7, target.y, -2.65))
			_route_waypoints.append(Vector3(target.x, target.y, -2.65))
			_route_waypoints.append(Vector3(target.x, target.y, -3.2))
		_route_waypoints.append(target)
	elif target.y < 1.0 and global_position.y > 1.0:
		if global_position.z < -3.05:
			_route_waypoints.append(Vector3(global_position.x, global_position.y, -2.65))
			_route_waypoints.append(Vector3(1.7, global_position.y, -2.65))
		_route_waypoints.append(Vector3(1.7, 3.2, STAIR_TOP.z))
		_route_waypoints.append(STAIR_TOP)
		_route_waypoints.append(STAIR_LANDING)
		_route_waypoints.append(STAIR_BOTTOM)
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 4.0))
		_route_waypoints.append(Vector3(STAIR_BOTTOM.x, 0.02, 5.4))
		_route_waypoints.append(Vector3(2.4, 0.02, 5.4))
		_route_waypoints.append(Vector3(2.4, 0.02, 4.2))
		_route_waypoints.append_array(_build_ground_safe_route(Vector3(2.4, 0.02, 4.2), target))
	elif target.y < 1.0 and global_position.y < 1.0:
		_route_waypoints.append_array(_build_ground_safe_route(global_position, target))

	if target.y > 6.5:
		if global_position.y < 6.5:
			var rooftop_seat_approach_z := -5.5 if target.z < -4.0 else -2.0
			_route_waypoints.append(Vector3(2.0, ROOFTOP_STAIR_TOP.y, ROOFTOP_STAIR_TOP.z))
			_route_waypoints.append(Vector3(2.0, ROOFTOP_STAIR_TOP.y, rooftop_seat_approach_z))
			_route_waypoints.append(Vector3(target.x, ROOFTOP_STAIR_TOP.y, rooftop_seat_approach_z))
		_route_waypoints.append(target)

	_direct_stair_route = false
	_move_target = _route_waypoints[0] if not _route_waypoints.is_empty() else target
	if is_instance_valid(navigation_agent):
		navigation_agent.target_position = _move_target


func _build_ground_safe_route(origin: Vector3, target: Vector3) -> Array[Vector3]:
	if is_instance_valid(_cafe) and _cafe.district_shared:
		if target in [CAMPUS_CLASSROOM, CAMPUS_SELF_SERVICE] or origin.z < -20.50:
			return _campus_workshop_route(origin, target)
	var pts: Array[Vector3] = []
	var cur := Vector3(origin.x, 0.02, origin.z)
	var dst := Vector3(target.x, 0.02, target.z)

	# 1. Exit Rear Parking Lot via East Covered Walkway
	if cur.z < -7.0 and dst.z >= -7.0:
		pts.append(EAST_WALKWAY_NORTH)
		pts.append(EAST_WALKWAY_SOUTH)
		cur = EAST_WALKWAY_SOUTH

	# 2. Exit East Plaza / Walkway to Front Plaza if entering indoor spaces
	var dst_is_indoor := dst.x <= 6.8 and dst.z < 4.85 and dst.z >= -6.8
	if cur.x > 6.8 and dst_is_indoor:
		if cur.z < 5.0:
			pts.append(EAST_WALKWAY_SOUTH)
		pts.append(MAIN_ENTRANCE_OUTSIDE)
		cur = MAIN_ENTRANCE_OUTSIDE

	# 3. Enter Indoor Wing from Outdoor Patio / Front Plaza
	if cur.z >= 4.85 and dst_is_indoor:
		if dst.x < -7.0:
			var acad_door_out := Vector3(-13.0, 0.02, 5.45)
			var acad_door_in := Vector3(-13.0, 0.02, 4.10)
			pts.append(acad_door_out)
			pts.append(acad_door_in)
			cur = acad_door_in
		else:
			if absf(cur.x) > 1.25:
				pts.append(MAIN_ENTRANCE_OUTSIDE)
			pts.append(MAIN_ENTRANCE_INSIDE)
			cur = MAIN_ENTRANCE_INSIDE

	# 4. Cross between Academy Wing (X < -7.0) and Main Hall (X >= -6.8) inside building
	if cur.x >= -6.8 and cur.z < 4.85 and dst.x < -7.0 and dst.z < 4.85:
		if cur.z < 1.10:
			pts.append(MAIN_AISLE_NORTH)
			pts.append(MAIN_AISLE_SOUTH)
			cur = MAIN_AISLE_SOUTH
		pts.append(Vector3(-5.80, 0.02, 3.95))
		pts.append(WEST_PORTAL_EAST)
		pts.append(WEST_PORTAL_WEST)
		cur = WEST_PORTAL_WEST
	elif cur.x < -7.0 and cur.z < 4.85 and dst.x >= -6.8:
		pts.append(Vector3(-8.40, 0.02, 2.00))
		pts.append(WEST_PORTAL_WEST)
		pts.append(WEST_PORTAL_EAST)
		pts.append(Vector3(-5.80, 0.02, 3.95))
		cur = Vector3(-5.80, 0.02, 3.95)

	# 5. Navigate inside Main Hall avoiding Lounge Tables & Chairs (X in [-5.35, 0.48], Z in [1.15, 3.55])
	var cur_in_main_hall := cur.x >= -6.8 and cur.x <= 6.8 and cur.z < 4.85 and cur.z >= -6.8
	var dst_in_main_hall := dst.x >= -6.8 and dst.x <= 6.8 and dst.z < 4.85 and dst.z >= -6.8
	if cur_in_main_hall and not dst_in_main_hall:
		if cur.z < 1.15:
			pts.append(Vector3(1.45, 0.02, clampf(cur.z, -0.80, 0.45)))
			pts.append(MAIN_AISLE_SOUTH)
		elif cur.z < 3.60 and cur.x < 1.0:
			pts.append(Vector3(cur.x, 0.02, 3.95 if cur.z >= 2.35 else -0.48))
			if pts[-1].z < 0.0:
				pts.append(MAIN_AISLE_NORTH)
			pts.append(MAIN_AISLE_SOUTH)
		pts.append(MAIN_ENTRANCE_INSIDE)
		pts.append(MAIN_ENTRANCE_OUTSIDE)
		cur = MAIN_ENTRANCE_OUTSIDE
		if dst.x > 6.8 and dst.z < 5.0:
			pts.append(EAST_WALKWAY_SOUTH)
	elif cur_in_main_hall and dst_in_main_hall:
		var crosses_lounge := (
			(cur.z >= 1.15 and dst.z < 1.15)
			or (cur.z < 1.15 and dst.z >= 1.15)
			or (_segment_hits_lounge_furniture(cur, dst))
		)
		if crosses_lounge:
			if cur.z >= 3.55:
				pts.append(MAIN_AISLE_SOUTH)
				if dst.z < 2.35:
					pts.append(MAIN_AISLE_NORTH)
					if dst.z >= 0.80:
						pts.append(Vector3(dst.x, 0.02, 0.65))
				else:
					pts.append(Vector3(dst.x, 0.02, 3.95))
			elif cur.z < 1.15:
				pts.append(Vector3(1.45, 0.02, clampf(cur.z, -0.78, 0.45)))
				if dst.z >= 2.35:
					pts.append(MAIN_AISLE_SOUTH)
					pts.append(Vector3(dst.x, 0.02, 3.95))
				elif dst.z >= 0.80:
					pts.append(Vector3(dst.x, 0.02, 0.65))

	# 6. Deduplicate very close consecutive points
	pts.append(target)
	var filtered: Array[Vector3] = []
	var prev := origin
	for pt in pts:
		if filtered.is_empty() and pt.distance_to(prev) < 0.18 and pts.size() > 1:
			continue
		if not filtered.is_empty() and filtered[-1].distance_to(pt) < 0.18:
			continue
		filtered.append(pt)
	if filtered.is_empty():
		filtered.append(target)
	return filtered


func _campus_workshop_route(origin: Vector3, target: Vector3) -> Array[Vector3]:
	var doorway := Vector3(0,.027,-23.91)
	var passage: Array[Vector3] = [
		MAIN_ENTRANCE_INSIDE, Vector3(-5.69,.027,3.95), Vector3(-5.74,.027,.52),
		Vector3(-5.74,.027,-4.53), Vector3(3.29,.027,-4.60),
		Vector3(3.29,.027,-8.24), Vector3(0,.027,-8.83), doorway,
	]
	if target in [CAMPUS_CLASSROOM, CAMPUS_SELF_SERVICE]:
		if origin.z < -20.50:
			return [doorway, target]
		passage.append(target)
	else:
		passage.reverse()
		passage.append(MAIN_ENTRANCE_OUTSIDE)
		passage.append(target)
	return passage


func _segment_hits_lounge_furniture(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 8):
		var t := float(i) / 8.0
		var p := a.lerp(b, t)
		if p.x >= -5.35 and p.x <= 0.55 and p.z >= 1.12 and p.z <= 3.58:
			return true
		if p.x >= 4.65 and p.x <= 6.20 and p.z >= 2.80 and p.z <= 4.65:
			return true
	return false


func _steer_around_obstacles(desired_dir: Vector3) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null or _direct_stair_route:
		return desired_dir
	var space_state := get_world_3d().direct_space_state
	var ray_origin := global_position + Vector3(0.0, 0.52, 0.0)
	var center_query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + desired_dir * CLEARANCE_RAY_LENGTH,
		OBSTACLE_AVOID_MASK,
		[get_rid()]
	)
	var center_hit := space_state.intersect_ray(center_query)
	if center_hit.is_empty():
		return desired_dir

	var best_dir := desired_dir
	var best_clearance := ray_origin.distance_to(center_hit["position"])
	for angle_deg in [-36.0, 36.0, -68.0, 68.0]:
		var candidate := desired_dir.rotated(Vector3.UP, deg_to_rad(angle_deg)).normalized()
		var q := PhysicsRayQueryParameters3D.create(
			ray_origin,
			ray_origin + candidate * (CLEARANCE_RAY_LENGTH + 0.22),
			OBSTACLE_AVOID_MASK,
			[get_rid()]
		)
		var hit := space_state.intersect_ray(q)
		var dist := CLEARANCE_RAY_LENGTH + 0.22 if hit.is_empty() else ray_origin.distance_to(hit["position"])
		if dist > best_clearance + 0.08:
			best_clearance = dist
			best_dir = candidate
			if hit.is_empty():
				break
	return best_dir


func _check_stuck_and_reroute(delta: float) -> void:
	if _direct_stair_route or _campus_workshop_walk:
		_last_progress_pos = global_position
		_stuck_check_timer = 0.0
		return
	_stuck_check_timer += delta
	if _stuck_check_timer < 0.50:
		return
	var moved := Vector2(
		global_position.x - _last_progress_pos.x,
		global_position.z - _last_progress_pos.z
	).length()
	_stuck_check_timer = 0.0
	_last_progress_pos = global_position
	if moved >= 0.14:
		_reroute_attempts = 0
		return

	_reroute_attempts += 1
	var to_goal := _final_destination - global_position
	to_goal.y = 0.0
	if to_goal.length() <= 0.48:
		return

	if _reroute_attempts == 1 and global_position.y < 1.0:
		var side_sign := 1.0 if global_position.x < 1.45 else -1.0
		var perp := Vector3(-to_goal.z, 0.0, to_goal.x).normalized() * 0.85 * side_sign
		var detour := Vector3(
			clampf(global_position.x + perp.x, -6.1, 4.2),
			0.02,
			clampf(global_position.z + perp.z, -0.82, 4.15)
		)
		_route_waypoints = _build_ground_safe_route(detour, _final_destination)
		_route_waypoints.push_front(detour)
		_route_waypoint_index = 0
		_move_target = _route_waypoints[0]
		if is_instance_valid(navigation_agent):
			navigation_agent.target_position = _move_target
	elif global_position.y < 1.0:
		var safe_hub := MAIN_AISLE_NORTH if absf(global_position.z - MAIN_AISLE_NORTH.z) < absf(global_position.z - MAIN_AISLE_SOUTH.z) else MAIN_AISLE_SOUTH
		if global_position.z > 4.6:
			safe_hub = MAIN_ENTRANCE_OUTSIDE
		_route_waypoints = _build_ground_safe_route(safe_hub, _final_destination)
		_route_waypoints.push_front(safe_hub)
		_route_waypoint_index = 0
		_move_target = _route_waypoints[0]
		if is_instance_valid(navigation_agent):
			navigation_agent.target_position = _move_target
		_reroute_attempts = 0


func _physics_process(delta: float) -> void:
	_update_umbrella_transition(delta)
	_update_social_and_dialogue(delta)
	if (
		_state == "idle"
		or _state == "queue_idle"
		or _state == "seated"
		or _state == "pickup_wait"
		or _state == "self_service_wait"
		or _state == "self_service_pause"
		or _state == "waiting"
	):
		_process_idle_state(delta)
		return

	_check_stuck_and_reroute(delta)

	var flat_dist := Vector2(global_position.x - _move_target.x, global_position.z - _move_target.z).length()
	var vert_dist := absf(global_position.y - _move_target.y)
	var desired_tol := navigation_agent.target_desired_distance if is_instance_valid(navigation_agent) else 0.45
	if _campus_workshop_walk:
		desired_tol = minf(desired_tol, .23)
	var reached_waypoint := (
		(flat_dist <= desired_tol and vert_dist <= 0.65)
		or (
			(_direct_stair_route or (is_instance_valid(navigation_agent) and navigation_agent.is_navigation_finished()))
			and global_position.distance_to(_move_target) <= desired_tol + 0.08
		)
	)
	if reached_waypoint:
		if _route_waypoint_index < _route_waypoints.size() - 1:
			_route_waypoint_index += 1
			_move_target = _route_waypoints[_route_waypoint_index]
			var current_waypoint := _route_waypoints[_route_waypoint_index]
			var previous_waypoint := _route_waypoints[_route_waypoint_index - 1]
			_direct_stair_route = (
				current_waypoint.distance_to(ROOFTOP_STAIR_LANDING) < 0.1
				or (
					previous_waypoint.distance_to(ROOFTOP_STAIR_LANDING) < 0.1
					and (
						current_waypoint.distance_to(ROOFTOP_STAIR_TOP) < 0.1
						or current_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
					)
				)
				or current_waypoint.distance_to(STAIR_LANDING) < 0.1
				or (
					previous_waypoint.distance_to(STAIR_LANDING) < 0.1
					and (
						current_waypoint.distance_to(STAIR_TOP) < 0.1
						or current_waypoint.distance_to(STAIR_BOTTOM) < 0.1
					)
				)
				or (
					previous_waypoint.distance_to(STAIR_BOTTOM) < 0.1
					and current_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 4.0)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 4.0)) < 0.1
					and current_waypoint.distance_to(Vector3(STAIR_BOTTOM.x, 0.02, 5.4)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(6.0, 3.2, -4.6)) < 0.1
					and current_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
				)
				or (
					previous_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
					and current_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
				)
				or (
					previous_waypoint.distance_to(ROOFTOP_STAIR_BOTTOM) < 0.1
					and current_waypoint.distance_to(Vector3(8.5, 3.2, -5.3)) < 0.1
				)
			)
			if is_instance_valid(navigation_agent):
				navigation_agent.target_position = _move_target
			_set_walking(false)
			velocity = Vector3.ZERO
			return
		_route_waypoints.clear()
		_complete_move()
		if not is_inside_tree() or _state in ["seated", "pickup_wait", "leaving", "waiting"]:
			return

	var next_position := _move_target
	if not _direct_stair_route and not _campus_workshop_walk and is_instance_valid(navigation_agent) and not navigation_agent.is_navigation_finished():
		var nav_next := navigation_agent.get_next_path_position()
		if nav_next.distance_to(global_position) > 0.05 and nav_next.distance_to(_move_target) <= global_position.distance_to(_move_target) + 2.2:
			next_position = nav_next
	var direction := next_position - global_position
	direction.y = 0
	if direction.length_squared() < 0.0025:
		direction = _move_target - global_position
		direction.y = 0
	if direction.length_squared() < 0.0025:
		_set_walking(false)
		velocity = Vector3.ZERO
		return
	direction = _steer_around_obstacles(direction.normalized())
	if is_on_floor():
		var floor_normal := get_floor_normal()
		if floor_normal.y > 0.01:
			direction = direction.slide(floor_normal).normalized()
	_set_walking(true)
	_walk_clock += delta * 8.0
	_visual_root.position.y = absf(sin(_walk_clock)) * 0.018
	_visual_root.rotation = Vector3.ZERO
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		var floor_normal := get_floor_normal()
		velocity.y = (
			-(velocity.x * floor_normal.x + velocity.z * floor_normal.z) / floor_normal.y
			if floor_normal.y > 0.01
			else 0.0
		)
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), 0.18)
	move_and_slide()


func _process_idle_state(delta: float) -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	_idle_variation_clock += delta
	var t := _idle_variation_clock + _idle_phase_offset
	if _state != "seated" and is_instance_valid(_visual_root):
		var weight_shift_x := sin(t * 0.85) * 0.016
		var breath_y := (sin(t * 1.9) * 0.5 + 0.5) * 0.008
		var glance_window := sin(t * 0.42)
		var subtle_yaw := sin(t * 1.15) * 0.11 if absf(glance_window) > 0.52 else sin(t * 0.55) * 0.035
		var subtle_roll := sin(t * 0.85) * 0.022
		_visual_root.position = Vector3(weight_shift_x, breath_y, 0.0)
		_visual_root.rotation = Vector3(sin(t * 1.3) * 0.014, subtle_yaw, subtle_roll)
	elif _state == "seated" and is_instance_valid(_visual_root):
		_visual_root.rotation = Vector3(sin(t * 1.1) * 0.012, sin(t * 0.65) * 0.06, 0.0)

	if _state == "waiting" or _state == "pickup_wait" or _state == "queue_idle":
		var look_z := -1.75
		var face_counter_yaw := PI if global_position.z > look_z else 0.0
		rotation.y = lerp_angle(rotation.y, face_counter_yaw, 1.0 - exp(-6.0 * delta))
	if _state == "self_service_wait":
		_idle_time += delta
		if _idle_time >= _self_service_duration:
			_finish_self_service()
		return
	if _state == "self_service_pause":
		_idle_time += delta
		if _idle_time >= _self_service_duration:
			start_self_service(Vector3(-13.2, 0.02, 0.35))
		return
	if _state == "seated":
		_idle_time += delta
		if _idle_time >= _seat_wait_time:
			_state = "seat_exit"
			move_to(_seat_record.get("stand_position", _exit_position), "seat_exit")


func _set_chair_exceptions(enabled: bool) -> void:
	if enabled:
		_active_chair_bodies = _seat_record.get("chair_bodies", [])
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				add_collision_exception_with(body)
	else:
		for body in _active_chair_bodies:
			if is_instance_valid(body) and body is PhysicsBody3D:
				remove_collision_exception_with(body)
		_active_chair_bodies.clear()


func _complete_move() -> void:
	_set_walking(false)
	velocity = Vector3.ZERO
	_visual_root.position = Vector3.ZERO
	if _state == "seat":
		global_position = _seat_record.get("position", _seat_position)
		_set_chair_exceptions(true)
		_collision_shape.set_deferred("disabled", true)
		rotation.y = float(_seat_record.get("facing_yaw", rotation.y))
		var visual_offset: Vector3 = _seat_record.get("visual_offset", Vector3(0.0, 0.04, 0.05))
		var marker := _seat_record.get("marker", null) as Marker3D
		if is_instance_valid(marker) and marker.has_meta("visual_offset"):
			visual_offset = marker.get_meta("visual_offset")
		_visual_root.position = visual_offset
		CHARACTER_VISUAL.set_sitting(_animation_player, true, _visual_root)
		set_order_bubble(customer_name)
		_state = "seated"
		_idle_time = 0.0
	elif _state == "seat_exit":
		global_position = _seat_record.get("stand_position", _exit_position)
		rotation.y = float(_seat_record.get("facing_yaw", rotation.y))
		_visual_root.position = Vector3.ZERO
		CHARACTER_VISUAL.set_sitting(_animation_player, false, _visual_root)
		_collision_shape.set_deferred("disabled", false)
		_set_chair_exceptions(false)
		if is_instance_valid(_cafe):
			_cafe.release_customer_seat(self)
		_seat_record.clear()
		move_to(_exit_position, "leaving")
	elif _state == "counter":
		_state = "waiting"
		_refresh_stage_informative_bubble()
		GameManager.customer_at_counter.emit(self)
	elif _state == "queue":
		_state = "queue_idle"
		rotation.y = PI
		_refresh_stage_informative_bubble()
	elif _state == "pickup_travel":
		_state = "pickup_wait"
		_refresh_stage_informative_bubble()
		GameManager.customer_at_pickup.emit(self)
	elif _state == "self_service_travel":
		_state = "self_service_wait"
		_idle_time = 0.0
		_self_service_duration = _random.randf_range(4.0, 8.0)
	elif _state == "leaving":
		queue_free()


func _set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	if _state == "seated":
		CHARACTER_VISUAL.set_sitting(_animation_player, not walking, _visual_root)
	else:
		CHARACTER_VISUAL.set_walking(_animation_player, walking)


func _on_customer_served(customer: Node3D) -> void:
	if customer != self:
		return
	if is_instance_valid(_held_cup):
		_held_cup.visible = true
	if order.get("serving") == "dine_in":
		if is_instance_valid(_cafe):
			_seat_record = _cafe.claim_customer_seat(self)
		if _seat_record.is_empty():
			move_to(_exit_position, "leaving")
			return
		_seat_position = _seat_record.get("position", _seat_position)
		_seat_wait_time = _random.randf_range(14.0, 26.0)
		var approach_target: Vector3 = _seat_record.get("stand_position", _seat_position) if _seat_position.y < 1.0 else _seat_position
		move_to(approach_target, "seat")
	else:
		set_order_bubble("%s\nTERIMA KASIH!" % customer_name)
		move_to(_exit_position, "leaving")


func call_to_pickup(target: Vector3) -> void:
	_pickup_position = target
	move_to(_pickup_position, "pickup_travel")
