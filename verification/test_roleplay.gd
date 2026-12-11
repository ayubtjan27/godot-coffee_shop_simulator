extends SceneTree

const MENU := "res://interface/main_menu.tscn"
const CAFE := "res://modules/coffee_shop/scenes/main_cafe.tscn"
const CITY := "res://world/city.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var state: Node = root.get_node("PlayerState")
	var world: Node = root.get_node("WorldManager")
	var phase: String = OS.get_cmdline_user_args()[-1]
	if phase == "--verify-fresh":
		for slot: int in range(2):
			var path: String = "user://roleplay_verification_%d.cfg" % slot
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		if not _expect(not state.has_checkpoint, "Verification requires a fresh profile"):
			return
		change_scene_to_file(MENU)
		await scene_changed
		await process_frame
		var camera: Camera3D = current_scene.get_node("CinematicCamera")
		var previous: Vector3 = camera.position
		await create_timer(0.3).timeout
		var drag := InputEventScreenTouch.new()
		drag.pressed = true
		drag.index = 3
		current_scene._unhandled_input(drag)
		var swipe := InputEventScreenDrag.new()
		swipe.index = 3
		swipe.relative = Vector2(130, 0)
		current_scene._unhandled_input(swipe)
		await create_timer(0.25).timeout
		if not _expect(camera.position.distance_to(previous) > 0.55, "Menu camera moves with swipe"):
			return
		current_scene._open_page(true)
		await create_timer(0.2).timeout
		if not _expect(current_scene._careers_page.visible and camera.fov > 46, "Careers tab reframes the live scene"):
			return
		world.resume()
		await _wait_for_transition(world)
		if not _expect(current_scene.scene_file_path == CITY, "Main menu starts the city"):
			return
		var city: Node3D = current_scene
		var avatar: CharacterBody3D = city.avatar
		if not _expect(Vector2(avatar.position.x, avatar.position.z).length() < 0.1, "New player spawns in Central Hall at map center"):
			return
		world.enter_cafe()
		if not _expect(not world.changing_zone, "Cafe is locked before contract"):
			return
		for point: Vector3 in [Vector3(0, 0, -6.8), Vector3(8, 0, -7.2), Vector3(18, 0, -8.4), Vector3(27.9, 0, -11.4), Vector3(28, 0, -14.8), Vector3(29.3, 0, -15.3)]:
			var arrived: bool = await _walk_to(avatar, point)
			if not _expect(arrived, "Player can walk to %s (from %s)" % [point, avatar.position]):
				return
		city._interact()
		if not _expect(city._contract.visible, "Nearby Store Manager opens the contract"):
			return
		city._sign_contract()
		var apron: Node = avatar.get_node_or_null("CharacterVisual/GreenApron")
		if not _expect(state.is_bartender_contract_signed and is_instance_valid(apron), "Signed contract unlocks the shared avatar uniform"):
			return
		if not _expect(state.last_zone_id == state.CITY_ZONE and state.last_position.distance_to(avatar.position) < 0.01, "Signing persists the manager-area checkpoint"):
			return
		if not _expect(await _walk_to(avatar, Vector3(28.0, 0.0, -18.5)), "Player can walk to the staff door"):
			return
		city._interact()
		await _wait_for_transition(world)
		if not _expect(current_scene.scene_file_path == CAFE, "Staff door opens the migrated cafe"):
			return
		var cafe_avatar: CharacterBody3D = current_scene.get_node("PlayerBarista")
		if not _expect(is_instance_valid(current_scene._hud), "Original cafe HUD is mounted"):
			return
		var cafe_manager: Node = root.get_node("GameManager")
		cafe_manager._grant_player_exp(120)
		if not _expect(state.bartender_level == 2 and state.player_level == 1 and state.player_xp == 120, "Job and player levels advance independently"):
			return
		cafe_avatar.teleport_to(Vector3(-0.8, 0.05, 4.2))
		cafe_avatar.restore_heading(0.4)
		world.cycle_camera()
		world.save_checkpoint()
		print("ROLEPLAY_FRESH_OK")
		quit()
	else:
		if not _expect(state.has_checkpoint and state.is_bartender_contract_signed and state.bartender_level == 2, "New process restores saved contract and job level"):
			return
		change_scene_to_file(MENU)
		await scene_changed
		world.resume()
		await _wait_for_transition(world)
		if not _expect(current_scene.scene_file_path == CAFE, "Continue restores the previous zone"):
			return
		var avatar: CharacterBody3D = current_scene.get_node("PlayerBarista")
		var flat := Vector2(avatar.position.x, avatar.position.z)
		if not _expect(flat.distance_to(Vector2(-0.8, 4.2)) < 0.12 and absf(avatar.rotation.y - 0.4) < 0.12, "Continue restores the exact safe position and yaw"):
			return
		if not _expect(state.camera_mode == "first_person_hands", "Camera choice persists across launch"):
			return
		await create_timer(0.4).timeout
		world.exit_cafe()
		await _wait_for_transition(world)
		if not _expect(current_scene.scene_file_path == CITY and state.last_zone_id == state.CITY_ZONE, "Exit returns to the city lobby and updates the checkpoint"):
			return
		for slot: int in range(2):
			var path: String = "user://roleplay_verification_%d.cfg" % slot
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		print("ROLEPLAY_RESTART_OK")
		quit()


func _walk_to(avatar: CharacterBody3D, target: Vector3) -> bool:
	for frame: int in range(740):
		var displacement: Vector3 = target - avatar.position
		var relative: Vector3 = displacement.rotated(Vector3.UP, -avatar._camera_yaw)
		var move := Vector2(-relative.x, -relative.z)
		if move.length() < 0.34:
			avatar.set_move_input(Vector2.ZERO)
			await physics_frame
			return true
		avatar.set_move_input(move.limit_length())
		await physics_frame
	avatar.set_move_input(Vector2.ZERO)
	return false


func _wait_for_transition(world: Node) -> void:
	while world.changing_zone:
		await process_frame
	await physics_frame
	await process_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition

