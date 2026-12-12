extends SceneTree

const MENU := "res://interface/main_menu.tscn"
const SHIFTS := preload("res://global/bartender_schedule.gd")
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
		if not await _verify_rpg(avatar, state, world.CAFE_SITE):
			return
		if not _expect(SHIFTS.regular_window(1, 420) == Vector2i(420, 900)
				and SHIFTS.regular_window(2, 900) == Vector2i(900, 1260)
				and SHIFTS.regular_window(3, 1440) == Vector2i(1260, 1740)
				and not SHIFTS.is_on_duty(3, 1740, Vector2i(-1, -1)),
				"Three shifts retain their boundaries across midnight"):
			return
		world.enter_cafe()
		if not _expect(not world.changing_zone and not city._work_mode, "Work is locked before the contract"):
			return
		for point: Vector3 in [Vector3(0, 0, -6.8), Vector3(8, 0, -7.2), Vector3(18, 0, -8.4),
				Vector3(25.8, 0, -8.6), Vector3(26.0, 0, -17.4), Vector3(26.0, 0, -20.1),
				Vector3(25.6, 0, -22), world.CAFE_SITE + city._orientation.RECEPTION]:
			var arrived: bool = await _walk_to(avatar, point)
			if not _expect(arrived, "Player can walk to %s (from %s)" % [point, avatar.position]):
				return
		city._interact()
		var orientation: Node3D = city._orientation
		if not _expect(orientation.dialog_visible(), "Nearby Bu Ratna opens the hiring conversation"):
			return
		orientation._walk_to_office()
		if not _expect(await _wait_for_dialog(orientation), "Bu Ratna leads the player to the meeting room"):
			return
		if not _expect(orientation.busy and absf(avatar.global_position.y - orientation.THIRD) < 0.1
				and avatar.global_position.distance_to(orientation.CHAIR) < 0.2,
				"The contract is offered upstairs after the lift"):
			return
		await orientation._sign_contract()
		var apron: Node = avatar.get_node_or_null("CharacterVisual/GreenApron")
		if not _expect(state.bartender_employed and state.is_bartender_contract_signed
				and is_instance_valid(apron) and orientation.dialog_visible()
				and avatar.global_position.distance_to(orientation.CASHIER) < 0.2,
				"Signed contract unlocks the apron and briefing back at the cashier"):
			return
		orientation._choose_shift(1)
		await _physics_frames(4)
		city.request_shop_open()
		if not _expect(current_scene == city and city.avatar == avatar and city._work_mode
				and world.active_zone == state.CAFE_ZONE and city._sign_board.text == "OPEN",
				"The shift opens the embedded shop with the same city scene and avatar"):
			return
		var cafe_avatar: CharacterBody3D = avatar
		var cafe_ui: Node = city._cafe._hud
		if not _expect(is_instance_valid(cafe_ui) and cafe_ui.visible and city._tutorial.visible,
				"The original Coffee Shop HUD and first-order tutorial are visible"):
			return
		var roleplay_dock: Control = cafe_ui.get_node("SafeArea/RoleplayControls/RoleplayActionDock")
		var cafe_dock: Control = cafe_ui.get_node("SafeArea/BottomRightMenuDock")
		if not _expect(not roleplay_dock.get_global_rect().intersects(cafe_dock.get_global_rect()),
				"Global controls and Coffee Shop quick access have separate touch targets"):
			return
		var cafe_manager: Node = root.get_node("GameManager")
		if not _expect(cafe_manager.world_time_minutes == state.world_minute, "Coffee Shop uses the same global clock"):
			return
		city._arrivals._customer_timer.stop()
		city._arrivals._walk_in(0)
		var guest: Node3D = city._cafe.get_node_or_null("DistrictArrival")
		if not _expect(is_instance_valid(guest) and guest.global_position.z > 15,
				"The customer starts outdoors in the same district scene"):
			return
		var start: Vector3 = guest.global_position
		await _physics_frames(30)
		if not _expect(guest.global_position.distance_to(start) > 0.5 and guest.global_position.distance_to(start) < 2.2,
				"The outdoor customer advances on foot at walking speed"):
			return
		for _frame: int in range(1500):
			if cafe_manager.active_customer == guest:
				break
			await physics_frame
		if not _expect(cafe_manager.active_customer == guest and guest.global_position.z < 6.0,
				"The same customer joins the original Coffee Shop order flow"):
			return
		for _index: int in range(4):
			cafe_manager.customer_served.emit(null)
		if not _expect(state.bartender_tutorial_orders == 3 and not city._tutorial.visible,
				"The tutorial ends after three completed orders"):
			return
		cafe_manager._grant_player_exp(120)
		if not _expect(state.bartender_level == 2 and state.player_level == 1 and state.player_xp == 120, "Job and player levels advance independently"):
			return
		cafe_avatar.teleport_to(Vector3(-0.8, 0.05, 4.2))
		cafe_avatar.restore_heading(0.4)
		world.cycle_camera()
		var human: Node3D = cafe_avatar.get_node("CharacterVisual/HumanModel")
		var hands: Node3D = cafe_avatar.get_node("CameraPivot/ThirdPersonCamera/FirstPersonHands")
		if not _expect(hands.visible and hands.get_child_count() == 2 and not human.visible,
				"The Coffee Shop FPP presentation displays one pair of hands"):
			return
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
		if not _expect(current_scene.scene_file_path == CITY and world.active_zone == state.CAFE_ZONE, "Continue restores the Coffee Shop within the district"):
			return
		var city: Node3D = current_scene
		var avatar: CharacterBody3D = city.avatar
		var flat := Vector2(avatar.global_position.x, avatar.global_position.z)
		if not _expect(flat.distance_to(Vector2(-0.8, 4.2)) < 0.12 and absf(avatar.rotation.y - 0.4) < 0.12, "Continue restores the exact safe position and yaw"):
			return
		if not _expect(state.camera_mode == "first_person_hands", "Camera choice persists across launch"):
			return
		if not _expect(state.bartender_shift == 1 and state.bartender_tutorial_orders == 3, "Shift and tutorial progress survive a restart"):
			return
		var now: int = state.absolute_world_minute()
		state.skip_to_world_minute(SHIFTS.current_window(1, now, state.bartender_first_shift).y)
		await _physics_frames(4)
		if not _expect(not city._work_mode and city._sign_board.text == "CLOSED", "Ending a shift closes work and customer admissions"):
			return
		for point: Vector3 in [Vector3(0, 0, 4.16), Vector3(0, 0, 6.7)]:
			if not _expect(await _walk_to(avatar, world.CAFE_SITE + point), "The player can leave the front door on foot"):
				return
		if not _expect(current_scene == city and city.avatar == avatar and state.last_zone_id == state.CITY_ZONE,
				"The player keeps the same avatar and updates the city checkpoint when leaving"):
			return
		state.skip_to_world_minute(state.absolute_world_minute() + 1450)
		if not _expect(city._duty and city._sign_board.text == "OPEN",
				"A missed shift opens on a later arrival without reopening completed shifts"):
			return
		if not _expect(state.end_bartender_contract() == OK and not state.bartender_employed
				and state.is_bartender_contract_signed and state.bartender_level == 2,
				"Former bartenders retain career progression"):
			return
		city._orientation.start_interview()
		if not _expect(city._orientation.dialog_visible(), "Former bartenders can apply again"):
			return
		for slot: int in range(2):
			var path: String = "user://roleplay_verification_%d.cfg" % slot
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		print("ROLEPLAY_RESTART_OK")
		quit()


