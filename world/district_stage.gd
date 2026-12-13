extends Node3D

const DISTRICT := preload("res://world/assets/district.glb")
const SKY_SHADER := preload("res://world/district_sky.gdshader")
const MELATI := preload("res://world/melati_neighborhood.gd")
const DORMITORY := preload("res://world/dormitory_district.gd")
const GALAXY_ROADS := preload("res://world/assets/galaxy_road_network.glb")

@export var menu_lighting: bool = false
var unified_district: bool = false
var _coffee_light: OmniLight3D
var _clock: float = 0.0


func _ready() -> void:
	var district: Node3D = DISTRICT.instantiate()
	district.name = "BlenderDistrict"
	if unified_district:
		_remove_old_coffee_facade(district)
		_open_coffee_corridor(district)
		_clear_melati_site(district)
	add_child(district)
	if unified_district:
		var melati: Node3D = MELATI.new()
		melati.name = "MelatiNeighborhood"
		add_child(melati)
		var dormitory: Node3D = DORMITORY.new()
		dormitory.name = "DormitoryDistrict"
		add_child(dormitory)
		var roads: Node3D = GALAXY_ROADS.instantiate()
		roads.name = "GalaxyRoadNetwork"
		add_child(roads)
		for body: StaticBody3D in roads.find_children("*", "StaticBody3D", true, false):
			body.collision_layer = 4
			body.collision_mask = 0
	for child: Node in district.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = child as StaticBody3D
		body.collision_layer = 4
		body.collision_mask = 0
		if menu_lighting:
			body.collision_layer = 0
	if not unified_district:
		_build_lighting()


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(_coffee_light):
		return
	_coffee_light.light_energy = 1.7 + sin(_clock * 1.12) * 0.06


func _clear_melati_site(district: Node3D) -> void:
	# The original Medical Clinic occupies the new park. Its palm at the junction is also replaced.
	const REPLACED := ["MainBody_002", "Physics_MainBody_002", "FrontDoor_002", "FrontGlassL_004",
		"FrontGlassR_004", "Plinth_002", "RoofCornice_004", "SignBoard_004", "PalmTrunk_002", "PalmFronds_002"]
	for node_name: String in REPLACED:
		var old_piece: Node = district.get_node_or_null(NodePath(node_name))
		if is_instance_valid(old_piece):
			district.remove_child(old_piece)
			old_piece.queue_free()


func _open_coffee_corridor(district: Node3D) -> void:
	const SETBACKS := {0: Vector3(-13,0,0), 1: Vector3(27,0,0), 2: Vector3(13,0,0),
		3: Vector3(13,0,0), 6: Vector3(-19,0,0), 7: Vector3(-30.4,0,-4.5)}
	for index: int in SETBACKS:
		for part: String in ["CityBlock_%d" % index, "Physics_CityBlock_%d" % index,
				"Windows_%d" % index, "RoofParapet" if index == 0 else "RoofParapet_%03d" % index,
				"Detail_CityBlock_%d" % index]:
			var building_part: Node3D = district.get_node_or_null(NodePath(part)) as Node3D
			if is_instance_valid(building_part):
				building_part.position += SETBACKS[index]
	for tag: String in ["Coffee Entrance Tree", "Physics_Tree trunk_001"]:
		var tree: Node3D = district.get_node_or_null(NodePath(tag)) as Node3D
		if is_instance_valid(tree):
			tree.position += Vector3(-4.15, 0, 6.30)
	for tag: String in ["Physics_Tree trunk_003", "Physics_Tree trunk_004"]:
		var trunk: Node = district.get_node_or_null(NodePath(tag))
		if is_instance_valid(trunk):
			district.remove_child(trunk)
			trunk.queue_free()


func _remove_old_coffee_facade(district: Node3D) -> void:
	const RETIRED := ["Coffee Shop ", "Coffee facade", "Coffee entrance", "SIMULATOR",
		"Cantilevered canopy", "Canopy lighting", "Stone entry planter", "Display backlight",
		"Oak display shelving", "Display coffee canister", "Display brass lid",
		"Reception pendant", "Reception cabinet", "Staff door", "Door light", "BAR & CAFE"]
	for item: Node in district.find_children("*", "Node3D", true, false):
		var node: Node3D = item as Node3D
		var title: String = str(node.name).trim_prefix("Physics_").replace("_", " ")
		var asset_position: Vector3 = district.transform.affine_inverse() * node.global_position if node.is_inside_tree() else node.position
		var is_coffee_label: bool = title.begins_with("COFFEE SHOP") and asset_position.x > 20.0
		for prefix: String in RETIRED:
			is_coffee_label = is_coffee_label or title.begins_with(prefix)
		if is_coffee_label and is_instance_valid(node.get_parent()):
			node.get_parent().remove_child(node)
			node.queue_free()


func _build_lighting() -> void:
	var world := WorldEnvironment.new()
	world.name = "DistrictEnvironment"
	var environment := Environment.new()
	var sky := Sky.new()
	var material := ShaderMaterial.new()
	material.shader = SKY_SHADER
	sky.sky_material = material
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9bfde")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.fog_enabled = true
	environment.fog_light_color = Color("#af9e93")
	environment.fog_density = 0.0026
	environment.fog_sky_affect = 0.08
	environment.glow_enabled = true
	environment.glow_intensity = 0.24
	environment.glow_hdr_threshold = 1.2
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "DuskSun"
	sun.rotation_degrees = Vector3(-22, 148, 0)
	sun.light_color = Color("#ffca99")
	sun.light_energy = 1.18
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 65.0 if not menu_lighting else 38.0
	add_child(sun)
	_coffee_light = _add_light(Vector3(28, 3.0, -11.6), Color("#ffb978"), 1.7, 10)
	_add_light(Vector3(28, 3.2, -16.2), Color("#ffd19b"), 2.4, 9)
	if menu_lighting:
		_add_light(Vector3(25.4, 2.9, -4.8), Color("#ffcfac"), 1.22, 8)
		_add_light(Vector3(31.2, 2.6, -8.6), Color("#a1c5e9"), 1.0, 7)
	else:
		_add_light(Vector3(0, 3.7, -0.1), Color("#ffd5a5"), 2.0, 8)


func _add_light(at: Vector3, tint: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.35
	add_child(light)
	return light

