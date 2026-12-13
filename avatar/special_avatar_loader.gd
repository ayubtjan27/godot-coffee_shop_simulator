extends RefCounted
class_name SpecialAvatarLoader

const SPECIAL_PATHS := {
	"ayub_tjan": "res://avatar/special_avatars/ayub_tjan.glb",
	"balto": "res://avatar/special_avatars/balto.glb",
	"dr_rio": "res://avatar/special_avatars/dr_rio.glb",
	"mom_illa": "res://avatar/special_avatars/mom_illa.glb",
	"sara_gabriella": "res://avatar/special_avatars/sara_gabriella.glb",
}

const CUSTOM_BODY_SOURCES := {
	"male_modern": "res://avatar/special_avatars/ayub_tjan.glb",
	"male_formal": "res://avatar/special_avatars/dr_rio.glb",
	"female_modern": "res://avatar/special_avatars/sara_gabriella.glb",
	"female_elegant": "res://avatar/special_avatars/mom_illa.glb",
}

const SKIN_TONES := {
	"kuning_langsat": Color(0.95, 0.84, 0.75),
	"sawo_cerah": Color(0.86, 0.70, 0.57),
	"sawo_matang": Color(0.74, 0.55, 0.41),
	"ambon_eksotis": Color(0.66, 0.47, 0.34),
	"cokelat_hangat": Color(0.54, 0.37, 0.26),
}

const BONE_CANDIDATES := {
	"right_hand": ["Palm.R", "DEF-hand.R", "hand.R", "CC_Base_R_Hand", "RightHand", "hand_r", "mixamorig:RightHand"],
	"left_hand": ["Palm.L", "DEF-hand.L", "hand.L", "CC_Base_L_Hand", "LeftHand", "hand_l", "mixamorig:LeftHand"],
	"middle_hand_r": ["MiddleHand.R", "DEF-f_middle.01.R", "f_middle.01.R", "CC_Base_R_Mid1", "RightHandMiddle1", "middle_01_r", "mixamorig:RightHandMiddle1"],
	"torso": ["Torso", "DEF-spine.003", "DEF-spine.002", "spine.003", "CC_Base_Spine02", "Spine2", "UpperChest", "spine_03", "mixamorig:Spine2"],
	"head": ["Head", "DEF-spine.006", "DEF-head", "head", "CC_Base_Head", "mixamorig:Head"],
}


static func exists(avatar_id: String) -> bool:
	var path: String = str(SPECIAL_PATHS.get(avatar_id, ""))
	return not path.is_empty() and ResourceLoader.exists(path)


static func find_standard_bone(skeleton: Skeleton3D, role_key: String) -> int:
	if not is_instance_valid(skeleton):
		return -1
	var names: Array = BONE_CANDIDATES.get(role_key, [])
	for candidate: Variant in names:
		var idx: int = skeleton.find_bone(str(candidate))
		if idx >= 0:
			return idx
	var lower_targets: Array[String] = []
	for candidate: Variant in names:
		lower_targets.append(str(candidate).to_lower())
	for i: int in range(skeleton.get_bone_count()):
		var bname: String = skeleton.get_bone_name(i).to_lower()
		for target: String in lower_targets:
			if bname == target or bname.ends_with(":" + target):
				return i
	if role_key == "middle_hand_r":
		return find_standard_bone(skeleton, "right_hand")
	return -1


static func build_special_human(root: Node3D, avatar_id: String, custom_style: Dictionary = {}) -> AnimationPlayer:
	var path: String = str(SPECIAL_PATHS.get(avatar_id, ""))
	if not custom_style.is_empty():
		var preset: String = str(custom_style.get("body_preset", "male_modern"))
		path = str(CUSTOM_BODY_SOURCES.get(preset, SPECIAL_PATHS["ayub_tjan"]))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return null
	instance.name = "HumanModel"
	var raw_height: float = _measure_model_height(instance)
	var base_scale: float = 1.0
	if raw_height > 3.2:
		base_scale = 0.36
	elif raw_height > 20.0:
		base_scale = 0.01
	var h_scale: float = clampf(float(custom_style.get("height_scale", 1.0)), 0.88, 1.12)
	var b_scale: float = clampf(float(custom_style.get("build_scale", 1.0)), 0.88, 1.15)
	instance.scale = Vector3(base_scale * b_scale, base_scale * h_scale, base_scale * b_scale)
	root.add_child(instance)

	if not custom_style.is_empty():
		_apply_custom_style(instance, custom_style)

	var anim_player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(anim_player):
		_ensure_standard_human_aliases(anim_player)
		play_human_action(anim_player, "Idle", true)
	return anim_player


static func build_balto(root: Node3D) -> AnimationPlayer:
	var path: String = str(SPECIAL_PATHS["balto"])
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var dog := packed.instantiate() as Node3D
	if dog == null:
		return null
	dog.name = "BaltoModel"
	root.add_child(dog)
	var anim_player := dog.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(anim_player):
		play_balto_action(anim_player, "Idle", true)
	return anim_player


static func play_balto_action(anim_player: AnimationPlayer, action: String, looped: bool = true) -> void:
	if not is_instance_valid(anim_player):
		return
	var candidates: Array[String] = ["Balto_" + action, action, "Balto_Idle"]
	for clip: String in candidates:
		if anim_player.has_animation(clip):
			var anim: Animation = anim_player.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
			if anim_player.current_animation != clip or not anim_player.is_playing():
				anim_player.play(clip, 0.22)
			return


