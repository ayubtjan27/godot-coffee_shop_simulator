extends Node3D

const BARISTA_SCENE := preload("res://scenes/characters/barista.tscn")
const CUSTOMER_SCENE := preload("res://scenes/characters/customer.tscn")
const CAFE_SCRIPT := preload("res://scripts/cafe_environment.gd")
const HUD_SCENE := preload("res://ui/hud.tscn")

var _barista: CharacterBody3D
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
	_sunlight.directional_shadow_max_distance = 22.0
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
	navigation_mesh.agent_radius = 0.3
	navigation_mesh.agent_height = 1.75
	_navigation_vertices = PackedVector3Array()
	_navigation_polygons.clear()
	_navigation_vertex_lookup.clear()
	_add_navigation_rectangle(navigation_mesh, -6.35, -6.9, 6.35, -2.5, 0.02)
	_add_navigation_rectangle(navigation_mesh, -6.35, -2.5, -5.45, 4.35, 0.02)
	_add_navigation_rectangle(navigation_mesh, -5.45, -0.95, 4.0, 1.55, 0.02)
	_add_navigation_rectangle(navigation_mesh, 0.5, -0.95, 1.2, 4.35, 0.02)
	_add_navigation_rectangle(navigation_mesh, -5.45, 3.6, 2.85, 4.35, 0.02)
	_add_navigation_rectangle(navigation_mesh, 3.45, 1.55, 5.05, 2.45, 0.02)
	_add_navigation_rectangle(navigation_mesh, 1.2, 1.55, 3.6, 4.35, 0.02)
	_add_navigation_rectangle(navigation_mesh, -2.6, 4.35, 2.85, 5.2, 0.02)
	_add_navigation_rectangle(navigation_mesh, -6.35, 5.0, 6.35, 19.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, 7.0, -6.9, 9.35, 17.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, 9.35, 4.35, 10.7, 5.65, 0.02)
	_add_navigation_rectangle(navigation_mesh, 10.7, -30.0, 15.7, 35.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, 6.35, 5.0, 7.0, 17.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, -28.5, -8.9, -9.12, 8.9, 0.02)
	_add_navigation_rectangle(navigation_mesh, -9.12, -1.65, -6.35, 1.65, 0.02)
	_add_navigation_rectangle(navigation_mesh, -8.9, 5.0, -6.35, 7.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, -8.0, 19.0, 8.0, 31.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, -14.9, -24.9, -1.2, -11.0, 0.02)
	_add_navigation_rectangle(navigation_mesh, -1.2, -20.9, 10.7, -18.5, 0.02)
	_add_navigation_rectangle(navigation_mesh, -1.2, -11.0, 0.8, -6.9, 0.02)

	_add_navigation_rectangle(navigation_mesh, -6.35, -6.9, 6.35, -3.05, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, -6.35, -3.05, 2.2, 1.55, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, 5.4, -3.05, 6.35, 1.55, CafeEnvironment.MEZZANINE_FLOOR_Y)
	_add_navigation_rectangle(navigation_mesh, 2.2, -3.05, 5.4, -2.25, CafeEnvironment.MEZZANINE_FLOOR_Y)

	_add_navigation_polygon(navigation_mesh, [
		Vector3(3.61, 0.02, 1.95),
		Vector3(4.89, 0.02, 2.45),
		Vector3(4.89, 1.65, -0.65),
		Vector3(3.61, 1.65, -0.65),
	])
	_add_navigation_rectangle(navigation_mesh, 3.45, -2.2, 5.05, -0.8, 1.65)
	_add_navigation_polygon(navigation_mesh, [
		Vector3(4.25, 1.65, -1.89),
		Vector3(4.25, 1.65, -0.61),
		Vector3(2.2, 3.2, -0.61),
		Vector3(2.2, 3.2, -1.89),
	])
	navigation_mesh.vertices = _navigation_vertices
	for polygon in _navigation_polygons:
		navigation_mesh.add_polygon(polygon)
	region.navigation_mesh = navigation_mesh
	add_child(region)

	GameManager.cashier_position = Vector3(-2.2, 0, 0.45)
	GameManager.seat_position = Vector3(3.6, 0, 2.3)
	GameManager.exit_position = Vector3(0, 0, 4.1)
	GameManager.pickup_position = Vector3(5.15, 0, 0.45)


func _spawn_barista() -> void:
	_barista = BARISTA_SCENE.instantiate()
	_barista.name = "PlayerBarista"
	_barista.position = Vector3(-2.2, 0, -2.65)
	add_child(_barista)


func _spawn_hud() -> void:
	var hud: CanvasLayer = HUD_SCENE.instantiate()
	_hud = hud
	add_child(hud)
	hud.call("set_barista", _barista)
	hud.call("set_environment_status", _weather_state)


func _start_customer_flow() -> void:
	_spawn_timer = Timer.new()
	_spawn_timer.name = "CustomerArrivalTimer"
	_spawn_timer.wait_time = 18.0
	_spawn_timer.one_shot = false
	_spawn_timer.timeout.connect(_spawn_customer)
	add_child(_spawn_timer)
	_spawn_timer.start()


func _spawn_customer() -> void:
	if not GameManager.shop_is_open:
		return
	if GameManager.queued_customers.size() >= 5:
		return
	var customer: CharacterBody3D = CUSTOMER_SCENE.instantiate()
	customer.name = "Customer"
	customer.position = Vector3(randf_range(-0.45, 0.45), 0, 4.0)
	customer.call(
		"configure",
		GameManager.seat_position,
		GameManager.exit_position,
		GameManager.pickup_position,
		get_node("CafeInterior")
	)
	add_child(customer)
	GameManager.register_customer(customer)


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
