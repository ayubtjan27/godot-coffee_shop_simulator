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
		var atlas: CanvasLayer = city._district_map
		if not _expect(atlas._mini.roads.size() > 100 and city.find_child("GalaxyRoadNetwork", true, false) != null,
				"Galaxy data is shared by the in-game map and playable district"):
			return
		atlas._toggle()
		atlas._set_waypoint(atlas.CAFE_POINT)
		if not _expect(atlas.is_open() and avatar._block_manual_movement and atlas._mini.waypoint == Vector2(world.CAFE_SITE.x, world.CAFE_SITE.z),
				"The map pin tracks the real Coffee Shop placement and map input doesn't move the avatar"):
			return
		atlas._toggle()
		if not _expect(city._arrivals._active_motorcycles > 0 and city._arrivals._pedestrians > 0,
				"Motorcycles and pedestrians appear on the Coffee Shop corridor before the business opens"):
			return
		if not await _verify_melati(city, avatar, world.CAFE_SITE):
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
				Vector3(25.6, 0, -22), world.CAFE_SITE + Vector3(0, 0, 6.17),
				world.CAFE_SITE + Vector3(0, 0, 3.91)]:
			var arrived: bool = await _walk_to(avatar, point)
			if not _expect(arrived, "Player can walk to %s (from %s)" % [point, avatar.position]):
				return
		if not _verify_campus_collision(city) or not _verify_campus_car_clearance(city) or not await _verify_basement_ramp(city, avatar, world):
			return
		if not await _verify_public_lift(city, avatar, world):
			return
		for point: Vector3 in [Vector3(-5.69, 0, 3.91), Vector3(-5.74, 0, .52), Vector3(-5.73, 0, -.38)]:
			if not _expect(await _walk_to(avatar, world.CAFE_SITE + point),
					"Player reaches Bu Ratna by the west gallery door at %s, from %s" % [point, avatar.global_position]):
				return
		city._interact()
		var orientation: Node3D = city._orientation
		if not _expect(orientation.dialog_visible(), "Nearby Bu Ratna opens the hiring conversation"):
			return
		await process_frame
		var conversation: CanvasLayer = orientation._conversation
		var layout: Vector2 = root.get_visible_rect().size
		if not _expect(conversation._speech.position.y > layout.y * .75 and conversation._choice_card.position.x > layout.x * .58
				and conversation._choice_card.position.y < layout.y * .25 and conversation._portrait.visible
				and conversation._portrait_world.transparent_bg and not conversation._faces.is_empty(),
				"Dialogue is at the bottom, choices at top right, and the talking portrait has a transparent viewport"):
			return
		while conversation._page < conversation._pages.size() - 1:
			conversation._options_box.get_child(0).pressed.emit()
		conversation._options_box.get_child(0).pressed.emit()
		if not _expect(await _wait_for_dialog(orientation), "Bu Ratna leads the player to the meeting room"):
			return
		if not _expect(orientation.busy and absf(avatar.global_position.y - orientation.FOURTH) < 0.1
				and avatar.global_position.distance_to(orientation.CHAIR) < 0.2 and root.get_camera_3d() == orientation._meeting_camera,
				"The contract is offered on floor four after the lift and bridge"):
			return
		conversation._options_box.get_child(0).pressed.emit()
		if not _expect(conversation._prompt.text == "Tanda tangan kontrak?" and not state.bartender_employed,
				"Reviewing the contract opens a separate confirmation without signing"):
			return
		await orientation._sign_contract()
		if not _expect(state.bartender_employed and state.is_bartender_contract_signed
				and not avatar._uniform_active and orientation.dialog_visible()
				and avatar.global_position.distance_to(orientation.CASHIER) < 0.2,
				"Signed contract unlocks the briefing and the player keeps their casual outfit until work starts"):
			return
		orientation._choose_shift(1)
		await _physics_frames(4)
		conversation._options_box.get_child(0).pressed.emit()
		if not _expect(conversation._detail_card.visible and conversation._detail_card.position.x < layout.x * .35
				and not orientation.dialog_visible(),
				"Employment details open separately on the left after selecting a shift"):
			return
		conversation.close()
		city.request_shop_open()
		if not _expect(current_scene == city and city.avatar == avatar and city._work_mode
				and world.active_zone == state.CAFE_ZONE and city._sign_board.text == "OPEN",
				"The shift opens the embedded shop with the same city scene and avatar"):
			return
		if not _expect(city._public_access.can_travel(1, 3) and city._public_access.can_travel(1, 4),
				"On-shift staff can use the elevator for the staff and inspection floors"):
			return
		var apron: MeshInstance3D = avatar._visual_root.find_child("GreenApron*", true, false) as MeshInstance3D
		if not _expect(avatar._uniform_active and is_instance_valid(apron),
				"The modular Blender apron is equipped only in work mode"):
			return
		if not _expect(avatar.to_local(apron.to_global(apron.get_aabb().get_center())).z > 0.08,
				"The apron hangs in front of the player"):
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
		cafe_ui._open_customer_dialogue(guest)
		await _physics_frames(25)
		var guest_dialogue: CanvasLayer = cafe_ui._customer_conversation
		if not _expect(guest_dialogue.is_conversation_open() and avatar._block_manual_movement
				and guest_dialogue._dialogue.visible_characters > 0 and not guest_dialogue._faces.is_empty(),
				"The same customer uses the reusable layout and has a moving portrait"):
			return
		cafe_ui._close_customer_dialogue()
		if not _expect(not avatar._block_manual_movement and cafe_manager.active_customer == guest,
				"Ending conversation restores movement and preserves the pending order"):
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
		if not _expect(not city._work_mode and not avatar._uniform_active and city._sign_board.text == "CLOSED",
				"Ending a shift restores the casual outfit and closes customer admissions"):
			return
		if not _expect(city._public_access.can_travel(1, 0) and city._orientation._manager_returning,
				"Staff regain lift access after closing and Bu Ratna patrols in the afternoon"):
			return
		if not await _verify_staff_stair(city, avatar, world) or not await _verify_staff_lift(city, avatar, world):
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
		while city._orientation._manager_returning:
			await physics_frame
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