static func play_human_action(anim_player: AnimationPlayer, action: String, looped: bool = true) -> void:
	if not is_instance_valid(anim_player):
		return
	var candidates: Array[String] = [
		"HumanArmature|Man_" + action,
		"HumanArmature|Female_" + action,
		action,
		"HumanArmature|Man_Idle",
	]
	for clip: String in candidates:
		if anim_player.has_animation(clip):
			var anim: Animation = anim_player.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
			if anim_player.current_animation != clip or not anim_player.is_playing():
				anim_player.play(clip, 0.20)
			return


static func count_hand_bones(root: Node3D) -> Dictionary:
	var skel := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if not is_instance_valid(skel):
		return {"left": 0, "right": 0, "total": 0}
	var left_idx: int = find_standard_bone(skel, "left_hand")
	var right_idx: int = find_standard_bone(skel, "right_hand")
	var left_count: int = 1 if left_idx >= 0 else 0
	var right_count: int = 1 if right_idx >= 0 else 0
	return {"left": left_count, "right": right_count, "total": left_count + right_count}


static func _measure_model_height(model: Node3D) -> float:
	var min_y: float = INF
	var max_y: float = -INF
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or str(mi.name).begins_with("WGT-"):
			continue
		var box: AABB = mi.get_aabb()
		min_y = minf(min_y, box.position.y)
		max_y = maxf(max_y, box.position.y + box.size.y)
	if not is_finite(min_y) or not is_finite(max_y):
		return 1.72
	return maxf(0.2, max_y - min_y)


static func _ensure_standard_human_aliases(anim_player: AnimationPlayer) -> void:
	var lib: AnimationLibrary = anim_player.get_animation_library("")
	if lib == null:
		return
	var map := {
		"HumanArmature|Man_Idle": ["Idle", "idle", "HumanArmature|Female_Idle"],
		"HumanArmature|Man_Walk": ["Walk", "walk", "Walking", "HumanArmature|Female_Walk"],
		"HumanArmature|Man_Run": ["Run", "run", "Running", "HumanArmature|Female_Run"],
		"HumanArmature|Man_Sitting": ["Sitting", "Sit", "sit", "HumanArmature|Female_Sitting"],
		"HumanArmature|Man_Jump": ["Jump", "jump"],
	}
	for target_name: String in map:
		if anim_player.has_animation(target_name):
			continue
		for alt: String in map[target_name]:
			if anim_player.has_animation(alt):
				var dup := anim_player.get_animation(alt).duplicate() as Animation
				lib.add_animation(target_name, dup)
				break


static func _apply_custom_style(instance: Node3D, style: Dictionary) -> void:
	var skin_key: String = str(style.get("skin_tone", "sawo_cerah"))
	var skin_col: Color = SKIN_TONES.get(skin_key, SKIN_TONES["sawo_cerah"])
	var hair_col := Color.from_string(str(style.get("hair_color", "#171412")), Color(0.09, 0.08, 0.07))
	var top_col := Color.from_string(str(style.get("top_color", "#233c54")), Color(0.14, 0.24, 0.33))
	var bottom_col := Color.from_string(str(style.get("bottom_color", "#1b1f26")), Color(0.11, 0.12, 0.15))
	var shoe_col := Color.from_string(str(style.get("shoe_color", "#dfd9ce")), Color(0.87, 0.85, 0.81))
	var show_glasses: bool = bool(style.get("glasses", false))

	for child: Node in instance.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var lower_obj: String = str(mi.name).to_lower()
		# Hide signature prologue props (stethoscope, doctor coat, usher pin, sling bag, diplomat badge) on custom citizen avatar
		if lower_obj.contains("stetho") or lower_obj.contains("labcoat") or lower_obj.contains("usher") or lower_obj.contains("cross") or lower_obj.contains("sling") or lower_obj.contains("crossbody") or lower_obj.contains("lanyard") or lower_obj.contains("idcard") or lower_obj.contains("badge"):
			mi.visible = false
			continue
		if lower_obj.contains("eyeglasses") or lower_obj.contains("glasses"):
			mi.visible = show_glasses
			continue
		if mi.mesh == null:
			continue
		for s_idx: int in range(mi.mesh.get_surface_count()):
			var base_mat := mi.mesh.surface_get_material(s_idx) as BaseMaterial3D
			if base_mat == null:
				continue
			var mname: String = base_mat.resource_name.to_lower()
			var dup := base_mat.duplicate() as BaseMaterial3D
			if mname.contains("body") or mname.contains("skin") or mname.contains("ears") or mname.contains("lips") or mname.contains("nails"):
				dup.albedo_color = skin_col
			elif lower_obj.contains("short") or lower_obj.contains("bob") or lower_obj.contains("hair") or lower_obj.contains("eyebrow"):
				dup.albedo_color = hair_col
			elif mname.contains("tee") or mname.contains("shirt") or mname.contains("blazer") or mname.contains("blouse"):
				dup.albedo_tree_reset_tint(top_col) if dup.has_method("albedo_tree_reset_tint") else null
				dup.albedo_texture = null
				dup.albedo_color = top_col
			elif mname.contains("chino") or mname.contains("slacks") or mname.contains("pants") or mname.contains("trousers"):
				dup.albedo_texture = null
				dup.albedo_color = bottom_col
			elif mname.contains("shoes") or lower_obj.contains("shoes"):
				dup.albedo_texture = null
				dup.albedo_color = shoe_col
			mi.set_surface_override_material(s_idx, dup)
