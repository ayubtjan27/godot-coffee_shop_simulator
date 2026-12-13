extends RefCounted
class_name CharacterVisual

const BARISTA_SCENE := "res://modules/coffee_shop/assets/models/characters/Male_Casual.fbx"
const BARISTA_ANIMATED_SCENE := "res://modules/coffee_shop/assets/models/characters/Barista_Animated.glb"
const CUSTOMER_SCENES: Array[String] = [
	"res://modules/coffee_shop/assets/models/characters/Male_LongSleeve.fbx",
	"res://modules/coffee_shop/assets/models/characters/Male_Shirt.fbx",
	"res://modules/coffee_shop/assets/models/characters/Male_Suit.fbx",
	"res://modules/coffee_shop/assets/models/characters/Female_Alternative.fbx",
	"res://modules/coffee_shop/assets/models/characters/Female_Casual.fbx",
	"res://modules/coffee_shop/assets/models/characters/Female_Dress.fbx",
	"res://modules/coffee_shop/assets/models/characters/Female_TankTop.fbx",
]

const CHARACTER_SCALE := 0.36
const UNIFORM_GREEN := Color(0.035, 0.25, 0.16)
const UNIFORM_TROUSERS := Color(0.12, 0.14, 0.15)
const MANAGER_BLAZER := Color(0.11, 0.23, 0.29)
const MANAGER_SCENE := "res://modules/coffee_shop/assets/models/characters/Female_Casual.fbx"


static func build_manager(root: Node3D, preferred_scene: String = MANAGER_SCENE) -> AnimationPlayer:
	var scene_path := preferred_scene if ResourceLoader.exists(preferred_scene) else MANAGER_SCENE
	var character_scene := load(scene_path) as PackedScene
	if character_scene == null:
		return null
	var character := character_scene.instantiate() as Node3D
	if character == null:
		return null
	character.name = "HumanModel"
	character.scale = Vector3.ONE * CHARACTER_SCALE
	root.add_child(character)
	for node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source_material == null:
				continue
			var mat := source_material.duplicate() as StandardMaterial3D
			var mat_name := source_material.resource_name.to_lower()
			if mat_name.contains("shirt") or mat_name.contains("top") or mat_name.contains("jacket"):
				mat.albedo_color = MANAGER_BLAZER
			elif mat_name.contains("pants") or mat_name.contains("bottom"):
				mat.albedo_color = UNIFORM_TROUSERS
			mesh_instance.set_surface_override_material(surface, mat)
	var badge := MeshInstance3D.new()
	badge.name = "ManagerPin"
	var pin_mesh := BoxMesh.new()
	pin_mesh.size = Vector3(0.08, 0.04, 0.02)
	badge.mesh = pin_mesh
	var pin_mat := StandardMaterial3D.new()
	pin_mat.albedo_color = Color(0.86, 0.70, 0.24)
	pin_mat.metallic = 0.75
	pin_mat.roughness = 0.24
	badge.material_override = pin_mat
	badge.position = Vector3(0.10, 1.18, 0.16)
	root.add_child(badge)
	var animation_player := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player != null:
		_play_action(animation_player, "Idle", true)
	return animation_player


static func build(root: Node3D, is_barista: bool, seed: int = 0, uniform: bool = true, player_scene: String = BARISTA_SCENE) -> AnimationPlayer:
	var scene_path: String = player_scene if is_barista else customer_model_for(seed)
	var character_scene := load(scene_path) as PackedScene
	if character_scene == null:
		push_error("Character model could not be loaded: %s" % scene_path)
		return null

	var character := character_scene.instantiate() as Node3D
	if character == null:
		push_error("Character model root is not Node3D: %s" % scene_path)
		return null
	character.name = "HumanModel"
	character.scale = Vector3.ONE * CHARACTER_SCALE
	root.add_child(character)
	if is_barista and uniform:
		_recolor_uniform(character)
		_add_apron(root)

	var animation_player := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		push_error("Character model has no AnimationPlayer: %s" % scene_path)
		return null
	if is_barista and player_scene == BARISTA_SCENE:
		_merge_blender_barista_animations(animation_player)
	_play_action(animation_player, "Idle", true)
	return animation_player