func _verify_public_lift(city: Node3D, avatar: CharacterBody3D, world: Node) -> bool:
	var access: Node3D = city._public_access
	var lobby_entry: Array[Vector3] = [Vector3(.8, 0, 2.25), Vector3(3.80, 0, 2.23), access.CALL_POINT]
	for point: Vector3 in lobby_entry:
		if not _expect(await _walk_to(avatar, world.CAFE_SITE + point),
				"Visitor can walk to the lobby lift at %s from %s" % [point, avatar.global_position]):
			return false
	if not _expect(access.request(), "A visitor can open the elevator floor selector"):
		return false
	if not _expect(access._floor_buttons[3].disabled and access._floor_buttons[4].disabled
			and not access._floor_buttons[5].disabled, "Visitors can reach the rooftop, with staff and inspection stops restricted"):
		return false
	for index: int in [0, 2, 5, 1]:
		await access.travel(index)
		await _physics_frames(8)
		if not _expect(access.floor_index == index and avatar.is_on_floor()
				and absf(avatar.global_position.y - access.FLOORS[index]) < .15,
				"Lift has a walkable landing at %s (player at %s)" % [access.TITLES[index], avatar.global_position]):
			return false
		var at: Vector3 = access.CALL_POINT + Vector3.UP * access.FLOORS[index]
		var walk: Array[Vector3] = []
		match index:
			0:
				walk = [at + Vector3.LEFT * 2.2, at]
			2:
				walk = [Vector3(3.80, 3.20, 3.22), Vector3(-3.95, 3.20, 3.22), Vector3(3.80, 3.20, 3.22), at]
			5:
				walk = [Vector3(3.76, 13.05, .58), Vector3(.3, 13.05, -.25), Vector3(3.76, 13.05, .58), at]
				if not _expect(absf(access._staff_doors[1].position.y - access.STAFF_ROOM.y) < .02,
						"Rooftop is reached through the public corridor while the staff room stays locked"):
					return false
		for point: Vector3 in walk:
			if not _expect(await _walk_to(avatar, world.CAFE_SITE + point),
					"Public landing connects at %s (player at %s)" % [point, avatar.global_position]):
				return false
	for point: Vector3 in [Vector3(3.78, 0, 2.23), Vector3(.8, 0, 2.25), Vector3(0, 0, 3.91)]:
		if not _expect(await _walk_to(avatar, world.CAFE_SITE + point), "Return from lift to entrance"):
			return false
	return true


