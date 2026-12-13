extends Node3D
class_name CafeEnvironment

const EXTERIOR_BUILDER = preload("res://modules/coffee_shop/scripts/exterior_complex.gd")

const WOOD := Color(0.24, 0.15, 0.095)
const WOOD_OAK := Color(0.56, 0.38, 0.22)
const WOOD_LIGHT := Color(0.48, 0.31, 0.18)
const FOREST := Color(0.075, 0.22, 0.15)
const EMERALD := Color(0.157, 0.447, 0.31)
const BRASS := Color(0.76, 0.58, 0.28)
const IRON_BLACK := Color(0.09, 0.10, 0.10)
const TILE := Color(0.67, 0.62, 0.52)
const WALL := Color(0.84, 0.79, 0.70)
const BRICK := Color(0.54, 0.30, 0.21)
const STEEL := Color(0.42, 0.46, 0.45)

const MAIN_HALL_CEILING_Y := 6.0
const MEZZANINE_FLOOR_Y := 3.2
const STAIR_LANDING_Y := 1.6
const STAIR_BOTTOM := Vector3(6.11, 0.0, 1.35)
const STAIR_LOWER_START := Vector3(6.11, 0.0, 1.06)
const STAIR_LOWER_END := Vector3(6.11, STAIR_LANDING_Y, -1.46)
const STAIR_LANDING := Vector3(6.11, STAIR_LANDING_Y, -2.11)
const STAIR_UPPER_START := Vector3(5.46, STAIR_LANDING_Y, -2.11)
const STAIR_UPPER_END := Vector3(2.94, MEZZANINE_FLOOR_Y, -2.11)
const STAIR_TOP := Vector3(2.65, MEZZANINE_FLOOR_Y, -2.11)
const VISITOR_LIFT_WELL := Rect2(4.65, 2.60, 2.44, 2.12)
const STAFF_STAIR_WELL := Rect2(-6.52, -1.53, 1.46, 5.24)

const LAYER_WALL := 1 | 4
const LAYER_CEILING := 1 | 8
const LAYER_FURNITURE := 16
const LAYER_BARTENDER_BLOCK_ONLY := 32

const SEAT_TYPE_OFFSETS := {
	"lounge_chair": Vector3(0.0, 0.025, 0.05),
	"dining_chair": Vector3(0.0, 0.045, 0.055),
	"booth_sofa": Vector3(0.0, 0.040, 0.060),
	"bar_stool": Vector3(0.0, 0.185, 0.020),
	"garden_bench": Vector3(0.0, 0.045, 0.055),
}
const SEAT_TYPE_HEIGHTS := {
	"lounge_chair": 0.45,
	"dining_chair": 0.48,
	"booth_sofa": 0.47,
	"bar_stool": 0.62,
	"garden_bench": 0.48,
}

var _customer_display: Label3D
var _barista_display: Label3D
var _pickup_call_banner: Label3D
var _pickup_banner_timer := 0.0
var _pickup_chime_player: AudioStreamPlayer
var _espresso_ting_player: AudioStreamPlayer
var _seat_spots: Array[Dictionary] = []
var _seat_markers: Array[Marker3D] = []
var _pickup_cups_root: Node3D
var _traffic_cars: Array[Dictionary] = []
var _auto_sliding_doors: Array[Dictionary] = []
var _counter_work_cup: Node3D
var _espresso_shot_glass: MeshInstance3D
var _espresso_drip_particles: GPUParticles3D
var _win11_accept_btn_mesh: MeshInstance3D
var _win11_status_lbl: Label3D
var _steamer_vapor_particles: GPUParticles3D
var _steamer_milk_bottle: MeshInstance3D
var _steamer_pitcher_active: MeshInstance3D
var _station_fx_timer := 0.0
var _station_fx_kind := ""


var district_shared: bool = false
var district_player: CharacterBody3D
var district_manager: Node3D
var main_door_held_open: bool = false
var door_unlocked: bool = true


func _ready() -> void:
	_build_room()
	_build_service_bar()
	_build_lounge()
	_build_decor()
	_build_second_floor()
	_build_customer_only_academy_gates()
	_build_pickup_chime_audio()
	var first_ext_child := get_child_count()
	EXTERIOR_BUILDER.build_phase2_academy_and_self_service(self, district_shared)
	EXTERIOR_BUILDER.build_phase3_patio_and_garden(self)
	if not district_shared:
		_traffic_cars = EXTERIOR_BUILDER.build_phase4_gate_road_and_parking(self)
	_build_automatic_mall_sliding_doors()
	_build_bar_station_live_props()
	_disable_shadows_since(first_ext_child)
	GameManager.order_changed.connect(_refresh_customer_display)
	GameManager.state_changed.connect(_refresh_customer_display)
	if GameManager.has_signal("pickup_called"):
		GameManager.pickup_called.connect(_on_pickup_called)
	if GameManager.has_signal("station_mechanic_triggered"):
		GameManager.station_mechanic_triggered.connect(_on_station_mechanic_triggered)
	_refresh_customer_display()


func _process(delta: float) -> void:
	for item in _traffic_cars:
		var follow := item.get("follow") as PathFollow3D
		if is_instance_valid(follow):
			follow.progress += float(item.get("speed", 6.5)) * delta
	if _pickup_banner_timer > 0.0:
		_pickup_banner_timer = maxf(0.0, _pickup_banner_timer - delta)
		if is_instance_valid(_pickup_call_banner) and _pickup_banner_timer <= 0.0:
			_pickup_call_banner.visible = false
	_update_automatic_sliding_doors(delta)
	_update_bar_station_live_props(delta)


func _build_pickup_chime_audio() -> void:
	_pickup_chime_player = AudioStreamPlayer.new()
	_pickup_chime_player.name = "PickupBellChime"
	_pickup_chime_player.volume_db = -8.0
	var sample_rate := 22050
	var duration_sec := 0.55
	var total_samples := int(float(sample_rate) * duration_sec)
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		var freq := 880.0 if t < 0.22 else 1174.66
		var local_t := t if t < 0.22 else (t - 0.22)
		var env := exp(-local_t * 9.5)
		var wave := (sin(TAU * freq * t) * 0.72 + sin(TAU * freq * 2.0 * t) * 0.28) * env
		var sample_i := clampi(int(wave * 18000.0), -32767, 32767)
		var unsigned_val := sample_i & 0xFFFF
		pcm[i * 2] = unsigned_val & 0xFF
		pcm[i * 2 + 1] = (unsigned_val >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = pcm
	_pickup_chime_player.stream = wav
	add_child(_pickup_chime_player)

	_espresso_ting_player = AudioStreamPlayer.new()
	_espresso_ting_player.name = "EspressoTingBell"
	_espresso_ting_player.volume_db = -6.0
	var ting_samples := int(float(sample_rate) * 0.42)
	var ting_pcm := PackedByteArray()
	ting_pcm.resize(ting_samples * 2)
	for i in range(ting_samples):
		var t := float(i) / float(sample_rate)
		var env := exp(-t * 11.5)
		var wave := (sin(TAU * 2093.0 * t) * 0.68 + sin(TAU * 3135.96 * t) * 0.32) * env
		var sample_i := clampi(int(wave * 19000.0), -32767, 32767)
		var uval := sample_i & 0xFFFF
		ting_pcm[i * 2] = uval & 0xFF
		ting_pcm[i * 2 + 1] = (uval >> 8) & 0xFF
	var ting_wav := AudioStreamWAV.new()
	ting_wav.format = AudioStreamWAV.FORMAT_16_BITS
	ting_wav.mix_rate = sample_rate
	ting_wav.stereo = false
	ting_wav.data = ting_pcm
	_espresso_ting_player.stream = ting_wav
	add_child(_espresso_ting_player)


func _on_pickup_called(customer_names: PackedStringArray, drink_name: String) -> void:
	if is_instance_valid(_pickup_call_banner):
		_pickup_call_banner.text = "PANGGILAN PICK-UP\n%s • %s" % [", ".join(customer_names).to_upper(), drink_name]
		_pickup_call_banner.visible = true
		_pickup_banner_timer = 7.5
	if is_instance_valid(_pickup_chime_player) and DisplayServer.get_name() != "headless":
		_pickup_chime_player.play()


func _build_customer_only_academy_gates() -> void:
	# Architectural Plaque above shared sliding portal: walkable sightseeing for player, customer-only workstations
	_box_layered("Academy customer badge plaque", Vector3(0.08, 0.34, 2.25), Vector3(-6.70, 3.16, 2.0), FOREST, 0.45, false, 0)
	var plaque_lbl := Label3D.new()
	plaque_lbl.name = "AcademyCustomerOnlySign"
	plaque_lbl.text = "GALERI KOPI\n(KELAS & BAR MANDIRI DI BELAKANG LOBI)" if district_shared else "COFFEE ACADEMY & SELF-SERVICE\n(GALERI TERBUKA • INTERAKSI PELANGGAN)"
	plaque_lbl.position = Vector3(-6.64, 3.16, 2.0)
	plaque_lbl.rotation.y = PI * 0.5
	plaque_lbl.font_size = 18
	plaque_lbl.pixel_size = 0.0022
	plaque_lbl.modulate = Color(0.98, 0.92, 0.72)
	plaque_lbl.outline_size = 5
	add_child(plaque_lbl)


func _build_automatic_mall_sliding_doors() -> void:
	_auto_sliding_doors.clear()
	_create_mall_sliding_door(
		"MainEntranceAutoDoor",
		Vector3(0.0, 0.0, 4.88),
		true,
		1.58,
		2.96,
		1.52,
		2.45
	)
	_create_mall_sliding_door(
		"AcademyPortalAutoDoor",
		Vector3(-6.88, 0.0, 2.0),
		false,
		1.72,
		2.84,
		1.55,
		2.35
	)
	_create_mall_sliding_door(
		"AcademyPatioAutoDoor",
		Vector3(-13.0, 0.0, 4.88),
		true,
		1.38,
		3.02,
		1.32,
		2.35
	)
	if district_shared:
		_create_mall_sliding_door("LobbyDropoffAutoDoor", Vector3(4.46, .027, -11.70),
			false, 1.47, 2.55, 1.48, 2.27)


func _create_mall_sliding_door(
	door_name: String,
	center_floor: Vector3,
	slide_along_x: bool,
	half_opening: float,
	door_height: float,
	slide_travel: float,
	sensor_radius: float
) -> void:
	var root := Node3D.new()
	root.name = door_name
	root.position = center_floor
	add_child(root)

	var sensor_mat := _material(Color(0.08, 0.10, 0.11), 0.25)
	var sensor_led_mat := StandardMaterial3D.new()
	sensor_led_mat.albedo_color = Color(0.18, 0.86, 0.54)
	sensor_led_mat.emission_enabled = true
	sensor_led_mat.emission = Color(0.18, 0.92, 0.56)
	sensor_led_mat.emission_energy_multiplier = 1.1

	for side_dir in [-1.0, 1.0]:
		var sensor_box := MeshInstance3D.new()
		var sb_mesh := BoxMesh.new()
		sb_mesh.size = Vector3(0.32, 0.07, 0.08) if slide_along_x else Vector3(0.08, 0.07, 0.32)
		sensor_box.mesh = sb_mesh
		sensor_box.material_override = sensor_mat
		sensor_box.position = (
			Vector3(0.0, door_height + 0.08, side_dir * 0.14)
			if slide_along_x
			else Vector3(side_dir * 0.14, door_height + 0.08, 0.0)
		)
		root.add_child(sensor_box)

		var led := MeshInstance3D.new()
		var l_mesh := BoxMesh.new()
		l_mesh.size = Vector3(0.08, 0.02, 0.09) if slide_along_x else Vector3(0.09, 0.02, 0.08)
		led.mesh = l_mesh
		led.material_override = sensor_led_mat
		led.position = sensor_box.position
		root.add_child(led)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.56, 0.82, 0.88, 0.28)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.12
	var frame_mat := _material(IRON_BLACK, 0.34)
	var leaf_w := half_opening + 0.04

	var leaves: Array[Node3D] = []
	var closed_offsets: Array[Vector3] = []
	var open_offsets: Array[Vector3] = []

	for leaf_sign in [-1.0, 1.0]:
		var leaf_root := Node3D.new()
		leaf_root.name = "SlidingGlassLeaf_%s" % ("L" if leaf_sign < 0.0 else "R")
		var closed_pos := (
			Vector3(leaf_sign * half_opening * 0.5, door_height * 0.5, 0.0)
			if slide_along_x
			else Vector3(0.0, door_height * 0.5, leaf_sign * half_opening * 0.5)
		)
		var open_pos := (
			closed_pos + Vector3(leaf_sign * slide_travel, 0.0, 0.0)
			if slide_along_x
			else closed_pos + Vector3(0.0, 0.0, leaf_sign * slide_travel)
		)
		leaf_root.position = closed_pos

		var pane := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(leaf_w, door_height - 0.06, 0.04) if slide_along_x else Vector3(0.04, door_height - 0.06, leaf_w)
		pane.mesh = pmesh
		pane.material_override = glass_mat
		leaf_root.add_child(pane)

		var top_rail := MeshInstance3D.new()
		var tr_mesh := BoxMesh.new()
		tr_mesh.size = Vector3(leaf_w, 0.06, 0.055) if slide_along_x else Vector3(0.055, 0.06, leaf_w)
		top_rail.mesh = tr_mesh
		top_rail.material_override = frame_mat
		top_rail.position = Vector3(0.0, door_height * 0.5 - 0.03, 0.0)
		leaf_root.add_child(top_rail)

		var bot_rail := MeshInstance3D.new()
		bot_rail.mesh = tr_mesh
		bot_rail.material_override = frame_mat
		bot_rail.position = Vector3(0.0, -door_height * 0.5 + 0.03, 0.0)
		leaf_root.add_child(bot_rail)

		root.add_child(leaf_root)
		leaves.append(leaf_root)
		closed_offsets.append(closed_pos)
		open_offsets.append(open_pos)

	_auto_sliding_doors.append({
		"name": door_name,
		"root": root,
		"center": center_floor,
		"sensor_radius": sensor_radius,
		"leaves": leaves,
		"closed": closed_offsets,
		"open": open_offsets,
		"open_ratio": 0.0,
		"player_inside_sensor": false,
	})


