extends Node3D

const BARISTA_SCENE := preload("res://avatar/avatar.tscn")
const CUSTOMER_SCENE := preload("res://modules/coffee_shop/scenes/characters/customer.tscn")
const CAFE_SCRIPT := preload("res://modules/coffee_shop/scripts/cafe_environment.gd")
const STORE_MANAGER_SCRIPT := preload("res://modules/coffee_shop/scripts/store_manager_npc.gd")
const HUD_SCENE := preload("res://modules/coffee_shop/ui/hud.tscn")
const ROLEPLAY_EXIT := preload("res://global/cafe_exit.gd")

var district_embedded: bool = false
var environment_builder: Node3D
var _barista: CharacterBody3D
var _store_manager_npc: Node3D
var _spawn_timer: Timer
var _hud: CanvasLayer
var _world_environment: Environment
var _sky_material: ProceduralSkyMaterial
var _sunlight: DirectionalLight3D
var _rain: GPUParticles3D
var _rain_zones: Array[GPUParticles3D] = []
var _rain_splash_mist: GPUParticles3D
var _storm_flash_timer := 0.0
var _storm_next_flash := 14.0
var _weather_random := RandomNumberGenerator.new()
var _weather_state := "Cerah"
var _time_phase := "Pagi Hari"
var _weather_remaining := 90.0
var _time_accumulator := 0.0
var _roleplay_day: int = 0
var _current_landscape_orient := DisplayServer.SCREEN_SENSOR_LANDSCAPE
var _orient_check_timer := 0.0
var _navigation_vertices := PackedVector3Array()
var _navigation_vertex_lookup: Dictionary = {}
var _navigation_polygons: Array[PackedInt32Array] = []


func _process(delta: float) -> void:
	if OS.get_name() == "Android":
		_orient_check_timer += delta
		if _orient_check_timer >= 0.35:
			_orient_check_timer = 0.0
			var accel := Input.get_accelerometer()
			if absf(accel.x) > 4.2 and absf(accel.x) > absf(accel.y) * 1.25:
				var desired_orient := DisplayServer.SCREEN_REVERSE_LANDSCAPE if accel.x > 0.0 else DisplayServer.SCREEN_LANDSCAPE
				if desired_orient != _current_landscape_orient:
					_current_landscape_orient = desired_orient
					DisplayServer.screen_set_orientation(desired_orient)
	if not district_embedded and WorldManager.active_zone != PlayerState.CAFE_ZONE:
		_time_accumulator += delta
		while _time_accumulator >= 1.0:
			_time_accumulator -= 1.0
			GameManager.advance_game_minute()
			_update_daylight()
	if _weather_state == "Hujan Badai":
		_storm_next_flash -= delta
		if _storm_next_flash <= 0.0:
			_storm_flash_timer = 0.22
			_storm_next_flash = _weather_random.randf_range(7.0, 18.0)
		if _storm_flash_timer > 0.0:
			_storm_flash_timer = maxf(0.0, _storm_flash_timer - delta)
			if is_instance_valid(_sunlight):
				_sunlight.light_energy = 1.95 if _storm_flash_timer > 0.10 else 0.72
			if _storm_flash_timer <= 0.0:
				_update_daylight()
	_weather_remaining -= delta
	if _weather_remaining <= 0.0:
		var next_weather := _pick_next_weather()
		_set_weather(next_weather)
		_weather_remaining = _weather_random.randf_range(55.0, 130.0)


func _pick_next_weather() -> String:
	var roll := _weather_random.randf()
	var candidate := "Cerah"
	if roll < 0.28:
		candidate = "Cerah"
	elif roll < 0.50:
		candidate = "Berawan"
	elif roll < 0.72:
		candidate = "Gerimis"
	elif roll < 0.91:
		candidate = "Hujan Deras"
	else:
		candidate = "Hujan Badai"
	if candidate == _weather_state:
		var cycle := ["Cerah", "Berawan", "Gerimis", "Hujan Deras", "Hujan Badai"]
		candidate = cycle[(cycle.find(candidate) + 1) % cycle.size()]
	return candidate


