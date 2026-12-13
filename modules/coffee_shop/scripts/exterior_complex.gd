extends RefCounted
class_name ExteriorComplexBuilder

const WOOD := Color(0.24, 0.15, 0.095)
const WOOD_OAK := Color(0.56, 0.38, 0.22)
const WOOD_LIGHT := Color(0.48, 0.31, 0.18)
const FOREST := Color(0.08, 0.25, 0.17)
const EMERALD := Color(0.157, 0.447, 0.31)
const IRON_BLACK := Color(0.09, 0.10, 0.10)
const DARK_STONE := Color(0.19, 0.21, 0.20)
const PAVER_A := Color(0.52, 0.50, 0.45)
const PAVER_B := Color(0.44, 0.42, 0.38)
const GRASS := Color(0.20, 0.42, 0.20)
const ASPHALT := Color(0.18, 0.19, 0.20)
const CONCRETE := Color(0.66, 0.65, 0.61)
const WALL_CREAM := Color(0.84, 0.80, 0.72)
const BRICK := Color(0.54, 0.30, 0.21)
const STEEL := Color(0.44, 0.47, 0.48)
const GOLD := Color(0.83, 0.69, 0.22)

const LAYER_WALL := 1 | 4
const LAYER_CEILING := 1 | 8
const LAYER_FURNITURE := 16