func _wait_for_dialog(orientation: Node3D) -> bool:
	for _frame: int in range(3400):
		if orientation.dialog_visible():
			return true
		await physics_frame
	return false


func _verify_rpg(avatar: CharacterBody3D, state: Node, site: Vector3) -> bool:
	var animations: AnimationPlayer = avatar._animation_player
	for clip: String in ["HoldWalk", "CrouchIdle", "CrouchWalk", "ProneIdle", "ProneWalk", "Drop", "Put", "Throw", "Use"]:
		if not _expect(animations.has_animation("HumanArmature|Man_Rpg" + clip), "Imported Blender clip: " + clip):
			return false
	if not _expect(is_instance_valid(avatar._pack) and avatar._right_hand >= 0
			and avatar._rig.find_bone("Palm.L") >= 0, "Backpack and the right/left hand rig are available"):
		return false
	await _physics_frames(12)
	var y: float = avatar.position.y
	avatar.jump()
	await _physics_frames(17)
	if not _expect(avatar.position.y - y > 0.35, "Jump lifts the shared avatar"):
		return false
	await _physics_frames(56)
	if not _expect(avatar.is_on_floor(), "Jump lands on the original floor"):
		return false
	for posture: String in ["crouch", "prone"]:
		avatar.cycle_stance(posture)
		await _physics_frames(28)
		if not _expect(avatar.stance == posture and avatar._stance_camera_offset < -0.23,
				"Avatar stance and camera lower for " + posture):
			return false
		var rig: Skeleton3D = avatar._rig
		var head: Vector3 = (rig.global_transform * rig.get_bone_global_pose(avatar._head)).origin
		var head_height: float = head.y - avatar.global_position.y
		if not _expect(head_height > (0.12 if posture == "prone" else 0.85), "Head stays above the floor while " + posture):
			return false
		var initial: Vector3 = avatar.position
		avatar.set_move_input(Vector2(0, 1))
		await _physics_frames(16)
		avatar.set_move_input(Vector2.ZERO)
		if not _expect(initial.distance_to(avatar.position) > 0.10, "Movement remains available while " + posture):
			return false
	avatar.cycle_stance("prone")
	await _physics_frames(26)
	var initial_time: int = state.world_minute
	state._clock_fraction = 0.0
	state.advance_clock(0.999)
	if not _expect(state.world_minute == initial_time, "A partial second does not advance the clock"):
		return false
	state.advance_clock(0.001)
	if not _expect(state.world_minute == (initial_time + 1) % 1440,
			"Clock advances one in-game minute per second"):
		return false
	avatar.teleport_to(Vector3(1.31, 0.06, -0.32) - site)
	avatar.restore_heading(PI)
	await _physics_frames(12)
	avatar.pickup()
	if not _expect(avatar.held_item() == "water_bottle" and not state.equipment["drops"].has("hub_bottle"),
			"Pickup moves the item from the world to the right hand"):
		return false
	avatar.perform("Use")
	await _physics_frames(70)
	avatar.perform("Put")
	await _physics_frames(70)
	if not _expect(avatar.held_item().is_empty() and state.equipment["drops"].size() == 4, "Put returns the item to the world"):
		return false
	await _physics_frames(4)
	avatar.pickup()
	avatar.store_held()
	if not _expect(int(state.equipment["inventory"].get("water_bottle", 0)) == 1,
			"The held item can be placed in the backpack"):
		return false
	avatar.use_from_inventory("water_bottle")
	await _physics_frames(65)
	if not _expect(avatar.held_item() == "water_bottle", "Inventory Use equips the item"):
		return false
	avatar.store_held()
	avatar.drop_from_inventory("water_bottle")
	await _physics_frames(105)
	if not _expect(not state.equipment["inventory"].has("water_bottle") and state.equipment["drops"].size() == 4,
			"Backpack Drop plays and creates a collectible object"):
		return false
	await _physics_frames(50)
	avatar.pickup()
	if not _expect(avatar.held_item() == "water_bottle", "Dropped bottle can be picked up again"):
		return false
	var previous_ids: Array = state.equipment["drops"].keys()
	avatar.perform("Throw")
	await _physics_frames(30)
	var thrown: RigidBody3D
	for id: String in state.equipment["drops"]:
		if id not in previous_ids:
			thrown = avatar._loose_items.get(id) as RigidBody3D
	if not _expect(is_instance_valid(thrown) and not thrown.freeze and thrown.linear_velocity.length() > 2.0,
			"Throw spawns a rigid body with forward momentum"):
		return false
	await _physics_frames(50)
	if not _expect(avatar.held_item().is_empty() and state.equipment["drops"].size() == 4, "Throw releases the item"):
		return false
	avatar.teleport_to(Vector3(0.0, 0.08, 0.0) - site)
	avatar.restore_heading(PI)
	await _physics_frames(8)
	return true


func _physics_frames(frames: int) -> void:
	for _frame: int in range(frames):
		await physics_frame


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