func _ready() -> void:
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if GameManager.has_method("reset_cafe_session"):
		GameManager.call("reset_cafe_session")
	_weather_random.randomize()
	_build_lighting()
	_build_cafe()
	_build_weather_effects()
	_set_weather(_weather_state)
	_build_navigation()
	if district_embedded:
		GameManager.world_time_minutes = PlayerState.world_minute
		_roleplay_day = PlayerState.world_day
		PlayerState.minute_advanced.connect(_advance_roleplay_minute)
		_update_daylight()
		return
	_spawn_barista()
	_spawn_store_manager()
	_spawn_hud()
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		GameManager.world_time_minutes = PlayerState.world_minute
		_roleplay_day = PlayerState.world_day
		PlayerState.minute_advanced.connect(_advance_roleplay_minute)
		_update_daylight()
		var exit_control: CanvasLayer = ROLEPLAY_EXIT.new()
		exit_control.avatar = _barista
		add_child(exit_control)
	_start_customer_flow()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_customer()


func _advance_roleplay_minute(minute: int) -> void:
	var nights: int = PlayerState.world_day - _roleplay_day
	_roleplay_day = PlayerState.world_day
	GameManager.world_time_minutes = 1439 if nights > 0 else posmod(minute - 1, 1440)
	GameManager.advance_game_minute()
	GameManager.world_time_minutes = minute
	_update_daylight()


func _build_lighting() -> void:
	var world := WorldEnvironment.new()
	world.name = "CafeWorld"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_material = ProceduralSkyMaterial.new()
	_sky_material.sky_top_color = Color(0.16, 0.23, 0.26)
	_sky_material.sky_horizon_color = Color(0.72, 0.61, 0.44)
	sky.sky_material = _sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.58, 0.62, 0.57)
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	_world_environment = environment
	add_child(world)

	_sunlight = DirectionalLight3D.new()
	_sunlight.name = "Soft afternoon sun"
	_sunlight.rotation_degrees = Vector3(-42, -24, 0)
	_sunlight.light_color = Color(1.0, 0.82, 0.63)
	_sunlight.light_energy = 1.15
	_sunlight.shadow_enabled = false
	_sunlight.directional_shadow_max_distance = 28.0
	add_child(_sunlight)


func _build_cafe() -> void:
	var cafe := Node3D.new()
	cafe.name = "CafeInterior"
	cafe.set_script(CAFE_SCRIPT)
	cafe.district_shared = district_embedded
	add_child(cafe)
	environment_builder = cafe