func _verify_campus_collision(city: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var paths: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(8.28,1.15,11.52), Vector3(8.28,1.15,-39)]),
		PackedVector3Array([Vector3(10.92,1.15,-39), Vector3(10.92,1.15,11.52)]),
		PackedVector3Array([Vector3(8.23,1.15,15.13), Vector3(14.8,1.15,15.13)]),
		PackedVector3Array([Vector3(0,1.15,-5.8), Vector3(0,1.15,-32.5)]),
		PackedVector3Array([Vector3(3.29,.55,-4.6), Vector3(3.29,.55,-8.24)]),
		PackedVector3Array([Vector3(0,1.15,-23.91), Vector3(-3.47,1.15,-23.91)]),
		PackedVector3Array([Vector3(0,1.15,-23.91), Vector3(4.35,1.15,-23.91)]),
		PackedVector3Array([Vector3(7.88,1.15,-11.70), Vector3(3.55,1.15,-11.70)]),
		PackedVector3Array([Vector3(0,4.35,-5.8), Vector3(0,4.35,-9.2)]),
		PackedVector3Array([Vector3(-5.56,10.85,-5), Vector3(-5.56,10.85,-29.2)]),
		PackedVector3Array([Vector3(-5.56,10.85,-29.2), Vector3(-12.63,10.85,-29.2)]),
	]
	for path: PackedVector3Array in paths:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(path[0], path[1], 20))
		if not _expect(hit.is_empty(), "Walkway or drive lane from %s to %s stays clear: %s" % [path[0], path[1], hit.get("collider")]):
			return false
	var locked: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(-12.56,10.86,-29.2), Vector3(-13.62,10.86,-29.2), 4))
	return _expect(not locked.is_empty(), "The bridge connects to a physically locked Manager entrance")


func _car_clearance_shape(profile: PackedVector2Array, bottom: float, top: float) -> ConvexPolygonShape3D:
	var vertices := PackedVector3Array()
	for point: Vector2 in profile:
		vertices.append(Vector3(point.x, bottom, point.y))
		vertices.append(Vector3(point.x, top, point.y))
	var hull := ConvexPolygonShape3D.new()
	hull.points = vertices
	return hull


func _verify_campus_car_clearance(city: Node3D) -> bool:
	var arrivals: Node3D = city._arrivals
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var hulls: Array[ConvexPolygonShape3D] = [
		_car_clearance_shape(PackedVector2Array([Vector2(-.74,-2.08), Vector2(.74,-2.08), Vector2(.884,-1.88),
			Vector2(.907,-1.31), Vector2(.908,1.27), Vector2(.857,1.89), Vector2(.73,2.08),
			Vector2(-.73,2.08), Vector2(-.857,1.89), Vector2(-.908,1.27), Vector2(-.907,-1.31), Vector2(-.884,-1.88)]), .235, .91),
		_car_clearance_shape(PackedVector2Array([Vector2(-.74,-1.69), Vector2(.74,-1.69), Vector2(.76,.94), Vector2(-.76,.94)]), .91, 1.55),
		_car_clearance_shape(PackedVector2Array([Vector2(-1.033,.63), Vector2(1.033,.63), Vector2(1.033,.85), Vector2(-1.033,.85)]), .91, 1.11),
	]
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 20
	var car_forward := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for trip: String in ["dropoff", "parking", "basement"]:
		var path: PathFollow3D = arrivals._campus_follower("ClearanceCheck", arrivals._campus_points(trip))
		if trip == "basement":
			path.rotation_mode = PathFollow3D.ROTATION_XYZ
		var route: Path3D = path.get_parent() as Path3D
		var length: float = route.curve.get_baked_length()
		var last_heading := Vector3.ZERO
		for index: int in range(ceili(length / .10) + 1):
			path.progress = minf(index * .10, length)
			query.transform = path.global_transform * car_forward
			var heading: Vector3 = query.transform.basis.z
			if index > 0 and not _expect(last_heading.angle_to(heading) < deg_to_rad(6.5),
					"The %s car follows a continuous turn at %s" % [trip, path.global_position]):
				route.queue_free()
				return false
			last_heading = heading
			for hull: ConvexPolygonShape3D in hulls:
				query.shape = hull
				var hits: Array[Dictionary] = space.intersect_shape(query, 1)
				if not hits.is_empty():
					_expect(false, "The %s car clips %s at %s" % [trip, hits[0].collider.name, path.global_position])
					route.queue_free()
					return false
		route.queue_free()
	return true