func _update_automatic_sliding_doors(delta: float) -> void:
	if _auto_sliding_doors.is_empty():
		return
	var parent_scene := get_parent()
	var actors: Array[Node3D] = []
	var player_node: Node3D = null
	if is_instance_valid(parent_scene):
		for child in parent_scene.get_children():
			if child is CharacterBody3D:
				actors.append(child)
				if child.name == "PlayerBarista":
					player_node = child
			elif child.name == "StoreManagerNPC" and child is Node3D:
				actors.append(child)

	if is_instance_valid(district_player):
		player_node = district_player
		if not actors.has(district_player):
			actors.append(district_player)
	if is_instance_valid(district_manager):
		actors.append(district_manager)
	for door in _auto_sliding_doors:
		var dcenter: Vector3 = door["center"]
		var srad: float = float(door["sensor_radius"])
		var detected := false
		var player_near := false
		for actor in actors:
			if not is_instance_valid(actor):
				continue
			var apos := actor.global_position
			if absf(apos.y - dcenter.y) > 1.6:
				continue
			var flat_d := Vector2(apos.x - dcenter.x, apos.z - dcenter.z).length()
			if flat_d <= srad:
				detected = true
				if actor == player_node:
					player_near = true
		if player_near and not bool(door["player_inside_sensor"]) and is_instance_valid(player_node):
			if player_node.has_method("trigger_door_hand_gesture"):
				player_node.call("trigger_door_hand_gesture")
		door["player_inside_sensor"] = player_near

		var cur_ratio := float(door["open_ratio"])
		var main_door: bool = absf(dcenter.z - 4.88) < 0.06 and absf(dcenter.x) < 0.10
		if district_shared and main_door:
			detected = (detected or main_door_held_open) and door_unlocked
		var target_ratio := 1.0 if detected else 0.0
		var speed := 3.4 if detected else 2.2
		cur_ratio = move_toward(cur_ratio, target_ratio, delta * speed)
		door["open_ratio"] = cur_ratio

		var leaves: Array = door["leaves"]
		var closed_arr: Array = door["closed"]
		var open_arr: Array = door["open"]
		for idx in range(leaves.size()):
			var leaf := leaves[idx] as Node3D
			if is_instance_valid(leaf):
				leaf.position = (closed_arr[idx] as Vector3).lerp(open_arr[idx] as Vector3, cur_ratio)