func _build_navigation() -> void:
	var region := NavigationRegion3D.new()
	region.name = "CustomerNavigation"
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.agent_radius = 0.40
	navigation_mesh.agent_height = 1.75
	_navigation_vertices = PackedVector3Array()
	_navigation_polygons.clear()
	_navigation_vertex_lookup.clear()

	# 1. Shared-vertex Ground Floor Main Hall grid (0.45m clearance around counter, lounge tables/chairs, window sofa, and walls)
	var hall_xs := [-6.35, -5.45, -1.25, 0.75, 1.35, 4.45, 5.20, 6.55]
	var hall_zs := [-5.65, -2.50, -0.95, 1.06, 3.62, 4.42, 5.25]
	for xi in range(hall_xs.size() - 1):
		for zi in range(hall_zs.size() - 1):
			var x0: float = hall_xs[xi]
			var x1: float = hall_xs[xi + 1]
			var z0: float = hall_zs[zi]
			var z1: float = hall_zs[zi + 1]
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			# Exclude Service & Pickup Counter band
			if cz > -2.50 and cz < -0.95 and cx > -5.45:
				continue
			# Exclude Lounge Tables & Chairs block
			if cz > 1.06 and cz < 3.62 and cx > -5.45 and cx < 0.75:
				continue
			# Exclude East Window Sofa nook
			if cz > 2.30 and cz < 4.45 and cx > 4.45:
				continue
			# Exclude East Stair footprint except lower stair approach
			if cx > 5.20 and (cz < 1.06 or cz > 2.30):
				continue
			# South doorway band (Z in 4.42..5.25): only open through central main entrance
			if cz > 4.42 and (cx < -1.30 or cx > 1.40):
				continue
			_add_navigation_rectangle(navigation_mesh, x0, z0, x1, z1, 0.02)

	# 2. Symmetric L-Shape Staircase -> Lantai 2 Mezzanine (Y = 0.02 -> 1.60 -> 3.20)
	_add_navigation_polygon(navigation_mesh, [
		Vector3(5.20, 0.02, 1.06),
		Vector3(6.55, 0.02, 1.06),
		Vector3(6.55, CafeEnvironment.STAIR_LANDING_Y, -1.46),
		Vector3(5.46, CafeEnvironment.STAIR_LANDING_Y, -1.46),
	])
	_add_navigation_rectangle(navigation_mesh, 5.46, -2.76, 6.55, -1.46, CafeEnvironment.STAIR_LANDING_Y)
	_add_navigation_polygon(navigation_mesh, [
		Vector3(5.46, CafeEnvironment.STAIR_LANDING_Y, -2.76),
		Vector3(5.46, CafeEnvironment.STAIR_LANDING_Y, -1.46),
		Vector3(2.94, CafeEnvironment.MEZZANINE_FLOOR_Y, -1.46),
		Vector3(2.94, CafeEnvironment.MEZZANINE_FLOOR_Y, -2.76),
	])
	_add_navigation_rectangle(navigation_mesh, -6.45, -3.55, 2.94, -2.76, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, 2.94, -3.55, 6.45, -2.76, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, -6.45, -2.76, -2.35, -1.46, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, -2.35, -2.76, 2.94, -1.46, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, -6.45, -1.46, -3.75, 3.35, CafeEnvironment.MEZZANINE_FLOOR_Y)

	# 3. Sliding Glass Door Portal + Coffee Academy & Self-Service Room (Customer-only wing)
	_add_navigation_rectangle(navigation_mesh, -7.45, 1.06, -6.35, 3.62, 0.02)
	_add_navigation_rectangle(navigation_mesh, -16.80, -2.85, -7.45, 0.55, 0.02)
	_add_navigation_rectangle(navigation_mesh, -9.80, 0.55, -7.45, 3.62, 0.02)
	_add_navigation_rectangle(navigation_mesh, -16.80, 2.45, -9.80, 4.42, 0.02)
	_add_navigation_rectangle(navigation_mesh, -9.80, 3.62, -7.45, 4.42, 0.02)
	_add_navigation_rectangle(navigation_mesh, -14.15, 4.42, -11.85, 5.25, 0.02)

	# 4. Outdoor Patio & Taman Hijau (shared edges at Z = 5.25)
	var out_xs := [-18.45, -14.15, -11.85, -1.25, 0.75, 1.35, 7.00, 9.25, 11.60]
	for oxi in range(out_xs.size() - 1):
		var ox0: float = out_xs[oxi]
		var ox1: float = out_xs[oxi + 1]
		if ox1 <= 7.00:
			_add_navigation_rectangle(navigation_mesh, ox0, 5.25, ox1, 11.85, 0.02)
			_add_navigation_rectangle(navigation_mesh, ox0, 12.65, ox1, 19.00, 0.02)
		else:
			_add_navigation_rectangle(navigation_mesh, ox0, 5.25, ox1, 11.85, 0.02)
	_add_navigation_rectangle(navigation_mesh, -14.15, 11.85, -11.85, 12.65, 0.02)
	_add_navigation_rectangle(navigation_mesh, -1.25, 11.85, 0.75, 12.65, 0.02)

	# 5. East Walkway, Rear Parking Lot, and Jalan Utama Sidewalk
	_add_navigation_rectangle(navigation_mesh, 7.00, -7.40, 9.25, 5.25, 0.02)
	_add_navigation_rectangle(navigation_mesh, -18.40, -16.20, 7.00, -11.80, 0.02)
	_add_navigation_rectangle(navigation_mesh, 7.00, -16.20, 9.25, -7.40, 0.02)
	_add_navigation_rectangle(navigation_mesh, 11.60, -21.00, 13.00, 5.25, 0.02)
	_add_navigation_rectangle(navigation_mesh, 11.60, 5.25, 13.00, 11.85, 0.02)
	_add_navigation_rectangle(navigation_mesh, 11.60, 11.85, 13.00, 22.00, 0.02)

	navigation_mesh.vertices = _navigation_vertices
	for polygon in _navigation_polygons:
		navigation_mesh.add_polygon(polygon)
	region.navigation_mesh = navigation_mesh
	add_child(region)

	GameManager.cashier_position = Vector3(-2.2, 0, -0.75)
	GameManager.seat_position = Vector3(-2.45, 0, 1.72)
	GameManager.exit_position = Vector3(9.7, 0, 10.1) if district_embedded else Vector3(8.8, 0, 6.2)
	GameManager.pickup_position = Vector3(4.35, 0, -0.75)


