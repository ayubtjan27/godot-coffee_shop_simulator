extends SceneTree


func _initialize() -> void:
	call_deferred("_test_hud_layout")


func _test_hud_layout() -> void:
	if int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) != 0:
		push_error("Android orientation is not set to landscape.")
		quit(1)
		return

	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://scripts/game_manager.gd") as GDScript).new()
		manager.name = "GameManager"
		root.add_child(manager)
	var generated_order: Dictionary = manager.call("_create_order")
	var generated_steps: Array = generated_order.get("steps", [])
	var has_bean_step := false
	var has_milk_variant_step := false
	for step in generated_steps:
		has_bean_step = has_bean_step or step.get("kind", "") == "beans"
		has_milk_variant_step = has_milk_variant_step or step.get("kind", "") == "milk_type"
	if str(generated_order.get("coffee_bean", "")).is_empty() or not has_bean_step:
		push_error("Generated customer orders should include a coffee-bean choice.")
		quit(1)
		return
	if not str(generated_order.get("milk_type", "")).is_empty() and not has_milk_variant_step:
		push_error("Milk-based customer orders should include a milk-variant choice.")
		quit(1)
		return

	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var player_scene := load("res://scenes/characters/barista.tscn") as PackedScene
	var player := player_scene.instantiate() as CharacterBody3D
	root.add_child(player)
	hud.call("set_barista", player)
	await process_frame
	var respawn_button := hud.get("_respawn_button") as Button
	var academy_panel := hud.get("_academy_panel") as Control
	var academy_step_label := hud.get("_academy_step_label") as Label
	if (
		respawn_button == null
		or respawn_button.text != "RESPAWN"
		or respawn_button.get_theme_font_size("font_size") < 15
		or academy_panel.anchor_right - academy_panel.anchor_left < 0.5
		or academy_step_label.get_theme_font_size("font_size") < 16
	):
		push_error("The respawn action and enlarged, readable Android pop-ups should be present.")
		quit(1)
		return
	player.teleport_to(Vector3(30.0, 0.0, 30.0))
	respawn_button.emit_signal("pressed")
	if player.global_position.distance_to(Vector3(0.0, 0.02, 4.1)) > 0.01:
		push_error("The dedicated HUD respawn button should restore the barista at the main entrance.")
		quit(1)
		return
	player.global_position = Vector3(0, 0, 4.2)
	var cashier_position: Vector3 = manager.get_script().get_script_constant_map()["STATION_POSITIONS"]["cashier"]
	var cashier_route: Array = player.call("_route_to_target", cashier_position)
	if (
		cashier_route.size() != 4
		or cashier_route[0].x > -5.5
		or cashier_route[1].x != cashier_route[0].x
		or cashier_route[1].z > -2.5
		or cashier_route[2].x != cashier_position.x
		or cashier_route[2].z != cashier_route[1].z
	):
		push_error("The cashier route should go around the left end before entering the bartender side.")
		quit(1)
		return
	var mezzanine_route: Array = player.call(
		"_route_to_target",
		Vector3(3.4, 3.2, -4.8)
	)
	if mezzanine_route.size() != 8 or mezzanine_route[0].distance_to(Vector3(4.25, 0.0, 2.45)) > 0.1:
		push_error("Auto movement to the mezzanine should use the current interior stair entrance.")
		quit(1)
		return
	if (
		mezzanine_route[1].distance_to(Vector3(4.25, 1.65, -1.25)) > 0.1
		or mezzanine_route[2].distance_to(Vector3(2.2, 3.2, -1.25)) > 0.1
		or mezzanine_route[3].distance_to(Vector3(1.7, 3.2, -1.25)) > 0.1
		or mezzanine_route[4].distance_to(Vector3(1.7, 3.2, -2.65)) > 0.1
		or mezzanine_route[5].distance_to(Vector3(3.4, 3.2, -2.65)) > 0.1
		or mezzanine_route[6].distance_to(Vector3(3.4, 3.2, -3.2)) > 0.1
	):
		push_error("The mezzanine route should follow the stairs and approach upper seats through the open aisle.")
		quit(1)
		return
	root.size = Vector2i(800, 360)
	await process_frame
	hud.call("_layout_ui")
	var forward: Vector3 = player.call("_movement_direction", Vector2(0, -1), float(player.get("_camera_yaw")))
	var right: Vector3 = player.call("_movement_direction", Vector2(1, 0), float(player.get("_camera_yaw")))
	if forward.z <= 0.0 or right.x >= 0.0:
		push_error("Joystick forward and right inputs should match the camera-relative screen directions.")
		quit(1)
		return
	var forward_yaw := float(player.call("_facing_yaw", Vector2(forward.x, forward.z)))
	var model_forward := Vector3(0, 0, 1).rotated(Vector3.UP, forward_yaw)
	if model_forward.dot(forward) < 0.99:
		push_error("The barista model must face the direction its movement is traveling.")
		quit(1)
		return
	player.call("_orbit_camera", Vector2(80, 0))
	var camera_yaw := float(player.get("_camera_yaw"))
	var camera_forward: Vector3 = player.call("_movement_direction", Vector2(0, -1), camera_yaw)
	if camera_forward.x >= 0.0:
		push_error("Dragging the camera right should keep forward movement aligned with the view.")
		quit(1)
		return
	var camera_right: Vector3 = player.call("_movement_direction", Vector2(1, 0), camera_yaw)
	var expected_camera_right := Vector3(-1, 0, 0).rotated(Vector3.UP, camera_yaw)
	if camera_right.dot(expected_camera_right) < 0.99:
		push_error("Joystick right should follow the camera's right side after orbiting.")
		quit(1)
		return
	var camera_left: Vector3 = player.call("_movement_direction", Vector2(-1, 0), camera_yaw)
	if camera_left.dot(-expected_camera_right) < 0.99:
		push_error("Joystick left should follow the camera's left side after orbiting.")
		quit(1)
		return
	var camera_forward_yaw := float(player.call("_facing_yaw", Vector2(camera_forward.x, camera_forward.z)))
	var camera_model_forward := Vector3(0, 0, 1).rotated(Vector3.UP, camera_forward_yaw)
	if camera_model_forward.dot(camera_forward) < 0.99:
		push_error("The barista must face the adjusted camera-relative movement direction.")
		quit(1)
		return
	player.rotation.y = 1.1
	player.call("_update_camera")
	var camera_pivot: Node3D = player.get_node("CameraPivot")
	if absf(wrapf(camera_pivot.global_rotation.y - float(player.get("_camera_yaw")), -PI, PI)) > 0.001:
		push_error("Turning the barista to move should not rotate the camera with the character.")
		quit(1)
		return
	player.rotation.y = 0.0
	player.call("_update_camera")
	var fixed_camera_yaw := float(player.get("_camera_yaw"))
	var player_position_before_move := player.global_position
	player.set("_virtual_move", Vector2(1, 0))
	for _frame in range(5):
		player.call("_physics_process", 0.1)
	player.set("_virtual_move", Vector2.ZERO)
	if not is_equal_approx(float(player.get("_camera_yaw")), fixed_camera_yaw):
		push_error("Joystick movement must not rotate the camera.")
		quit(1)
		return
	if player.global_position.distance_to(player_position_before_move) < 0.1:
		push_error("Joystick movement should move the barista.")
		quit(1)
		return
	var facing := Vector3(0, 0, 1).rotated(Vector3.UP, player.rotation.y)
	var expected_direction: Vector3 = player.call(
		"_movement_direction", Vector2(1, 0), fixed_camera_yaw
	)
	if facing.dot(expected_direction) < 0.95:
		push_error("The barista should still turn to face the joystick movement direction.")
		quit(1)
		return
	var camera_pivot_after_move: Node3D = player.get_node("CameraPivot")
	var camera_offset: Vector3 = (
		player.get_node("CameraPivot/ThirdPersonCamera").global_position
		- camera_pivot_after_move.global_position
	)
	var camera_back := Vector2(-sin(fixed_camera_yaw), -cos(fixed_camera_yaw))
	if Vector2(camera_offset.x, camera_offset.z).normalized().dot(camera_back) < 0.95:
		push_error("The camera should keep a fixed view direction while following the barista.")
		quit(1)
		return
	if camera_pivot_after_move.global_position.distance_to(
		player.global_position + Vector3(0, 1.55, 0)
	) > 0.01:
		push_error("The camera should follow the barista without rotating during joystick movement.")
		quit(1)
		return
	var viewport_size := player.get_viewport().get_visible_rect().size
	if bool(player.call("_is_camera_drag_position", viewport_size * Vector2(0.1, 0.5))) or bool(
		player.call("_is_camera_drag_position", viewport_size * Vector2(0.6, 0.9))
	):
		push_error("Camera orbit should be disabled in the lower-left and lower-center control area.")
		quit(1)
		return
	var camera_test_position := viewport_size * Vector2(0.8, 0.5)
	if not bool(player.call("_is_camera_drag_position", camera_test_position)):
		push_error("Camera orbit should remain available in the right-side gameplay area (%s)." % camera_test_position)
		quit(1)
		return
	var joystick := hud.get_node("SafeArea/MovementJoystick") as Control
	var station_panel: PanelContainer = hud.get("_station_panel")
	var camera_area: Control = hud.get("_camera_touch_area")
	var phone_button: Control = hud.get("_phone_button")
	if joystick == null or station_panel == null:
		push_error("Responsive HUD controls did not initialize.")
		quit(1)
		return
	if phone_button.position.x > 30.0 or phone_button.position.y <= joystick.position.y + joystick.size.y:
		push_error("The phone shortcut should sit in the bottom-left corner below the raised joystick.")
		quit(1)
		return
	if camera_area == null or not is_equal_approx(camera_area.anchor_left, 0.52) or not is_equal_approx(camera_area.anchor_bottom, 0.78):
		push_error("Mobile camera orbit should have a dedicated right-side touch area.")
		quit(1)
		return
	var camera_touch := InputEventScreenTouch.new()
	camera_touch.index = 9
	camera_touch.pressed = true
	var camera_yaw_before_drag := float(player.get("_camera_yaw"))
	camera_area.call("_gui_input", camera_touch)
	var camera_drag := InputEventScreenDrag.new()
	camera_drag.index = 9
	camera_drag.relative = Vector2(30, 0)
	camera_area.call("_gui_input", camera_drag)
	if is_equal_approx(float(player.get("_camera_yaw")), camera_yaw_before_drag):
		push_error("Dragging in the dedicated camera area should orbit the camera.")
		quit(1)
		return
	camera_touch.pressed = false
	camera_area.call("_gui_input", camera_touch)
	if absf(joystick.size.x - joystick.size.y) > 1.0:
		push_error("Movement joystick is not square at the test resolution.")
		quit(1)
		return
	if joystick.size.x < 180.0:
		push_error("The movement joystick should have a mobile-friendly touch diameter of at least 180 pixels.")
		quit(1)
		return
	var joystick_center := joystick.size * 0.5
	var joystick_travel := float(joystick.get("_travel"))
	var joystick_touch := InputEventScreenTouch.new()
	joystick_touch.index = 3
	joystick_touch.pressed = true
	joystick_touch.position = joystick_center
	joystick.call("_gui_input", joystick_touch)
	var joystick_drag := InputEventScreenDrag.new()
	joystick_drag.index = 3
	joystick_drag.position = joystick_center + Vector2(joystick_travel * 0.5, 0)
	joystick.call("_gui_input", joystick_drag)
	var joystick_input: Vector2 = player.get("_virtual_move")
	if joystick_input.x < 0.45 or joystick_input.x > 0.55:
		push_error("Dragging the joystick right should produce a positive horizontal input.")
		quit(1)
		return
	if bool(joystick.get("_run_icon_visible")) or bool(player.get("_sprint_pressed")):
		push_error("The sprint icon should stay hidden until the joystick is pulled farther.")
		quit(1)
		return
	joystick.call("_update_knob", joystick_center + Vector2(joystick_travel * 0.7, 0))
	if not bool(joystick.get("_run_icon_visible")) or bool(player.get("_sprint_pressed")):
		push_error("The sprint hint should appear before the joystick reaches its sprint hit radius.")
		quit(1)
		return
	for direction in [
		Vector2.LEFT,
		Vector2(-1, -1).normalized(),
		Vector2.UP,
		Vector2(1, -1).normalized(),
		Vector2.RIGHT,
		Vector2(1, 1).normalized(),
		Vector2.DOWN,
		Vector2(-1, 1).normalized(),
	]:
		joystick.call("_update_knob", joystick_center + direction * joystick_travel)
		if not bool(joystick.get("_run_icon_visible")) or not bool(player.get("_sprint_pressed")):
			push_error("Pulling the joystick toward any outer direction should reveal and activate sprint.")
			quit(1)
			return
	var joystick_yaw := float(player.get("_camera_yaw"))
	joystick_touch.pressed = false
	joystick.call("_gui_input", joystick_touch)
	if bool(player.get("_sprint_pressed")) or bool(joystick.get("_run_icon_visible")):
		push_error("Releasing the joystick should hide the sprint icon and stop sprinting.")
		quit(1)
		return
	if not is_equal_approx(float(player.get("_camera_yaw")), joystick_yaw):
		push_error("Joystick input must not directly orbit the camera.")
		quit(1)
		return

	var environment := Node3D.new()
	environment.set_script(load("res://scripts/cafe_environment.gd"))
	root.add_child(environment)
	await process_frame
	for wall_detail in [
		"West wall oak wainscoting",
		"West wall wainscot cap",
		"Coffee wall art frame 0",
		"Coffee wall art frame 3",
		"Mezzanine exposed brick accent",
	]:
		if environment.get_node_or_null(wall_detail) == null:
			push_error("The cafe walls should have visible finish and decor: %s." % wall_detail)
			quit(1)
			return
	player.teleport_to(Vector3(2.0, 0, -5.7))
	player.set("_camera_yaw", 0.0)
	player.set("_camera_pitch", 0.0)
	player.set("_camera_collision_distance", 3.0)
	player.call("_update_camera")
	var wall_camera := player.get_node("CameraPivot/ThirdPersonCamera") as Camera3D
	if wall_camera.global_position.z <= -6.84 or float(player.get("_camera_collision_distance")) >= 2.4:
		push_error("The third-person camera should zoom toward the barista before clipping into a wall.")
		quit(1)
		return
	var ceiling_body := StaticBody3D.new()
	ceiling_body.position = Vector3(0, 2.45, -1.0)
	var ceiling_shape := CollisionShape3D.new()
	var ceiling_box := BoxShape3D.new()
	ceiling_box.size = Vector3(4.0, 0.1, 3.0)
	ceiling_shape.shape = ceiling_box
	ceiling_body.add_child(ceiling_shape)
	environment.add_child(ceiling_body)
	player.teleport_to(Vector3.ZERO)
	player.set("_camera_yaw", 0.0)
	player.set("_camera_pitch", deg_to_rad(38.0))
	player.set("_camera_collision_distance", 2.4)
	player.call("_update_camera")
	if float(player.get("_camera_pitch")) > deg_to_rad(5.0):
		push_error("The camera should tilt down automatically when its view intersects a ceiling.")
		quit(1)
		return
	ceiling_body.queue_free()
	var counter_top := environment.get_node("Stone counter top") as MeshInstance3D
	var pickup_top := environment.get_node("Pickup stone top") as MeshInstance3D
	var mezzanine_floor := environment.get_node("Mezzanine rear floor") as MeshInstance3D
	var garden_floor := environment.get_node("Garden patio stone floor") as MeshInstance3D
	var lower_ramp := environment.get_node("Lower mezzanine stair flight support ramp") as MeshInstance3D
	var upper_ramp := environment.get_node("Upper mezzanine stair flight support ramp") as MeshInstance3D
	var cashier_display := environment.get_node("Barista Register Display") as Label3D
	var customer_display := environment.get_node("Customer Order Display") as Label3D
	if counter_top.position.z > -1.4 or absf(pickup_top.position.z - counter_top.position.z) > 0.01:
		push_error("The service counter should sit toward the back wall with pickup at its end.")
		quit(1)
		return
	if cashier_display == null or customer_display == null or cashier_display.rotation.y == customer_display.rotation.y:
		push_error("The cashier monitors should face the barista and customer on opposite sides.")
		quit(1)
		return
	if not customer_display.text.contains("SELAMAT DATANG"):
		push_error("The customer-facing monitor should show a welcome message before an order.")
		quit(1)
		return
	if (
		absf(mezzanine_floor.position.y + 0.09 - 3.2) > 0.05
		or garden_floor.position.z < 10.0
		or garden_floor.mesh.size.z < 14.0
	):
		push_error("The cafe should include an elevated lounge floor and an expanded outdoor patio.")
		quit(1)
		return
	for board_index in range(3):
		var board := environment.get_node_or_null("Backbar digital menu display %d" % board_index) as MeshInstance3D
		if board == null or not (board.material_override as StandardMaterial3D).emission_enabled:
			push_error("The backbar should have three emissive digital menu displays.")
			quit(1)
			return
	var lower_ramp_collision := environment.get_node("Lower mezzanine stair flight support ramp collision") as StaticBody3D
	var upper_ramp_collision := environment.get_node("Upper mezzanine stair flight support ramp collision") as StaticBody3D
	if (
		lower_ramp.rotation.x <= 0.0
		or upper_ramp.rotation.z >= 0.0
		or not ((lower_ramp_collision.get_node("WalkableSurface") as CollisionShape3D).shape is ConcavePolygonShape3D)
		or not ((upper_ramp_collision.get_node("WalkableSurface") as CollisionShape3D).shape is ConcavePolygonShape3D)
	):
		push_error("Both compact stair flights need one-sided, non-blocking walkable ramp collision surfaces.")
		quit(1)
		return
	if (
		environment.get_node_or_null("Lounge table 0 collision") == null
		or environment.get_node_or_null("Modern lounge chair collision") == null
	):
		push_error("Tables and chairs must block characters rather than remain decorative meshes.")
		quit(1)
		return
	for chair_index in range(4):
		var mezzanine_chair_collision := environment.get_node_or_null(
			"Modern mezzanine chair %d collision" % chair_index
		) as StaticBody3D
		if mezzanine_chair_collision == null or mezzanine_chair_collision.get_child_count() < 2:
			push_error("Every mezzanine dine-in table should have a physical chair and collision.")
			quit(1)
			return
	var umbrella_count := 0
	for child in environment.get_children():
		if child.name.begins_with("Forest green patio umbrella "):
			umbrella_count += 1
	if umbrella_count < 4:
		push_error("The outdoor patio should provide four shaded dine-in tables.")
		quit(1)
		return
	if (
		environment.get_node_or_null("Half-height stair landing collision") == null
		or environment.get_node_or_null("Garden tree trunk collision") == null
		or lower_ramp.position.z > 1.0
	):
		push_error("The stair turn must be solid, and outdoor tree trunks should block characters.")
		quit(1)
		return
	var interior_floor := environment.get_node("Warm stone tile floor") as MeshInstance3D
	var interior_floor_mesh := interior_floor.mesh as BoxMesh
	if interior_floor_mesh.size.z >= 14.0:
		push_error("The interior and outdoor floors must meet without overlapping and z-fighting.")
		quit(1)
		return
	var test_save_path := "user://coffee_shop_save_hud_test.cfg"
	manager.set("cash", 123456)
	if int(manager.call("_save_local_progress", test_save_path)) != OK:
		push_error("Local progress should be written to the device.")
		quit(1)
		return
	var saved_config := ConfigFile.new()
	if saved_config.load(test_save_path) != OK or int(saved_config.get_value("profile", "cash", 0)) != 123456:
		push_error("Local progress should be readable after saving.")
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
	await physics_frame
	var stair_ray := PhysicsRayQueryParameters3D.create(Vector3(4.25, 4.0, 0.0), Vector3(4.25, -1.0, 0.0))
	var stair_hit := environment.get_world_3d().direct_space_state.intersect_ray(stair_ray)
	if stair_hit.is_empty() or not str(stair_hit.get("collider").name).contains("Lower mezzanine stair flight support ramp collision"):
		push_error("The lower stair's walkable collision surface should be active: %s." % stair_hit)
		quit(1)
		return
	player.call("teleport_to", Vector3(4.25, 0, 2.45))
	player.set("_camera_yaw", 0.0)
	player.set("_movement_reference_yaw", 0.0)
	player.set("_movement_input_active", false)
	player.call("set_move_input", Vector2(0, 1))
	var lower_frames := 0
	while player.global_position.z > -0.75 and lower_frames < 100:
		await physics_frame
		lower_frames += 1
	player.call("set_move_input", Vector2.ZERO)
	if lower_frames >= 100 or player.global_position.y < 1.55:
		var collision_details := ""
		for collision_index in range(player.get_slide_collision_count()):
			var slide_collision := player.get_slide_collision(collision_index)
			collision_details += "%s @ %s %s; " % [slide_collision.get_collider().get_path(), slide_collision.get_collider().global_position, slide_collision.get_normal()]
		push_error("The first stair flight should reach the mid-height landing: %s velocity=%s collisions=%s." % [player.global_position, player.velocity, collision_details])
		quit(1)
		return
	player.call("set_move_input", Vector2(0, 1))
	var landing_frames := 0
	while player.global_position.z > -1.1 and landing_frames < 30:
		await physics_frame
		landing_frames += 1
	player.call("set_move_input", Vector2.ZERO)
	if player.global_position.y < 1.55 or player.global_position.z > -0.9 or player.global_position.z < -1.65:
		push_error("The player should cross the half-height landing without walking off it: %s." % player.global_position)
		quit(1)
		return
	player.call("set_move_input", Vector2(1, 0))
	for _frame in range(70):
		await physics_frame
	player.call("set_move_input", Vector2.ZERO)
	if player.global_position.y < 3.1 or player.global_position.x > 2.4:
		push_error("The turned stair flight should reach the mezzanine without leaving the interior: %s." % player.global_position)
		quit(1)
		return
	var seat_spots: Array = environment.get("_seat_spots")
	var upper_seat: Dictionary = {}
	for index in range(seat_spots.size()):
		var candidate: Dictionary = seat_spots[index]
		if float(candidate["position"].y) > 1.0:
			upper_seat = candidate.duplicate()
			upper_seat["index"] = index
			break
	if upper_seat.is_empty():
		push_error("The mezzanine should expose reserved dine-in seat positions.")
		quit(1)
		return
	var upper_stand_position: Vector3 = upper_seat["stand_position"]
	player.call("teleport_to", upper_stand_position)
	player.call("sit_at", upper_seat)
	await physics_frame
	for _frame in range(120):
		await physics_frame
		if bool(player.call("is_sitting")):
			break
	if not bool(player.call("is_sitting")):
		push_error("The player should reach and sit at a mezzanine seat.")
		quit(1)
		return
	var upper_seat_position: Vector3 = upper_seat["position"]
	for _frame in range(60):
		await physics_frame
		if player.global_position.distance_to(upper_seat_position) > 0.02:
			push_error("The seated barista must remain anchored on the mezzanine floor.")
			quit(1)
			return
	player.call("stand_up")
	for _frame in range(6):
		await physics_frame
	if absf(player.global_position.y - upper_seat_position.y) > 0.05:
		push_error("Standing from a mezzanine seat should not drop the barista through the floor.")
		quit(1)
		return
	var expected_station_top := 0.35 if root.get_visible_rect().size.y < 440.0 else 0.38
	if not is_equal_approx(station_panel.anchor_top, expected_station_top):
		push_error("Station panel did not match the current viewport layout.")
		quit(1)
		return
	var pickup_panel: Control = hud.get("_pickup_panel")
	if pickup_panel.visible:
		push_error("Pickup orders should remain collapsed until the pickup toggle is selected.")
		quit(1)
		return
	hud.call("_toggle_pickup")
	if not pickup_panel.visible:
		push_error("The pickup panel should open only when its toggle is selected.")
		quit(1)
		return
	hud.call("_toggle_pickup")

	manager.set("stage", "accepted")
	manager.set("current_order", {"steps": []})
	var station_positions: Dictionary = manager.get_script().get_script_constant_map()["STATION_POSITIONS"]
	var primary_button: Button
	player.global_position = station_positions["cashier"]
	hud.call("_update_action_state")
	primary_button = hud.get("_primary_button")
	if primary_button.disabled or not primary_button.text.begins_with("JALAN KE"):
		push_error("The station action should offer auto-movement when the player is not nearby.")
		quit(1)
		return
	hud.call("_on_primary_action")
	if not bool(player.get("_auto_move_active")):
		push_error("Selecting a distant station action should start character auto-movement.")
		quit(1)
		return

	var active_customer := Node3D.new()
	root.add_child(active_customer)
	manager.set("shop_is_open", true)
	manager.set("stage", "waiting")
	manager.set("active_customer", active_customer)
	manager.set("current_order", {"drink": "Americano"})
	manager.set("cashier_position", Vector3(-2.2, 0, 0.45))
	active_customer.global_position = Vector3(-2.2, 0, 0.45)
	player.global_position = station_positions["cashier"]
	hud.call("_toggle_auto_direction")
	if manager.get("stage") != "accepted":
		push_error("Auto direction should accept an arrived customer at the cashier.")
		quit(1)
		return
	if not customer_display.text.contains("Americano"):
		push_error("The customer monitor should display the active drink order.")
		quit(1)
		return
	if not bool(player.get("_auto_move_active")) or player.get("_auto_move_target") != station_positions["espresso"]:
		push_error("Auto direction should guide the barista from cashier to the espresso machine.")
		quit(1)
		return
	if not is_equal_approx(float(player.get("_auto_move_radius")), 0.45):
		push_error("Auto direction should stop beside, not in front of, the assigned service station.")
		quit(1)
		return
	hud.call("_toggle_auto_direction")
	manager.set("active_customer", null)
	manager.set("current_order", {})
	active_customer.queue_free()

	player.global_position = station_positions["espresso"]
	hud.call("_update_action_state")
	if primary_button.disabled:
		push_error("Station action should remain enabled at the espresso machine.")
		quit(1)
		return
	manager.set("stage", "brewing")
	manager.set("current_order", {
		"steps": [
			{"kind": "beans"},
			{"kind": "milk_type"},
			{"kind": "milk"},
			{"kind": "syrup"},
		],
	})
	manager.set("current_step", 0)
	if hud.call("_required_station") != "espresso":
		push_error("Coffee bean selection should route the player to the espresso station.")
		quit(1)
		return
	hud.call("_configure_choice")
	var choice_options: HBoxContainer = hud.get("_choice_options")
	if choice_options.get_child_count() != 2:
		push_error("Coffee bean selection should offer distinct recipe options.")
		quit(1)
		return
	manager.set("current_step", 1)
	if hud.call("_required_station") != "milk":
		push_error("Milk variant selection should route the player to the milk steamer.")
		quit(1)
		return
	hud.call("_configure_choice")
	if choice_options.get_child_count() != 3:
		push_error("Milk variants should be presented as selectable options.")
		quit(1)
		return
	manager.set("current_step", 2)
	hud.call("_configure_choice")
	if choice_options.get_child_count() != 3:
		push_error("Milk temperature should be presented as separate selectable chips.")
		quit(1)
		return
	player.global_position = station_positions["milk"]
	hud.call("_update_action_state")
	primary_button = hud.get("_primary_button")
	if not primary_button.disabled or not primary_button.text.begins_with("PILIH"):
		push_error("The recipe action must require an explicit choice before confirming a step.")
		quit(1)
		return
	hud.call("_select_choice", 2)
	if int(hud.get("_selected_choice_index")) != 2:
		push_error("Selecting a recipe chip should update the active choice.")
		quit(1)
		return
	hud.call("_update_action_state")
	if primary_button.disabled or not primary_button.text.contains("65°C"):
		push_error("Confirming a recipe step should clearly show the selected option.")
		quit(1)
		return
	manager.set("current_step", 3)
	player.global_position = station_positions["syrup"]
	if hud.call("_required_station") != "syrup":
		push_error("Syrup step should route the player to the syrup station.")
		quit(1)
		return
	hud.call("_configure_choice")
	if choice_options.get_child_count() != 4:
		push_error("Syrup amount should be presented as separate selectable chips.")
		quit(1)
		return

	var phone_overlay: Control = hud.get("_phone_overlay")
	if phone_overlay.visible:
		push_error("The phone menu should not be visible until its button is pressed.")
		quit(1)
		return
	var settings_overlay: Control = hud.get("_settings_overlay")
	hud.call("_toggle_settings")
	if not settings_overlay.visible or phone_overlay.visible:
		push_error("The gear should open a settings panel separate from the phone.")
		quit(1)
		return
	var settings_content: VBoxContainer = hud.get("_settings_content")
	var has_save := false
	var has_help := false
	var has_control_settings := false
	var has_support := false
	var has_save_exit := false
	for child in settings_content.get_children():
		if child is Button:
			match child.text:
				"Simpan progres":
					has_save = true
				"Bantuan":
					has_help = true
				"Pengaturan kontrol":
					has_control_settings = true
				"Dukung pengembangan":
					has_support = true
				"Simpan & keluar":
					has_save_exit = true
	if not (has_save and has_help and has_control_settings and has_support and has_save_exit):
		push_error("Settings should provide save, help, controls, support, and save-and-exit actions.")
		quit(1)
		return
	var outside_tap := InputEventMouseButton.new()
	outside_tap.button_index = MOUSE_BUTTON_LEFT
	outside_tap.pressed = true
	outside_tap.position = Vector2(4, 4)
	hud.call("_input", outside_tap)
	if settings_overlay.visible:
		push_error("Tapping outside the settings panel should dismiss it.")
		quit(1)
		return
	hud.call("_toggle_queue")
	if not (hud.get("_queue_list") as Control).visible:
		push_error("The task queue should expand when its toggle is pressed.")
		quit(1)
		return
	hud.call("_toggle_utility")
	if (hud.get("_station_body") as Control).visible or station_panel.anchor_bottom - station_panel.anchor_top >= 0.2:
		push_error("The station menu should collapse to a compact header.")
		quit(1)
		return
	hud.call("_toggle_phone")
	if not phone_overlay.visible:
		push_error("The phone menu should open from its HUD button.")
		quit(1)
		return
	hud.call("_on_phone_backdrop_input", outside_tap)
	if phone_overlay.visible:
		push_error("Tapping outside the phone should dismiss its app drawer.")
		quit(1)
		return
	hud.call("_toggle_phone")
	var phone_body: Control = hud.get("_phone_body")
	var app_grid := phone_body.get_child(3) as GridContainer
	var map_app_button := app_grid.get_child(0).get_child(0) as Button
	map_app_button.emit_signal("pressed")
	if not is_instance_valid(map_app_button) or map_app_button.is_inside_tree():
		push_error("Opening a phone app should defer freeing the button while its pressed signal is emitted.")
		quit(1)
		return
	var phone_frame: Control = hud.get("_phone_frame")
	if not is_equal_approx(phone_frame.anchor_left, 0.0) or not is_equal_approx(phone_frame.anchor_right, 1.0):
		push_error("The map should expand to the full screen from the phone app drawer.")
		quit(1)
		return
	hud.call("_close_phone")
	hud.call("_toggle_phone")
	phone_frame = hud.get("_phone_frame")
	if not phone_overlay.visible or phone_frame.anchor_left <= 0.0 or phone_frame.anchor_right >= 1.0:
		push_error("Reopening the phone after the full-screen map should restore its portrait app drawer.")
		quit(1)
		return
	hud.call("_close_phone")
	hud.call("_toggle_phone")
	hud.call("_show_full_map")
	phone_frame = hud.get("_phone_frame")
	var map_board: Control = hud.get("_map_board")
	await process_frame
	var map_floor := Rect2(Vector2(16, 16), map_board.size - Vector2(32, 32))
	var milk_position: Vector3 = station_positions["milk"]
	var map_point: Vector2 = map_board.call("_world_to_map", map_floor, milk_position)
	var map_touch := InputEventScreenTouch.new()
	map_touch.position = map_board.get_global_transform_with_canvas() * map_point
	map_touch.pressed = true
	map_board.call("_gui_input", map_touch)
	if player.global_position.distance_to(milk_position) > 0.01 or phone_overlay.visible:
		push_error("Selecting a station on the full-screen map should teleport and close the phone.")
		quit(1)
		return
	hud.call("_toggle_phone")
	hud.call("_show_full_map")
	await process_frame
	map_board = hud.get("_map_board")
	var map_floor_buttons: Dictionary = hud.get("_map_floor_buttons")
	if map_floor_buttons.size() != 4:
		push_error("The full-screen map should provide floor tabs plus an integrated site plan.")
		quit(1)
		return
	(map_floor_buttons["mezzanine"] as Button).emit_signal("pressed")
	if str(map_board.get("map_floor")) != "mezzanine":
		push_error("Selecting the mezzanine map tab should show its dedicated floor plan.")
		quit(1)
		return
	map_floor = Rect2(Vector2(16, 16), map_board.size - Vector2(32, 32))
	var mezzanine_position := Vector3(0.0, 3.2, -2.8)
	map_point = map_board.call("_world_to_map", map_floor, mezzanine_position)
	map_touch.position = map_board.get_global_transform_with_canvas() * map_point
	map_touch.pressed = true
	map_board.call("_gui_input", map_touch)
	if player.global_position.distance_to(mezzanine_position) > 0.01 or phone_overlay.visible:
		push_error("Selecting the mezzanine marker should teleport from its dedicated floor map.")
		quit(1)
		return
	player.set("_camera_yaw", 0.0)
	player.call("_update_camera")
	await physics_frame
	var camera := player.get_node("CameraPivot/ThirdPersonCamera") as Camera3D
	if camera.global_position.z <= -6.84:
		push_error("The mezzanine teleport should keep the third-person camera inside the rear wall.")
		quit(1)
		return
	hud.call("_toggle_phone")
	hud.call("_show_full_map")
	await process_frame
	map_board = hud.get("_map_board")
	(map_floor_buttons["garden"] as Button).emit_signal("pressed")
	if str(map_board.get("map_floor")) != "garden":
		push_error("Selecting the outdoor map tab should show the garden and east road plan.")
		quit(1)
		return
	map_floor = Rect2(Vector2(16, 16), map_board.size - Vector2(32, 32))
	var garden_position := Vector3(0, 0, 23.0)
	map_point = map_board.call("_world_to_map", map_floor, garden_position)
	map_touch.position = map_board.get_global_transform_with_canvas() * map_point
	map_touch.pressed = true
	map_board.call("_gui_input", map_touch)
	if player.global_position.distance_to(garden_position) > 0.01 or phone_overlay.visible:
		push_error("Selecting the garden area on the map should teleport the barista there.")
		quit(1)
		return

	print("Landscape HUD, explicit recipe choices, settings, popup dismissal, mezzanine, patio, and map teleport passed.")
	environment.queue_free()
	hud.queue_free()
	player.queue_free()
	await process_frame
	await process_frame
	quit()
