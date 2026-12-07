extends Node3D
class_name CafeEnvironment

const WOOD := Color(0.24, 0.15, 0.095)
const WOOD_LIGHT := Color(0.48, 0.31, 0.18)
const FOREST := Color(0.075, 0.22, 0.15)
const BRASS := Color(0.63, 0.46, 0.23)
const TILE := Color(0.67, 0.62, 0.52)
const WALL := Color(0.82, 0.77, 0.66)
const STEEL := Color(0.40, 0.44, 0.43)
const MEZZANINE_FLOOR_Y := 4.19
const STAIR_BOTTOM := Vector3(4.25, 0.0, 2.45)
const STAIR_LANDING := Vector3(4.25, 2.165, -1.25)
const STAIR_TOP := Vector3(2.2, MEZZANINE_FLOOR_Y, -1.25)

var _customer_display: Label3D
var _seat_spots: Array[Dictionary] = []


func _ready() -> void:
	_build_room()
	_build_service_bar()
	_build_lounge()
	_build_decor()
	_build_second_floor()
	_build_outdoor()
	GameManager.order_changed.connect(_refresh_customer_display)
	GameManager.state_changed.connect(_refresh_customer_display)
	_refresh_customer_display()


func _build_room() -> void:
	_box("Warm stone tile floor", Vector3(14, 0.18, 12), Vector3(0, -0.12, -1), TILE, 0.78, true)
	_box("Back wall", Vector3(14, 4.4, 0.22), Vector3(0, 2.05, -6.95), WALL, 0.9, true)
	_box("Left wall", Vector3(0.22, 4.4, 14), Vector3(-6.95, 2.05, 0), WALL, 0.9, true)
	_box("Right wall front pier", Vector3(0.22, 4.4, 4.2), Vector3(6.95, 2.05, -4.8), WALL, 0.9, true)
	_box("Right wall rear pier", Vector3(0.22, 4.4, 4.2), Vector3(6.95, 2.05, 4.8), WALL, 0.9, true)
	_box("Window sill wall", Vector3(0.22, 1.0, 5.4), Vector3(6.95, 0.5, 0), WALL, 0.9, true)
	_box("Window header wall", Vector3(0.22, 1.15, 5.4), Vector3(6.95, 3.775, 0), WALL, 0.9, true)
	_glass_panel("Dine-in window", Vector3(0.05, 2.25, 5.4), Vector3(6.95, 2.125, 0))
	_box("Front wall left", Vector3(4.4, 4.4, 0.22), Vector3(-4.8, 2.05, 4.95), WALL, 0.9, true)
	_box("Front wall right outer", Vector3(1.3, 4.4, 0.22), Vector3(6.35, 2.05, 4.95), WALL, 0.9, true)
	_box("Front wall right inner", Vector3(0.7, 4.4, 0.22), Vector3(3.2, 2.05, 4.95), WALL, 0.9, true)
	_box("Front sign header", Vector3(5.2, 0.55, 0.28), Vector3(0, 3.78, 4.8), FOREST, 0.65)
	_box("Entry mat", Vector3(2.3, 0.035, 1.1), Vector3(0, 0.0, 4.1), FOREST, 0.96)
	_box("Rear window glass", Vector3(2.1, 1.7, 0.04), Vector3(-4.5, 2.45, -6.81), Color(0.36, 0.60, 0.65), 0.12)
	_box("Window sill", Vector3(2.35, 0.12, 0.2), Vector3(-4.5, 1.55, -6.72), WOOD_LIGHT, 0.65)
	_box("Wall shelf", Vector3(3.2, 0.12, 0.42), Vector3(4.85, 2.75, -6.62), WOOD_LIGHT, 0.75)
	for index in range(5):
		_box("Shelf coffee tin %d" % index, Vector3(0.35, 0.48, 0.3), Vector3(3.7 + index * 0.56, 3.04, -6.58), [FOREST, Color(0.68, 0.49, 0.28), Color(0.76, 0.73, 0.65)][index % 3], 0.58)


