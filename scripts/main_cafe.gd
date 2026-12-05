extends Node3D

const BARISTA_SCENE := preload("res://scenes/characters/barista.tscn")
const CUSTOMER_SCENE := preload("res://scenes/characters/customer.tscn")
const CAFE_SCRIPT := preload("res://scripts/cafe_environment.gd")
const HUD_SCENE := preload("res://ui/hud.tscn")

var _barista: CharacterBody3D
var _spawn_timer: Timer


func _ready() -> void:
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	_build_lighting()
	_build_cafe()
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
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.16, 0.23, 0.26)
	sky_material.sky_horizon_color = Color(0.72, 0.61, 0.44)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.58, 0.62, 0.57)
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var sunlight := DirectionalLight3D.new()
	sunlight.name = "Soft afternoon sun"
	sunlight.rotation_degrees = Vector3(-42, -24, 0)
	sunlight.light_color = Color(1.0, 0.82, 0.63)
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = false
	sunlight.directional_shadow_max_distance = 22.0
	add_child(sunlight)


func _build_cafe() -> void:
	var cafe := Node3D.new()
	cafe.name = "CafeInterior"
	cafe.set_script(CAFE_SCRIPT)
	add_child(cafe)


func _build_navigation() -> void:
	var region := NavigationRegion3D.new()
	region.name = "CustomerNavigation"
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.agent_radius = 0.32
	navigation_mesh.agent_height = 1.8
	navigation_mesh.vertices = PackedVector3Array([
		Vector3(-6.3, 0.02, -6.35),
		Vector3(6.3, 0.02, -6.35),
		Vector3(6.3, 0.02, 4.35),
		Vector3(-6.3, 0.02, 4.35),
	])
	navigation_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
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
	var hud := HUD_SCENE.instantiate()
	add_child(hud)
	hud.call("set_barista", _barista)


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
		GameManager.pickup_position
	)
	add_child(customer)
	GameManager.register_customer(customer)