static func build_phase2_academy_and_self_service(env: Node3D, manager_lift: bool = false) -> void:
	# 1. Room shell: 1-story indoor wing X in [-19.0, -7.0], Z in [-7.0, +5.0], ceiling Y = 4.2m (NO 2nd floor!)
	env.call("_box_layered", "Academy polished floor", Vector3(12.0, 0.18, 12.0), Vector3(-13.0, -0.063 if manager_lift else -0.09, -1.0), Color(0.55, 0.54, 0.50), 0.72, true, LAYER_WALL)
	if manager_lift:
		for slab: Array in [[-19.1, -9.13, -7.1, 5.1], [-9.13, -6.92, -7.1, -4.17], [-9.13, -6.92, -2.00, 5.1]]:
			var x: float = (slab[0] + slab[1]) * 0.5
			var z: float = (slab[2] + slab[3]) * 0.5
			var width: float = slab[1] - slab[0]
			var length: float = slab[3] - slab[2]
			env.call("_box_layered", "Academy ceiling beside lift", Vector3(width, 0.20, length), Vector3(x, 4.30, z), DARK_STONE, 0.84, true, LAYER_CEILING)
			env.call("_box_layered", "Academy roof beside lift", Vector3(width, 0.16, length), Vector3(x, 4.48, z), DARK_STONE, 0.82, false, 0)
	else:
		env.call("_box_layered", "Academy ceiling slab", Vector3(12.2, 0.20, 12.2), Vector3(-13.0, 4.30, -1.0), Color(0.24, 0.26, 0.25), 0.85, true, LAYER_CEILING)
		env.call("_box_layered", "Academy exterior roof cap", Vector3(12.4, 0.16, 12.4), Vector3(-13.0, 4.48, -1.0), DARK_STONE, 0.82, false, LAYER_CEILING)

	# Industrial ceiling beams & warm pendant lamps at Y = 2.95m
	for beam_idx in range(4):
		var bx := -17.2 + beam_idx * 2.8
		env.call("_box_layered", "Academy ceiling beam %d" % beam_idx, Vector3(0.18, 0.22, 11.6), Vector3(bx, 4.08, -1.0), IRON_BLACK, 0.55, false, LAYER_CEILING)
	for lamp_idx in range(3):
		var lx := -16.2 + lamp_idx * 3.1
		env.call("_box_layered", "Academy pendant cord %d" % lamp_idx, Vector3(0.025, 1.15, 0.025), Vector3(lx, 3.62, -2.2), IRON_BLACK, 0.5, false, 0)
		var shade: MeshInstance3D = env.call("_sphere", "Academy pendant shade %d" % lamp_idx, Vector3(0.38, 0.18, 0.38), Vector3(lx, 3.0, -2.2), GOLD, 0.35)
		var shade_mat := shade.material_override as StandardMaterial3D
		shade_mat.emission_enabled = true
		shade_mat.emission = Color(1.0, 0.76, 0.42)
		shade_mat.emission_energy_multiplier = 0.45

	# North & West solid walls (height 4.2m, butt-jointed cleanly without overlap!)
	env.call("_box_layered", "Academy north wall", Vector3(12.0, 4.2, 0.24), Vector3(-13.0, 2.1, -6.88), WALL_CREAM, 0.88, true, LAYER_WALL)
	env.call("_box_layered", "Academy north brick accent", Vector3(11.5, 1.8, 0.04), Vector3(-13.0, 3.25, -6.74), BRICK, 0.9, false, 0)
	env.call("_box_layered", "Academy west wall", Vector3(0.24, 4.2, 11.52), Vector3(-18.88, 2.1, -1.0), WALL_CREAM, 0.88, true, LAYER_WALL)

	# South floor-to-ceiling glass facade (Z = +4.88) with wide sliding glass door to Outdoor Patio at X in [-14.5, -11.5]
	env.call("_box_layered", "Academy south header beam", Vector3(12.0, 1.1, 0.24), Vector3(-13.0, 3.65, 4.88), IRON_BLACK, 0.48, true, LAYER_WALL)
	env.call("_glass_panel", "Academy south glass west", Vector3(4.2, 3.1, 0.06), Vector3(-16.65, 1.55, 4.88))
	env.call("_glass_panel", "Academy south glass east", Vector3(4.2, 3.1, 0.06), Vector3(-9.35, 1.55, 4.88))
	# Sliding glass door frames (open 2.6m center doorway X in [-14.3, -11.7] equipped with 2-way automatic sliding glass leaves)
	for frame_x in [-14.45, -11.55]:
		env.call("_box_layered", "Academy patio door frame", Vector3(0.12, 3.1, 0.14), Vector3(frame_x, 1.55, 4.88), IRON_BLACK, 0.42, true, LAYER_WALL)

	# Sliding glass door assembly on shared wall with Main Hall (X = -7.0, opening Z in [0.2, 3.8], height 2.9m)
	env.call("_box_layered", "Shared portal black frame top", Vector3(0.28, 0.12, 3.76), Vector3(-6.88, 2.94, 2.0), IRON_BLACK, 0.38, false, 0)
	for post_z in [0.16, 3.84]:
		env.call("_box_layered", "Shared portal black jamb", Vector3(0.28, 2.9, 0.10), Vector3(-6.88, 1.45, post_z), IRON_BLACK, 0.38, false, 0)

	# Wall signage "COFFEE ACADEMY"
	var academy_sign := Label3D.new()
	academy_sign.name = "CoffeeAcademyWallTitle"
	academy_sign.text = "GALERI KOPI" if manager_lift else "COFFEE ACADEMY"
	academy_sign.position = Vector3(-13.0, 3.55, -6.70)
	academy_sign.font_size = 46
	academy_sign.pixel_size = 0.006
	academy_sign.modulate = Color(0.16, 0.13, 0.10)
	academy_sign.outline_size = 3
	academy_sign.outline_modulate = Color(0.92, 0.86, 0.72)
	env.add_child(academy_sign)
	if manager_lift:
		for z: float in [-5.15, -1.65, 2.62]:
			_add_garden_bench(env, "Bangku galeri", Vector3(-17.22,0,z), PI / 2)
		return

	# 2. Zona Coffee Academy (Barista Training Counter + Rear Espresso Workbench + Educational Boards)
	# Rear Barista Espresso Workbench (Z = -5.95, X in [-17.4, -8.8]) with 3 Commercial Espresso Machines & Grinders
	env.call("_box_layered", "Academy rear workbench base", Vector3(8.4, 0.96, 0.92), Vector3(-13.1, 0.48, -5.95), WOOD_OAK, 0.65, true, LAYER_FURNITURE)
	env.call("_box_layered", "Academy rear marble top", Vector3(8.56, 0.10, 1.02), Vector3(-13.1, 1.01, -5.95), DARK_STONE, 0.28, false, 0)

	for unit_idx in range(3):
		var ux := -16.0 + unit_idx * 2.85
		# Commercial Dual-Group Espresso Machine
		env.call("_box_layered", "Academy espresso machine %d" % unit_idx, Vector3(1.18, 0.66, 0.56), Vector3(ux, 1.39, -5.98), STEEL, 0.22, false, 0)
		env.call("_box_layered", "Academy espresso head %d" % unit_idx, Vector3(0.72, 0.18, 0.18), Vector3(ux, 1.36, -5.65), IRON_BLACK, 0.28, false, 0)
		env.call("_box_layered", "Academy espresso tray %d" % unit_idx, Vector3(0.96, 0.06, 0.28), Vector3(ux, 1.09, -5.62), STEEL, 0.30, false, 0)
		# Burr Coffee Grinder + Hopper
		env.call("_box_layered", "Academy coffee grinder %d" % unit_idx, Vector3(0.32, 0.48, 0.32), Vector3(ux + 0.84, 1.30, -5.95), IRON_BLACK, 0.32, false, 0)
		env.call("_cylinder", "Academy bean hopper %d" % unit_idx, 0.13, 0.26, Vector3(ux + 0.84, 1.66, -5.95), Color(0.55, 0.43, 0.28), 0.22, false)
		# Digital Scale
		env.call("_box_layered", "Academy digital scale %d" % unit_idx, Vector3(0.24, 0.045, 0.24), Vector3(ux - 0.82, 1.08, -5.85), IRON_BLACK, 0.26, false, 0)

	# Educational Boards on North Wall (Coffee Flavor Wheel + Brew Ratio Guide) & Floating Bean Display Shelves
	_textured_board(env, "Academy Coffee Flavor Wheel", Vector3(1.55, 1.55, 0.06), Vector3(-14.1, 2.35, -6.72), "res://modules/coffee_shop/assets/textures/flavor_wheel.png", 0.35)
	_textured_board(env, "Academy Brew Ratio Guide", Vector3(1.85, 1.38, 0.06), Vector3(-11.9, 2.35, -6.72), "res://modules/coffee_shop/assets/textures/brew_guide.png", 0.45)

	for side_s in [-1.0, 1.0]:
		var sx: float = -13.0 + side_s * 3.85
		for lvl in range(2):
			var sy := 1.95 + lvl * 0.62
			env.call("_box_layered", "Academy bean shelf", Vector3(1.65, 0.08, 0.36), Vector3(sx, sy, -6.66), WOOD_OAK, 0.66, false, 0)
			for bag in range(3):
				var bag_col: Color = [Color(0.68, 0.49, 0.28), FOREST, Color(0.38, 0.22, 0.14)][bag]
				env.call("_box_layered", "Academy roast bag", Vector3(0.26, 0.36, 0.20), Vector3(sx - 0.48 + bag * 0.48, sy + 0.22, -6.64), bag_col, 0.62, false, 0)

	# Front Long Oak-and-Marble Training & Cupping Island Table (Z = -3.45, X in [-16.6, -9.6])
	env.call("_box_layered", "Academy cupping counter base", Vector3(6.8, 0.96, 1.05), Vector3(-13.1, 0.48, -3.45), WOOD_OAK, 0.64, true, LAYER_FURNITURE)
	env.call("_box_layered", "Academy cupping marble top", Vector3(7.0, 0.11, 1.18), Vector3(-13.1, 1.01, -3.45), DARK_STONE, 0.26, false, 0)
	# 6 Cupping Bowls + Kettles + Digital Scales on Cupping Island
	for bowl_idx in range(6):
		var cx := -15.4 + bowl_idx * 0.46
		env.call("_cylinder", "Academy cupping bowl %d" % bowl_idx, 0.09, 0.10, Vector3(cx, 1.11, -3.35), Color(0.94, 0.93, 0.90), 0.25, false)
	for scale_idx in range(2):
		var scx := -11.6 + scale_idx * 0.95
		env.call("_box_layered", "Academy pour scale %d" % scale_idx, Vector3(0.26, 0.05, 0.26), Vector3(scx, 1.09, -3.42), IRON_BLACK, 0.25, false, 0)
		env.call("_cylinder", "Academy gooseneck kettle %d" % scale_idx, 0.11, 0.24, Vector3(scx + 0.34, 1.18, -3.42), IRON_BLACK, 0.22, false)

	# 3. Zona Self-Service Coffee Bar (Island Counter at X in [-16.4, -10.2], Z = +1.55)
	env.call("_box_layered", "Self-Service island base", Vector3(6.0, 0.96, 1.12), Vector3(-13.3, 0.48, 1.55), WOOD_OAK, 0.64, true, LAYER_FURNITURE)
	env.call("_box_layered", "Self-Service stone top", Vector3(6.2, 0.11, 1.24), Vector3(-13.3, 1.01, 1.55), DARK_STONE, 0.28, false, 0)
	# Overhead suspended "SELF-SERVICE BAR" sign
	env.call("_box_layered", "Self-Service sign rod L", Vector3(0.04, 1.35, 0.04), Vector3(-14.7, 3.45, 1.55), IRON_BLACK, 0.4, false, 0)
	env.call("_box_layered", "Self-Service sign rod R", Vector3(0.04, 1.35, 0.04), Vector3(-11.9, 3.45, 1.55), IRON_BLACK, 0.4, false, 0)
	var ss_board: MeshInstance3D = env.call("_box_layered", "Self-Service header board", Vector3(3.3, 0.46, 0.10), Vector3(-13.3, 2.68, 1.55), Color(0.08, 0.15, 0.12), 0.35, false, 0)
	var ss_mat := ss_board.material_override as StandardMaterial3D
	ss_mat.emission_enabled = true
	ss_mat.emission = Color(0.06, 0.18, 0.12)
	ss_mat.emission_energy_multiplier = 0.4
	for side_dir in [-1.0, 1.0]:
		var ss_lbl := Label3D.new()
		ss_lbl.text = "SELF-SERVICE BAR"
		ss_lbl.position = Vector3(-13.3, 2.68, 1.55 + side_dir * 0.062)
		if side_dir < 0.0:
			ss_lbl.rotation.y = PI
		ss_lbl.font_size = 28
		ss_lbl.pixel_size = 0.0045
		ss_lbl.modulate = Color(0.96, 0.90, 0.72)
		ss_lbl.outline_size = 4
		env.add_child(ss_lbl)

	# Automatic Bean-to-Cup Dispensers (2 units)
	for disp_idx in range(2):
		var dx := -15.3 + disp_idx * 1.15
		env.call("_box_layered", "Bean-to-cup dispenser %d" % disp_idx, Vector3(0.68, 0.76, 0.56), Vector3(dx, 1.44, 1.55), IRON_BLACK, 0.26, false, 0)
		var disp_screen: MeshInstance3D = env.call("_box_layered", "Dispenser touch display %d" % disp_idx, Vector3(0.36, 0.24, 0.03), Vector3(dx, 1.56, 1.25), EMERALD, 0.18, false, 0)
		(disp_screen.material_override as StandardMaterial3D).emission_enabled = true
		(disp_screen.material_override as StandardMaterial3D).emission = Color(0.2, 0.7, 0.45)

	# Flavored Syrup Rack (5 bottles) + Milk Steamer Station + Digital Guide Screen + Cup & Lid Towers
	for syr_idx in range(5):
		var syr_col: Color = [Color(0.58, 0.31, 0.12), Color(0.75, 0.52, 0.18), Color(0.42, 0.18, 0.12), Color(0.28, 0.45, 0.24), Color(0.66, 0.36, 0.20)][syr_idx]
		env.call("_cylinder", "Self-Service syrup %d" % syr_idx, 0.065, 0.36, Vector3(-13.15 + syr_idx * 0.21, 1.24, 1.62), syr_col, 0.24, false)
	env.call("_box_layered", "Self-Service milk steamer", Vector3(0.52, 0.54, 0.46), Vector3(-11.75, 1.33, 1.55), STEEL, 0.22, false, 0)
	var guide_tablet: MeshInstance3D = env.call("_box_layered", "Self-Service digital guide", Vector3(0.54, 0.36, 0.05), Vector3(-11.0, 1.32, 1.35), Color(0.08, 0.24, 0.18), 0.20, false, 0)
	guide_tablet.rotation.x = -0.25
	(guide_tablet.material_override as StandardMaterial3D).emission_enabled = true
	(guide_tablet.material_override as StandardMaterial3D).emission = Color(0.16, 0.56, 0.36)
	for tower_idx in range(2):
		env.call("_cylinder", "Self-Service cup organizer %d" % tower_idx, 0.11, 0.44, Vector3(-10.55 + tower_idx * 0.26, 1.28, 1.62), Color(0.90, 0.87, 0.80), 0.38, false)

	# 2 Small Tasting Tables & Chairs inside Academy Room (with SeatMarkers!)
	for t_idx in range(2):
		var tx := -17.6
		var tz := -0.4 + t_idx * 2.5
		var tbl_body := _add_table(env, "Academy tasting table %d" % t_idx, Vector3(tx, 0.0, tz), Vector3(0.95, 0.09, 0.78))
		var chair_z := tz - 0.68
		var chair_bodies := _add_chair(env, "Academy tasting chair %d" % t_idx, Vector3(tx, 0.0, chair_z), 0.0)
		chair_bodies.append(tbl_body)
		env.call("_register_seat_marker", Vector3(tx, 0.0, chair_z), 0.0, Vector3(0.78, 0.0, 0.0), Vector3(0.0, 0.045, 0.055), chair_bodies, "academy", "dining_chair")


