extends Node3D

const BARISTA_SCENE := preload("res://scenes/characters/barista.tscn")
const CUSTOMER_SCENE := preload("res://scenes/characters/customer.tscn")
const CAFE_SCRIPT := preload("res://scripts/cafe_environment.gd")
const STORE_MANAGER_SCRIPT := preload("res://scripts/store_manager_npc.gd")
const HUD_SCENE := preload("res://ui/hud.tscn")

var _barista: CharacterBody3D
var _store_manager_npc: Node3D
var _spawn_timer: Timer
var _hud: CanvasLayer
var _world_environment: Environment
var _sky_material: ProceduralSkyMaterial
var _sunlight: DirectionalLight3D
var _rain: GPUParticles3D
var _weather_random := RandomNumberGenerator.new()
var _weather_state := "Cerah"
var _weather_remaining := 90.0
var _time_accumulator := 0.0
var _navigation_vertices := PackedVector3Array()
var _navigation_vertex_lookup: Dictionary = {}
var _navigation_polygons: Array[PackedInt32Array] = []


func _process(delta: float) -> void:
	_time_accumulator += delta
	while _time_accumulator >= 1.0:
		_time_accumulator -= 1.0
		GameManager.advance_game_minute()
		_update_daylight()
	_weather_remaining -= delta
	if _weather_remaining <= 0.0:
		var next_weather: String = ["Cerah", "Berawan", "Hujan"][_weather_random.randi_range(0, 2)]
		if next_weather == _weather_state:
			next_weather = ["Cerah", "Berawan", "Hujan"][(["Cerah", "Berawan", "Hujan"].find(next_weather) + 1) % 3]
		_set_weather(next_weather)
		_weather_remaining = _weather_random.randf_range(85.0, 175.0)


func _ready() -> void:
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	_weather_random.randomize()
	_build_lighting()
	_build_cafe()
	_build_weather_effects()
	_set_weather(_weather_state)
	_build_navigation()
	_spawn_barista()
	_spawn_store_manager()
	_spawn_hud()
	_start_customer_flow()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_customer()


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
	add_child(cafe)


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
	GameManager.exit_position = Vector3(8.8, 0, 6.2)
	GameManager.pickup_position = Vector3(4.35, 0, -0.75)


func _spawn_barista() -> void:
	_barista = BARISTA_SCENE.instantiate()
	_barista.name = "PlayerBarista"
	_barista.position = Vector3(-2.2, 0, -2.65)
	add_child(_barista)
	if _barista.has_method("apply_camera_settings"):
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
		customer.position = entry_points[_weather_random.randi_range(0, entry_points.size() - 1)]
		customer.call(
			"configure",
			GameManager.seat_position,
			GameManager.exit_position,
			GameManager.pickup_position,
			get_node("CafeInterior")
		)
		add_child(customer)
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
	_rain = GPUParticles3D.new()
	_rain.name = "Garden Rain"
	_rain.position = Vector3(0, 6.0, 12.0)
	_rain.amount = 420
	_rain.lifetime = 1.8
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-8, -8, -9), Vector3(16, 16, 18))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(7.0, 1.0, 7.0)
	process_material.direction = Vector3(-0.12, -1.0, 0.0)
	process_material.gravity = Vector3(-0.5, -10.0, 0.0)
	process_material.initial_velocity_min = 7.0
	process_material.initial_velocity_max = 9.0
	process_material.scale_min = 0.8
	process_material.scale_max = 1.15
	process_material.color = Color(0.72, 0.84, 0.92, 0.55)
	_rain.process_material = process_material
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.025, 0.28)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.72, 0.84, 0.92, 0.55)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mesh.material = rain_material
	_rain.draw_pass_1 = rain_mesh
	add_child(_rain)


func _set_weather(weather: String) -> void:
	_weather_state = weather
	_rain.emitting = weather == "Hujan"
	match weather:
		"Berawan":
			_sky_material.sky_top_color = Color(0.23, 0.27, 0.29)
			_sky_material.sky_horizon_color = Color(0.56, 0.55, 0.5)
			_sunlight.light_color = Color(0.78, 0.82, 0.84)
		"Hujan":
			_sky_material.sky_top_color = Color(0.14, 0.18, 0.22)
			_sky_material.sky_horizon_color = Color(0.38, 0.42, 0.44)
			_sunlight.light_color = Color(0.68, 0.74, 0.8)
		_:
			_sky_material.sky_top_color = Color(0.16, 0.23, 0.26)
			_sky_material.sky_horizon_color = Color(0.72, 0.61, 0.44)
			_sunlight.light_color = Color(1.0, 0.82, 0.63)
	_update_daylight()
	if is_instance_valid(_hud):
		_hud.call("set_environment_status", weather)


func _update_daylight() -> void:
	if not is_instance_valid(_sunlight):
		return
	var hour := float(GameManager.world_time_minutes % 1440) / 60.0
	var daylight := clampf(sin((hour - 6.0) / 12.0 * PI), 0.18, 1.0)
	var weather_multiplier := 1.0 if _weather_state == "Cerah" else (0.72 if _weather_state == "Berawan" else 0.52)
	_sunlight.light_energy = 1.15 * daylight * weather_multiplier