func _verify_basement_ramp(city: Node3D, avatar: CharacterBody3D, world: Node) -> bool:
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var sign: Label3D = city._public_access.get_node("BasementRampSign")
	var parking_side := Vector3(0, 1.56, -41.95) - sign.global_position
	if not _expect(sign.global_basis.z.dot(parking_side.normalized()) > .85 and not sign.double_sided,
			"The front of the B1 ramp sign faces the rear parking approach"):
		return false
	for x: float in [-10.95,-8.48]:
		for sample: Vector2 in [Vector2(-36,-.60), Vector2(-28.55,-1.56), Vector2(-20,-2.67)]:
			var from := Vector3(x,.52,sample.x)
			var to := Vector3(x,-3.5,sample.x)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 4))
			if not _expect(not hit.is_empty() and absf((hit.get("position", from) as Vector3).y-sample.y) < .1,
					"Basement lanes remain open to the sloping surface at %s rather than hitting the district ground" % from):
				return false
	var saved := avatar.global_position
	var yaw := avatar.rotation.y
	avatar.teleport_to(Vector3(-10.45,.08,-42.48))
	await _physics_frames(8)
	for point: Vector3 in [Vector3(-10.45,-.60,-36), Vector3(-10.45,-3.12,-15.9),
			Vector3(-10.45,-3.13,-2.11), Vector3(3.83,-3.13,-2.11), Vector3(3.83,-3.13,3.66)]:
		if not _expect(await _walk_to(avatar, world.CAFE_SITE + point) and absf(avatar.global_position.y-point.y) < .18,
				"Player can walk from parking through the ramp into B1 at %s (player at %s)" % [point, avatar.global_position]):
			return false
	var camera_mode: String = avatar.get_camera_view_mode()
	var camera_zoom: float = avatar._camera_distance
	var camera_pitch: float = avatar._camera_pitch
	avatar.teleport_to(Vector3(6.12, -3.13, -1.85))
	avatar._camera_pitch = 0.0
	avatar.apply_camera_settings({"view_mode": "third_person_follow", "zoom_distance": 3.0})
	avatar.restore_heading(-PI / 2)
	await _physics_frames(36)
	if not _expect(avatar.tpp_wall_avoidance and avatar._camera_clearance(Vector3.FORWARD, 3.0) < .70
			and avatar._effective_camera_distance > 1.9 and is_equal_approx(avatar._camera_yaw, -PI / 2),
			"B1 chase camera finds room along the wall while keeping the player's steering heading"):
		return false
	avatar.teleport_to(Vector3(0.0, -3.13, -1.85))
	await _physics_frames(36)
	if not _expect(is_zero_approx(avatar._tpp_wall_yaw) and avatar._effective_camera_distance > 2.8,
			"B1 chase camera returns to the selected orbit in the open aisle"):
		return false
	avatar._camera_pitch = camera_pitch
	avatar.apply_camera_settings({"view_mode": camera_mode, "zoom_distance": camera_zoom})
	avatar.teleport_to(saved)
	avatar.restore_heading(yaw)
	await _physics_frames(4)
	return true