static func build_phase3_patio_and_garden(env: Node3D) -> void:
	# 1. Outdoor Patio Stone Paver Floor: X in [-19.0, +7.0], Z in [+5.0, +12.5]
	# Note: keep node name "Garden patio stone floor" with size.z >= 14.0 or dedicated slab so test_hud_layout passes!
	# Let's place "Garden patio stone floor" spanning Z in [5.0, 19.5] under the patio & garden base, with lush grass overlay on Z in [12.5, 19.5]!
	env.call("_box_layered", "Garden patio stone floor", Vector3(26.0, 0.18, 14.5), Vector3(-6.0, -0.09, 12.25), PAVER_A, 0.90, true, LAYER_WALL)

	# Checkerboard stone paver tiles across Patio (Z in [5.2, 12.2])
	for row in range(6):
		for col in range(11):
			var px := -17.5 + col * 2.3
			var pz := 5.75 + row * 1.15
			var col_tone := PAVER_B if (row + col) % 2 == 0 else Color(0.58, 0.55, 0.49)
			env.call("_box_layered", "Patio stone paver %d_%d" % [row, col], Vector3(2.12, 0.016, 1.02), Vector3(px, 0.008, pz), col_tone, 0.88, false, 0)

	# Wooden Pergola Structure spanning Patio (X in [-18.2, +6.4], Z in [5.1, 12.2], Y = 3.35m)
	for post_x in [-18.0, -12.0, -6.0, 0.0, 6.2]:
		env.call("_box_layered", "Patio pergola post", Vector3(0.20, 3.35, 0.20), Vector3(post_x, 1.675, 12.15), WOOD, 0.72, true, LAYER_WALL)
	env.call("_box_layered", "Patio pergola front beam", Vector3(24.6, 0.22, 0.22), Vector3(-5.9, 3.35, 12.15), WOOD_OAK, 0.68, false, LAYER_CEILING)
	env.call("_box_layered", "Patio pergola wall ledger", Vector3(24.6, 0.20, 0.18), Vector3(-5.9, 3.42, 5.10), WOOD_OAK, 0.68, false, LAYER_CEILING)
	for rafter_idx in range(13):
		var rx := -17.9 + rafter_idx * 2.0
		env.call("_box_layered", "Patio pergola rafter %d" % rafter_idx, Vector3(0.14, 0.16, 7.2), Vector3(rx, 3.48, 8.6), WOOD_LIGHT, 0.70, false, LAYER_CEILING)

	# Warm Hanging String Lights under Pergola
	for strand_z in [6.8, 9.2, 11.4]:
		env.call("_box_layered", "Pergola light wire", Vector3(23.8, 0.02, 0.02), Vector3(-5.9, 3.24, strand_z), IRON_BLACK, 0.5, false, 0)
		for bulb_idx in range(9):
			var bx := -16.6 + bulb_idx * 2.65
			var bulb: MeshInstance3D = env.call("_sphere", "Pergola string bulb", Vector3(0.08, 0.10, 0.08), Vector3(bx, 3.16, strand_z), Color(1.0, 0.86, 0.55), 0.18)
			var bmat := bulb.material_override as StandardMaterial3D
			bmat.emission_enabled = true
			bmat.emission = Color(1.0, 0.78, 0.42)
			bmat.emission_energy_multiplier = 1.6
	for light_x in [-13.0, -4.5, 3.5]:
		var patio_light := OmniLight3D.new()
		patio_light.name = "PatioPergolaWarmLight"
		patio_light.position = Vector3(light_x, 3.0, 8.8)
		patio_light.light_color = Color(1.0, 0.79, 0.48)
		patio_light.light_energy = 0.72
		patio_light.omni_range = 8.5
		patio_light.shadow_enabled = false
		env.add_child(patio_light)

	# 5 Outdoor Table-and-Chair Sets with Matte Black Frames & Dark Forest Green Umbrellas
	var patio_tables := [
		Vector3(-15.5, 0.0, 8.2),
		Vector3(-10.2, 0.0, 9.6),
		Vector3(-4.6, 0.0, 8.2),
		Vector3(1.6, 0.0, 9.6),
		Vector3(4.8, 0.0, 7.8),
	]
	for t_idx in range(patio_tables.size()):
		var tpos: Vector3 = patio_tables[t_idx]
		var tbl_body := _add_table(env, "Patio dine-in table %d" % t_idx, tpos, Vector3(1.24, 0.10, 0.90))
		env.call("_cylinder", "Patio umbrella pole %d" % t_idx, 0.045, 2.35, tpos + Vector3(0, 1.65, 0), IRON_BLACK, 0.42, false)
		var umbrella_mesh := CylinderMesh.new()
		umbrella_mesh.top_radius = 0.08
		umbrella_mesh.bottom_radius = 1.38
		umbrella_mesh.height = 0.42
		var umbrella := MeshInstance3D.new()
		umbrella.name = "Forest green patio umbrella %d" % t_idx
		umbrella.mesh = umbrella_mesh
		umbrella.position = tpos + Vector3(0, 2.86, 0)
		var umat := StandardMaterial3D.new()
		umat.albedo_color = FOREST
		umat.roughness = 0.78
		umbrella.material_override = umat
		env.add_child(umbrella)
		for side in [-1.0, 1.0]:
			var cz: float = tpos.z + side * 0.76
			var yaw := 0.0 if side < 0.0 else PI
			var cbodies := _add_chair(env, "Patio black chair %d_%s" % [t_idx, "N" if side < 0 else "S"], Vector3(tpos.x, 0.0, cz), yaw)
			cbodies.append(tbl_body)
			env.call("_register_seat_marker", Vector3(tpos.x, 0.0, cz), yaw, Vector3(0.0, 0.0, side * 0.80), Vector3(0.0, 0.045, 0.055), cbodies, "patio", "dining_chair")

	# Low Wooden Patio Divider Planters between Patio & Garden (with wide open walkways at X = -13.0, -2.0, +3.0)
	for planter_x in [-16.6, -7.5, 0.8, 5.6]:
		env.call("_box_layered", "Patio divider planter", Vector3(2.2, 0.54, 0.56), Vector3(planter_x, 0.27, 12.15), WOOD_OAK, 0.76, true, LAYER_FURNITURE)
		for bush in range(3):
			env.call("_sphere", "Patio planter foliage", Vector3(0.36, 0.42, 0.32), Vector3(planter_x - 0.65 + bush * 0.65, 0.68, 12.15), Color(0.16, 0.46, 0.22), 0.90)

	# 2. Garden Zone (Taman Hijau): X in [-19.0, +7.0], Z in [+12.5, +19.5]
	env.call("_box_layered", "Lush green garden lawn", Vector3(26.0, 0.03, 7.0), Vector3(-6.0, 0.015, 16.0), GRASS, 0.95, false, 0)

	# Curved Stepping-Stone Pathway winding from Patio entrances across Garden
	var stepping_stones := [
		Vector3(-13.0, 0.035, 13.0), Vector3(-12.2, 0.035, 14.1), Vector3(-10.8, 0.035, 15.1),
		Vector3(-9.1, 0.035, 15.8), Vector3(-7.2, 0.035, 16.1), Vector3(-5.2, 0.035, 16.0),
		Vector3(-3.3, 0.035, 15.4), Vector3(-2.2, 0.035, 14.2), Vector3(-2.0, 0.035, 13.0),
		Vector3(-1.4, 0.035, 16.5), Vector3(0.4, 0.035, 17.0), Vector3(2.2, 0.035, 16.2),
		Vector3(3.0, 0.035, 14.6), Vector3(3.1, 0.035, 13.1),
	]
	for st_idx in range(stepping_stones.size()):
		env.call("_cylinder", "Garden stepping stone %d" % st_idx, 0.58, 0.045, stepping_stones[st_idx], Color(0.64, 0.61, 0.54), 0.88, false)

	# Minimalist Stone Water Fountain at (-4.8, 0.0, 17.6)
	env.call("_box_layered", "Garden fountain stone basin", Vector3(2.3, 0.38, 1.9), Vector3(-4.8, 0.19, 17.6), Color(0.32, 0.35, 0.34), 0.38, true, LAYER_FURNITURE)
	var water_pool: MeshInstance3D = env.call("_box_layered", "Garden fountain water surface", Vector3(1.96, 0.06, 1.56), Vector3(-4.8, 0.36, 17.6), Color(0.24, 0.58, 0.66), 0.10, false, 0)
	(water_pool.material_override as StandardMaterial3D).emission_enabled = true
	(water_pool.material_override as StandardMaterial3D).emission = Color(0.14, 0.42, 0.48)
	(water_pool.material_override as StandardMaterial3D).emission_energy_multiplier = 0.35
	env.call("_box_layered", "Garden fountain monolith pillar", Vector3(0.64, 1.35, 0.38), Vector3(-4.8, 0.72, 18.05), Color(0.44, 0.46, 0.45), 0.52, true, LAYER_FURNITURE)
	var cascade: MeshInstance3D = env.call("_box_layered", "Garden fountain water cascade", Vector3(0.34, 0.85, 0.08), Vector3(-4.8, 0.76, 17.81), Color(0.72, 0.92, 0.98), 0.08, false, 0)
	(cascade.material_override as StandardMaterial3D).emission_enabled = true
	(cascade.material_override as StandardMaterial3D).emission = Color(0.55, 0.85, 0.95)
	(cascade.material_override as StandardMaterial3D).emission_energy_multiplier = 0.55

	# 4 Wood-and-Iron Garden Benches (each registered with valid SeatMarkers!)
	var benches := [
		[Vector3(-10.8, 0.0, 17.4), PI],
		[Vector3(-7.4, 0.0, 14.3), 0.0],
		[Vector3(-0.6, 0.0, 18.2), PI],
		[Vector3(4.6, 0.0, 16.0), -PI * 0.5],
	]
	for b_idx in range(benches.size()):
		var bpos: Vector3 = benches[b_idx][0]
		var byaw: float = benches[b_idx][1]
		var bench_bodies := _add_garden_bench(env, "Garden park bench %d" % b_idx, bpos, byaw)
		var forward := Vector3(0, 0, 1).rotated(Vector3.UP, byaw)
		var right_vec := Vector3(1, 0, 0).rotated(Vector3.UP, byaw)
		for slot in [-0.42, 0.42]:
			var seat_pos: Vector3 = bpos + right_vec * slot
			env.call("_register_seat_marker", seat_pos, byaw, forward * 0.82, Vector3(0.0, 0.045, 0.055), bench_bodies, "garden", "garden_bench")

	# Bollard Garden Lights & Shade Trees (preserving "Garden tree trunk collision" for test_hud_layout!)
	var bollards := [
		Vector3(-13.8, 0.0, 13.6), Vector3(-8.8, 0.0, 16.6), Vector3(-3.2, 0.0, 14.8),
		Vector3(1.4, 0.0, 17.4), Vector3(4.0, 0.0, 13.8),
	]
	for bol_idx in range(bollards.size()):
		var bp: Vector3 = bollards[bol_idx]
		env.call("_cylinder", "Garden bollard post %d" % bol_idx, 0.07, 0.68, bp + Vector3(0, 0.34, 0), IRON_BLACK, 0.45, false)
		var bhead: MeshInstance3D = env.call("_cylinder", "Garden bollard lamp %d" % bol_idx, 0.08, 0.16, bp + Vector3(0, 0.74, 0), Color(1.0, 0.85, 0.52), 0.15, false)
		(bhead.material_override as StandardMaterial3D).emission_enabled = true
		(bhead.material_override as StandardMaterial3D).emission = Color(1.0, 0.78, 0.42)
		(bhead.material_override as StandardMaterial3D).emission_energy_multiplier = 1.4

	var trees := [
		Vector3(-17.4, 0.0, 15.2), Vector3(-14.6, 0.0, 18.4), Vector3(-8.4, 0.0, 18.7),
		Vector3(2.8, 0.0, 18.6), Vector3(6.1, 0.0, 14.4),
	]
	for tr_idx in range(trees.size()):
		var tp: Vector3 = trees[tr_idx]
		var trunk_name := "Garden tree trunk" if tr_idx == 0 else "Garden shade tree trunk %d" % tr_idx
		env.call("_cylinder", trunk_name, 0.18, 2.3, tp + Vector3(0, 1.15, 0), WOOD_LIGHT, 0.88, true)
		env.call("_sphere", "Garden shade canopy %d" % tr_idx, Vector3(1.45, 1.15, 1.45), tp + Vector3(0, 2.75, 0), Color(0.14, 0.38, 0.18), 0.92)