func _build_bar_station_live_props() -> void:
	_counter_work_cup = Node3D.new()
	_counter_work_cup.name = "CounterWorkCup"
	_counter_work_cup.position = Vector3(-0.35, 1.18, -2.14)
	_counter_work_cup.visible = false
	var wc_body := MeshInstance3D.new()
	wc_body.name = "CupBody"
	var wc_cyl := CylinderMesh.new()
	wc_cyl.top_radius = 0.045
	wc_cyl.bottom_radius = 0.036
	wc_cyl.height = 0.11
	wc_body.mesh = wc_cyl
	wc_body.material_override = _material(Color(0.95, 0.94, 0.90), 0.24)
	_counter_work_cup.add_child(wc_body)
	var wc_liq := MeshInstance3D.new()
	wc_liq.name = "CupLiquid"
	var wl_cyl := CylinderMesh.new()
	wl_cyl.top_radius = 0.040
	wl_cyl.bottom_radius = 0.034
	wl_cyl.height = 0.025
	wc_liq.mesh = wl_cyl
	wc_liq.material_override = _material(Color(0.18, 0.08, 0.03), 0.24)
	wc_liq.position = Vector3(0.0, -0.035, 0.0)
	_counter_work_cup.add_child(wc_liq)
	add_child(_counter_work_cup)

	_espresso_shot_glass = _cylinder("EspressoShotGlassLive", 0.024, 0.055, Vector3(-0.35, 1.16, -2.02), Color(0.84, 0.92, 0.96), 0.10, false)
	(_espresso_shot_glass.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(_espresso_shot_glass.material_override as StandardMaterial3D).albedo_color = Color(0.84, 0.92, 0.96, 0.55)
	_espresso_shot_glass.visible = false

	_espresso_drip_particles = GPUParticles3D.new()
	_espresso_drip_particles.name = "EspressoLiquidDripFX"
	_espresso_drip_particles.position = Vector3(-0.16, 1.32, -2.10)
	_espresso_drip_particles.amount = 26
	_espresso_drip_particles.lifetime = 0.42
	_espresso_drip_particles.emitting = false
	var dmat := ParticleProcessMaterial.new()
	dmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dmat.emission_box_extents = Vector3(0.012, 0.005, 0.008)
	dmat.direction = Vector3(0.0, -1.0, 0.0)
	dmat.spread = 3.0
	dmat.gravity = Vector3(0.0, -4.5, 0.0)
	dmat.initial_velocity_min = 0.35
	dmat.initial_velocity_max = 0.55
	dmat.color = Color(0.18, 0.08, 0.025, 0.95)
	_espresso_drip_particles.process_material = dmat
	var dquad := QuadMesh.new()
	dquad.size = Vector2(0.008, 0.028)
	var dq_mat := StandardMaterial3D.new()
	dq_mat.albedo_color = Color(0.20, 0.09, 0.03, 0.95)
	dq_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	dq_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dquad.material = dq_mat
	_espresso_drip_particles.draw_pass_1 = dquad
	add_child(_espresso_drip_particles)

	_steamer_milk_bottle = _cylinder("SteamerMilkBottleLive", 0.044, 0.20, Vector3(1.78, 1.22, -2.05), Color(0.95, 0.94, 0.90), 0.28, false)
	_steamer_milk_bottle.visible = false

	_steamer_pitcher_active = _cylinder("SteamerMilkJugLive", 0.048, 0.13, Vector3(2.08, 1.21, -1.96), STEEL, 0.18, false)
	_steamer_pitcher_active.visible = false

	_steamer_vapor_particles = GPUParticles3D.new()
	_steamer_vapor_particles.name = "MilkSteamerVaporFX"
	_steamer_vapor_particles.position = Vector3(2.08, 1.30, -1.92)
	_steamer_vapor_particles.amount = 28
	_steamer_vapor_particles.lifetime = 0.75
	_steamer_vapor_particles.emitting = false
	var vmat := ParticleProcessMaterial.new()
	vmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	vmat.emission_sphere_radius = 0.04
	vmat.direction = Vector3(0.0, 1.0, 0.0)
	vmat.spread = 28.0
	vmat.gravity = Vector3(0.0, 0.65, 0.0)
	vmat.initial_velocity_min = 0.18
	vmat.initial_velocity_max = 0.42
	vmat.scale_min = 0.6
	vmat.scale_max = 1.2
	vmat.color = Color(0.96, 0.97, 0.98, 0.42)
	_steamer_vapor_particles.process_material = vmat
	var vquad := QuadMesh.new()
	vquad.size = Vector2(0.09, 0.09)
	var vq_mat := StandardMaterial3D.new()
	vq_mat.albedo_color = Color(0.96, 0.98, 1.0, 0.36)
	vq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vq_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	vq_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vquad.material = vq_mat
	_steamer_vapor_particles.draw_pass_1 = vquad
	add_child(_steamer_vapor_particles)


func _on_station_mechanic_triggered(kind: String, payload: Dictionary) -> void:
	_station_fx_kind = kind
	_station_fx_timer = 1.25
	var ord: Dictionary = payload.get("order", {})
	if kind == "espresso":
		if is_instance_valid(_espresso_ting_player) and DisplayServer.get_name() != "headless":
			_espresso_ting_player.play()
		if is_instance_valid(_espresso_shot_glass):
			_espresso_shot_glass.visible = true
		if is_instance_valid(_espresso_drip_particles):
			_espresso_drip_particles.emitting = true
	elif kind in ["milk_type", "milk"]:
		if is_instance_valid(_steamer_milk_bottle):
			_steamer_milk_bottle.visible = true
			var bmat := _steamer_milk_bottle.material_override as StandardMaterial3D
			match str(ord.get("milk_type", "Full cream")):
				"Oat":
					bmat.albedo_color = Color(0.84, 0.75, 0.58)
				"Soy":
					bmat.albedo_color = Color(0.92, 0.88, 0.74)
				_:
					bmat.albedo_color = Color(0.96, 0.96, 0.94)
		if is_instance_valid(_steamer_pitcher_active):
			_steamer_pitcher_active.visible = true
		if kind == "milk" and is_instance_valid(_steamer_vapor_particles):
			_steamer_vapor_particles.emitting = true


func _update_bar_station_live_props(delta: float) -> void:
	if _station_fx_timer > 0.0:
		_station_fx_timer = maxf(0.0, _station_fx_timer - delta)
		var phase := 1.0 - (_station_fx_timer / 1.25)
		if _station_fx_kind == "espresso" and is_instance_valid(_espresso_shot_glass):
			_espresso_shot_glass.position = Vector3(-0.26, 1.16 + sin(phase * PI) * 0.10, -2.06 - sin(phase * PI) * 0.06)
			_espresso_shot_glass.rotation.z = sin(phase * PI) * 0.85
		elif _station_fx_kind == "milk" and is_instance_valid(_steamer_pitcher_active):
			_steamer_pitcher_active.position = Vector3(2.04, 1.21 + sin(phase * PI) * 0.11, -2.02 - sin(phase * PI) * 0.08)
			_steamer_pitcher_active.rotation.z = sin(phase * PI) * 0.78
		if _station_fx_timer <= 0.0:
			if is_instance_valid(_espresso_shot_glass):
				_espresso_shot_glass.visible = false
				_espresso_shot_glass.rotation = Vector3.ZERO
			if is_instance_valid(_steamer_milk_bottle):
				_steamer_milk_bottle.visible = false
			if is_instance_valid(_steamer_pitcher_active):
				_steamer_pitcher_active.visible = false
				_steamer_pitcher_active.rotation = Vector3.ZERO
			if is_instance_valid(_steamer_vapor_particles):
				_steamer_vapor_particles.emitting = false
			if is_instance_valid(_espresso_drip_particles):
				_espresso_drip_particles.emitting = false

	if is_instance_valid(_counter_work_cup):
		var show_on_counter := false
		if GameManager.stage == "brewing" and bool(GameManager.current_order.get("cup_collected", false)):
			var steps: Array = GameManager.current_order.get("steps", [])
			if GameManager.current_step < steps.size():
				var ckind := str(steps[GameManager.current_step].get("kind", ""))
				if ckind in ["beans", "espresso"]:
					show_on_counter = true
					_counter_work_cup.position = Vector3(-0.16, 1.18, -2.12)
				elif ckind in ["milk_type", "milk"]:
					show_on_counter = true
					_counter_work_cup.position = Vector3(1.84, 1.18, -2.12)
		_counter_work_cup.visible = show_on_counter


func _build_room() -> void:
	# Floor 1 Main Hall Slab (X: [-7, 7], Z: [-7, 5], size.z = 12.0 so zero overlap with Z >= 5 patio)
	_slab_with_wells("Warm stone tile floor", Vector3(14.0, 0.18, 12.0), Vector3(0.0, -0.063 if district_shared else -0.09, -1.0),
		TILE, 0.76, true, LAYER_WALL, [VISITOR_LIFT_WELL])

	# High Ceiling (Y = 6.0m) + Industrial Steel Beams + Roof Cap
	_slab_with_wells("Main Hall ceiling slab", Vector3(14.2, 0.22, 12.2), Vector3(0.0, MAIN_HALL_CEILING_Y + 0.11, -1.0),
		Color(0.22, 0.24, 0.23), 0.84, true, LAYER_CEILING, [VISITOR_LIFT_WELL, STAFF_STAIR_WELL])
	_slab_with_wells("Main Hall exterior roof cap", Vector3(14.5, 0.18, 12.5), Vector3(0.0, MAIN_HALL_CEILING_Y + 0.31, -1.0),
		Color(0.17, 0.19, 0.18), 0.82, false, LAYER_CEILING, [VISITOR_LIFT_WELL, STAFF_STAIR_WELL])
	for beam_idx in range(5):
		var bx := -5.6 + beam_idx * 2.8
		_slab_with_wells("Main Hall industrial beam %d" % beam_idx, Vector3(0.22, 0.26, 11.6), Vector3(bx, MAIN_HALL_CEILING_Y - 0.13, -1.0), IRON_BLACK, 0.52, false, LAYER_CEILING, [VISITOR_LIFT_WELL, STAFF_STAIR_WELL])
	for cross_z in [-5.2, -1.2, 2.8]:
		_slab_with_wells("Main Hall cross purlin", Vector3(13.6, 0.16, 0.18), Vector3(0.0, MAIN_HALL_CEILING_Y - 0.10, cross_z), IRON_BLACK, 0.52, false, LAYER_CEILING, [VISITOR_LIFT_WELL, STAFF_STAIR_WELL])

	if district_shared:
		for x: float in [-5.50, 5.50]:
			_box_layered("Gallery opening stone pier", Vector3(3.0, MAIN_HALL_CEILING_Y, .24), Vector3(x, MAIN_HALL_CEILING_Y * .5, -6.88), WALL, .88, true, LAYER_WALL)
		_box_layered("Gallery opening head beam", Vector3(8, .42, .24), Vector3(0, 5.79, -6.88), WOOD_OAK, .72, false, 0)
	else:
		_box_layered("Back wall", Vector3(14.0, MAIN_HALL_CEILING_Y, 0.24), Vector3(0.0, MAIN_HALL_CEILING_Y * 0.5, -6.88), WALL, 0.88, true, LAYER_WALL)
		_box_layered("Mezzanine rear brick accent", Vector3(13.4, 2.55, 0.04), Vector3(0.0, 4.58, -6.73), BRICK, 0.90, false, 0)

	# West Shared Wall with Coffee Academy
	if district_shared:
		_box_layered("West wall below manager entrance", Vector3(0.24, 3.2, 6.88), Vector3(-6.88, 1.6, -3.32), WALL, 0.88, true, LAYER_WALL)
		_box_layered("West wall north pier", Vector3(0.24, 2.8, 2.85), Vector3(-6.88, 4.6, -5.335), WALL, 0.88, true, LAYER_WALL)
		_box_layered("West wall south pier", Vector3(0.24, 2.8, 2.25), Vector3(-6.88, 4.6, -1.005), WALL, 0.88, true, LAYER_WALL)
		_box_layered("West manager lintel", Vector3(0.24, 0.48, 1.78), Vector3(-6.88, 5.76, -3.02), WALL, 0.88, true, LAYER_WALL)
	else:
		_box_layered("Left wall north section", Vector3(0.24, MAIN_HALL_CEILING_Y, 6.88), Vector3(-6.88, 3.0, -3.32), WALL, 0.88, true, LAYER_WALL)
	_box_layered("Left wall portal header", Vector3(0.24, 3.05, 3.76), Vector3(-6.88, 4.475, 2.0), WALL, 0.88, true, LAYER_WALL)
	_box_layered("Left wall south pier", Vector3(0.24, MAIN_HALL_CEILING_Y, 0.88), Vector3(-6.88, 3.0, 4.32), WALL, 0.88, true, LAYER_WALL)
	if not district_shared:
		_box_layered("Mezzanine west brick accent", Vector3(0.04, 2.55, 10.2), Vector3(-6.73, 4.58, -1.6), BRICK, 0.90, false, 0)

	# East Side Wall
	_box_layered("Right wall stair backing", Vector3(0.24, MAIN_HALL_CEILING_Y, 8.36), Vector3(6.88, 3.0, -2.58), WALL, 0.88, true, LAYER_WALL)
	_box_layered("Right wall south pier", Vector3(0.24, MAIN_HALL_CEILING_Y, 0.36), Vector3(6.88, 3.0, 4.58), WALL, 0.88, true, LAYER_WALL)
	_box_layered("Right wall window sill", Vector3(0.24, 0.85, 2.80), Vector3(6.88, 0.425, 3.0), WALL, 0.88, true, LAYER_WALL)
	_box_layered("Right wall window header", Vector3(0.24, 2.75, 2.80), Vector3(6.88, 4.625, 3.0), WALL, 0.88, true, LAYER_WALL)
	_glass_panel("Dine-in east window", Vector3(0.06, 2.40, 2.80), Vector3(6.88, 2.05, 3.0))

	# South Front Facade
	_box_layered("Front facade top fascia", Vector3(14.0, 0.45, 0.26), Vector3(0.0, 5.775, 4.88), IRON_BLACK, 0.45, true, LAYER_WALL)
	_box_layered("Front facade corner pier L", Vector3(0.36, 5.55, 0.26), Vector3(-6.82, 2.775, 4.88), IRON_BLACK, 0.45, true, LAYER_WALL)
	_box_layered("Front facade corner pier R", Vector3(0.36, 5.55, 0.26), Vector3(6.82, 2.775, 4.88), IRON_BLACK, 0.45, true, LAYER_WALL)
	_box_layered("Front entrance jamb L", Vector3(0.18, 5.55, 0.26), Vector3(-1.72, 2.775, 4.88), IRON_BLACK, 0.42, true, LAYER_WALL)
	_box_layered("Front entrance jamb R", Vector3(0.18, 5.55, 0.26), Vector3(1.72, 2.775, 4.88), IRON_BLACK, 0.42, true, LAYER_WALL)
	_box_layered("Front entrance transom bar", Vector3(3.26, 0.18, 0.26), Vector3(0.0, 3.05, 4.88), IRON_BLACK, 0.42, true, LAYER_WALL)
	_glass_panel("Front curtain glass lower L", Vector3(4.82, 3.0, 0.06), Vector3(-4.22, 1.50, 4.88))
	_glass_panel("Front curtain glass lower R", Vector3(4.82, 3.0, 0.06), Vector3(4.22, 1.50, 4.88))
	_glass_panel("Front curtain glass upper L", Vector3(4.82, 2.42, 0.06), Vector3(-4.22, 4.35, 4.88))
	_glass_panel("Front curtain glass upper C", Vector3(3.26, 2.42, 0.06), Vector3(0.0, 4.35, 4.88))
	_glass_panel("Front curtain glass upper R", Vector3(4.82, 2.42, 0.06), Vector3(4.22, 4.35, 4.88))
	for mullion_x in [-4.22, 4.22]:
		_box_layered("Front glass mullion", Vector3(0.10, 5.55, 0.14), Vector3(mullion_x, 2.775, 4.88), IRON_BLACK, 0.42, false, 0)
	_box_layered("Front mid transom L", Vector3(4.82, 0.14, 0.14), Vector3(-4.22, 3.05, 4.88), IRON_BLACK, 0.42, false, 0)
	_box_layered("Front mid transom R", Vector3(4.82, 0.14, 0.14), Vector3(4.22, 3.05, 4.88), IRON_BLACK, 0.42, false, 0)
	_box_layered("Entry mat", Vector3(2.4, 0.025, 1.05), Vector3(0.0, 0.012, 4.2), FOREST, 0.94, false, 0)


func _slab_with_wells(label: String, size: Vector3, center: Vector3, color: Color, roughness: float, solid: bool, layer: int, wells: Array[Rect2]) -> void:
	if not district_shared:
		_box_layered(label, size, center, color, roughness, solid, layer)
		return
	var pieces: Array[Rect2] = [Rect2(Vector2(center.x, center.z) - Vector2(size.x, size.z) / 2.0, Vector2(size.x, size.z))]
	for well: Rect2 in wells:
		var remaining: Array[Rect2] = []
		for piece: Rect2 in pieces:
			var cut: Rect2 = piece.intersection(well)
			if not cut.has_area():
				remaining.append(piece)
				continue
			for section: Rect2 in [
				Rect2(piece.position, Vector2(cut.position.x - piece.position.x, piece.size.y)),
				Rect2(Vector2(cut.end.x, piece.position.y), Vector2(piece.end.x - cut.end.x, piece.size.y)),
				Rect2(Vector2(cut.position.x, piece.position.y), Vector2(cut.size.x, cut.position.y - piece.position.y)),
				Rect2(Vector2(cut.position.x, cut.end.y), Vector2(cut.size.x, piece.end.y - cut.end.y)),
			]:
				if section.has_area():
					remaining.append(section)
		pieces = remaining
	for index: int in range(pieces.size()):
		var piece: Rect2 = pieces[index]
		var at: Vector2 = piece.get_center()
		_box_layered(label if pieces.size() == 1 else "%s %d" % [label, index],
			Vector3(piece.size.x, size.y, piece.size.y), Vector3(at.x, center.y, at.y), color, roughness, solid, layer)


func _instantiate_blender_asset(node_name: String, res_path: String, pos: Vector3, yaw: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation.y = yaw
	add_child(inst)
	return inst


func _add_station_plaque(station_title: String, pos: Vector3) -> void:
	var plaque := Label3D.new()
	plaque.text = station_title
	plaque.position = pos
	plaque.rotation.y = PI
	plaque.font_size = 15
	plaque.pixel_size = 0.0020
	plaque.modulate = Color(0.95, 0.88, 0.64)
	plaque.outline_size = 4
	add_child(plaque)


func _build_service_bar() -> void:
	# Main Service Counter (X in [-4.60, +3.70], Z = -1.75) + Pickup Counter (X in [+3.75, +5.35], Z = -1.75)
	_box_layered("Service counter base", Vector3(8.30, 1.0, 1.02), Vector3(-0.45, 0.5, -1.75), WOOD_OAK, 0.64, true, LAYER_FURNITURE)
	_box_layered("Service counter dark kickplate", Vector3(8.34, 0.12, 1.05), Vector3(-0.45, 0.06, -1.75), IRON_BLACK, 0.50, false, 0)
	_box_layered("Stone counter top", Vector3(8.42, 0.12, 1.18), Vector3(-0.45, 1.06, -1.75), Color(0.18, 0.20, 0.19), 0.26, false, 0)

	# Backbar Prep Cabinet along North Wall
	_box_layered("Backbar lower cabinet", Vector3(8.2, 0.94, 0.82), Vector3(-1.7, 0.47, -6.28), WOOD_OAK, 0.66, true, LAYER_FURNITURE)
	_box_layered("Backbar stone worktop", Vector3(8.3, 0.09, 0.90), Vector3(-1.7, 0.985, -6.28), Color(0.18, 0.20, 0.19), 0.28, false, 0)

	# 1. Mesin Kasir Windows 11 Coffee Shop Order OS (Blender 5.3 GLB + Windows 11 Fluent Barista Touch Screen)
	var pos_model := _instantiate_blender_asset("POS2026TerminalModel", "res://modules/coffee_shop/assets/models/pos_2026.glb", Vector3(-2.2, 1.12, -1.75), 0.0)
	if pos_model == null:
		_box_layered("POS cash drawer", Vector3(0.56, 0.11, 0.44), Vector3(-2.2, 1.175, -1.75), IRON_BLACK, 0.28, false, 0)
		_box_layered("POS dual bezel housing", Vector3(0.68, 0.42, 0.05), Vector3(-2.2, 1.56, -1.75), IRON_BLACK, 0.20, false, 0)
		_box_layered("POS receipt printer", Vector3(0.17, 0.16, 0.20), Vector3(-2.59, 1.20, -1.77), IRON_BLACK, 0.26, false, 0)
		_box_layered("POS NFC QRIS pad", Vector3(0.15, 0.05, 0.20), Vector3(-1.81, 1.145, -1.63), IRON_BLACK, 0.22, false, 0)
	_add_station_plaque("MESIN KASIR", Vector3(-2.2, 1.05, -2.35))

	# Windows 11 Desktop & Coffee Shop Order OS UI Panel on Barista Screen (facing -Z toward barista)
	var win11_wall := _box_layered("Win11DesktopWallpaper", Vector3(0.60, 0.34, 0.004), Vector3(-2.2, 1.56, -1.782), Color(0.09, 0.15, 0.26), 0.15, false, 0)
	var w11_mat := win11_wall.material_override as StandardMaterial3D
	w11_mat.emission_enabled = true
	w11_mat.emission = Color(0.10, 0.22, 0.42)
	w11_mat.emission_energy_multiplier = 0.75

	var win11_window := _box_layered("Win11OrderOSWindow", Vector3(0.55, 0.27, 0.004), Vector3(-2.2, 1.575, -1.786), Color(0.95, 0.97, 0.99), 0.18, false, 0)
	var ww_mat := win11_window.material_override as StandardMaterial3D
	ww_mat.emission_enabled = true
	ww_mat.emission = Color(0.88, 0.93, 0.98)
	ww_mat.emission_energy_multiplier = 0.55

	var win11_titlebar := _box_layered("Win11WindowTitlebar", Vector3(0.55, 0.036, 0.005), Vector3(-2.2, 1.692, -1.788), Color(0.08, 0.36, 0.68), 0.18, false, 0)
	(win11_titlebar.material_override as StandardMaterial3D).emission_enabled = true
	(win11_titlebar.material_override as StandardMaterial3D).emission = Color(0.10, 0.42, 0.80)

	var win11_title_lbl := Label3D.new()
	win11_title_lbl.name = "Win11TitlebarLabel"
	win11_title_lbl.position = Vector3(-2.2, 1.692, -1.793)
	win11_title_lbl.rotation.y = PI
	win11_title_lbl.text = "⊞ CoffeePOS 11 — Kasir Utama          —   □   ✕"
	win11_title_lbl.font_size = 11
	win11_title_lbl.pixel_size = 0.0014
	win11_title_lbl.modulate = Color.WHITE
	add_child(win11_title_lbl)

	# POS Live Sales Bar Chart inside Windows 11 App (right side of POS window)
	var chart_heights := [0.042, 0.068, 0.054, 0.084]
	var chart_colors := [Color(0.15, 0.56, 0.92), Color(0.16, 0.72, 0.48), Color(0.92, 0.68, 0.18), Color(0.24, 0.48, 0.88)]
	for ch_i in range(chart_heights.size()):
		var bh: float = chart_heights[ch_i]
		var bar_mesh := _box_layered(
			"Win11SalesChartBar_%d" % ch_i,
			Vector3(0.022, bh, 0.006),
			Vector3(-2.41 + float(ch_i) * 0.030, 1.545 + bh * 0.5, -1.790),
			chart_colors[ch_i],
			0.18,
			false,
			0
		)
		(bar_mesh.material_override as StandardMaterial3D).emission_enabled = true
		(bar_mesh.material_override as StandardMaterial3D).emission = chart_colors[ch_i]

	var win11_taskbar := _box_layered("Win11CenteredTaskbar", Vector3(0.60, 0.028, 0.005), Vector3(-2.2, 1.405, -1.787), Color(0.07, 0.10, 0.16), 0.18, false, 0)
	for tb_i in range(4):
		var tb_col := Color(0.12, 0.56, 0.98) if tb_i == 0 else Color(0.82, 0.88, 0.95)
		var tb_icon := _box_layered("Win11TaskbarIcon_%d" % tb_i, Vector3(0.018, 0.018, 0.006), Vector3(-2.245 + float(tb_i) * 0.03, 1.405, -1.790), tb_col, 0.15, false, 0)
		(tb_icon.material_override as StandardMaterial3D).emission_enabled = true
		(tb_icon.material_override as StandardMaterial3D).emission = tb_col

	var win11_tray := Label3D.new()
	win11_tray.name = "Win11SystemTray"
	win11_tray.position = Vector3(-2.42, 1.405, -1.792)
	win11_tray.rotation.y = PI
	win11_tray.text = "Wi-Fi  🔊  09:49"
	win11_tray.font_size = 9
	win11_tray.pixel_size = 0.0013
	win11_tray.modulate = Color(0.88, 0.92, 0.98)
	add_child(win11_tray)

	_win11_accept_btn_mesh = _box_layered("Win11AcceptOrderButton", Vector3(0.22, 0.056, 0.006), Vector3(-2.2, 1.475, -1.790), Color(0.08, 0.58, 0.34), 0.18, false, 0)
	var acc_mat := _win11_accept_btn_mesh.material_override as StandardMaterial3D
	acc_mat.emission_enabled = true
	acc_mat.emission = Color(0.12, 0.76, 0.44)
	acc_mat.emission_energy_multiplier = 0.9

	_win11_status_lbl = Label3D.new()
	_win11_status_lbl.name = "Win11AcceptButtonLabel"
	_win11_status_lbl.position = Vector3(-2.2, 1.475, -1.796)
	_win11_status_lbl.rotation.y = PI
	_win11_status_lbl.text = "✓ ACCEPT ORDER"
	_win11_status_lbl.font_size = 14
	_win11_status_lbl.pixel_size = 0.0018
	_win11_status_lbl.modulate = Color.WHITE
	_win11_status_lbl.outline_size = 3
	add_child(_win11_status_lbl)

	_customer_display = Label3D.new()
	_customer_display.name = "Customer Order Display"
	_customer_display.position = Vector3(-2.2, 1.56, -1.705)
	_customer_display.font_size = 20
	_customer_display.pixel_size = 0.0021
	_customer_display.modulate = Color(0.95, 0.96, 0.90)
	_customer_display.outline_size = 5
	_customer_display.outline_modulate = Color(0.04, 0.12, 0.09)
	_customer_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_customer_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_customer_display)

	_barista_display = Label3D.new()
	_barista_display.name = "Barista Register Display"
	_barista_display.position = Vector3(-2.2, 1.60, -1.796)
	_barista_display.rotation.y = PI
	_barista_display.text = "Windows 11 • CoffeeOrder OS\nSTAND BY • MENUNGGU ORDER"
	_barista_display.font_size = 15
	_barista_display.pixel_size = 0.0017
	_barista_display.modulate = Color(0.08, 0.14, 0.22)
	_barista_display.outline_size = 2
	_barista_display.outline_modulate = Color(0.95, 0.97, 0.99)
	_barista_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barista_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_barista_display)

	# 2. Complete Coffee Bar Suite in Ergonomic Workflow Order:
	# Kasir (-2.20) -> Tempat Gelas (-1.32) -> Mesin Kopi (-0.35) -> Sirup (0.58) & Gula (1.22) -> Susu (1.98) -> Es & Gula Batu (2.74) -> Finishing (3.45) -> Meja Pick-Up (4.55)
	var cups_st := _instantiate_blender_asset("DineInCupsRackModel", "res://modules/coffee_shop/assets/models/dinein_cups.glb", Vector3(-1.32, 1.12, -1.78), PI)
	if cups_st == null:
		_box_layered("Dine-in cup rack", Vector3(0.42, 0.04, 0.34), Vector3(-1.32, 1.14, -1.78), WOOD_OAK, 0.58, false, 0)
		for c_i in range(3):
			_cylinder("Dine-in ceramic mug %d" % c_i, 0.045, 0.09, Vector3(-1.45 + c_i * 0.13, 1.20, -1.82), Color(0.96, 0.95, 0.92), 0.22)
	_add_station_plaque("TEMPAT GELAS", Vector3(-1.32, 1.05, -2.35))

	var maker := _instantiate_blender_asset("CoffeeMakerModel", "res://modules/coffee_shop/assets/models/coffee_maker.glb", Vector3(-0.35, 1.12, -1.75), PI)
	if maker == null:
		_build_procedural_espresso_equipment()
	_add_station_plaque("MESIN KOPI", Vector3(-0.35, 1.05, -2.35))

	var syrup_st := _instantiate_blender_asset("SyrupStationModel", "res://modules/coffee_shop/assets/models/syrup_station.glb", Vector3(0.58, 1.12, -1.75), PI)
	if syrup_st == null:
		for syr_idx in range(4):
			var scol: Color = [Color(0.72, 0.52, 0.20), Color(0.56, 0.28, 0.09), Color(0.32, 0.16, 0.07), Color(0.44, 0.22, 0.11)][syr_idx]
			_cylinder("Syrup bottle %d" % syr_idx, 0.055, 0.32, Vector3(0.36 + syr_idx * 0.15, 1.28, -1.75), scol, 0.22)
	_add_station_plaque("SIRUP", Vector3(0.58, 1.05, -2.35))

	var sugar_st := _instantiate_blender_asset("SugarStationModel", "res://modules/coffee_shop/assets/models/sugar_station.glb", Vector3(1.22, 1.12, -1.75), PI)
	if sugar_st == null:
		_cylinder("Sugar jar", 0.065, 0.18, Vector3(1.13, 1.21, -1.75), Color(0.95, 0.94, 0.90), 0.18)
		_cylinder("Palm sugar jar", 0.065, 0.20, Vector3(1.31, 1.22, -1.75), Color(0.42, 0.22, 0.09), 0.22)
	_add_station_plaque("GULA", Vector3(1.22, 1.05, -2.35))

	var steamer := _instantiate_blender_asset("MilkSteamerModel", "res://modules/coffee_shop/assets/models/milk_steamer.glb", Vector3(1.98, 1.12, -1.75), PI)
	if steamer == null:
		_box_layered("Milk steamer unit", Vector3(0.34, 0.42, 0.34), Vector3(1.98, 1.33, -1.82), STEEL, 0.22, false, 0)
		_cylinder("Steamer pitcher", 0.08, 0.20, Vector3(2.14, 1.22, -1.72), STEEL, 0.20)
	_add_station_plaque("STEAMER SUSU", Vector3(1.98, 1.05, -2.35))

	var ice_st := _instantiate_blender_asset("IceStationModel", "res://modules/coffee_shop/assets/models/ice_station.glb", Vector3(2.74, 1.12, -1.75), PI)
	if ice_st == null:
		_box_layered("Ice cube storage bin", Vector3(0.42, 0.22, 0.36), Vector3(2.74, 1.23, -1.75), STEEL, 0.20, false, 0)
		_box_layered("Ice cube scoop", Vector3(0.06, 0.05, 0.10), Vector3(2.94, 1.28, -1.72), IRON_BLACK, 0.30, false, 0)
	_add_station_plaque("ES & GULA BATU", Vector3(2.74, 1.05, -2.35))

	var mixer_st := _instantiate_blender_asset("MixerFinishingModel", "res://modules/coffee_shop/assets/models/mixer_finishing.glb", Vector3(3.45, 1.12, -1.75), PI)
	if mixer_st == null:
		_box_layered("Mixing bar mat", Vector3(0.48, 0.015, 0.40), Vector3(3.45, 1.128, -1.75), IRON_BLACK, 0.72, false, 0)
		_box_layered("Electric mixer base", Vector3(0.16, 0.34, 0.18), Vector3(3.38, 1.29, -1.82), STEEL, 0.22, false, 0)
	_add_station_plaque("PROSES FINISHING", Vector3(3.45, 1.05, -2.35))

	# Backbar Dishwashing Sink & Drying Rack
	_box_layered("Sink basin frame", Vector3(0.92, 0.06, 0.62), Vector3(1.25, 1.04, -6.25), STEEL, 0.22, false, 0)
	_box_layered("Sink basin water", Vector3(0.76, 0.02, 0.46), Vector3(1.25, 1.05, -6.25), Color(0.55, 0.78, 0.88), 0.12, false, 0)
	_cylinder("Sink faucet stem", 0.022, 0.34, Vector3(1.25, 1.22, -6.48), STEEL, 0.18)
	_box_layered("Sink faucet spout", Vector3(0.04, 0.04, 0.20), Vector3(1.25, 1.38, -6.38), STEEL, 0.18, false, 0)
	_box_layered("Drying rack base", Vector3(0.58, 0.03, 0.44), Vector3(2.05, 1.045, -6.25), STEEL, 0.28, false, 0)

	# 3. Meja Pick-Up Pesanan (X = 4.55, Z = -1.75) + 3D Served Cup Slots + Name Call Banner
	_box_layered("Pickup counter", Vector3(1.75, 0.90, 0.94), Vector3(4.55, 0.45, -1.75), WOOD_LIGHT, 0.66, true, LAYER_FURNITURE)
	_box_layered("Pickup stone top", Vector3(1.85, 0.11, 1.04), Vector3(4.55, 0.955, -1.75), Color(0.24, 0.26, 0.25), 0.28, false, 0)
	_instantiate_blender_asset("PickupTableModel", "res://modules/coffee_shop/assets/models/pickup_table.glb", Vector3(4.55, 0.0, -1.75), 0.0)
	_box_layered("Pickup sign", Vector3(1.35, 0.30, 0.05), Vector3(4.55, 1.28, -1.75), FOREST, 0.65, false, 0)
	var pickup_label := Label3D.new()
	pickup_label.name = "PickupSignLabel"
	pickup_label.text = "MEJA PICK-UP"
	pickup_label.position = Vector3(4.55, 1.28, -1.71)
	pickup_label.font_size = 24
	pickup_label.pixel_size = 0.0023
	pickup_label.modulate = Color(0.98, 0.95, 0.85)
	add_child(pickup_label)

	_pickup_call_banner = Label3D.new()
	_pickup_call_banner.name = "PickupCallBanner"
	_pickup_call_banner.position = Vector3(4.55, 1.66, -1.71)
	_pickup_call_banner.font_size = 22
	_pickup_call_banner.pixel_size = 0.0024
	_pickup_call_banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pickup_call_banner.modulate = Color(1.0, 0.88, 0.38)
	_pickup_call_banner.outline_size = 7
	_pickup_call_banner.visible = false
	add_child(_pickup_call_banner)

	_pickup_cups_root = Node3D.new()
	_pickup_cups_root.name = "PickupCupsRoot"
	add_child(_pickup_cups_root)

	# 4. Floor Queue Markers in front of Cashier POS 2026
	for q_i in range(3):
		var q_pos := Vector3(-2.2 + 0.95 + float(q_i) * 0.92, 0.008, -0.55)
		_cylinder("QueueFloorDisc_%d" % q_i, 0.22, 0.012, q_pos, FOREST if q_i > 0 else BRASS, 0.55, false)


func _build_procedural_espresso_equipment() -> void:
	_box_layered("Espresso machine body", Vector3(1.18, 0.62, 0.58), Vector3(-0.65, 1.43, -1.75), IRON_BLACK, 0.24, false, 0)
	_box_layered("Espresso machine steel front", Vector3(1.04, 0.42, 0.08), Vector3(-0.65, 1.42, -2.04), STEEL, 0.22, false, 0)
	for gh_x in [-0.90, -0.40]:
		_box_layered("Espresso group head", Vector3(0.18, 0.16, 0.20), Vector3(gh_x, 1.36, -2.08), BRASS, 0.24, false, 0)


func _refresh_pickup_cups() -> void:
	if not is_instance_valid(_pickup_cups_root):
		return
	for child in _pickup_cups_root.get_children():
		child.queue_free()
	var count := mini(GameManager.pickup_orders.size(), 5)
	for i in range(count):
		var pickup: Dictionary = GameManager.pickup_orders[i]
		var order: Dictionary = pickup.get("order", pickup)
		var serving_str := str(order.get("serving", "dine_in"))
		var is_dine_in := serving_str == "dine_in"
		var slot_x := 4.05 + float(i) * 0.25
		var slot_pos := Vector3(slot_x, 1.018, -1.72)

		# Glowing ready coaster ring under cup
		var ring := MeshInstance3D.new()
		var rmesh := CylinderMesh.new()
		rmesh.top_radius = 0.078
		rmesh.bottom_radius = 0.078
		rmesh.height = 0.008
		ring.mesh = rmesh
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.20, 0.78, 0.48)
		rmat.emission_enabled = true
		rmat.emission = Color(0.22, 0.85, 0.52)
		rmat.emission_energy_multiplier = 0.9
		ring.material_override = rmat
		ring.position = slot_pos
		_pickup_cups_root.add_child(ring)

		var glb_path := "res://modules/coffee_shop/assets/models/pickup_cup_dinein.glb" if is_dine_in else "res://modules/coffee_shop/assets/models/pickup_bag_takeaway.glb"
		if not is_dine_in and not ResourceLoader.exists(glb_path):
			glb_path = "res://modules/coffee_shop/assets/models/pickup_cup_takeaway.glb"
		var loaded_cup := false
		if ResourceLoader.exists(glb_path):
			var cup_scene := load(glb_path) as PackedScene
			if cup_scene != null:
				var cup_inst := cup_scene.instantiate() as Node3D
				if cup_inst != null:
					cup_inst.name = "ServedDineInCup_%d" % i if is_dine_in else "ServedTakeawayBrownBag_%d" % i
					cup_inst.position = slot_pos + Vector3(0.0, 0.004, 0.0)
					_pickup_cups_root.add_child(cup_inst)
					loaded_cup = true
		if not loaded_cup:
			if is_dine_in:
				var cup := MeshInstance3D.new()
				cup.name = "ServedDineInCup_%d" % i
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.052
				mesh.bottom_radius = 0.038
				mesh.height = 0.12
				cup.mesh = mesh
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.96, 0.95, 0.91)
				mat.roughness = 0.22
				cup.material_override = mat
				cup.position = slot_pos + Vector3(0.0, 0.068, 0.0)
				_pickup_cups_root.add_child(cup)
			else:
				var bag := MeshInstance3D.new()
				bag.name = "ServedTakeawayBrownBag_%d" % i
				var bmesh := BoxMesh.new()
				bmesh.size = Vector3(0.14, 0.21, 0.10)
				bag.mesh = bmesh
				var bmat := StandardMaterial3D.new()
				bmat.albedo_color = Color(0.55, 0.37, 0.20)
				bmat.roughness = 0.78
				bag.material_override = bmat
				bag.position = slot_pos + Vector3(0.0, 0.108, 0.0)
				_pickup_cups_root.add_child(bag)

		var cname := str(order.get("customer_name", "Pelanggan"))
		var dname := str(order.get("drink", "Kopi"))
		var cup_label := Label3D.new()
		cup_label.text = "#%d %s\n%s" % [i + 1, cname, dname]
		cup_label.position = slot_pos + Vector3(0.0, 0.24, 0.0)
		cup_label.font_size = 16
		cup_label.pixel_size = 0.0020
		cup_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cup_label.modulate = Color(0.99, 0.96, 0.84)
		cup_label.outline_size = 6
		_pickup_cups_root.add_child(cup_label)


