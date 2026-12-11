extends RefCounted

const CHARACTER_VISUAL := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const PLAYER_SCENE := "res://avatar/assets/player.glb"
const MANAGER_SCENE := "res://avatar/assets/store_manager.glb"


static func build(root: Node3D, uniform: bool) -> AnimationPlayer:
	if ResourceLoader.exists(PLAYER_SCENE):
		return CHARACTER_VISUAL.build(root, true, 101, uniform, PLAYER_SCENE)
	return CHARACTER_VISUAL.build(root, true, 101, uniform)


static func build_manager(root: Node3D) -> AnimationPlayer:
	return CHARACTER_VISUAL.build_manager(root, MANAGER_SCENE)