static func build_phase4_gate_road_and_parking(env: Node3D, district_traffic: bool = false) -> Array[Dictionary]:
	var traffic_cars: Array[Dictionary] = []

	# 1. East Covered Pedestrian Walkway & Entrance Plaza (X in [+7.0, +11.6], Z in [-8.0, +12.5])
	env.call("_box_layered", "Main Gate stone plaza", Vector3(4.8, 0.16, 10.5), Vector3(9.3, -0.08, 7.25), PAVER_A, 0.88, true, LAYER_WALL)
	env.call("_box_layered", "Covered east pedestrian walkway", Vector3(2.6, 0.16, 12.6), Vector3(8.3, -0.08, -1.3), CONCRETE, 0.82, true, LAYER_WALL)
	# Driveway lane from Main Gate North to Rear Parking Lot (X in [9.6, 11.6], Z in [-8.0, +5.5])
	env.call("_box_layered", "Complex access driveway", Vector3(2.2, 0.16, 13.6), Vector3(10.6, -0.08, -1.2), ASPHALT, 0.92, true, LAYER_WALL)

	# Covered Walkway Canopy (connecting Rear Parking -> Main Hall Front Plaza)
	for post_idx in range(6):
		var cz := -7.2 + post_idx * 2.35
		env.call("_box_layered", "Walkway canopy post L %d" % post_idx, Vector3(0.14, 2.9, 0.14), Vector3(7.25, 1.45, cz), IRON_BLACK, 0.45, true, LAYER_WALL)
		env.call("_box_layered", "Walkway canopy post R %d" % post_idx, Vector3(0.14, 2.9, 0.14), Vector3(9.35, 1.45, cz), IRON_BLACK, 0.45, true, LAYER_WALL)
		env.call("_box_layered", "Walkway timber accent %d" % post_idx, Vector3(0.08, 2.5, 0.08), Vector3(9.26, 1.35, cz), WOOD_OAK, 0.65, false, 0)
	env.call("_box_layered", "Walkway pitched canopy roof", Vector3(2.55, 0.18, 12.4), Vector3(8.3, 2.98, -1.3), IRON_BLACK, 0.52, true, LAYER_CEILING)

	# 2. Gerbang Utama (Main Gate) at East Entrance from Jalan Utama (X ~ 10.4, Z in [4.6, 10.8])
	# Architectural Dark Steel Portal Pillars + Warm Timber Louvers (Slats)
	for pillar_idx in range(2):
		var pz := 4.4 if pillar_idx == 0 else 9.8
		env.call("_box_layered", "Main Gate steel portal %d" % pillar_idx, Vector3(0.32, 4.6, 1.55), Vector3(10.85, 2.3, pz), IRON_BLACK, 0.38, true, LAYER_WALL)
		for slat in range(5):
			var sz := pz - 0.52 + slat * 0.26
			env.call("_box_layered", "Main Gate timber louver %d_%d" % [pillar_idx, slat], Vector3(0.18, 3.95, 0.10), Vector3(10.85, 2.05, sz), WOOD_OAK, 0.62, false, 0)

	# Illuminated Monument Sign ("GERBANG UTAMA" + Revamped "A" Logo)
	env.call("_box_layered", "Monument sign grass plinth", Vector3(1.2, 0.14, 3.4), Vector3(11.15, 0.07, 9.8), GRASS, 0.92, false, 0)
	env.call("_box_layered", "Monument sign dark base", Vector3(0.46, 0.28, 2.95), Vector3(11.15, 0.24, 9.8), IRON_BLACK, 0.42, true, LAYER_WALL)
	_textured_double_sided_sign(
		env,
		"Main Gate Monument Sign",
		Vector3(2.85, 1.18, 0.26),
		Vector3(11.15, 0.96, 9.8),
		PI * 0.5,
		"res://modules/coffee_shop/assets/textures/gate_monument_sign.png",
		0.65
	)

	# Modern Glass-and-Wood Guardhouse (Pos Jaga) + Automatic Barrier Gate Arm (Palang Pintu)
	if not district_traffic:
		var gh_center := Vector3(9.65, 0.0, 8.25)
		env.call("_box_layered", "Guardhouse lower wood wall", Vector3(1.85, 0.95, 1.85), gh_center + Vector3(0, 0.475, 0), WOOD_OAK, 0.65, true, LAYER_WALL)
		env.call("_glass_panel", "Guardhouse wrap glass", Vector3(1.78, 1.25, 1.78), gh_center + Vector3(0, 1.58, 0))
		for corner_x in [-0.88, 0.88]:
			for corner_z in [-0.88, 0.88]:
				env.call("_box_layered", "Guardhouse steel mullion", Vector3(0.10, 2.25, 0.10), gh_center + Vector3(corner_x, 1.125, corner_z), IRON_BLACK, 0.4, false, 0)
		env.call("_box_layered", "Guardhouse flat overhang roof", Vector3(2.25, 0.18, 2.25), gh_center + Vector3(0, 2.30, 0), IRON_BLACK, 0.46, true, LAYER_CEILING)
	# Automatic Barrier Arm
	env.call("_box_layered", "Gate barrier pedestal", Vector3(0.36, 1.05, 0.36), Vector3(10.85, 0.525, 7.1), IRON_BLACK, 0.38, true, LAYER_FURNITURE)
	env.call("_box_layered", "Gate automatic barrier arm", Vector3(2.4, 0.09, 0.09), Vector3(9.55, 0.92, 7.1), Color(0.95, 0.95, 0.95), 0.32, false, 0)
	for stripe in range(3):
		env.call("_box_layered", "Gate barrier red stripe %d" % stripe, Vector3(0.36, 0.095, 0.095), Vector3(8.75 + stripe * 0.78, 0.92, 7.1), Color(0.84, 0.20, 0.18), 0.35, false, 0)

	# 3. Jalan Utama (Two-Way Asphalt Road + Sidewalks + Streetlights + Path3D Traffic!)
	# West Sidewalk (X in [11.6, 13.3]), Asphalt Road (X in [13.3, 21.3]), East Sidewalk (X in [21.3, 23.0])
	env.call("_box_layered", "Main Road west sidewalk", Vector3(1.7, 0.16, 48.0), Vector3(12.45, -0.06, 1.0), CONCRETE, 0.86, true, LAYER_WALL)
	env.call("_box_layered", "Main Road tactile strip", Vector3(0.22, 0.02, 46.0), Vector3(12.35, 0.03, 1.0), Color(0.86, 0.74, 0.26), 0.78, false, 0)
	env.call("_box_layered", "Main Road two-way asphalt", Vector3(8.0, 0.16, 48.0), Vector3(17.3, -0.10, 1.0), ASPHALT, 0.94, true, LAYER_WALL)
	env.call("_box_layered", "Main Road east sidewalk", Vector3(1.7, 0.16, 48.0), Vector3(22.15, -0.06, 1.0), CONCRETE, 0.86, true, LAYER_WALL)

	# Road Lane Markings (solid white edge lines + dashed white center divider)
	env.call("_box_layered", "Road edge line west", Vector3(0.12, 0.015, 46.0), Vector3(13.55, -0.01, 1.0), Color(0.92, 0.92, 0.90), 0.8, false, 0)
	env.call("_box_layered", "Road edge line east", Vector3(0.12, 0.015, 46.0), Vector3(21.05, -0.01, 1.0), Color(0.92, 0.92, 0.90), 0.8, false, 0)
	for dash_idx in range(16):
		var dz := -20.5 + dash_idx * 2.9
		env.call("_box_layered", "Road center white dash %d" % dash_idx, Vector3(0.14, 0.016, 1.45), Vector3(17.3, -0.01, dz), Color(0.95, 0.95, 0.93), 0.78, false, 0)

	# Streetlights & Street Trees along Jalan Utama
	for lamp_idx in range(6):
		var sz := -18.0 + lamp_idx * 7.6
		env.call("_cylinder", "Main Road streetlight pole %d" % lamp_idx, 0.075, 4.8, Vector3(12.95, 2.4, sz), IRON_BLACK, 0.42, true)
		env.call("_box_layered", "Streetlight arm %d" % lamp_idx, Vector3(1.15, 0.08, 0.12), Vector3(13.48, 4.76, sz), IRON_BLACK, 0.42, false, 0)
		var led: MeshInstance3D = env.call("_box_layered", "Streetlight LED head %d" % lamp_idx, Vector3(0.44, 0.06, 0.20), Vector3(13.92, 4.71, sz), Color(0.96, 0.94, 0.86), 0.15, false, 0)
		(led.material_override as StandardMaterial3D).emission_enabled = true
		(led.material_override as StandardMaterial3D).emission = Color(1.0, 0.94, 0.80)
		(led.material_override as StandardMaterial3D).emission_energy_multiplier = 1.2
		if lamp_idx != 3:
			env.call("_cylinder", "Sidewalk shade tree %d" % lamp_idx, 0.14, 2.1, Vector3(22.1, 1.05, sz + 2.2), WOOD_LIGHT, 0.88, false)
			env.call("_sphere", "Sidewalk tree canopy %d" % lamp_idx, Vector3(1.1, 0.95, 1.1), Vector3(22.1, 2.45, sz + 2.2), Color(0.16, 0.40, 0.19), 0.92)

	# Lightweight Path3D + PathFollow3D Vehicle Traffic (6 Low-Poly Cars across 2 directions, 0 dynamic shadows!)
	var car_palette := [
		Color(0.90, 0.91, 0.92),
		Color(0.24, 0.34, 0.48),
		Color(0.56, 0.58, 0.60),
		Color(0.16, 0.18, 0.20),
		Color(0.68, 0.58, 0.46),
		Color(0.76, 0.22, 0.20),
	]
	for lane_idx in range(0 if district_traffic else 2):
		var lane_x := 15.3 if lane_idx == 0 else 19.3
		var z_start := -23.0 if lane_idx == 0 else 25.0
		var z_end := 25.0 if lane_idx == 0 else -23.0
		var road_path := Path3D.new()
		road_path.name = "MainRoadTrafficPath_%d" % lane_idx
		var curve := Curve3D.new()
		curve.add_point(Vector3(lane_x, 0.0, z_start))
		curve.add_point(Vector3(lane_x, 0.0, z_end))
		road_path.curve = curve
		env.add_child(road_path)
		var lane_length := absf(z_end - z_start)
		for car_slot in range(3):
			var follow := PathFollow3D.new()
			follow.name = "TrafficCarFollow_%d_%d" % [lane_idx, car_slot]
			follow.loop = true
			follow.rotation_mode = PathFollow3D.ROTATION_Y
			follow.progress = (lane_length / 3.0) * float(car_slot) + float(lane_idx) * 6.5
			road_path.add_child(follow)
			var car_idx := lane_idx * 3 + car_slot
			var car_node := build_car("TrafficCar_%d" % car_idx, car_palette[car_idx % car_palette.size()], car_idx % 2 == 1)
			# PathFollow3D faces -Z along forward tangent in Godot; orient car cleanly along travel direction
			car_node.rotation.y = PI
			follow.add_child(car_node)
			traffic_cars.append({
				"follow": follow,
				"speed": 6.2 + float(car_slot) * 0.75,
				"length": lane_length,
			})

	# 4. Rear Parking Area (Area Parkir Mobil): X in [-19.0, +11.6], Z in [-21.0, -7.0]
	env.call("_box_layered", "Rear parking asphalt lot", Vector3(30.6, 0.16, 14.0), Vector3(-3.7, -0.09, -14.0), ASPHALT, 0.93, true, LAYER_WALL)
	env.call("_box_layered", "Rear parking perimeter wall north", Vector3(30.6, 1.45, 0.24), Vector3(-3.7, 0.725, -20.88), CONCRETE, 0.88, true, LAYER_WALL)
	env.call("_box_layered", "Rear parking perimeter wall west", Vector3(0.24, 1.45, 14.0), Vector3(-18.88, 0.725, -14.0), CONCRETE, 0.88, true, LAYER_WALL)

	# 10 Marked Parking Slots (5 along North row Z = -18.0, 5 along South/Building row Z = -9.8) + Wheel Stoppers
	var slot_x_starts := [-16.5, -13.5, -10.5, -4.5, -1.5]
	for row_idx in range(2):
		var slot_z := -18.0 if row_idx == 0 else -9.8
		var stopper_z := -19.6 if row_idx == 0 else -8.2
		for s_idx in range(slot_x_starts.size()):
			var sx: float = slot_x_starts[s_idx]
			env.call("_box_layered", "Parking line L", Vector3(0.10, 0.016, 4.6), Vector3(sx - 1.35, 0.005, slot_z), Color(0.94, 0.94, 0.92), 0.8, false, 0)
			if s_idx == slot_x_starts.size() - 1 or s_idx == 2:
				env.call("_box_layered", "Parking line R", Vector3(0.10, 0.016, 4.6), Vector3(sx + 1.35, 0.005, slot_z), Color(0.94, 0.94, 0.92), 0.8, false, 0)
			env.call("_box_layered", "Parking concrete wheel stopper", Vector3(1.85, 0.14, 0.22), Vector3(sx, 0.07, stopper_z), CONCRETE, 0.86, true, LAYER_FURNITURE)

	# Landscaped Green Planter Islands + LED Parking Lot Light Poles
	for island_x in [-7.5, 2.2]:
		env.call("_box_layered", "Parking planter curb", Vector3(2.4, 0.22, 4.6), Vector3(island_x, 0.11, -14.0), CONCRETE, 0.85, true, LAYER_FURNITURE)
		env.call("_box_layered", "Parking island grass", Vector3(2.05, 0.25, 4.25), Vector3(island_x, 0.13, -14.0), GRASS, 0.94, false, 0)
		env.call("_cylinder", "Parking LED light pole", 0.08, 4.4, Vector3(island_x, 2.2, -14.0), IRON_BLACK, 0.42, true)
		var p_lamp: MeshInstance3D = env.call("_box_layered", "Parking LED fixture", Vector3(0.56, 0.12, 0.56), Vector3(island_x, 4.42, -14.0), Color(1.0, 0.93, 0.78), 0.18, false, 0)
		(p_lamp.material_override as StandardMaterial3D).emission_enabled = true
		(p_lamp.material_override as StandardMaterial3D).emission = Color(1.0, 0.90, 0.70)
		(p_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 1.25
		for shrub in [-1.2, 1.2]:
			env.call("_sphere", "Parking island tropical shrub", Vector3(0.65, 0.55, 0.65), Vector3(island_x, 0.52, -14.0 + shrub), Color(0.16, 0.44, 0.21), 0.90)

	# 5 Parked Customer Cars in Rear Parking Bays (with StaticBody3D collision so player walks around them!)
	var parked_specs := [
		[Vector3(-16.5, 0.0, -18.0), 0.0, Color(0.74, 0.76, 0.78), false],
		[Vector3(-10.5, 0.0, -18.0), 0.0, Color(0.20, 0.24, 0.30), true],
		[Vector3(-4.5, 0.0, -18.0), 0.0, Color(0.92, 0.92, 0.90), false],
		[Vector3(-13.5, 0.0, -9.8), PI, Color(0.60, 0.50, 0.40), true],
		[Vector3(-1.5, 0.0, -9.8), PI, Color(0.32, 0.46, 0.54), false],
	]
	for p_idx in range(parked_specs.size()):
		var ppos: Vector3 = parked_specs[p_idx][0]
		var pyaw: float = parked_specs[p_idx][1]
		var pcol: Color = parked_specs[p_idx][2]
		var is_suv: bool = parked_specs[p_idx][3]
		var parked_car := build_car("ParkedCustomerCar_%d" % p_idx, pcol, is_suv)
		parked_car.position = ppos
		parked_car.rotation.y = pyaw
		env.add_child(parked_car)
		var roof_height := 1.55 if is_suv else 1.45
		var car_col := StaticBody3D.new()
		car_col.name = "ParkedCarCollision_%d" % p_idx
		car_col.collision_layer = LAYER_FURNITURE
		car_col.position = ppos + Vector3(0, roof_height * .5, 0)
		car_col.rotation.y = pyaw
		var cshape := CollisionShape3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(1.86, roof_height, 4.1)
		cshape.shape = cbox
		car_col.add_child(cshape)
		env.add_child(car_col)

	return traffic_cars


static var _car_paints: Dictionary[Color, StandardMaterial3D] = {}


static func build_car(car_name: String, body_color: Color, is_suv: bool) -> Node3D:
	var model_path := "res://assets/vehicle/cars/city_crossover/city_crossover.glb" if is_suv else \
			"res://assets/vehicle/cars/urban_hatch/urban_hatch.glb"
	if not ResourceLoader.exists(model_path, "PackedScene"):
		return _build_low_poly_car(car_name, body_color, is_suv)
	var asset: PackedScene = load(model_path) as PackedScene
	var car: Node3D = asset.instantiate() as Node3D
	car.name = car_name
	var body: MeshInstance3D = car.find_child("Body", true, false) as MeshInstance3D
	if body == null or body.mesh == null:
		return car
	for surface: int in range(body.mesh.get_surface_count()):
		var material: StandardMaterial3D = body.mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null and material.resource_name == "Car body paint":
			if not _car_paints.has(body_color):
				var paint: StandardMaterial3D = material.duplicate() as StandardMaterial3D
				paint.albedo_color = body_color
				_car_paints[body_color] = paint
			body.set_surface_override_material(surface, _car_paints[body_color])
			break
	return car


static func _build_low_poly_car(car_name: String, body_color: Color, is_suv: bool) -> Node3D:
	var root := Node3D.new()
	root.name = car_name

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.roughness = 0.28
	body_mat.metallic = 0.22

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.16, 0.20)
	glass_mat.roughness = 0.14

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.10, 0.10, 0.11)
	tire_mat.roughness = 0.85

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.84)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.80)
	head_mat.emission_energy_multiplier = 0.85

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.88, 0.16, 0.14)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(0.88, 0.14, 0.12)
	tail_mat.emission_energy_multiplier = 0.75

	# Lower chassis
	_car_part(root, Vector3(1.82, 0.56, 4.05), Vector3(0, 0.52, 0), body_mat)
	# Upper cabin (SUV taller & longer cabin, Sedan sleeker cabin)
	var cabin_size := Vector3(1.58, 0.56, 2.35) if is_suv else Vector3(1.54, 0.48, 1.88)
	var cabin_z := -0.22 if is_suv else -0.12
	_car_part(root, cabin_size, Vector3(0, 1.04, cabin_z), body_mat)
	_car_part(root, cabin_size * Vector3(1.01, 0.74, 0.86), Vector3(0, 1.05, cabin_z), glass_mat)
	# Headlights (+Z front) & Taillights (-Z rear)
	for side in [-0.62, 0.62]:
		_car_part(root, Vector3(0.32, 0.14, 0.06), Vector3(side, 0.58, 2.02), head_mat)
		_car_part(root, Vector3(0.34, 0.14, 0.06), Vector3(side, 0.60, -2.02), tail_mat)
	# 4 Wheels (shadow casting OFF for 60 FPS Android!)
	for wx in [-0.88, 0.88]:
		for wz in [-1.25, 1.28]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.33
			cyl.bottom_radius = 0.33
			cyl.height = 0.22
			cyl.radial_segments = 12
			wheel.mesh = cyl
			wheel.material_override = tire_mat
			wheel.position = Vector3(wx, 0.33, wz)
			wheel.rotation.z = PI * 0.5
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(wheel)
	return root