func _refresh_customer_display() -> void:
	_refresh_pickup_cups()
	if is_instance_valid(_customer_display):
		if GameManager.current_order.is_empty():
			_customer_display.text = "SELAMAT DATANG\nSILAKAN PESAN"
		else:
			var code := str(GameManager.current_order.get("order_code", "POS 2026"))
			var pay_stat := str(GameManager.current_order.get("payment_status", "MENUNGGU"))
			_customer_display.text = "%s • %s\n%s (Rp %d)" % [
				code if not code.is_empty() else "PESANAN AKTIF",
				pay_stat,
				GameManager.current_order.get("drink", "KOPI"),
				int(GameManager.current_order.get("price", 28000)),
			]
	if is_instance_valid(_barista_display):
		if GameManager.current_order.is_empty():
			_barista_display.text = "Windows 11 • CoffeeOrder OS\nMENUNGGU ORDER PELANGGAN"
			if is_instance_valid(_win11_status_lbl):
				_win11_status_lbl.text = "STAND BY"
		else:
			var batch_n := int(GameManager.call("get_same_drink_batch_count")) if GameManager.has_method("get_same_drink_batch_count") else 1
			var batch_tag := " [BATCH x%d]" % batch_n if batch_n >= 2 else ""
			_barista_display.text = "Windows 11 • Order #%s%s\n%s — %s (Rp %d)" % [
				str(GameManager.current_order.get("order_code", "NEW")),
				batch_tag,
				str(GameManager.current_order.get("customer_name", "TAMU")).to_upper(),
				str(GameManager.current_order.get("drink", "KOPI")),
				int(GameManager.current_order.get("price", 28000)),
			]
			if is_instance_valid(_win11_status_lbl):
				_win11_status_lbl.text = "✓ ACCEPT ORDER" if GameManager.stage == "waiting" else "IN PROGRESS"