static func customer_model_for(seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed != 0 else randi()
	return CUSTOMER_SCENES[rng.randi_range(0, CUSTOMER_SCENES.size() - 1)]


static func _merge_blender_barista_animations(target_player: AnimationPlayer) -> void:
	if not is_instance_valid(target_player) or not ResourceLoader.exists(BARISTA_ANIMATED_SCENE):
		return
	var packed := load(BARISTA_ANIMATED_SCENE) as PackedScene
	if packed == null:
		return
	var temp_root := packed.instantiate() as Node3D
	if temp_root == null:
		return
	var src_player := temp_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(src_player):
		var target_lib: AnimationLibrary = target_player.get_animation_library("")
		if target_lib == null:
			target_lib = AnimationLibrary.new()
			target_player.add_animation_library("", target_lib)
		var base_idle := target_player.get_animation("HumanArmature|Man_Idle") if target_player.has_animation("HumanArmature|Man_Idle") else null
		var base_walk := target_player.get_animation("HumanArmature|Man_Walk") if target_player.has_animation("HumanArmature|Man_Walk") else base_idle
		if base_idle != null:
			var arm_bones := [
				"Shoulder.L", "UpperArm.L", "LowerArm.L", "Palm.L", "Fingers.L",
				"Shoulder.R", "UpperArm.R", "LowerArm.R", "Palm.R", "Fingers.R",
			]
			var custom_defs := [
				["HumanArmature|Man_HoldCup_Idle", base_idle],
				["HumanArmature|Man_HoldCup_Walk", base_walk],
				["HumanArmature|Man_Cashier_Action", base_idle],
				["HumanArmature|Man_Brew_Action", base_idle],
				["HumanArmature|Man_Pour_Action", base_idle],
				["HumanArmature|Man_Mix_Action", base_idle],
			]
			for item in custom_defs:
				var anim_name: String = item[0]
				var base_anim: Animation = item[1]
				if not src_player.has_animation(anim_name) or target_lib.has_animation(anim_name):
					continue
				var src_anim := src_player.get_animation(anim_name)
				var merged := base_anim.duplicate(true) as Animation
				merged.length = maxf(0.4, src_anim.length)
				for ti in range(src_anim.get_track_count()):
					if src_anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
						continue
					var tpath := str(src_anim.track_get_path(ti))
					var is_arm := false
					for bname in arm_bones:
						if tpath.ends_with(":" + bname):
							is_arm = true
							break
					if not is_arm:
						continue
					var dst_idx := merged.find_track(NodePath(tpath), Animation.TYPE_ROTATION_3D)
					if dst_idx < 0:
						dst_idx = merged.add_track(Animation.TYPE_ROTATION_3D)
						merged.track_set_path(dst_idx, NodePath(tpath))
					else:
						for ki in range(merged.track_get_key_count(dst_idx) - 1, -1, -1):
							merged.track_remove_key(dst_idx, ki)
					for ki in range(src_anim.track_get_key_count(ti)):
						merged.rotation_track_insert_key(
							dst_idx,
							src_anim.track_get_key_time(ti, ki),
							src_anim.track_get_key_value(ti, ki)
						)
				target_lib.add_animation(anim_name, merged)
	temp_root.free()


static func set_walking(animation_player: AnimationPlayer, walking: bool) -> void:
	if not is_instance_valid(animation_player):
		return
	_play_action(animation_player, "Walk" if walking else "Idle", true)


static func set_sitting(animation_player: AnimationPlayer, sitting: bool, root: Node3D = null) -> void:
	if is_instance_valid(root):
		var apron := root.get_node_or_null("GreenApron") as Node3D
		if is_instance_valid(apron):
			apron.position = Vector3(0.0, 0.72, 0.145) if sitting else Vector3(0.0, 0.94, 0.155)
			apron.rotation_degrees = Vector3(-22.0, 0.0, 0.0) if sitting else Vector3(0.0, 0.0, 0.0)
	if not is_instance_valid(animation_player):
		return
	if sitting:
		var character_type := "Man" if animation_player.has_animation("HumanArmature|Man_Idle") else "Female"
		var sit_anim := "HumanArmature|%s_Sitting" % character_type
		if animation_player.has_animation(sit_anim):
			var anim := animation_player.get_animation(sit_anim)
			anim.loop_mode = Animation.LOOP_LINEAR
			animation_player.play(sit_anim)
			return
	_play_action(animation_player, "Idle", true)


static func play_barista_pose(animation_player: AnimationPlayer, action: String, looped: bool = true) -> void:
	if not is_instance_valid(animation_player):
		return
	var target_anim := _find_animation_by_action(animation_player, "Man", action)
	if target_anim.is_empty():
		target_anim = _find_animation_by_action(animation_player, "Man", "Idle")
	if target_anim.is_empty():
		return
	var anim := animation_player.get_animation(target_anim)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	if animation_player.current_animation != target_anim or not animation_player.is_playing():
		animation_player.play(target_anim)


static func _find_animation_by_action(animation_player: AnimationPlayer, character_type: String, action: String) -> String:
	var direct := "HumanArmature|%s_%s" % [character_type, action]
	if animation_player.has_animation(direct):
		return direct
	var nested := "HumanArmature|HumanArmature|%s_%s" % [character_type, action]
	if animation_player.has_animation(nested):
		return nested
	var suffix := "%s_%s" % [character_type, action]
	for anim_name in animation_player.get_animation_list():
		if str(anim_name).ends_with(suffix):
			return str(anim_name)
	return ""


static func _play_action(animation_player: AnimationPlayer, action: String, looped: bool) -> void:
	var is_man := not _find_animation_by_action(animation_player, "Man", "Idle").is_empty()
	var character_type := "Man" if is_man else "Female"
	var animation_name := _find_animation_by_action(animation_player, character_type, action)
	if not animation_name.is_empty():
		var animation := animation_player.get_animation(animation_name)
		animation.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
		animation_player.play(animation_name)
	else:
		push_error("Character animation is missing: %s_%s" % [character_type, action])


static func _recolor_uniform(character: Node) -> void:
	for node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source_material == null:
				continue
			var material := source_material.duplicate() as StandardMaterial3D
			var material_name := source_material.resource_name.to_lower()
			if material_name.contains("shirt") or material_name.contains("jacket"):
				material.albedo_color = UNIFORM_GREEN
			elif material_name.contains("pants"):
				material.albedo_color = UNIFORM_TROUSERS
			mesh_instance.set_surface_override_material(surface, material)


static func _add_apron(root: Node3D) -> void:
	var apron := MeshInstance3D.new()
	apron.name = "GreenApron"
	var apron_mesh := BoxMesh.new()
	apron_mesh.size = Vector3(0.32, 0.48, 0.022)
	apron.mesh = apron_mesh
	var apron_material := StandardMaterial3D.new()
	apron_material.albedo_color = Color(0.028, 0.21, 0.13)
	apron_material.roughness = 0.86
	apron.material_override = apron_material
	apron.position = Vector3(0.0, 0.94, 0.155)
	root.add_child(apron)

	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = Color(0.018, 0.14, 0.09)
	strap_mat.roughness = 0.88

	var bib := MeshInstance3D.new()
	bib.name = "ApronChestBib"
	var bib_mesh := BoxMesh.new()
	bib_mesh.size = Vector3(0.22, 0.22, 0.020)
	bib.mesh = bib_mesh
	bib.material_override = apron_material
	bib.position = Vector3(0.0, 0.24, 0.002)
	apron.add_child(bib)

	var pocket := MeshInstance3D.new()
	pocket.name = "ApronFrontPocket"
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.18, 0.12, 0.012)
	pocket.mesh = pmesh
	pocket.material_override = strap_mat
	pocket.position = Vector3(0.0, -0.04, 0.014)
	apron.add_child(pocket)

	var waist_tie := MeshInstance3D.new()
	waist_tie.name = "ApronWaistStrap"
	var wmesh := BoxMesh.new()
	wmesh.size = Vector3(0.35, 0.032, 0.22)
	waist_tie.mesh = wmesh
	waist_tie.material_override = strap_mat
	waist_tie.position = Vector3(0.0, 0.10, -0.10)
	apron.add_child(waist_tie)

	for side_x in [-0.085, 0.085]:
		var neck_strap := MeshInstance3D.new()
		var nmesh := BoxMesh.new()
		nmesh.size = Vector3(0.026, 0.16, 0.018)
		neck_strap.mesh = nmesh
		neck_strap.material_override = strap_mat
		neck_strap.position = Vector3(side_x, 0.41, -0.018)
		neck_strap.rotation_degrees = Vector3(18.0, 0.0, 0.0)
		apron.add_child(neck_strap)


static func apply_cold_rain_gear(root: Node3D, seed_val: int = 0) -> Node3D:
	if not is_instance_valid(root):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val if seed_val != 0 else 77
	var jacket_colors := [
		Color(0.16, 0.24, 0.34),
		Color(0.25, 0.22, 0.18),
		Color(0.14, 0.27, 0.22),
		Color(0.34, 0.18, 0.16),
	]
	var jcol: Color = jacket_colors[rng.randi_range(0, jacket_colors.size() - 1)]

	var character := root.get_node_or_null("HumanModel") as Node3D
	if is_instance_valid(character):
		for node in character.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if src == null:
					continue
				var nm := src.resource_name.to_lower()
				if nm.contains("shirt") or nm.contains("top") or nm.contains("jacket") or nm.contains("dress"):
					var dup := src.duplicate() as StandardMaterial3D
					dup.albedo_color = jcol
					dup.roughness = 0.62
					mi.set_surface_override_material(s, dup)

	var jacket_overlay := Node3D.new()
	jacket_overlay.name = "RainJacketLayer"
	var jmat := StandardMaterial3D.new()
	jmat.albedo_color = jcol.darkened(0.08)
	jmat.roughness = 0.56
	var collar := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.125
	cmesh.bottom_radius = 0.145
	cmesh.height = 0.09
	collar.mesh = cmesh
	collar.material_override = jmat
	collar.position = Vector3(0.0, 1.34, 0.01)
	jacket_overlay.add_child(collar)
	root.add_child(jacket_overlay)

	var umbrella_root := Node3D.new()
	umbrella_root.name = "CustomerUmbrella"
	umbrella_root.position = Vector3(-0.23, 0.94, 0.18)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.72, 0.75, 0.77)
	metal_mat.metallic = 0.85
	metal_mat.roughness = 0.22

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.18, 0.12, 0.08)
	handle_mat.roughness = 0.55

	var canopy_colors := [
		Color(0.10, 0.26, 0.20),
		Color(0.15, 0.22, 0.34),
		Color(0.42, 0.16, 0.16),
		Color(0.14, 0.15, 0.17),
	]
	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = canopy_colors[rng.randi_range(0, canopy_colors.size() - 1)]
	canopy_mat.roughness = 0.48

	var shaft := MeshInstance3D.new()
	shaft.name = "UmbrellaShaft"
	var sh_mesh := CylinderMesh.new()
	sh_mesh.top_radius = 0.009
	sh_mesh.bottom_radius = 0.009
	sh_mesh.height = 0.78
	shaft.mesh = sh_mesh
	shaft.material_override = metal_mat
	shaft.position = Vector3(0.0, 0.38, 0.0)
	umbrella_root.add_child(shaft)

	var grip := MeshInstance3D.new()
	grip.name = "UmbrellaGrip"
	var gr_mesh := CylinderMesh.new()
	gr_mesh.top_radius = 0.016
	gr_mesh.bottom_radius = 0.015
	gr_mesh.height = 0.12
	grip.mesh = gr_mesh
	grip.material_override = handle_mat
	grip.position = Vector3(0.0, -0.02, 0.0)
	umbrella_root.add_child(grip)

	var open_canopy := Node3D.new()
	open_canopy.name = "OpenCanopy"
	open_canopy.position = Vector3(0.0, 0.74, 0.0)
	var dome := MeshInstance3D.new()
	var dm_mesh := CylinderMesh.new()
	dm_mesh.top_radius = 0.04
	dm_mesh.bottom_radius = 0.56
	dm_mesh.height = 0.22
	dm_mesh.radial_segments = 16
	dome.mesh = dm_mesh
	dome.material_override = canopy_mat
	open_canopy.add_child(dome)
	umbrella_root.add_child(open_canopy)

	var folded_wrap := MeshInstance3D.new()
	folded_wrap.name = "FoldedCanopyStick"
	var fw_mesh := CylinderMesh.new()
	fw_mesh.top_radius = 0.024
	fw_mesh.bottom_radius = 0.036
	fw_mesh.height = 0.56
	folded_wrap.mesh = fw_mesh
	folded_wrap.material_override = canopy_mat
	folded_wrap.position = Vector3(0.0, 0.42, 0.0)
	folded_wrap.visible = false
	umbrella_root.add_child(folded_wrap)

	root.add_child(umbrella_root)
	return umbrella_root
