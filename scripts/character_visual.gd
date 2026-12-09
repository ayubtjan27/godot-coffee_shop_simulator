extends RefCounted
class_name CharacterVisual

const BARISTA_SCENE := "res://assets/models/characters/Male_Casual.fbx"
const CUSTOMER_SCENES: Array[String] = [
	"res://assets/models/characters/Male_LongSleeve.fbx",
	"res://assets/models/characters/Male_Shirt.fbx",
	"res://assets/models/characters/Male_Suit.fbx",
	"res://assets/models/characters/Female_Alternative.fbx",
	"res://assets/models/characters/Female_Casual.fbx",
	"res://assets/models/characters/Female_Dress.fbx",
	"res://assets/models/characters/Female_TankTop.fbx",
]

const CHARACTER_SCALE := 0.36
const UNIFORM_GREEN := Color(0.035, 0.25, 0.16)
const UNIFORM_TROUSERS := Color(0.12, 0.14, 0.15)
const MANAGER_BLAZER := Color(0.11, 0.23, 0.29)
const MANAGER_SCENE := "res://assets/models/characters/Female_Casual.fbx"


static func build_manager(root: Node3D) -> AnimationPlayer:
	var scene_path := MANAGER_SCENE if ResourceLoader.exists(MANAGER_SCENE) else BARISTA_SCENE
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


static func build(root: Node3D, is_barista: bool, seed: int = 0) -> AnimationPlayer:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed if seed != 0 else randi()
	var scene_path := BARISTA_SCENE
	if not is_barista:
		scene_path = CUSTOMER_SCENES[rng.randi_range(0, CUSTOMER_SCENES.size() - 1)]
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
	if is_barista:
		_recolor_uniform(character)
		_add_apron(root)

	var animation_player := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		push_error("Character model has no AnimationPlayer: %s" % scene_path)
		return null
	_play_action(animation_player, "Idle", true)
	return animation_player


static func set_walking(animation_player: AnimationPlayer, walking: bool) -> void:
	if not is_instance_valid(animation_player):
		return
	_play_action(animation_player, "Walk" if walking else "Idle", true)


static func set_sitting(animation_player: AnimationPlayer, sitting: bool, root: Node3D = null) -> void:
	if is_instance_valid(root):
		var apron := root.get_node_or_null("GreenApron") as Node3D
		if is_instance_valid(apron):
			apron.position = Vector3(0, 0.66, -0.14) if sitting else Vector3(0, 0.92, -0.18)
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


static func _play_action(animation_player: AnimationPlayer, action: String, looped: bool) -> void:
	var character_type := "Man" if animation_player.has_animation("HumanArmature|Man_Idle") else "Female"
	var animation_name := "HumanArmature|%s_%s" % [character_type, action]
	if animation_player.has_animation(animation_name):
		var animation := animation_player.get_animation(animation_name)
		animation.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
		animation_player.play(animation_name)
	else:
		push_error("Character animation is missing: %s" % animation_name)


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
	apron_mesh.size = Vector3(0.4, 0.56, 0.045)
	apron.mesh = apron_mesh
	var apron_material := StandardMaterial3D.new()
	apron_material.albedo_color = Color(0.025, 0.19, 0.12)
	apron_material.roughness = 0.9
	apron.material_override = apron_material
	apron.position = Vector3(0, 0.92, -0.18)
	root.add_child(apron)