func _verify_staff_lift(city: Node3D, avatar: CharacterBody3D, world: Node) -> bool:
	var access: Node3D = city._public_access
	var saved: Vector3 = avatar.global_position
	var yaw: float = avatar.rotation.y
	avatar.teleport_to(access.CALL_POINT + Vector3.UP * .05)
	await _physics_frames(8)
	for index: int in [3, 4]:
		await access.travel(index)
		await _physics_frames(8)
		if not _expect(access.floor_index == index and avatar.is_on_floor(), "Staff lift has a walkable landing on %s" % access.TITLES[index]):
			return false
	if not _expect(await _walk_to(avatar, world.CAFE_SITE + Vector3(3.7,9.72,-3.1))
			and await _walk_to(avatar, world.CAFE_SITE + Vector3(-5.56,9.72,-3.1))
			and await _walk_to(avatar, world.CAFE_SITE + Vector3(-5.56,9.72,-29.2))
			and await _walk_to(avatar, world.CAFE_SITE + Vector3(-12.61,9.72,-29.2))
			and avatar.is_on_floor(), "Staff can walk across the inspection gallery and the bridge"):
		return false
	world.save_checkpoint()
	var state: Node = root.get_node("PlayerState")
	if not _expect(state.last_zone_id == state.CITY_ZONE and absf(state.last_position.y - 9.72) < .16,
			"Upper floor checkpoints stay within the supported city snapshot schema"):
		return false
	avatar.teleport_to(saved)
	avatar.restore_heading(yaw)
	await _physics_frames(4)
	return true


func _verify_staff_stair(city: Node3D, avatar: CharacterBody3D, world: Node) -> bool:
	var saved: Vector3 = avatar.global_position
	var facing: float = avatar.rotation.y
	var access: Node3D = city._public_access
	avatar.teleport_to(access.STAFF_STAIR + Vector3(0, .08, -.68))
	await _physics_frames(12)
	for point: Vector3 in [Vector3(-5.79, 6.42, 4.06), Vector3(-4.32, 6.42, 4.04),
			Vector3(-4.32, 6.42, .37), Vector3(-4.88, 6.42, -1.46), Vector3(-4.88, 6.42, -2.77)]:
		var arrived: bool = await _walk_to(avatar, world.CAFE_SITE + point)
		if not _expect(arrived and absf(avatar.global_position.y - point.y) < .28,
				"Staff can take the stairs into their room at %s (player at %s)" % [point, avatar.global_position]):
			return false
	avatar.teleport_to(saved)
	avatar.restore_heading(facing)
	await _physics_frames(4)
	return true


func _verify_melati(city: Node3D, avatar: CharacterBody3D, site: Vector3) -> bool:
	var neighborhood: Node3D = city.find_child("MelatiNeighborhood", true, false) as Node3D
	if not _expect(is_instance_valid(neighborhood), "Melati is part of the live city scene"):
		return false
	var lane: Path3D = neighborhood.get_node("InnerTrafficLane")
	var rider: PathFollow3D = lane.get_child(0)
	var preceding: float = rider.progress
	await _physics_frames(22)
	if not _expect(rider.progress > preceding + 0.5 and rider.has_node("CityScooter/Rider")
			and neighborhood.get_node("ParkPromenade").get_child_count() == 3,
			"Helmeted NPCs drive the scooter route and pedestrians populate the promenade"):
		return false
	for point: Vector3 in [Vector3(0, 0, 7.9), Vector3(8, 0, 8.15), Vector3(15, 0, 8.4),
			Vector3(24.1, 0, 8.4), Vector3(24.1, 0, 19.8), Vector3(31.6, 0, 20.0)]:
		var arrived: bool = await _walk_to(avatar, point)
		if not _expect(arrived, "Player can walk from Central Hall into Melati Park at %s (from %s)" % [point, avatar.position]):
			return false
	avatar.teleport_to(Vector3(0, .08, 0) - site)
	avatar.restore_heading(PI)
	await _physics_frames(8)
	return true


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

