extends Node3D
class_name CafeEnvironment

const WOOD := Color(0.24, 0.15, 0.095)
const WOOD_LIGHT := Color(0.48, 0.31, 0.18)
const FOREST := Color(0.075, 0.22, 0.15)
const BRASS := Color(0.63, 0.46, 0.23)
const TILE := Color(0.67, 0.62, 0.52)
const WALL := Color(0.82, 0.77, 0.66)
const STEEL := Color(0.40, 0.44, 0.43)


func _ready() -> void:
	_build_room()
	_build_service_bar()
	_build_lounge()
	_build_decor()


func _build_room() -> void:
	_box("Warm stone tile floor", Vector3(14, 0.18, 14), Vector3(0, -0.12, 0), TILE, 0.78, true)
	_box("Back wall", Vector3(14, 4.4, 0.22), Vector3(0, 2.05, -6.95), WALL, 0.9, true)
	_box("Left wall", Vector3(0.22, 4.4, 14), Vector3(-6.95, 2.05, 0), WALL, 0.9, true)
	_box("Right wall", Vector3(0.22, 4.4, 14), Vector3(6.95, 2.05, 0), WALL, 0.9, true)
	_box("Front wall left", Vector3(4.4, 4.4, 0.22), Vector3(-4.8, 2.05, 4.95), WALL, 0.9, true)
	_box("Front wall right", Vector3(4.4, 4.4, 0.22), Vector3(4.8, 2.05, 4.95), WALL, 0.9, true)
	_box("Front sign header", Vector3(5.2, 0.55, 0.28), Vector3(0, 3.78, 4.8), FOREST, 0.65)
	_box("Ceiling beam", Vector3(14, 0.18, 14), Vector3(0, 4.35, 0), WOOD, 0.9)
	_box("Entry mat", Vector3(2.3, 0.035, 1.1), Vector3(0, 0.0, 4.1), FOREST, 0.96)
	_box("Rear window glass", Vector3(2.1, 1.7, 0.04), Vector3(-4.5, 2.45, -6.81), Color(0.36, 0.60, 0.65), 0.12)
	_box("Window sill", Vector3(2.35, 0.12, 0.2), Vector3(-4.5, 1.55, -6.72), WOOD_LIGHT, 0.65)
	_box("Wall shelf", Vector3(3.2, 0.12, 0.42), Vector3(4.85, 2.75, -6.62), WOOD_LIGHT, 0.75)
	for index in range(5):
		_box("Shelf coffee tin %d" % index, Vector3(0.35, 0.48, 0.3), Vector3(3.7 + index * 0.56, 3.04, -6.58), [FOREST, Color(0.68, 0.49, 0.28), Color(0.76, 0.73, 0.65)][index % 3], 0.58)


func _build_service_bar() -> void:
	_box("Service counter base", Vector3(9.0, 1.0, 1.05), Vector3(0, 0.5, -0.75), WOOD, 0.68, true)
	_box("Stone counter top", Vector3(9.2, 0.13, 1.22), Vector3(0, 1.08, -0.75), Color(0.24, 0.27, 0.25), 0.32)
	_box("Cash register base", Vector3(0.76, 0.15, 0.58), Vector3(-3.1, 1.22, -0.72), STEEL, 0.33)
	_box("Cash register screen", Vector3(0.72, 0.49, 0.08), Vector3(-3.1, 1.52, -0.84), Color(0.04, 0.12, 0.11), 0.24)
	_box("Screen glass", Vector3(0.64, 0.4, 0.018), Vector3(-3.1, 1.53, -0.79), Color(0.16, 0.40, 0.34), 0.12)
	var generated_equipment := false
	if ResourceLoader.exists("res://assets/models/espresso_equipment.glb"):
		var equipment_scene: PackedScene = load("res://assets/models/espresso_equipment.glb")
		var equipment: Node3D = equipment_scene.instantiate()
		equipment.position = Vector3(0, 0, -0.82)
		add_child(equipment)
		generated_equipment = true
	else:
		_build_procedural_espresso_equipment()
	if not generated_equipment:
		_box("Milk pitcher", Vector3(0.32, 0.38, 0.28), Vector3(1.45, 1.34, -0.7), STEEL, 0.25)
		_box("Syrup bottle one", Vector3(0.2, 0.48, 0.2), Vector3(2.05, 1.37, -0.72), Color(0.35, 0.14, 0.09), 0.28)
		_box("Syrup bottle two", Vector3(0.2, 0.48, 0.2), Vector3(2.34, 1.37, -0.72), Color(0.55, 0.31, 0.12), 0.28)
		_box("Syrup bottle three", Vector3(0.2, 0.48, 0.2), Vector3(2.63, 1.37, -0.72), Color(0.31, 0.25, 0.17), 0.28)
	_box("Pastry oven", Vector3(1.0, 0.72, 0.8), Vector3(3.72, 1.46, -0.82), Color(0.22, 0.22, 0.2), 0.36)
	_box("Oven glass", Vector3(0.75, 0.4, 0.03), Vector3(3.72, 1.45, -0.4), Color(0.11, 0.16, 0.15), 0.16)
	_box("Pickup counter", Vector3(2.1, 0.84, 0.78), Vector3(5.15, 0.42, 0.48), WOOD_LIGHT, 0.68, true)
	_box("Pickup stone top", Vector3(2.18, 0.12, 0.86), Vector3(5.15, 0.9, 0.48), Color(0.3, 0.31, 0.28), 0.32)
	_box("Pickup sign", Vector3(1.55, 0.34, 0.05), Vector3(5.15, 1.25, 0.08), FOREST, 0.72)