func _spawn_barista() -> void:
	_barista = BARISTA_SCENE.instantiate()
	_barista.name = "PlayerBarista"
	_barista.position = Vector3(-2.2, 0, -2.65)
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		_barista.position = WorldManager.arrival_position
	add_child(_barista)
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		WorldManager.attach_avatar(_barista)
	elif _barista.has_method("apply_camera_settings"):
		_barista.call("apply_camera_settings", GameManager.camera_settings)


func _spawn_store_manager() -> void:
	_store_manager_npc = Node3D.new()
	_store_manager_npc.name = "StoreManagerNPC"
	_store_manager_npc.set_script(STORE_MANAGER_SCRIPT)
	_store_manager_npc.position = GameManager.store_manager_position
	_store_manager_npc.rotation.y = 0.35
	add_child(_store_manager_npc)
	if is_instance_valid(_barista) and _store_manager_npc.has_method("set_barista_reference"):
		_store_manager_npc.call("set_barista_reference", _barista)


func _spawn_hud() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	_hud = hud
	add_child(hud)
	hud.call("set_barista", _barista)
	hud.call("set_environment_status", _weather_state)


func attach_district_player(player: CharacterBody3D) -> void:
	_barista = player
	environment_builder.district_player = player


func set_work_hud(enabled: bool) -> void:
	if enabled and not is_instance_valid(_hud):
		_spawn_hud()
	if is_instance_valid(_hud):
		_hud.visible = enabled
		_hud.set_process_input(enabled)
		if not enabled:
			_hud._close_phone()
			_hud._close_settings()


func _start_customer_flow() -> void:
	_spawn_timer = Timer.new()
	_spawn_timer.name = "CustomerArrivalTimer"
	_spawn_timer.wait_time = _weather_random.randf_range(3.0, 6.5)
	_spawn_timer.one_shot = true
	_spawn_timer.timeout.connect(_spawn_customer)
	add_child(_spawn_timer)
	_spawn_timer.start()


func _spawn_customer() -> void:
	var active_count := GameManager.queued_customers.size() + int(is_instance_valid(GameManager.active_customer))
	if GameManager.shop_is_open and active_count < 6:
		var customer: CharacterBody3D = CUSTOMER_SCENE.instantiate()
		customer.name = "Customer"
		var entry_points := [
			Vector3(_weather_random.randf_range(-0.55, 0.55), 0.0, 5.45),
			Vector3(8.4, 0.0, 5.8),
			Vector3(8.3, 0.0, -6.5),
		]
		if not is_instance_valid(GameManager.active_customer):
			customer.position = Vector3(0.0, 0.02, 5.25)
		else:
			customer.position = entry_points[_weather_random.randi_range(0, entry_points.size() - 1)]
		customer.call(
			"configure",
			GameManager.seat_position,
			GameManager.exit_position,
			GameManager.pickup_position,
			get_node("CafeInterior")
		)
		add_child(customer)
		if customer.has_method("set_weather_arrival_gear"):
			customer.call("set_weather_arrival_gear", _weather_state)
		GameManager.register_customer(customer)
	_spawn_timer.wait_time = _weather_random.randf_range(4.0, 9.0)
	_spawn_timer.start()


func _add_navigation_rectangle(
	_navigation_mesh: NavigationMesh,
	x_min: float,
	z_min: float,
	x_max: float,
	z_max: float,
	y: float
) -> void:
	_add_navigation_polygon(_navigation_mesh, [
		Vector3(x_min, y, z_min),
		Vector3(x_max, y, z_min),
		Vector3(x_max, y, z_max),
		Vector3(x_min, y, z_max),
	])


func _add_navigation_polygon(_navigation_mesh: NavigationMesh, points: Array[Vector3]) -> void:
	var polygon := PackedInt32Array()
	for point in points:
		if not _navigation_vertex_lookup.has(point):
			_navigation_vertex_lookup[point] = _navigation_vertices.size()
			_navigation_vertices.append(point)
		polygon.append(int(_navigation_vertex_lookup[point]))
	_navigation_polygons.append(polygon)


func _build_weather_effects() -> void:
	_rain_zones.clear()

	# Strictly outdoor rain emitters placed ONLY outside the building footprint (building occupies X in [-19.0, 7.0], Z in [-7.0, 5.0]; east canopy X in [7.0, 9.5], Z in [-7.5, 4.9]):
	# 1. South Outdoor Patio & Green Garden (Z in [5.45, 20.5], X in [-18.5, 11.5])
	_rain = _create_outdoor_rain_zone(
		"Garden Rain",
		Vector3(-3.5, 9.5, 12.95),
		Vector3(15.0, 0.6, 7.5),
		900
	)
	# 2. Rear Outdoor Parking Lot (Z in [-20.8, -7.45], X in [-18.5, 11.5])
	_create_outdoor_rain_zone(
		"OutdoorParkingRain",
		Vector3(-3.5, 9.5, -14.15),
		Vector3(15.0, 0.6, 6.65),
		650
	)
	# 3. East Main Road & Open Gate Plaza (X in [9.85, 22.85], Z in [-21.0, 21.0])
	_create_outdoor_rain_zone(
		"OutdoorMainRoadRain",
		Vector3(16.35, 9.5, 0.0),
		Vector3(6.5, 0.6, 21.0),
		650
	)

	_rain_splash_mist = GPUParticles3D.new()
	_rain_splash_mist.name = "RainSplashMist"
	_rain_splash_mist.position = Vector3(-3.5, 0.14, 13.0)
	_rain_splash_mist.amount = 320
	_rain_splash_mist.lifetime = 0.55
	_rain_splash_mist.emitting = false
	_rain_splash_mist.visibility_aabb = AABB(Vector3(-18, -2, -9), Vector3(36, 6, 18))
	var splash_mat := ParticleProcessMaterial.new()
	splash_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	splash_mat.emission_box_extents = Vector3(14.5, 0.05, 7.2)
	splash_mat.direction = Vector3(0.0, 1.0, 0.0)
	splash_mat.spread = 52.0
	splash_mat.gravity = Vector3(0.0, -3.8, 0.0)
	splash_mat.initial_velocity_min = 0.45
	splash_mat.initial_velocity_max = 1.15
	splash_mat.scale_min = 0.65
	splash_mat.scale_max = 1.35
	splash_mat.color = Color(0.84, 0.92, 0.98, 0.34)
	_rain_splash_mist.process_material = splash_mat
	var splash_quad := QuadMesh.new()
	splash_quad.size = Vector2(0.08, 0.08)
	var sq_mat := StandardMaterial3D.new()
	sq_mat.albedo_color = Color(0.86, 0.93, 0.99, 0.34)
	sq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sq_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	splash_quad.material = sq_mat
	_rain_splash_mist.draw_pass_1 = splash_quad
	add_child(_rain_splash_mist)