func _extract_glb_seat_anchor_offset(chair_inst: Node3D, seat_type: String) -> Vector3:
	var fallback: Vector3 = SEAT_TYPE_OFFSETS.get(seat_type, Vector3(0.0, 0.045, 0.055))
	if not is_instance_valid(chair_inst):
		return fallback
	var anchor := chair_inst.find_child("SeatAnchor", true, false) as Node3D
	if anchor == null:
		return fallback
	var base_hip_y := 0.425 if seat_type != "bar_stool" else 0.435
	return Vector3(anchor.position.x, maxf(0.02, anchor.position.y - base_hip_y), anchor.position.z)


func _build_lounge() -> void:
	for index in range(3):
		var x := -4.6 + index * 2.15
		_box_layered("Lounge table %d" % index, Vector3(1.22, 0.10, 0.84), Vector3(x, 0.78, 2.35), WOOD_OAK, 0.58, true, LAYER_FURNITURE)
		_cylinder("Table pedestal %d" % index, 0.075, 0.74, Vector3(x, 0.38, 2.35), IRON_BLACK, 0.46, true)
		_cylinder("Lounge coffee cup %d" % index, 0.08, 0.13, Vector3(x + 0.26, 0.90, 2.32), Color(0.92, 0.89, 0.82), 0.30)
		var tbl_col := get_node_or_null("Lounge table %d collision" % index) as StaticBody3D
		for side in [-1.0, 1.0]:
			var z := 1.72 if side < 0 else 2.98
			# North chair (z=1.72) faces +Z (yaw=0.0) toward table (z=2.35); South chair (z=2.98) faces -Z (yaw=PI) toward table!
			var yaw := 0.0 if side < 0 else PI
			var back_z := z + (0.25 if side > 0 else -0.25)
			var seat_name := "Chair seat" if (index == 0 and side < 0) else "Chair seat %d_%s" % [index, "N" if side < 0 else "S"]
			var back_name := "Chair back" if (index == 0 and side < 0) else "Chair back %d_%s" % [index, "N" if side < 0 else "S"]

			var glb_chair := _instantiate_blender_asset(
				"BlenderLoungeChair_%d_%s" % [index, "N" if side < 0 else "S"],
				"res://modules/coffee_shop/assets/models/chair_lounge.glb",
				Vector3(x, 0.0, z),
				yaw
			)
			var seat_box := _box_layered(seat_name, Vector3(0.58, 0.07, 0.56), Vector3(x, 0.415, z), WOOD_OAK, 0.64, true, LAYER_FURNITURE)
			var back_box := _box_layered(back_name, Vector3(0.58, 0.44, 0.07), Vector3(x, 0.71, back_z), WOOD, 0.68, true, LAYER_FURNITURE)
			if glb_chair != null:
				seat_box.visible = false
				back_box.visible = false
			else:
				for lx in [-0.25, 0.25]:
					for lz in [-0.24, 0.24]:
						_box_layered("Lounge chair leg", Vector3(0.05, 0.42, 0.05), Vector3(x + lx, 0.21, z + lz), IRON_BLACK, 0.42, false, 0)

			var cbodies: Array = []
			var s_col := get_node_or_null("%s collision" % seat_name) as StaticBody3D
			var b_col := get_node_or_null("%s collision" % back_name) as StaticBody3D
			if is_instance_valid(s_col):
				cbodies.append(s_col)
			if is_instance_valid(b_col):
				cbodies.append(b_col)
			if is_instance_valid(tbl_col):
				cbodies.append(tbl_col)
			var v_offset := _extract_glb_seat_anchor_offset(glb_chair, "lounge_chair")
			_register_seat_marker(Vector3(x, 0.0, z), yaw, Vector3(0.0, 0.0, side * 0.80), v_offset, cbodies, "main_hall", "lounge_chair")

	# East Window-side Emerald Sofa Nook (facing -Z toward table at Z = 3.35 -> yaw = PI!)
	var window_x: float = 2.73 if district_shared else 5.35
	_box_layered("Window-side dine-in table", Vector3(1.05, 0.10, 0.74), Vector3(window_x, 0.78, 3.35), WOOD_OAK, 0.58, true, LAYER_FURNITURE)
	_cylinder("Window table pedestal", 0.075, 0.74, Vector3(window_x, 0.38, 3.35), IRON_BLACK, 0.46, true)
	_box_layered("Window-side chair seat", Vector3(1.15, 0.46, 0.62), Vector3(window_x, 0.23, 4.18), EMERALD, 0.78, true, LAYER_FURNITURE)
	_box_layered("Window-side chair back", Vector3(1.15, 0.54, 0.14), Vector3(window_x, 0.72, 4.44), EMERALD, 0.78, true, LAYER_FURNITURE)
	var win_bodies: Array = []
	for cname in ["Window-side chair seat collision", "Window-side chair back collision", "Window-side dine-in table collision"]:
		var col := get_node_or_null(cname) as StaticBody3D
		if is_instance_valid(col):
			win_bodies.append(col)
	_register_seat_marker(Vector3(window_x, 0.0, 4.12), PI, Vector3(-0.95, 0.0, -0.75), SEAT_TYPE_OFFSETS["booth_sofa"], win_bodies, "main_hall", "booth_sofa")

	# West Espresso Tasting High-Bar & 2 Blender 5.3 Bar Stools (X = -4.25..-3.50, Z = -0.58, facing counter at -Z -> yaw = PI)
	for st_i in range(2):
		var sx := -4.25 + float(st_i) * 0.72
		var sz := -0.78
		var stool_glb := _instantiate_blender_asset("BlenderBarStool_%d" % st_i, "res://modules/coffee_shop/assets/models/chair_stool.glb", Vector3(sx, 0.0, sz), PI)
		var stool_col_mesh := _cylinder("Bar stool seat %d" % st_i, 0.20, 0.08, Vector3(sx, 0.58, sz), EMERALD, 0.58, true)
		if stool_glb != null:
			stool_col_mesh.visible = false
		else:
			_cylinder("Bar stool post %d" % st_i, 0.04, 0.54, Vector3(sx, 0.27, sz), IRON_BLACK, 0.36, false)
			_cylinder("Bar stool footring %d" % st_i, 0.18, 0.02, Vector3(sx, 0.185, sz), BRASS, 0.28, false)
		var sbodies: Array = []
		var scol := get_node_or_null("Bar stool seat %d collision" % st_i) as StaticBody3D
		var counter_col := get_node_or_null("Service counter base collision") as StaticBody3D
		if is_instance_valid(scol):
			sbodies.append(scol)
		if is_instance_valid(counter_col):
			sbodies.append(counter_col)
		var stool_offset := _extract_glb_seat_anchor_offset(stool_glb, "bar_stool")
		_register_seat_marker(Vector3(sx, 0.0, sz), PI, Vector3(0.0, 0.0, 0.72), stool_offset, sbodies, "main_hall", "bar_stool")


