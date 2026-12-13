extends RefCounted

const CHARACTER_VISUAL := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const SPECIAL_LOADER := preload("res://avatar/special_avatar_loader.gd")
const PLAYER_SCENE := "res://avatar/assets/player.glb"
const MANAGER_SCENE := "res://avatar/assets/store_manager.glb"
const BARTENDER_UNIFORM := "res://modules/coffee_shop/assets/uniforms/bartender.glb"


static func build(root: Node3D, uniform: bool) -> AnimationPlayer:
	if uniform and ResourceLoader.exists(BARTENDER_UNIFORM):
		return CHARACTER_VISUAL.build(root, true, 101, false, BARTENDER_UNIFORM)
	if not uniform and not PlayerState.is_legacy_verification_mode():
		if PlayerState.story_phase == PlayerState.PHASE_CUSTOM:
			var custom_anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(root, "ayub_tjan", PlayerState.custom_avatar)
			if is_instance_valid(custom_anim):
				return custom_anim
		elif SPECIAL_LOADER.exists("ayub_tjan"):
			var ayub_anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(root, "ayub_tjan")
			if is_instance_valid(ayub_anim):
				return ayub_anim
	if ResourceLoader.exists(PLAYER_SCENE):
		return CHARACTER_VISUAL.build(root, true, 101, uniform, PLAYER_SCENE)
	return CHARACTER_VISUAL.build(root, true, 101, uniform)


static func build_manager(root: Node3D) -> AnimationPlayer:
	return CHARACTER_VISUAL.build_manager(root, MANAGER_SCENE)