func _create_outdoor_rain_zone(zone_name: String, center_pos: Vector3, extents: Vector3, particle_count: int) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.name = zone_name
	emitter.position = center_pos
	emitter.amount = particle_count
	emitter.lifetime = 0.92
	emitter.emitting = false
	emitter.visibility_aabb = AABB(-extents - Vector3(2, 12, 2), extents * 2.0 + Vector3(4, 15, 4))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = extents
	pmat.direction = Vector3(-0.04, -1.0, 0.05)
	pmat.spread = 2.2
	pmat.gravity = Vector3(-0.15, -16.0, 0.25)
	pmat.initial_velocity_min = 11.5
	pmat.initial_velocity_max = 15.0
	pmat.scale_min = 0.85
	pmat.scale_max = 1.25
	pmat.color = Color(0.76, 0.87, 0.95, 0.58)
	emitter.process_material = pmat
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.022, 0.42)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.78, 0.88, 0.96, 0.58)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mesh.material = rain_material
	emitter.draw_pass_1 = rain_mesh
	add_child(emitter)
	_rain_zones.append(emitter)
	return emitter


func _set_weather(weather: String) -> void:
	if weather == "Hujan":
		weather = "Hujan Deras"
	_weather_state = weather
	var is_raining := weather in ["Gerimis", "Hujan Deras", "Hujan Badai"]
	if is_instance_valid(_rain_splash_mist):
		_rain_splash_mist.emitting = weather in ["Hujan Deras", "Hujan Badai"]

	var ratio := 0.0
	var dir_vec := Vector3(-0.03, -1.0, 0.04)
	var grav_vec := Vector3(-0.15, -15.0, 0.20)
	var vmin := 10.0
	var vmax := 14.0
	var drop_size := Vector2(0.020, 0.38)
	var drop_col := Color(0.78, 0.88, 0.96, 0.50)

	match weather:
		"Gerimis":
			ratio = 0.32
			dir_vec = Vector3(-0.02, -1.0, 0.02)
			grav_vec = Vector3(-0.08, -11.5, 0.12)
			vmin = 8.5
			vmax = 11.0
			drop_size = Vector2(0.016, 0.26)
			drop_col = Color(0.80, 0.89, 0.96, 0.38)
		"Hujan Deras":
			ratio = 0.78
			dir_vec = Vector3(-0.05, -1.0, 0.06)
			grav_vec = Vector3(-0.25, -18.0, 0.35)
			vmin = 13.5
			vmax = 17.5
			drop_size = Vector2(0.022, 0.46)
			drop_col = Color(0.76, 0.87, 0.96, 0.58)
			if is_instance_valid(_rain_splash_mist):
				_rain_splash_mist.amount_ratio = 0.65
		"Hujan Badai":
			ratio = 1.0
			dir_vec = Vector3(-0.10, -1.0, 0.10)
			grav_vec = Vector3(-0.65, -23.0, 0.65)
			vmin = 18.0
			vmax = 23.5
			drop_size = Vector2(0.026, 0.60)
			drop_col = Color(0.74, 0.86, 0.97, 0.72)
			if is_instance_valid(_rain_splash_mist):
				_rain_splash_mist.amount_ratio = 1.0
			_storm_next_flash = _weather_random.randf_range(4.0, 10.0)

	for emitter in _rain_zones:
		if not is_instance_valid(emitter):
			continue
		emitter.emitting = is_raining
		if is_raining:
			emitter.amount_ratio = ratio
			var pm := emitter.process_material as ParticleProcessMaterial
			var qm := emitter.draw_pass_1 as QuadMesh
			var qmat := qm.material as StandardMaterial3D
			pm.direction = dir_vec
			pm.gravity = grav_vec
			pm.initial_velocity_min = vmin
			pm.initial_velocity_max = vmax
			qm.size = drop_size
			qmat.albedo_color = drop_col

	_update_daylight()
	if is_instance_valid(_hud):
		_hud.call("set_environment_status", weather, _time_phase)
	for child in get_children():
		if child is CharacterBody3D and child.name.begins_with("Customer") and child.has_method("set_weather_arrival_gear"):
			child.call("set_weather_arrival_gear", weather)