func _build_service_bar() -> void:
	_box("Service counter base", Vector3(9.0, 1.0, 1.05), Vector3(0, 0.5, -1.55), WOOD, 0.68, true)
	_box("Stone counter top", Vector3(9.2, 0.13, 1.22), Vector3(0, 1.08, -1.55), Color(0.24, 0.27, 0.25), 0.32)
	_box("Cash register base", Vector3(0.76, 0.15, 0.58), Vector3(-2.2, 1.22, -1.55), STEEL, 0.33)
	_box("Cash register screen", Vector3(0.72, 0.49, 0.08), Vector3(-2.2, 1.52, -1.66), Color(0.04, 0.12, 0.11), 0.24)
	_box("Barista screen glass", Vector3(0.64, 0.4, 0.018), Vector3(-2.2, 1.53, -1.715), Color(0.16, 0.40, 0.34), 0.12)
	_box("Customer display glass", Vector3(0.54, 0.31, 0.018), Vector3(-2.2, 1.55, -1.39), Color(0.17, 0.42, 0.35), 0.12)
	_customer_display = Label3D.new()
	_customer_display.name = "Customer Order Display"
	_customer_display.position = Vector3(-2.2, 1.55, -1.375)
	_customer_display.font_size = 20
	_customer_display.pixel_size = 0.0025
	_customer_display.modulate = Color(0.72, 1.0, 0.78)
	_customer_display.outline_size = 4
	_customer_display.no_depth_test = false
	_customer_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_customer_display.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_customer_display)
	var register_text := Label3D.new()
	register_text.name = "Barista Register Display"
	register_text.position = Vector3(-2.2, 1.53, -1.73)
	register_text.rotation.y = PI
	register_text.text = "BEAN & BLOOM\nKASIR"
	register_text.font_size = 18
	register_text.pixel_size = 0.0025
	register_text.modulate = Color(0.78, 1.0, 0.85)
	register_text.outline_size = 4
	register_text.no_depth_test = false
	register_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	register_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(register_text)
	var generated_equipment := false
	if ResourceLoader.exists("res://assets/models/espresso_equipment.glb"):
		var equipment_scene: PackedScene = load("res://assets/models/espresso_equipment.glb")
		var equipment: Node3D = equipment_scene.instantiate()
		equipment.position = Vector3(0, 0, -1.62)
		add_child(equipment)
		generated_equipment = true
	else:
		_build_procedural_espresso_equipment()
	if not generated_equipment:
		_box("Milk pitcher", Vector3(0.32, 0.38, 0.28), Vector3(1.45, 1.34, -1.5), STEEL, 0.25)
		_box("Syrup bottle one", Vector3(0.2, 0.48, 0.2), Vector3(2.05, 1.37, -1.52), Color(0.35, 0.14, 0.09), 0.28)
		_box("Syrup bottle two", Vector3(0.2, 0.48, 0.2), Vector3(2.34, 1.37, -1.52), Color(0.55, 0.31, 0.12), 0.28)
		_box("Syrup bottle three", Vector3(0.2, 0.48, 0.2), Vector3(2.63, 1.37, -1.52), Color(0.31, 0.25, 0.17), 0.28)
		_box("Knock box", Vector3(0.38, 0.22, 0.32), Vector3(0.3, 1.22, -1.48), Color(0.16, 0.18, 0.17), 0.32)
		_box("Tamping mat", Vector3(0.46, 0.04, 0.38), Vector3(0.3, 1.16, -1.2), Color(0.12, 0.14, 0.13), 0.88)
		_cylinder("Rinsing pitcher", 0.12, 0.28, Vector3(1.02, 1.28, -1.48), STEEL, 0.24)
		_box("Cup stack", Vector3(0.34, 0.4, 0.32), Vector3(-2.0, 1.34, -1.52), Color(0.84, 0.8, 0.7), 0.35)
		for index in range(3):
			_cylinder(
				"Tea and coffee canister %d" % index,
				0.13,
				0.32,
				Vector3(3.9 + index * 0.38, 1.32, -1.48),
				[Color(0.56, 0.34, 0.17), Color(0.73, 0.66, 0.5), Color(0.3, 0.36, 0.31)][index],
				0.48
			)
	_box("Pastry oven", Vector3(1.0, 0.72, 0.8), Vector3(3.72, 1.46, -1.62), Color(0.22, 0.22, 0.2), 0.36)
	_box("Oven glass", Vector3(0.75, 0.4, 0.03), Vector3(3.72, 1.45, -1.2), Color(0.11, 0.16, 0.15), 0.16)
	_box("Pickup counter", Vector3(2.1, 0.84, 0.78), Vector3(5.15, 0.42, -1.55), WOOD_LIGHT, 0.68, true)
	_box("Pickup stone top", Vector3(2.18, 0.12, 0.86), Vector3(5.15, 0.9, -1.55), Color(0.3, 0.31, 0.28), 0.32)
	_box("Pickup sign", Vector3(1.55, 0.34, 0.05), Vector3(5.15, 1.25, -1.55), FOREST, 0.72)


func _build_procedural_espresso_equipment() -> void:
	_box("Espresso machine body", Vector3(1.7, 0.98, 0.72), Vector3(-0.65, 1.62, -1.62), STEEL, 0.24)
	_box("Espresso machine front", Vector3(1.5, 0.62, 0.08), Vector3(-0.65, 1.55, -1.23), Color(0.28, 0.31, 0.3), 0.27)
	_box("Machine drip tray", Vector3(1.15, 0.09, 0.48), Vector3(-0.65, 1.14, -1.17), STEEL, 0.3)
	_box("Espresso group head", Vector3(0.24, 0.26, 0.32), Vector3(-0.65, 1.28, -1.16), BRASS, 0.25)
	_cylinder("Steam wand", 0.035, 0.55, Vector3(-0.06, 1.34, -1.22), STEEL)
	_box("Grinder body", Vector3(0.48, 0.68, 0.45), Vector3(0.67, 1.47, -1.62), Color(0.13, 0.15, 0.14), 0.32)
	_cylinder("Grinder hopper", 0.17, 0.36, Vector3(0.67, 1.96, -1.62), Color(0.62, 0.57, 0.46), 0.18)