static func _car_part(parent: Node3D, dims: Vector3, pos: Vector3, mat: StandardMaterial3D) -> void:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dims
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


static func _textured_board(env: Node3D, label: String, dims: Vector3, pos: Vector3, tex_path: String, emission_strength: float) -> void:
	env.call("_box_layered", "%s frame" % label, dims + Vector3(0.10, 0.10, 0.0), pos, IRON_BLACK, 0.35, false, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(dims.x, dims.y)
	var screen := MeshInstance3D.new()
	screen.name = label
	screen.mesh = quad
	screen.position = pos + Vector3(0, 0, dims.z * 0.5 + 0.012)
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		mat.albedo_texture = tex
		if emission_strength > 0.0:
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = emission_strength
	else:
		mat.albedo_color = Color(0.92, 0.90, 0.84)
	mat.roughness = 0.28
	screen.material_override = mat
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	env.add_child(screen)


static func _textured_double_sided_sign(env: Node3D, label: String, dims: Vector3, pos: Vector3, yaw: float, tex_path: String, emission_strength: float) -> void:
	var frame: MeshInstance3D = env.call("_box_layered", "%s frame" % label, dims, pos, IRON_BLACK, 0.36, true, LAYER_WALL)
	frame.rotation.y = yaw
	var body := env.get_node_or_null("%s frame collision" % label) as Node3D
	if is_instance_valid(body):
		body.rotation.y = yaw
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = emission_strength
	else:
		mat.albedo_color = Color(0.95, 0.94, 0.90)
	mat.roughness = 0.22
	for side in [-1.0, 1.0]:
		var quad := QuadMesh.new()
		quad.size = Vector2(dims.x - 0.10, dims.y - 0.10)
		var face := MeshInstance3D.new()
		face.name = "%s face %s" % [label, "A" if side > 0 else "B"]
		face.mesh = quad
		var normal_offset := Vector3(0, 0, side * (dims.z * 0.5 + 0.012)).rotated(Vector3.UP, yaw)
		face.position = pos + normal_offset
		face.rotation.y = yaw if side > 0 else yaw + PI
		face.material_override = mat
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		env.add_child(face)


static func _add_table(env: Node3D, label: String, floor_pos: Vector3, top_dims: Vector3) -> StaticBody3D:
	env.call("_box_layered", label, top_dims, floor_pos + Vector3(0, 0.76, 0), WOOD_OAK, 0.58, true, LAYER_FURNITURE)
	env.call("_cylinder", "%s pedestal" % label, 0.065, 0.72, floor_pos + Vector3(0, 0.36, 0), IRON_BLACK, 0.45, false)
	env.call("_box_layered", "%s base plate" % label, Vector3(0.46, 0.03, 0.46), floor_pos + Vector3(0, 0.015, 0), IRON_BLACK, 0.45, false, 0)
	env.call("_cylinder", "%s coffee cup" % label, 0.07, 0.11, floor_pos + Vector3(0.20, 0.86, 0.04), Color(0.92, 0.89, 0.82), 0.30, false)
	return env.get_node_or_null("%s collision" % label) as StaticBody3D


static func _add_chair(env: Node3D, label: String, floor_pos: Vector3, facing_yaw: float) -> Array:
	var bodies: Array = []
	env.call("_box_layered", "%s seat" % label, Vector3(0.56, 0.08, 0.54), floor_pos + Vector3(0, 0.44, 0), WOOD_OAK, 0.62, true, LAYER_FURNITURE)
	var seat_col := env.get_node_or_null("%s seat collision" % label) as StaticBody3D
	if is_instance_valid(seat_col):
		bodies.append(seat_col)
	var back_offset := Vector3(0, 0.76, -0.24).rotated(Vector3.UP, facing_yaw)
	var back_mesh: MeshInstance3D = env.call("_box_layered", "%s back" % label, Vector3(0.56, 0.44, 0.07), floor_pos + back_offset, WOOD, 0.66, true, LAYER_FURNITURE)
	back_mesh.rotation.y = facing_yaw
	var back_col := env.get_node_or_null("%s back collision" % label) as StaticBody3D
	if is_instance_valid(back_col):
		back_col.rotation.y = facing_yaw
		bodies.append(back_col)
	for lx in [-0.23, 0.23]:
		for lz in [-0.22, 0.22]:
			var lpos := floor_pos + Vector3(lx, 0.21, lz).rotated(Vector3.UP, facing_yaw)
			env.call("_box_layered", "%s leg" % label, Vector3(0.045, 0.42, 0.045), lpos, IRON_BLACK, 0.42, false, 0)
	return bodies


static func _add_garden_bench(env: Node3D, label: String, floor_pos: Vector3, facing_yaw: float) -> Array:
	var bodies: Array = []
	var seat_mesh: MeshInstance3D = env.call("_box_layered", "%s seat" % label, Vector3(1.56, 0.09, 0.56), floor_pos + Vector3(0, 0.44, 0), WOOD_OAK, 0.64, true, LAYER_FURNITURE)
	seat_mesh.rotation.y = facing_yaw
	var seat_col := env.get_node_or_null("%s seat collision" % label) as StaticBody3D
	if is_instance_valid(seat_col):
		seat_col.rotation.y = facing_yaw
		bodies.append(seat_col)
	var back_offset := Vector3(0, 0.78, -0.25).rotated(Vector3.UP, facing_yaw)
	var back_mesh: MeshInstance3D = env.call("_box_layered", "%s back" % label, Vector3(1.56, 0.46, 0.08), floor_pos + back_offset, WOOD_OAK, 0.64, true, LAYER_FURNITURE)
	back_mesh.rotation.y = facing_yaw
	var back_col := env.get_node_or_null("%s back collision" % label) as StaticBody3D
	if is_instance_valid(back_col):
		back_col.rotation.y = facing_yaw
		bodies.append(back_col)
	for side_x in [-0.68, 0.68]:
		var leg_offset := Vector3(side_x, 0.26, 0.0).rotated(Vector3.UP, facing_yaw)
		var leg_mesh: MeshInstance3D = env.call("_box_layered", "%s iron frame" % label, Vector3(0.08, 0.52, 0.56), floor_pos + leg_offset, IRON_BLACK, 0.42, false, 0)
		leg_mesh.rotation.y = facing_yaw
	return bodies