func get_time_of_day_phase(minutes: int = -1) -> String:
	var mins := minutes if minutes >= 0 else int(GameManager.world_time_minutes)
	var hour := float(mins % 1440) / 60.0
	if hour >= 4.0 and hour < 6.0:
		return "Subuh"
	elif hour >= 6.0 and hour < 11.0:
		return "Pagi Hari"
	elif hour >= 11.0 and hour < 15.0:
		return "Siang Hari"
	elif hour >= 15.0 and hour < 18.5:
		return "Sore Hari"
	return "Malam Hari"


func _update_daylight() -> void:
	if not is_instance_valid(_sunlight) or not is_instance_valid(_sky_material) or _world_environment == null:
		return
	var mins := int(GameManager.world_time_minutes % 1440)
	var hour := float(mins) / 60.0
	_time_phase = get_time_of_day_phase(mins)

	# 5 Distinct Time-of-Day Lighting Profiles: Subuh, Pagi Hari, Siang Hari, Sore Hari, Malam Hari
	var sky_top := Color(0.16, 0.26, 0.34)
	var sky_hor := Color(0.74, 0.65, 0.48)
	var sun_col := Color(1.0, 0.88, 0.72)
	var amb_col := Color(0.58, 0.62, 0.57)
	var sun_energy := 1.10
	var amb_energy := 0.52
	var sun_rot := Vector3(-42.0, -24.0, 0.0)
	var indoor_lamp_boost := 0.75

	match _time_phase:
		"Subuh":
			var t := clampf((hour - 4.0) / 2.0, 0.0, 1.0)
			sky_top = Color(0.06, 0.09, 0.19).lerp(Color(0.15, 0.22, 0.35), t)
			sky_hor = Color(0.26, 0.22, 0.34).lerp(Color(0.76, 0.52, 0.42), t)
			sun_col = Color(0.72, 0.64, 0.82).lerp(Color(1.0, 0.74, 0.54), t)
			amb_col = Color(0.30, 0.34, 0.46).lerp(Color(0.48, 0.50, 0.54), t)
			sun_energy = lerpf(0.26, 0.62, t)
			amb_energy = lerpf(0.30, 0.44, t)
			sun_rot = Vector3(lerpf(-12.0, -24.0, t), -68.0, 0.0)
			indoor_lamp_boost = lerpf(1.25, 0.92, t)
		"Pagi Hari":
			var t := clampf((hour - 6.0) / 5.0, 0.0, 1.0)
			sky_top = Color(0.15, 0.28, 0.44).lerp(Color(0.18, 0.42, 0.66), t)
			sky_hor = Color(0.84, 0.68, 0.50).lerp(Color(0.76, 0.84, 0.90), t)
			sun_col = Color(1.0, 0.84, 0.66).lerp(Color(1.0, 0.96, 0.88), t)
			amb_col = Color(0.54, 0.58, 0.58).lerp(Color(0.64, 0.68, 0.66), t)
			sun_energy = lerpf(0.78, 1.18, t)
			amb_energy = lerpf(0.48, 0.58, t)
			sun_rot = Vector3(lerpf(-26.0, -62.0, t), lerpf(-56.0, -24.0, t), 0.0)
			indoor_lamp_boost = 0.65
		"Siang Hari":
			var t := clampf((hour - 11.0) / 4.0, 0.0, 1.0)
			sky_top = Color(0.16, 0.44, 0.72)
			sky_hor = Color(0.74, 0.85, 0.93)
			sun_col = Color(1.0, 0.98, 0.93)
			amb_col = Color(0.68, 0.71, 0.69)
			sun_energy = 1.32 - absf(t - 0.5) * 0.14
			amb_energy = 0.62
			sun_rot = Vector3(lerpf(-76.0, -58.0, t), lerpf(-12.0, 26.0, t), 0.0)
			indoor_lamp_boost = 0.52
		"Sore Hari":
			var t := clampf((hour - 15.0) / 3.5, 0.0, 1.0)
			sky_top = Color(0.18, 0.32, 0.48).lerp(Color(0.14, 0.13, 0.24), t)
			sky_hor = Color(0.88, 0.68, 0.44).lerp(Color(0.86, 0.40, 0.24), t)
			sun_col = Color(1.0, 0.78, 0.52).lerp(Color(1.0, 0.54, 0.30), t)
			amb_col = Color(0.62, 0.54, 0.46).lerp(Color(0.42, 0.34, 0.38), t)
			sun_energy = lerpf(1.02, 0.38, t)
			amb_energy = lerpf(0.52, 0.35, t)
			sun_rot = Vector3(lerpf(-46.0, -11.0, t), lerpf(32.0, 68.0, t), 0.0)
			indoor_lamp_boost = lerpf(0.78, 1.22, t)
		"Malam Hari":
			sky_top = Color(0.03, 0.05, 0.10)
			sky_hor = Color(0.08, 0.11, 0.18)
			sun_col = Color(0.56, 0.68, 0.92)
			amb_col = Color(0.20, 0.24, 0.32)
			sun_energy = 0.20
			amb_energy = 0.28
			sun_rot = Vector3(-38.0, 42.0, 0.0)
			indoor_lamp_boost = 1.42

	var weather_multiplier := 1.0
	var cloud_tint := Color(0.42, 0.46, 0.50)
	var cloud_blend := 0.0
	match _weather_state:
		"Berawan":
			weather_multiplier = 0.76
			cloud_blend = 0.38
		"Gerimis":
			weather_multiplier = 0.62
			cloud_blend = 0.52
		"Hujan Deras":
			weather_multiplier = 0.48
			cloud_blend = 0.68
			cloud_tint = Color(0.28, 0.32, 0.37)
		"Hujan Badai":
			weather_multiplier = 0.35
			cloud_blend = 0.82
			cloud_tint = Color(0.16, 0.19, 0.24)

	_sky_material.sky_top_color = sky_top.lerp(cloud_tint.darkened(0.28), cloud_blend)
	_sky_material.sky_horizon_color = sky_hor.lerp(cloud_tint, cloud_blend)
	_sunlight.light_color = sun_col.lerp(Color(0.72, 0.78, 0.86), cloud_blend * 0.65)
	_sunlight.rotation_degrees = sun_rot
	_sunlight.light_energy = sun_energy * weather_multiplier
	_world_environment.ambient_light_color = amb_col
	_world_environment.ambient_light_energy = amb_energy * lerpf(1.0, 0.82, cloud_blend)

	var cafe_interior := get_node_or_null("CafeInterior")
	if is_instance_valid(cafe_interior):
		for light_node in cafe_interior.find_children("*", "OmniLight3D", false, false):
			var omni := light_node as OmniLight3D
			if omni.name.begins_with("Warm pendant"):
				omni.light_energy = 0.92 * indoor_lamp_boost
			elif omni.name.begins_with("PatioPergola"):
				omni.light_energy = 0.72 * indoor_lamp_boost

	if is_instance_valid(_hud):
		_hud.call("set_environment_status", _weather_state, _time_phase)