func _refresh_customer_display() -> void:
	if not is_instance_valid(_customer_display):
		return
	if GameManager.current_order.is_empty():
		_customer_display.text = "SELAMAT DATANG\nSILAKAN PESAN"
	else:
		_customer_display.text = "PESANAN ANDA\n%s" % GameManager.current_order.get("drink", "KOPI")


func _build_lounge() -> void:
	for index in range(3):
		var x := -5.2 + index * 1.95
		_box("Lounge table %d" % index, Vector3(1.25, 0.11, 0.85), Vector3(x, 0.92, 2.45), WOOD_LIGHT, 0.62, true)
		_cylinder("Table pedestal %d" % index, 0.09, 0.82, Vector3(x, 0.44, 2.45), STEEL, 0.52, true)
		_cylinder("Lounge coffee cup %d" % index, 0.11, 0.16, Vector3(x + 0.28, 1.06, 2.42), Color(0.84, 0.8, 0.7), 0.32)
		for side in [-1.0, 1.0]:
			var z := 1.85 if side < 0 else 3.05
			var seat_position := Vector3(x, 0, z)
			var back_z := z + (0.32 if side > 0 else -0.32)
			_box("Chair seat", Vector3(0.78, 0.12, 0.72), Vector3(x, 0.48, z), FOREST, 0.72, true)
			_box("Chair back", Vector3(0.78, 0.74, 0.12), Vector3(x, 0.83, back_z), WOOD, 0.75, true)
			_register_seat(seat_position, PI if side > 0 else 0.0, Vector3(0, 0, side * 0.82))
	var window_table_position := Vector3(6.12, 0, 3.5)
	_box("Window-side dine-in table", Vector3(1.0, 0.11, 0.72), Vector3(6.12, 0.92, 3.5), WOOD_LIGHT, 0.62, true)
	_cylinder("Window table pedestal", 0.09, 0.82, Vector3(6.12, 0.44, 3.5), STEEL, 0.52, true)
	_cylinder("Window table coffee cup", 0.11, 0.16, Vector3(6.35, 1.06, 3.48), Color(0.84, 0.8, 0.7), 0.32)
	_box("Window-side chair seat", Vector3(0.7, 0.12, 0.62), Vector3(5.96, 0.48, 2.72), FOREST, 0.72, true)
	_box("Window-side chair back", Vector3(0.7, 0.74, 0.12), Vector3(5.96, 0.83, 2.42), WOOD, 0.75, true)
	_register_seat(window_table_position + Vector3(-0.16, 0, -0.78), 0.0, Vector3(0, 0, -0.82))
	_box("Plant pot", Vector3(0.52, 0.55, 0.52), Vector3(-6.15, 0.28, -3.9), Color(0.45, 0.25, 0.16), 0.88)
	for index in range(5):
		var leaf := _sphere("Plant leaf", Vector3(0.16, 0.52, 0.13), Vector3(-6.15 + sin(index * TAU / 5.0) * 0.23, 0.78, -3.9 + cos(index * TAU / 5.0) * 0.23), FOREST, 0.92)
		leaf.rotation.z = sin(index * TAU / 5.0) * 0.4


