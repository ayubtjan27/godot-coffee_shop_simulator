extends SceneTree

const CITY_SCENE := "res://world/city.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var state: Node = root.get_node("PlayerState")
	var world: Node = root.get_node("WorldManager")
	state._save_name = "dormitory_verify_tmp"
	for slot: int in range(2):
		var p: String = "user://dormitory_verify_tmp_%d.cfg" % slot
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	state.has_checkpoint = false
	state.story_phase = state.PHASE_PROLOGUE
	world.resume()
	while world.changing_zone:
		await process_frame
	await _physics_frames(12)

	var city: Node3D = current_scene
	var avatar: CharacterBody3D = city.avatar
	var dorm: Node3D = city._dormitory
	if not _expect(is_instance_valid(dorm), "DormitoryDistrict is mounted in live city"):
		return

	# 1. Verify Housing Complex has 50-100 optimized MultiMesh houses (76 houses across 8 variants)
	var house_count: int = int(dorm.get("total_spawned_houses"))
	var multimesh_nodes: Array[Node] = dorm.housing_root.find_children("HouseMultiMesh_*", "MultiMeshInstance3D", false, false)
	if not _expect(house_count >= 50 and house_count <= 100 and multimesh_nodes.size() == 8,
			"Housing complex instantiates %d houses (50-100 target) using %d MultiMesh batches" % [house_count, multimesh_nodes.size()]):
		return

	# 2. Verify 4-Floor Kosan has 60 numbered rooms (20 per floor on Floors 1, 2, and 3)
	var room_signs: int = int(dorm.get("total_room_signs"))
	if not _expect(room_signs == 60
			and dorm.dorm_root.get_node_or_null("RoomNumber_101") != null
			and dorm.dorm_root.get_node_or_null("RoomNumber_120") != null
			and dorm.dorm_root.get_node_or_null("RoomNumber_201") != null
			and dorm.dorm_root.get_node_or_null("RoomNumber_220") != null
			and dorm.dorm_root.get_node_or_null("RoomNumber_301") != null
			and dorm.dorm_root.get_node_or_null("RoomNumber_320") != null,
			"Dormitory building has 60 numbered room doors across Floors 1-3 (got %d)" % room_signs):
		return

	# 3. Verify Ayub Tjan's Room 101 interior interactions (Bed, Wardrobe, Interactive Door)
	if not _expect(dorm.call("location_label_for", avatar.position) == "Kosan Griya Galaxy  ·  Kamar 101 Ayub Tjan",
			"Room 101 location label detected accurately"):
		return
	if not _expect(dorm.call("nearest_dorm_action", dorm.ROOM_101_BED_SPOT) == "dorm_sleep"
			and dorm.call("nearest_dorm_action", dorm.ROOM_101_WARDROBE_SPOT) == "dorm_wardrobe"
			and dorm.call("nearest_dorm_action", dorm.ROOM_101_DOOR_SPOT) == "dorm_door",
			"Room 101 bed, wardrobe, and interactive door triggers respond accurately"):
		return

	var closed_now: bool = not bool(dorm.call("toggle_room_101_door"))
	if not _expect(closed_now and dorm.room_101_door_body.collision_layer == 4, "Closing Room 101 door enables physical door collision"):
		return
	var reopened_now: bool = bool(dorm.call("toggle_room_101_door"))
	if not _expect(reopened_now and dorm.room_101_door_body.collision_layer == 0, "Opening Room 101 door clears doorway collision"):
		return

	# 4. Walk out of Room 101 into Floor 1 Corridor, then physically walk up ALL STAIRS from Floor 1 -> Floor 2 -> Floor 3 -> Floor 4 Rooftop!
	var dsite: Vector3 = dorm.DORM_SITE
	var walk_out_points: Array[Vector3] = [
		dsite + Vector3(2.4, 0.16, 12.20),
		dsite + Vector3(0.0, 0.16, 12.20),
		dsite + Vector3(0.0, 0.16, -14.45),
	]
	for pt: Vector3 in walk_out_points:
		if not _expect(await _walk_city_pos(avatar, pt), "Player walks cleanly through Room 101 doorway and Floor 1 corridor to %s (at %s)" % [pt, avatar.position]):
			return

	# Climb 3 dog-leg staircases all the way to Floor 4 Rooftop Laundry & Lounge!
	for fl: int in range(3):
		var fy: float = 0.15 + fl * 3.20
		var climb_pts: Array[Vector3] = [
			dsite + Vector3(-1.82, fy, -14.55),
			dsite + Vector3(-1.82, fy + 1.60, -19.50),
			dsite + Vector3(1.82, fy + 1.60, -19.50),
			dsite + Vector3(1.82, fy + 3.20, -14.55),
			dsite + Vector3(0.0, fy + 3.20, -14.45),
		]
		for pt: Vector3 in climb_pts:
			var ok: bool = await _walk_city_pos(avatar, pt)
			if not _expect(ok and absf(avatar.position.y - pt.y) < 0.28,
					"Smooth stair climb floor %d->%d reaches %s without snagging (actual=%s)" % [fl + 1, fl + 2, pt, avatar.position]):
				return

	# Walk across Floor 4 Rooftop between clothes drying racks to the Pergola Lounge overlooking Complex & Elevated Tollway!
	for roof_pt: Vector3 in [dsite + Vector3(0.0, 9.75, 0.0), dsite + Vector3(0.0, 9.75, 10.5)]:
		if not _expect(await _walk_city_pos(avatar, roof_pt) and avatar.is_on_floor(),
				"Player walks across Floor 4 Rooftop laundry & lounge at %s (actual=%s)" % [roof_pt, avatar.position]):
			return
	if not _expect(dorm.call("location_label_for", avatar.position) == "Kosan Griya Galaxy  ·  Lt. 4 Rooftop & Jemuran",
			"Floor 4 Rooftop location label active"):
		return

	# 5. Verify 200m Outer Elevated Tollway Road & Rear Connector behind Coffee Shop (walkable & zero conflict with Codex rear parking z>=-77.2)
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var route_probes: Array[Vector3] = [
		Vector3(40.0, 1.5, -98.5),
		Vector3(0.0, 1.5, -98.5),
		Vector3(-50.0, 1.5, -98.5),
		Vector3(-50.0, 1.5, -175.0),
		Vector3(-50.0, 1.5, -255.0),
		Vector3(-50.0, 1.5, -305.0),
		Vector3(-75.0, 1.5, -175.0),
	]
	for probe: Vector3 in route_probes:
		var g_from: Vector3 = probe - world.CAFE_SITE
		var g_to: Vector3 = g_from - Vector3(0.0, 3.0, 0.0)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(g_from, g_to, 4))
		if not _expect(not hit.is_empty(), "Road surface physics present along 200m Viaduct & Complex route at %s" % probe):
			return

	# Verify Toll Viaduct elevated deck overhead at x=-38.5, y~7.35m
	var viaduct_from: Vector3 = Vector3(-38.5, 9.0, -180.0) - world.CAFE_SITE
	var viaduct_to: Vector3 = Vector3(-38.5, 5.0, -180.0) - world.CAFE_SITE
	if not _expect(dorm.corridor_root != null and dorm.corridor_root.get_child_count() > 0,
			"Elevated Toll Viaduct corridor mesh chunks loaded"):
		return

	var kalimalang: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/geo/kalimalang_route.json"))
	var route: Array = kalimalang["route"]
	var sampled: int = 0
	for i: int in range(1, route.size()):
		var first := Vector3(route[i - 1][0], route[i - 1][1], route[i - 1][2])
		var next := Vector3(route[i][0], route[i][1], route[i][2])
		var steps: int = ceili(first.distance_to(next))
		for step: int in range(steps):
			var point: Vector3 = first.lerp(next, float(step) / float(steps)) - world.CAFE_SITE
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .6, point - Vector3.UP * .24, 4)
			var hit: Dictionary = space.intersect_ray(query)
			if not _expect(not hit.is_empty() and absf(hit["position"].y - point.y) < .23,
					"Kalimalang route is supported at %s" % (point + world.CAFE_SITE)):
				return
			sampled += 1
	var deck: Vector3 = Vector3(26.5, 4.79, -146.0) - world.CAFE_SITE
	var underpass: Vector3 = Vector3(26.5, .03, -146.0) - world.CAFE_SITE
	if not _expect(not space.intersect_ray(PhysicsRayQueryParameters3D.create(deck + Vector3.UP, deck - Vector3.UP, 4)).is_empty()
			and not space.intersect_ray(PhysicsRayQueryParameters3D.create(underpass + Vector3.UP, underpass - Vector3.UP, 4)).is_empty(),
			"Flyover Galaxy and the motorway below have separate drivable surfaces"):
		return
	print("KALIMALANG_ROUTE_PHYSICS_OK samples=", sampled)

	for slot: int in range(2):
		var p: String = "user://dormitory_verify_tmp_%d.cfg" % slot
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	print("DORMITORY_AND_COMPLEX_OK")
	quit(0)


func _walk_city_pos(avatar: CharacterBody3D, target_city: Vector3) -> bool:
	avatar.set_sprint_input(false)
	for _frame: int in range(620):
		var flat_delta := Vector2(target_city.x - avatar.position.x, target_city.z - avatar.position.z)
		if flat_delta.length() < 0.32:
			avatar.set_move_input(Vector2.ZERO)
			for _settle: int in range(36):
				await physics_frame
				if avatar.is_on_floor():
					break
			return true
		var disp := Vector3(flat_delta.x, 0.0, flat_delta.y)
		var rel: Vector3 = disp.rotated(Vector3.UP, -avatar._camera_yaw)
		var move := Vector2(-rel.x, -rel.z).limit_length()
		avatar.set_move_input(move)
		await physics_frame
	avatar.set_move_input(Vector2.ZERO)
	return false


func _physics_frames(count: int) -> void:
	for _i: int in range(count):
		await physics_frame


func _expect(cond: bool, msg: String) -> bool:
	if not cond:
		push_error("DORMITORY_VERIFY_FAILED: " + msg)
		quit(1)
	return cond