func _build_second_floor() -> void:
	var first_new_child := get_child_count()

	# 1. Solid Lantai 2 Mezzanine Floor Slabs at Y = 3.20m
	_box_layered("Mezzanine rear floor", Vector3(13.52, 0.18, 4.00), Vector3(0.0, MEZZANINE_FLOOR_Y - 0.09, -4.76), WOOD_OAK, 0.72, true, LAYER_WALL)
	_box_layered("Mezzanine stair arrival floor", Vector3(9.70, 0.18, 1.30), Vector3(-1.91, MEZZANINE_FLOOR_Y - 0.09, -2.11), WOOD_OAK, 0.72, true, LAYER_WALL)
	_box_layered("Mezzanine west balcony floor", Vector3(4.56, 0.18, 5.06), Vector3(-4.48, MEZZANINE_FLOOR_Y - 0.09, 1.07), WOOD_OAK, 0.72, true, LAYER_WALL)
	if district_shared:
		_slab_with_wells("Lobby lift gallery", Vector3(8.98, .18, 2.80), Vector3(2.29, MEZZANINE_FLOOR_Y - .09, 3.34),
			WOOD_OAK, .72, true, LAYER_WALL, [VISITOR_LIFT_WELL])
		_glass_panel("Lobby lift gallery guard", Vector3(8.98, .98, .06), Vector3(2.29, 3.70, 1.96))

	_box_layered("Mezzanine steel fascia Z", Vector3(5.24, 0.22, 0.08), Vector3(0.32, MEZZANINE_FLOOR_Y - 0.10, -1.45), IRON_BLACK, 0.42, false, 0)
	_box_layered("Mezzanine steel fascia X", Vector3(0.08, 0.22, 5.08), Vector3(-2.20, MEZZANINE_FLOOR_Y - 0.10, 1.07), IRON_BLACK, 0.42, false, 0)
	_box_layered("Mezzanine steel fascia S", Vector3(4.58, 0.22, 0.08), Vector3(-4.48, MEZZANINE_FLOOR_Y - 0.10, 3.60), IRON_BLACK, 0.42, false, 0)

	# 2. Symmetric Solid L-Shape Staircase against East Side Wall
	_build_stair_flight_z("Lower mezzanine stair flight", STAIR_LOWER_START, STAIR_LOWER_END, 1.30, 9)
	_box_layered("Half-height stair landing", Vector3(1.30, STAIR_LANDING_Y, 1.30), Vector3(6.11, STAIR_LANDING_Y * 0.5, -2.11), WOOD_OAK, 0.68, false, 0)
	_box_layered("Stair landing walkable slab", Vector3(1.32, 0.18, 1.32), Vector3(6.11, STAIR_LANDING_Y - 0.09, -2.11), WOOD_LIGHT, 0.64, true, LAYER_WALL)
	_build_stair_flight_x("Upper mezzanine stair flight", STAIR_UPPER_START, STAIR_UPPER_END, 1.30, 9)
	_box_layered("Landing corner post SW", Vector3(0.06, 1.06, 0.06), Vector3(5.43, STAIR_LANDING_Y + 0.53, -1.43), IRON_BLACK, 0.38, false, 0)
	_box_layered("Landing corner post NW", Vector3(0.06, 1.06, 0.06), Vector3(5.43, STAIR_LANDING_Y + 0.53, -2.79), IRON_BLACK, 0.38, false, 0)
	_box_layered("Landing side handrail N", Vector3(1.34, 0.08, 0.08), Vector3(6.11, STAIR_LANDING_Y + 1.04, -2.79), WOOD_OAK, 0.55, true, LAYER_WALL)

	# 3. Transparent Glass Balcony Railing
	for rail in [
		["center atrium", Vector3(5.10, 0.92, 0.05), Vector3(0.36, MEZZANINE_FLOOR_Y + 0.48, -1.46), Vector3(5.14, 0.08, 0.10)],
		["west atrium", Vector3(0.05, 0.92, 3.42 if district_shared else 5.06), Vector3(-2.20, MEZZANINE_FLOOR_Y + 0.48, .25 if district_shared else 1.07), Vector3(0.10, 0.08, 3.45 if district_shared else 5.10)],
		["south balcony", Vector3(4.56, 0.92, 0.05), Vector3(-4.48, MEZZANINE_FLOOR_Y + 0.48, 3.60), Vector3(4.60, 0.08, 0.10)],
	]:
		var rname: String = rail[0]
		var gdims: Vector3 = rail[1]
		var rpos: Vector3 = rail[2]
		var top_dims: Vector3 = rail[3]
		_glass_panel("Atrium glass balustrade %s" % rname, gdims, rpos)
		_box_layered("Atrium black rail bottom %s" % rname, top_dims * Vector3(1.0, 0.7, 1.0), rpos - Vector3(0, 0.44, 0), IRON_BLACK, 0.38, false, 0)
		_box_layered("Atrium wood handrail %s" % rname, top_dims, rpos + Vector3(0, 0.48, 0), WOOD_OAK, 0.52, true, LAYER_WALL)

	# 4. Mezzanine Coworking Furniture
	for index in range(4):
		var x := (-5.0 if not district_shared else -5.95) + index * (2.95 if not district_shared else 3.88)
		if district_shared and index in [1, 2]:
			continue
		_box_layered("Upper lounge banquette %d" % index, Vector3(1.85, 0.48, 0.74), Vector3(x, MEZZANINE_FLOOR_Y + 0.24, -5.85), EMERALD, 0.78, true, LAYER_FURNITURE)
		_box_layered("Upper lounge back %d" % index, Vector3(1.85, 0.68, 0.16), Vector3(x, MEZZANINE_FLOOR_Y + 0.68, -6.16), EMERALD, 0.78, true, LAYER_FURNITURE)
		_box_layered("Upper lounge table %d" % index, Vector3(1.24, 0.09, 0.72), Vector3(x, MEZZANINE_FLOOR_Y + 0.76, -4.85), WOOD_OAK, 0.58, true, LAYER_FURNITURE)
		_cylinder("Upper table pedestal %d" % index, 0.07, 0.72, Vector3(x, MEZZANINE_FLOOR_Y + 0.37, -4.85), IRON_BLACK, 0.46, true)
		_box_layered("Upper coworking laptop base %d" % index, Vector3(0.42, 0.03, 0.28), Vector3(x - 0.15, MEZZANINE_FLOOR_Y + 0.82, -4.86), STEEL, 0.35, false, 0)
		_box_layered("Upper coworking laptop screen %d" % index, Vector3(0.40, 0.26, 0.03), Vector3(x - 0.15, MEZZANINE_FLOOR_Y + 0.96, -4.98), IRON_BLACK, 0.24, false, 0)
		_cylinder("Upper lounge coffee cup %d" % index, 0.07, 0.11, Vector3(x + 0.35, MEZZANINE_FLOOR_Y + 0.86, -4.82), Color(0.92, 0.88, 0.80), 0.30)

		_box_layered("Mezzanine dining chair seat %d" % index, Vector3(0.64, 0.09, 0.58), Vector3(x, MEZZANINE_FLOOR_Y + 0.44, -4.08), EMERALD, 0.74, true, LAYER_FURNITURE)
		_box_layered("Mezzanine dining chair back %d" % index, Vector3(0.64, 0.48, 0.09), Vector3(x, MEZZANINE_FLOOR_Y + 0.76, -3.80), WOOD, 0.68, true, LAYER_FURNITURE)
		for leg in range(4):
			var leg_x := x + (-0.26 if leg % 2 == 0 else 0.26)
			var leg_z := -4.30 if leg < 2 else -3.86
			_box_layered("Mezzanine dining chair leg %d-%d" % [index, leg], Vector3(0.05, 0.42, 0.05), Vector3(leg_x, MEZZANINE_FLOOR_Y + 0.21, leg_z), IRON_BLACK, 0.42, false, 0)

		var booth_bodies: Array = []
		for bname in [
			"Upper lounge banquette %d collision" % index,
			"Upper lounge back %d collision" % index,
			"Upper lounge table %d collision" % index,
		]:
			var col := get_node_or_null(bname) as StaticBody3D
			if is_instance_valid(col):
				booth_bodies.append(col)
		var chair_bodies: Array = []
		for cname in [
			"Mezzanine dining chair seat %d collision" % index,
			"Mezzanine dining chair back %d collision" % index,
			"Upper lounge table %d collision" % index,
		]:
			var col := get_node_or_null(cname) as StaticBody3D
			if is_instance_valid(col):
				chair_bodies.append(col)

		_register_seat_marker(Vector3(x, MEZZANINE_FLOOR_Y, -5.65), 0.0, Vector3(1.18, 0.0, 0.25), SEAT_TYPE_OFFSETS["booth_sofa"], booth_bodies, "mezzanine", "booth_sofa")
		_register_seat_marker(Vector3(x, MEZZANINE_FLOOR_Y, -4.08), PI, Vector3(0.0, 0.0, 0.76), SEAT_TYPE_OFFSETS["dining_chair"], chair_bodies, "mezzanine", "dining_chair")

	# 2 Balcony-Edge Wooden 2-Seat Coworking Tables
	for b_idx in range(2):
		var bz: float = 1.78 if district_shared and b_idx == 1 else -0.1 + b_idx * 2.15
		var bx: float = -3.67 if district_shared and b_idx == 1 else -3.05
		_box_layered("Balcony edge table %d" % b_idx, Vector3(0.92, 0.09, 0.78), Vector3(bx, MEZZANINE_FLOOR_Y + 0.76, bz), WOOD_OAK, 0.58, true, LAYER_FURNITURE)
		_cylinder("Balcony edge pedestal %d" % b_idx, 0.065, 0.72, Vector3(bx, MEZZANINE_FLOOR_Y + 0.37, bz), IRON_BLACK, 0.45, false)
		_box_layered("Balcony laptop %d" % b_idx, Vector3(0.36, 0.03, 0.26), Vector3(bx + 0.05, MEZZANINE_FLOOR_Y + 0.82, bz), STEEL, 0.35, false, 0)
		var btbl_col := get_node_or_null("Balcony edge table %d collision" % b_idx) as StaticBody3D
		for side in [-1.0, 1.0]:
			var cz: float = bz + side * 0.68
			var cyaw := 0.0 if side < 0 else PI
			_box_layered("Balcony chair seat %d_%s" % [b_idx, "N" if side < 0 else "S"], Vector3(0.56, 0.08, 0.54), Vector3(bx, MEZZANINE_FLOOR_Y + 0.44, cz), WOOD_OAK, 0.62, true, LAYER_FURNITURE)
			_box_layered("Balcony chair back %d_%s" % [b_idx, "N" if side < 0 else "S"], Vector3(0.56, 0.44, 0.08), Vector3(bx, MEZZANINE_FLOOR_Y + 0.74, cz + side * 0.24), WOOD, 0.66, true, LAYER_FURNITURE)
			var cb: Array = []
			for cn in [
				"Balcony chair seat %d_%s collision" % [b_idx, "N" if side < 0 else "S"],
				"Balcony chair back %d_%s collision" % [b_idx, "N" if side < 0 else "S"],
			]:
				var cnode := get_node_or_null(cn) as StaticBody3D
				if is_instance_valid(cnode):
					cb.append(cnode)
			if is_instance_valid(btbl_col):
				cb.append(btbl_col)
			_register_seat_marker(Vector3(bx, MEZZANINE_FLOOR_Y, cz), cyaw, Vector3(-0.82, 0.0, 0.0), SEAT_TYPE_OFFSETS["dining_chair"], cb, "mezzanine", "dining_chair")

	_disable_shadows_since(first_new_child)


func _build_stair_flight_z(label: String, start: Vector3, finish: Vector3, width: float, steps: int) -> void:
	var run := absf(start.z - finish.z)
	var rise := finish.y - start.y
	var direction := -1.0 if finish.z < start.z else 1.0
	var length := Vector2(run, rise).length()
	var angle := atan2(rise, run)
	var center := (start + finish) * 0.5
	var ramp := _box_layered("%s support ramp" % label, Vector3(width, 0.18, length), center, WOOD, 0.70, false, 0)
	ramp.rotation.x = angle * -direction
	_add_ramp_surface_collision(label, start, finish, width, true)
	var tread := run / float(steps)
	var riser := rise / float(steps)
	for index in range(steps):
		var step_top_y := start.y + riser * float(index + 1)
		var block_pos := Vector3(
			start.x,
			step_top_y * 0.5,
			start.z + direction * tread * (float(index) + 0.5)
		)
		_box_layered(
			"%s riser block %02d" % [label, index + 1],
			Vector3(width - 0.02, step_top_y - 0.03, tread + 0.02),
			block_pos - Vector3(0, 0.015, 0),
			Color(0.20, 0.18, 0.16),
			0.78,
			false,
			0
		)
		_box_layered(
			"%s tread %02d" % [label, index + 1],
			Vector3(width, 0.045, tread + 0.03),
			Vector3(block_pos.x, step_top_y - 0.022, block_pos.z),
			WOOD_OAK,
			0.62,
			false,
			0
		)
	_add_stair_rail_single_side(label, start, finish, width, true, -1.0)


func _build_stair_flight_x(label: String, start: Vector3, finish: Vector3, width: float, steps: int) -> void:
	var run := absf(start.x - finish.x)
	var rise := finish.y - start.y
	var direction := -1.0 if finish.x < start.x else 1.0
	var length := Vector2(run, rise).length()
	var angle := atan2(rise, run)
	var center := (start + finish) * 0.5
	var ramp := _box_layered("%s support ramp" % label, Vector3(length, 0.22, width), center - Vector3(0, 0.10, 0), IRON_BLACK, 0.55, false, 0)
	ramp.rotation.z = angle * direction
	_add_ramp_surface_collision(label, start, finish, width, false)
	var tread := run / float(steps)
	var riser := rise / float(steps)
	for index in range(steps):
		var step_top_y := start.y + riser * float(index + 1)
		var base_y := start.y + riser * maxf(0.0, float(index) - 1.2)
		var block_h := maxf(0.22, step_top_y - base_y)
		var step_x := start.x + direction * tread * (float(index) + 0.5)
		_box_layered(
			"%s riser block %02d" % [label, index + 1],
			Vector3(tread + 0.03, block_h, width - 0.02),
			Vector3(step_x, step_top_y - block_h * 0.5, start.z),
			Color(0.18, 0.17, 0.16),
			0.76,
			false,
			0
		)
		_box_layered(
			"%s tread %02d" % [label, index + 1],
			Vector3(tread + 0.035, 0.045, width),
			Vector3(step_x, step_top_y - 0.022, start.z),
			WOOD_OAK,
			0.62,
			false,
			0
		)
	_add_stair_rail_single_side(label, start, finish, width, false, 1.0)
	_add_stair_rail_single_side(label, start, finish, width, false, -1.0)