func _build_second_floor() -> void:
	var first_new_child := get_child_count()
	_box("Mezzanine rear floor", Vector3(14, 0.18, 3.95), Vector3(0, MEZZANINE_FLOOR_Y - 0.09, -5.025), TILE, 0.78, true)
	_box("Mezzanine front left floor", Vector3(9.4, 0.18, 4.6), Vector3(-2.5, MEZZANINE_FLOOR_Y - 0.09, -0.75), TILE, 0.78, true)
	_box("Mezzanine front right floor", Vector3(1.6, 0.18, 4.6), Vector3(6.2, MEZZANINE_FLOOR_Y - 0.09, -0.75), TILE, 0.78, true)

	_build_stair_flight_z(
		"Lower mezzanine stair flight",
		STAIR_BOTTOM,
		Vector3(STAIR_LANDING.x, STAIR_LANDING.y, -0.65),
		1.28,
		11
	)
	_box("Half-height stair landing", Vector3(1.42, 0.14, 1.4), Vector3(4.25, 2.095, -1.5), WOOD_LIGHT, 0.68, true)
	_build_stair_flight_x(
		"Upper mezzanine stair flight",
		STAIR_LANDING,
		STAIR_TOP,
		1.28,
		11
	)

	_box("Second floor rear wall", Vector3(14, 5.0, 0.22), Vector3(0, 6.69, -6.95), WALL, 0.9, true)
	_box("Second floor left wall", Vector3(0.22, 5.0, 14), Vector3(-6.95, 6.69, 0), WALL, 0.9, true)
	_box("Second floor right wall", Vector3(0.22, 5.0, 14), Vector3(6.95, 6.69, 0), WALL, 0.9, true)
	_box("Upper timber beam rear", Vector3(14, 0.22, 0.24), Vector3(0, 9.12, -6.75), WOOD, 0.72)
	_box("Upper timber beam front", Vector3(14, 0.22, 0.24), Vector3(0, 9.12, 1.3), WOOD, 0.72)
	for index in range(5):
		var x := -5.6 + index * 2.8
		_box("Upper roof rafter", Vector3(0.16, 0.18, 8.1), Vector3(x, 9.04, -2.7), WOOD_LIGHT, 0.7)
	for index in range(8):
		var z := -6.1 + index * 1.05
		_box("Upper ceiling timber slat", Vector3(13.6, 0.12, 0.16), Vector3(0, 8.94, z), WOOD, 0.7)
	_build_rattan_feature()

	for index in range(4):
		var x := -4.8 + index * 3.0
		_box("Upper lounge banquette", Vector3(1.9, 0.62, 0.78), Vector3(x, MEZZANINE_FLOOR_Y + 0.37, -5.35), FOREST, 0.82, true)
		_box("Upper lounge back", Vector3(1.9, 0.82, 0.16), Vector3(x, MEZZANINE_FLOOR_Y + 0.78, -5.68), WOOD, 0.78, true)
		_box("Upper lounge table", Vector3(1.25, 0.1, 0.72), Vector3(x, MEZZANINE_FLOOR_Y + 0.78, -3.9), WOOD_LIGHT, 0.62, true)
		_cylinder("Upper table pedestal", 0.075, 0.72, Vector3(x, MEZZANINE_FLOOR_Y + 0.39, -3.9), STEEL, 0.52, true)
		_box(
			"Upper coworking laptop base %d" % index,
			Vector3(0.46, 0.035, 0.32),
			Vector3(x - 0.16, MEZZANINE_FLOOR_Y + 0.855, -3.91),
			STEEL,
			0.42
		)
		_box(
			"Upper coworking laptop screen %d" % index,
			Vector3(0.44, 0.3, 0.035),
			Vector3(x - 0.16, MEZZANINE_FLOOR_Y + 1.01, -4.04),
			Color(0.08, 0.14, 0.13),
			0.28
		)
		_cylinder(
			"Upper lounge coffee cup %d" % index,
			0.075,
			0.12,
			Vector3(x + 0.38, MEZZANINE_FLOOR_Y + 0.9, -3.88),
			Color(0.88, 0.83, 0.72),
			0.3
		)
		_box(
			"Mezzanine dining chair seat %d" % index,
			Vector3(0.78, 0.12, 0.72),
			Vector3(x, MEZZANINE_FLOOR_Y + 0.48, -3.1),
			FOREST,
			0.72,
			true
		)
		_box(
			"Mezzanine dining chair back %d" % index,
			Vector3(0.78, 0.74, 0.12),
			Vector3(x, MEZZANINE_FLOOR_Y + 0.83, -2.75),
			WOOD,
			0.75,
			true
		)
		for leg in range(4):
			var leg_x := x + (-0.29 if leg % 2 == 0 else 0.29)
			var leg_z := -3.35 if leg < 2 else -2.85
			_box(
				"Mezzanine dining chair leg %d-%d" % [index, leg],
				Vector3(0.08, 0.42, 0.08),
				Vector3(leg_x, MEZZANINE_FLOOR_Y + 0.21, leg_z),
				WOOD,
				0.78,
				true
			)
		_register_seat(Vector3(x, MEZZANINE_FLOOR_Y, -4.65), 0.0, Vector3(1.3, 0, 0))
		_register_seat(Vector3(x, MEZZANINE_FLOOR_Y, -3.1), PI, Vector3(1.3, 0, 0))

	for rail in [
		["left", Vector3(0.06, 0.76, 4.6), Vector3(-1.9, 4.62, 1.2), Vector3(0.1, 0.1, 4.6)],
		["right", Vector3(0.06, 0.76, 4.6), Vector3(6.45, 4.62, 1.2), Vector3(0.1, 0.1, 4.6)],
		["front", Vector3(4.1, 0.76, 0.06), Vector3(0.35, 4.62, 3.45), Vector3(4.1, 0.1, 0.1)],
		["front right", Vector3(1.4, 0.76, 0.06), Vector3(5.55, 4.62, 3.45), Vector3(1.4, 0.1, 0.1)],
	]:
		var rail_name: String = rail[0]
		var glass_dimensions: Vector3 = rail[1]
		var rail_position: Vector3 = rail[2]
		var top_dimensions: Vector3 = rail[3]
		_glass_panel("Atrium glass balustrade %s" % rail_name, glass_dimensions, rail_position)
		_box(
			"Atrium dark metal handrail %s" % rail_name,
			top_dimensions,
			rail_position + Vector3(0, 0.43, 0),
			Color(0.08, 0.1, 0.095),
			0.38,
			true
		)

	_box("Upper floor planter", Vector3(0.6, 0.46, 0.6), Vector3(-5.8, 4.38, -1.1), Color(0.45, 0.25, 0.16), 0.88)
	for index in range(5):
		_sphere(
			"Mezzanine planter leaf",
			Vector3(0.18, 0.5, 0.16),
			Vector3(-5.8 + sin(index * TAU / 5.0) * 0.24, 4.82, -1.1 + cos(index * TAU / 5.0) * 0.24),
			FOREST,
			0.92
		)
	_disable_shadows_since(first_new_child)