func _build_procedural_espresso_equipment() -> void:
	_box("Espresso machine body", Vector3(1.7, 0.98, 0.72), Vector3(-0.65, 1.62, -0.84), STEEL, 0.24)
	_box("Espresso machine front", Vector3(1.5, 0.62, 0.08), Vector3(-0.65, 1.55, -0.45), Color(0.28, 0.31, 0.3), 0.27)
	_box("Machine drip tray", Vector3(1.15, 0.09, 0.48), Vector3(-0.65, 1.14, -0.37), STEEL, 0.3)
	_box("Espresso group head", Vector3(0.24, 0.26, 0.32), Vector3(-0.65, 1.28, -0.36), BRASS, 0.25)
	_cylinder("Steam wand", 0.035, 0.55, Vector3(-0.06, 1.34, -0.42), STEEL)
	_box("Grinder body", Vector3(0.48, 0.68, 0.45), Vector3(0.67, 1.47, -0.84), Color(0.13, 0.15, 0.14), 0.32)
	_cylinder("Grinder hopper", 0.17, 0.36, Vector3(0.67, 1.96, -0.84), Color(0.62, 0.57, 0.46), 0.18)


func _build_lounge() -> void:
	for index in range(3):
		var x := -4.8 + index * 2.0
		_box("Lounge table %d" % index, Vector3(1.25, 0.11, 0.85), Vector3(x, 0.92, 2.45), WOOD_LIGHT, 0.62)
		_cylinder("Table pedestal %d" % index, 0.09, 0.82, Vector3(x, 0.44, 2.45), STEEL)
		for side in [-1.0, 1.0]:
			var z := 1.85 if side < 0 else 3.05
			_box("Chair seat", Vector3(0.78, 0.12, 0.72), Vector3(x, 0.48, z), FOREST, 0.72)
			_box("Chair back", Vector3(0.78, 0.74, 0.12), Vector3(x, 0.83, z + (0.32 if side > 0 else -0.32)), WOOD, 0.75)
	_box("Plant pot", Vector3(0.52, 0.55, 0.52), Vector3(-6.15, 0.28, -3.9), Color(0.45, 0.25, 0.16), 0.88)
	for index in range(5):
		var leaf := _sphere("Plant leaf", Vector3(0.16, 0.52, 0.13), Vector3(-6.15 + sin(index * TAU / 5.0) * 0.23, 0.78, -3.9 + cos(index * TAU / 5.0) * 0.23), FOREST, 0.92)
		leaf.rotation.z = sin(index * TAU / 5.0) * 0.4


func _build_decor() -> void:
	_box("Menu board", Vector3(3.4, 1.1, 0.12), Vector3(0.0, 3.15, -6.75), Color(0.08, 0.1, 0.085), 0.92)
	for index in range(3):
		_box("Pendant cord", Vector3(0.025, 0.58, 0.025), Vector3(-3.1 + index * 3.1, 3.96, 0.4), BRASS, 0.48)
		_sphere("Pendant shade", Vector3(0.42, 0.2, 0.42), Vector3(-3.1 + index * 3.1, 3.62, 0.4), BRASS, 0.32)
		var light := OmniLight3D.new()
		light.name = "Warm pendant light"
		light.position = Vector3(-3.1 + index * 3.1, 3.35, 0.4)
		light.light_color = Color(1.0, 0.75, 0.46)
		light.light_energy = 0.85
		light.omni_range = 6.0
		light.shadow_enabled = index == 1
		add_child(light)


func _box(
	label: String,
	dimensions: Vector3,
	position: Vector3,
	color: Color,
	roughness: float,
	collision: bool = false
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
	roughness: float = 0.52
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
	return instance


func _sphere(
	label: String,
	scale: Vector3,
	position: Vector3,
	color: Color,
	roughness: float
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.scale = scale
	instance.position = position
	instance.material_override = _material(color, roughness)
	add_child(instance)
	return instance


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