func _add_ramp_surface_collision(
	label: String,
	start: Vector3,
	finish: Vector3,
	width: float,
	along_z: bool
) -> void:
	var side := Vector3(width * 0.5, 0, 0) if along_z else Vector3(0, 0, width * 0.5)
	var start_left := start - side
	var start_right := start + side
	var finish_right := finish + side
	var finish_left := finish - side
	var faces := PackedVector3Array()
	if (start_right - start_left).cross(finish_right - start_left).y > 0.0:
		faces.append_array([start_left, start_right, finish_right, start_left, finish_right, finish_left])
	else:
		faces.append_array([start_left, finish_right, start_right, start_left, finish_left, finish_right])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.name = "WalkableSurface"
	collision.shape = shape
	var body := StaticBody3D.new()
	body.name = "%s support ramp collision" % label
	body.collision_layer = LAYER_WALL
	body.add_child(collision)
	add_child(body)


func _add_stair_rail_single_side(label: String, start: Vector3, finish: Vector3, width: float, along_z: bool, side: float) -> void:
	for index in range(7):
		var progress := float(index) / 6.0
		var post_pos := start.lerp(finish, progress)
		post_pos.y += 0.52
		if along_z:
			post_pos.x += side * (width * 0.5 + 0.04)
		else:
			post_pos.z += side * (width * 0.5 + 0.04)
		_box_layered("%s black baluster" % label, Vector3(0.05, 1.04, 0.05), post_pos, IRON_BLACK, 0.38, false, 0)
	var rail_center := (start + finish) * 0.5
	rail_center.y += 1.04
	if along_z:
		rail_center.x += side * (width * 0.5 + 0.04)
		var rail := _box_layered("%s wood handrail" % label, Vector3(0.09, 0.08, start.distance_to(finish) + 0.08), rail_center, WOOD_OAK, 0.52, true, LAYER_WALL)
		rail.rotation.x = atan2(finish.y - start.y, absf(finish.z - start.z)) * (1.0 if finish.z < start.z else -1.0)
		var col := get_node_or_null("%s wood handrail collision" % label) as Node3D
		if is_instance_valid(col):
			col.rotation = rail.rotation
	else:
		rail_center.z += side * (width * 0.5 + 0.04)
		var rail := _box_layered("%s wood handrail %s" % [label, "S" if side > 0 else "N"], Vector3(start.distance_to(finish) + 0.08, 0.08, 0.09), rail_center, WOOD_OAK, 0.52, true, LAYER_WALL)
		rail.rotation.z = atan2(finish.y - start.y, finish.x - start.x)
		var col := get_node_or_null("%s wood handrail %s collision" % [label, "S" if side > 0 else "N"]) as Node3D
		if is_instance_valid(col):
			col.rotation = rail.rotation


func _build_decor() -> void:
	for index in range(3):
		var x := -3.35 + index * 2.02
		_box_layered(
			"Backbar digital menu frame %d" % index,
			Vector3(1.94, 1.08, 0.08),
			Vector3(x, 2.52, -6.72),
			IRON_BLACK,
			0.28,
			false,
			0
		)
		var display := _box_layered(
			"Backbar digital menu display %d" % index,
			Vector3(1.82, 0.96, 0.02),
			Vector3(x, 2.52, -6.665),
			Color(0.95, 0.95, 0.95),
			0.18,
			false,
			0
		)
		var display_material := display.material_override as StandardMaterial3D
		var tex_path := "res://modules/coffee_shop/assets/textures/menu_board_%d.png" % index
		if ResourceLoader.exists(tex_path):
			var menu_tex := load(tex_path) as Texture2D
			display_material.albedo_texture = menu_tex
			display_material.emission_enabled = true
			display_material.emission_texture = menu_tex
			display_material.emission_energy_multiplier = 0.85
		else:
			display_material.emission_enabled = true
			display_material.emission = Color(0.14, 0.42, 0.25)
			display_material.emission_energy_multiplier = 0.72

	for shelf_x in [-5.35, 2.65]:
		for shelf_level in range(2):
			var shelf_y := 1.92 + shelf_level * 0.62
			_box_layered(
				"Backbar floating shelf %s %d" % [str(shelf_x), shelf_level],
				Vector3(1.45, 0.08, 0.38),
				Vector3(shelf_x, shelf_y, -6.56),
				WOOD_OAK,
				0.64,
				false,
				0
			)
			for item_index in range(3):
				var item_x: float = shelf_x - 0.44 + item_index * 0.44
				var item_color: Color = [Color(0.58, 0.38, 0.20), FOREST, Color(0.84, 0.80, 0.72)][item_index]
				_box_layered(
					"Backbar coffee jar",
					Vector3(0.24, 0.34, 0.22),
					Vector3(item_x, shelf_y + 0.21, -6.56),
					item_color,
					0.56,
					false,
					0
				)

	for index in range(4):
		var lx := -4.2 + index * 2.8
		var lz := 0.8 if index % 2 == 0 else -0.4
		_box_layered("Pendant cord %d" % index, Vector3(0.025, 2.95, 0.025), Vector3(lx, 4.52, lz), IRON_BLACK, 0.48, false, 0)
		var shade := _sphere("Pendant shade %d" % index, Vector3(0.44, 0.22, 0.44), Vector3(lx, 3.0, lz), BRASS, 0.28)
		var smat := shade.material_override as StandardMaterial3D
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.76, 0.42)
		smat.emission_energy_multiplier = 0.55
		var light := OmniLight3D.new()
		light.name = "Warm pendant light %d" % index
		light.position = Vector3(lx, 2.86, lz)
		light.light_color = Color(1.0, 0.78, 0.48)
		light.light_energy = 0.92
		light.omni_range = 7.5
		light.shadow_enabled = false
		add_child(light)


func _register_seat_marker(
	floor_position: Vector3,
	facing_yaw: float,
	stand_offset: Vector3,
	visual_offset: Vector3 = Vector3(0.0, 0.045, 0.055),
	chair_bodies: Array = [],
	zone: String = "main_hall",
	seat_type: String = "dining_chair"
) -> Marker3D:
	var seat_index := _seat_spots.size()
	var marker := Marker3D.new()
	marker.name = "SeatAnchor_%02d" % seat_index
	var forward := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, facing_yaw)
	var surface_h := float(SEAT_TYPE_HEIGHTS.get(seat_type, 0.48))
	marker.position = floor_position + Vector3(0.0, surface_h, 0.0) + forward * visual_offset.z
	marker.rotation.y = facing_yaw
	marker.set_meta("seat_index", seat_index)
	marker.set_meta("floor_position", floor_position)
	marker.set_meta("visual_offset", visual_offset)
	marker.set_meta("seat_type", seat_type)
	marker.set_meta("seat_surface_y", surface_h)
	marker.set_meta("zone", zone)
	marker.add_to_group("seat_markers")
	marker.add_to_group("seat_anchors")
	add_child(marker)
	_seat_markers.append(marker)
	_seat_spots.append({
		"position": floor_position,
		"facing_yaw": facing_yaw,
		"stand_position": floor_position + stand_offset,
		"visual_offset": visual_offset,
		"seat_type": seat_type,
		"marker": marker,
		"chair_bodies": chair_bodies,
		"zone": zone,
		"occupant": 0,
	})
	return marker


func find_player_seat(position: Vector3, max_distance: float = 1.65) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := max_distance
	for index in range(_seat_spots.size()):
		var spot: Dictionary = _seat_spots[index]
		if str(spot.get("zone", "")) == "academy":
			continue
		var seat_position: Vector3 = spot["position"]
		if int(spot["occupant"]) != 0:
			continue
		var distance := Vector2(position.x - seat_position.x, position.z - seat_position.z).length()
		if distance <= nearest_distance and absf(position.y - seat_position.y) < 1.0:
			nearest_distance = distance
			nearest = spot.duplicate()
			nearest["index"] = index
	return nearest


func claim_customer_seat(customer: Node3D) -> Dictionary:
	var available: Array[int] = []
	for index in range(_seat_spots.size()):
		var spot: Dictionary = _seat_spots[index]
		if int(spot["occupant"]) == 0:
			available.append(index)
	if available.is_empty():
		return {}
	var chosen_index: int = available[randi_range(0, available.size() - 1)]
	_seat_spots[chosen_index]["occupant"] = customer.get_instance_id()
	var result := _seat_spots[chosen_index].duplicate()
	result["index"] = chosen_index
	return result


func reserve_seat_for_player(seat_index: int) -> void:
	if seat_index >= 0 and seat_index < _seat_spots.size() and int(_seat_spots[seat_index]["occupant"]) == 0:
		_seat_spots[seat_index]["occupant"] = -1


func release_seat_for_player(seat_index: int) -> void:
	if seat_index >= 0 and seat_index < _seat_spots.size() and int(_seat_spots[seat_index]["occupant"]) == -1:
		_seat_spots[seat_index]["occupant"] = 0


func release_customer_seat(customer: Node3D) -> void:
	for spot in _seat_spots:
		if int(spot["occupant"]) == customer.get_instance_id():
			spot["occupant"] = 0


func _exit_tree() -> void:
	if GameManager.order_changed.is_connected(_refresh_customer_display):
		GameManager.order_changed.disconnect(_refresh_customer_display)
	if GameManager.state_changed.is_connected(_refresh_customer_display):
		GameManager.state_changed.disconnect(_refresh_customer_display)
	if GameManager.has_signal("pickup_called") and GameManager.pickup_called.is_connected(_on_pickup_called):
		GameManager.pickup_called.disconnect(_on_pickup_called)
	if GameManager.has_signal("station_mechanic_triggered") and GameManager.station_mechanic_triggered.is_connected(_on_station_mechanic_triggered):
		GameManager.station_mechanic_triggered.disconnect(_on_station_mechanic_triggered)


func _disable_shadows_since(first_child_index: int) -> void:
	var children := get_children()
	for index in range(first_child_index, children.size()):
		var geometry := children[index] as GeometryInstance3D
		if is_instance_valid(geometry):
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _box(
	label: String,
	dimensions: Vector3,
	position: Vector3,
	color: Color,
	roughness: float,
	collision: bool = false
) -> MeshInstance3D:
	return _box_layered(label, dimensions, position, color, roughness, collision, LAYER_WALL)


func _box_layered(
	label: String,
	dimensions: Vector3,
	position: Vector3,
	color: Color,
	roughness: float,
	collision: bool = false,
	layer_mask: int = LAYER_WALL
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.name = "%s collision" % label
		body.collision_layer = layer_mask
		body.position = position
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = dimensions
		shape.shape = box_shape
		body.add_child(shape)
		add_child(body)
	return instance


func _glass_panel(label: String, dimensions: Vector3, position: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.38, 0.66, 0.72, 0.22)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.10
	material.metallic = 0.08
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	add_child(instance)
	var body := StaticBody3D.new()
	body.name = "%s collision" % label
	body.collision_layer = LAYER_WALL
	body.position = position
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = dimensions
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)
	return instance


func _cylinder(
	label: String,
	radius: float,
	height: float,
	position: Vector3,
	color: Color,
	roughness: float = 0.52,
	collision: bool = false
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color, roughness)
	add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.name = "%s collision" % label
		body.collision_layer = LAYER_FURNITURE
		body.position = position
		var shape := CollisionShape3D.new()
		var cylinder_shape := CylinderShape3D.new()
		cylinder_shape.radius = radius
		cylinder_shape.height = height
		shape.shape = cylinder_shape
		body.add_child(shape)
		add_child(body)
	return instance


func _sphere(
	label: String,
	scale_vec: Vector3,
	position: Vector3,
	color: Color,
	roughness: float
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.scale = scale_vec
	instance.position = position
	instance.material_override = _material(color, roughness)
	add_child(instance)
	return instance


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