func _build_outdoor() -> void:
	var first_new_child := get_child_count()
	_box("Garden patio stone floor", Vector3(14, 0.18, 14), Vector3(0, -0.12, 12), Color(0.48, 0.48, 0.39), 0.94, true)
	_box("East garden footpath", Vector3(2.4, 0.08, 22), Vector3(8.15, -0.03, 6), Color(0.62, 0.57, 0.47), 0.9, true)
	_box("Garden road connector", Vector3(1.35, 0.08, 2.4), Vector3(10.03, -0.03, 5), Color(0.62, 0.57, 0.47), 0.9, true)
	_box("East-side public road", Vector3(5.0, 0.12, 30), Vector3(13.2, -0.04, 5), Color(0.18, 0.2, 0.19), 0.96, true)
	for index in range(11):
		_box("Road center marker %d" % index, Vector3(0.12, 0.025, 1.1), Vector3(13.2, 0.035, -8.0 + index * 2.55), Color(0.88, 0.78, 0.53), 0.84)
	_box("Garden road curb", Vector3(0.18, 0.2, 30), Vector3(10.55, 0.02, 5), Color(0.69, 0.64, 0.53), 0.86)
	for index in range(24):
		_box(
			"East facade timber screen %d" % index,
			Vector3(0.14, 3.35, 0.12),
			Vector3(7.14, 2.0, -6.1 + index * 0.44),
			WOOD_LIGHT if index % 3 == 0 else WOOD,
			0.82
		)
	for index in range(8):
		var z := 5.4 + index * 1.35
		_box("Garden entry path paver", Vector3(2.2, 0.035, 0.95), Vector3(0, 0.005, z), Color(0.7, 0.65, 0.54), 0.9)

	for table_index in range(4):
		var x := -4.3 + table_index * (8.6 / 3.0)
		var z := 10.2 if table_index % 2 == 0 else 14.5
		_box("Garden dine-in table", Vector3(1.3, 0.12, 0.9), Vector3(x, 0.92, z), WOOD_LIGHT, 0.62, true)
		_cylinder("Garden table pedestal", 0.09, 0.82, Vector3(x, 0.44, z), STEEL, 0.52, true)
		_cylinder("Garden coffee cup", 0.11, 0.16, Vector3(x + 0.3, 1.06, z), Color(0.84, 0.8, 0.7), 0.32)
		_cylinder("Patio umbrella pole", 0.045, 1.8, Vector3(x, 1.92, z), STEEL, 0.46)
		var umbrella_mesh := CylinderMesh.new()
		umbrella_mesh.top_radius = 0.08
		umbrella_mesh.bottom_radius = 1.0
		umbrella_mesh.height = 0.34
		var umbrella := MeshInstance3D.new()
		umbrella.name = "Forest green patio umbrella %d" % table_index
		umbrella.mesh = umbrella_mesh
		umbrella.position = Vector3(x, 2.82, z)
		umbrella.material_override = _material(FOREST, 0.76)
		add_child(umbrella)
		for side in [-1.0, 1.0]:
			var chair_z: float = z + float(side) * 0.78
			_box("Garden chair seat", Vector3(0.76, 0.12, 0.66), Vector3(x, 0.48, chair_z), FOREST, 0.72, true)
			_box("Garden chair back", Vector3(0.76, 0.72, 0.12), Vector3(x, 0.82, chair_z + side * 0.32), WOOD, 0.75, true)
			_register_seat(Vector3(x, 0, chair_z), PI if side > 0 else 0.0, Vector3(0, 0, side * 0.82))

	for side in [-1.0, 1.0]:
		for index in range(4):
			var z := 7.4 + index * 3.2
			_box("Garden raised planter", Vector3(1.05, 0.58, 1.05), Vector3(side * 6.05, 0.29, z), WOOD, 0.82)
			_cylinder("Garden tree trunk", 0.12, 1.5, Vector3(side * 6.05, 1.32, z), WOOD_LIGHT, 0.9, true)
			_sphere("Garden canopy", Vector3(0.9, 0.85, 0.9), Vector3(side * 6.05, 2.1, z), FOREST, 0.94)

	_box("Patio pergola post left", Vector3(0.16, 3.1, 0.16), Vector3(-5.0, 1.55, 13.0), WOOD, 0.68, true)
	_box("Patio pergola post right", Vector3(0.16, 3.1, 0.16), Vector3(5.0, 1.55, 13.0), WOOD, 0.68, true)
	_box("Patio pergola crossbeam", Vector3(10.1, 0.18, 0.2), Vector3(0, 3.05, 13.0), WOOD_LIGHT, 0.65)
	_box("Pergola weatherproof roof panel", Vector3(4.8, 0.16, 4.2), Vector3(-2.55, 3.12, 13.0), WOOD_LIGHT, 0.72)
	_box("Pergola roof fascia", Vector3(4.95, 0.18, 0.18), Vector3(-2.55, 3.0, 10.82), WOOD, 0.68)
	for index in range(7):
		_box(
			"Patio pergola slat",
			Vector3(0.16, 0.12, 4.2),
			Vector3(-4.3 + index * 1.43, 3.08, 13.0),
			WOOD,
			0.68
		)
	_box("Garden water feature basin", Vector3(1.7, 0.34, 1.7), Vector3(0, 0.17, 17.6), Color(0.31, 0.38, 0.34), 0.3)
	_cylinder("Garden water feature", 0.38, 0.32, Vector3(0, 0.51, 17.6), Color(0.31, 0.53, 0.57), 0.12)
	_disable_shadows_since(first_new_child)


func _build_stair_flight_z(label: String, start: Vector3, finish: Vector3, width: float, steps: int) -> void:
	var run := absf(start.z - finish.z)
	var rise := finish.y - start.y
	var direction := -1.0 if finish.z < start.z else 1.0
	var length := Vector2(run, rise).length()
	var angle := atan2(rise, run)
	var center := (start + finish) * 0.5
	var ramp := _box("%s support ramp" % label, Vector3(width, 0.16, length), center, WOOD_LIGHT, 0.7)
	ramp.rotation.x = angle * -direction
	_add_ramp_surface_collision(label, start, finish, width, true)
	var tread := run / float(steps)
	var riser := rise / float(steps)
	for index in range(steps):
		var step_height := riser * float(index + 1)
		var position := Vector3(
			start.x,
			start.y + step_height * 0.5,
			start.z + direction * tread * (float(index) + 0.5)
		)
		var shade: Color = [WOOD_LIGHT, Color(0.43, 0.28, 0.16), Color(0.52, 0.35, 0.21)][index % 3]
		_box("%s tread %02d" % [label, index + 1], Vector3(width, step_height, tread + 0.025), position, shade, 0.76)
	_add_stair_rails(label, start, finish, width, true)


func _build_stair_flight_x(label: String, start: Vector3, finish: Vector3, width: float, steps: int) -> void:
	var run := absf(start.x - finish.x)
	var rise := finish.y - start.y
	var direction := -1.0 if finish.x < start.x else 1.0
	var length := Vector2(run, rise).length()
	var angle := atan2(rise, run)
	var center := (start + finish) * 0.5
	var ramp := _box("%s support ramp" % label, Vector3(length, 0.16, width), center, WOOD_LIGHT, 0.7)
	ramp.rotation.z = angle * direction
	_add_ramp_surface_collision(label, start, finish, width, false)
	var tread := run / float(steps)
	var riser := rise / float(steps)
	for index in range(steps):
		var step_height := riser * float(index + 1)
		var position := Vector3(
			start.x + direction * tread * (float(index) + 0.5),
			start.y + step_height * 0.5,
			start.z
		)
		var shade: Color = [WOOD_LIGHT, Color(0.43, 0.28, 0.16), Color(0.52, 0.35, 0.21)][index % 3]
		_box("%s tread %02d" % [label, index + 1], Vector3(tread + 0.025, step_height, width), position, shade, 0.76)
	_add_stair_rails(label, start, finish, width, false)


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
	body.add_child(collision)
	add_child(body)


func _add_stair_rails(label: String, start: Vector3, finish: Vector3, width: float, along_z: bool) -> void:
	for side in [-1.0, 1.0]:
		var first_post := 0 if along_z else 1
		for index in range(first_post, 7):
			var progress := float(index) / 6.0
			var post_position := start.lerp(finish, progress)
			post_position.y += 0.58
			if along_z:
				post_position.x += side * (width * 0.5 + 0.12)
			else:
				post_position.z += side * (width * 0.5 + 0.12)
			_box("%s brass baluster" % label, Vector3(0.055, 1.08, 0.055), post_position, BRASS, 0.42, true)
		var rail_center := (start + finish) * 0.5
		rail_center.y += 1.1
		if along_z:
			rail_center.x += side * (width * 0.5 + 0.12)
			var rail := _box("%s timber handrail" % label, Vector3(0.12, 0.12, start.distance_to(finish)), rail_center, WOOD, 0.58, true)
			rail.rotation.x = atan2(finish.y - start.y, absf(finish.z - start.z)) * (1.0 if finish.z < start.z else -1.0)
		else:
			rail_center.z += side * (width * 0.5 + 0.12)
			var rail := _box("%s timber handrail" % label, Vector3(start.distance_to(finish), 0.12, 0.12), rail_center, WOOD, 0.58, true)
			rail.rotation.z = atan2(finish.y - start.y, finish.x - start.x)


func _build_rattan_feature() -> void:
	var rattan_material := _material(Color(0.58, 0.41, 0.25), 0.82)
	for index in range(4):
		var hoop := MeshInstance3D.new()
		hoop.name = "Woven atrium pendant hoop %d" % index
		var torus := TorusMesh.new()
		torus.inner_radius = 0.025
		torus.outer_radius = 0.72
		torus.rings = 24
		torus.ring_segments = 8
		hoop.mesh = torus
		hoop.material_override = rattan_material
		hoop.position = Vector3(3.9, 7.35, -0.7)
		hoop.scale = Vector3(1.8, 0.78, 1.0)
		hoop.rotation_degrees = Vector3(index * 17.0, index * 43.0, index * 13.0)
		add_child(hoop)


func _register_seat(position: Vector3, facing_yaw: float, stand_offset: Vector3) -> void:
	_seat_spots.append({
		"position": position,
		"facing_yaw": facing_yaw,
		"stand_position": position + stand_offset,
		"occupant": 0,
	})


func find_player_seat(position: Vector3, max_distance: float = 1.5) -> Dictionary:
	var nearest: Dictionary = {}
	var nearest_distance := max_distance
	for index in range(_seat_spots.size()):
		var spot: Dictionary = _seat_spots[index]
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
	var available := -1
	var nearest_distance := INF
	for index in range(_seat_spots.size()):
		var spot: Dictionary = _seat_spots[index]
		if int(spot["occupant"]) != 0:
			continue
		var seat_position: Vector3 = spot["position"]
		if absf(customer.global_position.y - seat_position.y) > 4.5:
			continue
		var distance := customer.global_position.distance_to(seat_position)
		if distance < nearest_distance:
			nearest_distance = distance
			available = index
	if available < 0:
		return {}
	_seat_spots[available]["occupant"] = customer.get_instance_id()
	var result := _seat_spots[available].duplicate()
	result["index"] = available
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


func _disable_shadows_since(first_child_index: int) -> void:
	var children := get_children()
	for index in range(first_child_index, children.size()):
		var geometry := children[index] as GeometryInstance3D
		if is_instance_valid(geometry):
			geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_decor() -> void:
	_build_wall_finishes()

	for index in range(3):
		var x := -2.15 + index * 2.15
		_box(
			"Backbar digital menu frame %d" % index,
			Vector3(1.95, 0.92, 0.1),
			Vector3(x, 3.12, -6.75),
			Color(0.025, 0.035, 0.03),
			0.34
		)
		var display := _box(
			"Backbar digital menu display %d" % index,
			Vector3(1.78, 0.75, 0.025),
			Vector3(x, 3.12, -6.685),
			Color(0.08, 0.2, 0.14),
			0.28
		)
		var display_material := display.material_override as StandardMaterial3D
		display_material.emission_enabled = true
		display_material.emission = Color(0.12, 0.38, 0.22)
		display_material.emission_energy_multiplier = 0.65
		var display_text := Label3D.new()
		display_text.name = "Backbar menu text %d" % index
		display_text.position = Vector3(x, 3.12, -6.66)
		display_text.font_size = 16
		display_text.pixel_size = 0.005
		display_text.modulate = Color(0.88, 0.9, 0.72)
		display_text.outline_size = 3
		display_text.text = [
			"ESPRESSO\nSINGLE  22K\nDOUBLE  27K",
			"LATTE\nHOT  32K\nICED  35K",
			"MANUAL BREW\nV60  30K\nCOLD BREW  34K",
		][index]
		display_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		display_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(display_text)

	for shelf_side in [-1.0, 1.0]:
		for shelf_level in range(2):
			var shelf_x: float = shelf_side * (4.75 if shelf_level == 0 else 5.65)
			var shelf_y: float = 2.18 + shelf_level * 0.62
			_box(
				"Backbar floating shelf %s %d" % [shelf_side, shelf_level],
				Vector3(1.25, 0.09, 0.42),
				Vector3(shelf_x, shelf_y, -6.62),
				WOOD_LIGHT,
				0.68
			)
			for item_index in range(3):
				var item_x: float = shelf_x - 0.42 + item_index * 0.42
				var item_color: Color = (
					[Color(0.35, 0.18, 0.1), Color(0.73, 0.57, 0.32), Color(0.78, 0.74, 0.62)][item_index]
				)
				_box(
					"Backbar coffee jar %s %d-%d" % [shelf_side, shelf_level, item_index],
					Vector3(0.24, 0.34, 0.25),
					Vector3(item_x, shelf_y + 0.21, -6.62),
					item_color,
					0.56
				)

	for index in range(3):
		_box("Pendant cord", Vector3(0.025, 0.58, 0.025), Vector3(-3.1 + index * 3.1, 3.96, 0.4), BRASS, 0.48)
		_sphere("Pendant shade", Vector3(0.42, 0.2, 0.42), Vector3(-3.1 + index * 3.1, 3.62, 0.4), BRASS, 0.32)
		var light := OmniLight3D.new()
		light.name = "Warm pendant light"
		light.position = Vector3(-3.1 + index * 3.1, 3.35, 0.4)
		light.light_color = Color(1.0, 0.75, 0.46)
		light.light_energy = 0.85
		light.omni_range = 6.0
		light.shadow_enabled = false
		add_child(light)


func _build_wall_finishes() -> void:
	_box(
		"West wall oak wainscoting",
		Vector3(0.09, 1.28, 12.6),
		Vector3(-6.77, 0.72, -0.5),
		Color(0.31, 0.23, 0.16),
		0.78
	)
	_box(
		"West wall wainscot cap",
		Vector3(0.13, 0.09, 12.72),
		Vector3(-6.75, 1.39, -0.5),
		WOOD_LIGHT,
		0.66
	)
	_box(
		"West wall baseboard",
		Vector3(0.12, 0.14, 12.72),
		Vector3(-6.75, 0.08, -0.5),
		WOOD,
		0.72
	)
	for index in range(14):
		var z := -6.35 + index * 0.9
		_box(
			"West wall panel stile %02d" % index,
			Vector3(0.04, 1.06, 0.035),
			Vector3(-6.69, 0.73, z),
			WOOD_LIGHT if index % 3 == 0 else Color(0.4, 0.29, 0.2),
			0.76
		)
	for index in range(4):
		_build_west_wall_art(index, -4.85 + index * 3.0, 2.48)
	for index in range(2):
		_build_west_wall_art(index + 4, -4.35 + index * 2.2, 6.55)
	_build_mezzanine_brick_feature()


func _build_west_wall_art(index: int, wall_z: float, wall_y: float) -> void:
	var art_colors: Array[Color] = [
		Color(0.21, 0.29, 0.23),
		Color(0.68, 0.48, 0.29),
		Color(0.37, 0.23, 0.17),
		Color(0.75, 0.68, 0.52),
	]
	_box(
		"Coffee wall art frame %d" % index,
		Vector3(0.09, 1.08, 0.82),
		Vector3(-6.76, wall_y, wall_z),
		WOOD,
		0.58
	)
	_box(
		"Coffee wall art print %d" % index,
		Vector3(0.025, 0.88, 0.62),
		Vector3(-6.70, wall_y, wall_z),
		art_colors[index % art_colors.size()],
		0.9
	)
	_box(
		"Coffee poster cup %d" % index,
		Vector3(0.035, 0.18, 0.22),
		Vector3(-6.675, wall_y - 0.11, wall_z),
		Color(0.88, 0.82, 0.68),
		0.44
	)
	_box(
		"Coffee poster cup band %d" % index,
		Vector3(0.04, 0.035, 0.24),
		Vector3(-6.67, wall_y - 0.12, wall_z),
		BRASS,
		0.48
	)
	for steam_index in range(2):
		_box(
			"Coffee poster steam %d-%d" % [index, steam_index],
			Vector3(0.025, 0.15, 0.025),
			Vector3(-6.675, wall_y + 0.12, wall_z - 0.045 + steam_index * 0.09),
			Color(0.94, 0.87, 0.72),
			0.72
		)


func _build_mezzanine_brick_feature() -> void:
	_box(
		"Mezzanine brick mortar bed",
		Vector3(4.0, 3.72, 0.035),
		Vector3(4.65, 6.25, -6.82),
		Color(0.42, 0.31, 0.25),
		0.96
	)
	var brick_material := StandardMaterial3D.new()
	brick_material.vertex_color_use_as_albedo = true
	brick_material.roughness = 0.92
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(brick_material)
	var brick_colors: Array[Color] = [
		Color(0.47, 0.25, 0.18),
		Color(0.55, 0.30, 0.21),
		Color(0.61, 0.35, 0.25),
		Color(0.42, 0.23, 0.18),
		Color(0.65, 0.39, 0.28),
	]
	for row in range(12):
		var row_y := 4.46 + row * 0.29
		var row_offset := 0.0 if row % 2 == 0 else 0.26
		for column in range(7):
			var left := 2.72 + column * 0.55 + row_offset
			var right := minf(left + 0.49, 6.62)
			var bottom := row_y
			var top := row_y + 0.245
			surface.set_color(brick_colors[(row * 3 + column) % brick_colors.size()])
			surface.add_vertex(Vector3(left, bottom, -6.78))
			surface.add_vertex(Vector3(right, bottom, -6.78))
			surface.add_vertex(Vector3(right, top, -6.78))
			surface.add_vertex(Vector3(left, bottom, -6.78))
			surface.add_vertex(Vector3(right, top, -6.78))
			surface.add_vertex(Vector3(left, top, -6.78))
	surface.generate_normals()
	var bricks := MeshInstance3D.new()
	bricks.name = "Mezzanine exposed brick accent"
	bricks.mesh = surface.commit()
	bricks.material_override = brick_material
	bricks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bricks)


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


func _glass_panel(label: String, dimensions: Vector3, position: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.65, 0.7, 0.22)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.12
	material.metallic = 0.08
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	add_child(instance)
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
