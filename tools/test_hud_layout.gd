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

	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame
	var player := CharacterBody3D.new()
	player.set_script(load("res://scripts/barista.gd"))
	root.add_child(player)
	hud.call("set_barista", player)
	await process_frame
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
		player.global_position + Vector3(0, 2.6, 0)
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
	if joystick == null or station_panel == null:
		push_error("Responsive HUD controls did not initialize.")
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
	var joystick_center := joystick.size * 0.5
	var joystick_touch := InputEventScreenTouch.new()
	joystick_touch.index = 3
	joystick_touch.pressed = true
	joystick_touch.position = joystick_center
	joystick.call("_gui_input", joystick_touch)
	var joystick_drag := InputEventScreenDrag.new()
	joystick_drag.index = 3
	joystick_drag.position = joystick_center + Vector2(22, 0)
	joystick.call("_gui_input", joystick_drag)
	var joystick_input: Vector2 = player.get("_virtual_move")
	if joystick_input.x < 0.45 or joystick_input.x > 0.55:
		push_error("Dragging the joystick right should produce a positive horizontal input.")
		quit(1)
		return
	var joystick_yaw := float(player.get("_camera_yaw"))
	joystick_touch.pressed = false
	joystick.call("_gui_input", joystick_touch)
	if not is_equal_approx(float(player.get("_camera_yaw")), joystick_yaw):
		push_error("Joystick input must not directly orbit the camera.")
		quit(1)
		return

	var environment := Node3D.new()
	environment.set_script(load("res://scripts/cafe_environment.gd"))
	root.add_child(environment)
	await process_frame
	var counter_top := environment.get_node("Stone counter top") as MeshInstance3D
	var pickup_top := environment.get_node("Pickup stone top") as MeshInstance3D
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
	player.global_position = station_positions["cashier"]
	hud.call("_update_action_state")
	var primary_button: Button = hud.get("_primary_button")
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
	if not is_equal_approx(float(player.get("_auto_move_radius")), 1.15):
		push_error("Auto direction should stop within the service interaction radius.")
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
	manager.set("current_order", {"steps": [{"kind": "milk"}, {"kind": "syrup"}]})
	manager.set("current_step", 0)
	if hud.call("_required_station") != "milk":
		push_error("Milk step should route the player to the milk steamer.")
		quit(1)
		return
	hud.call("_configure_choice")
	var choice_options: HBoxContainer = hud.get("_choice_options")
	if choice_options.get_child_count() != 3:
		push_error("Milk temperature should be presented as separate selectable chips.")
		quit(1)
		return
	hud.call("_select_choice", 2)
	if int(hud.get("_selected_choice_index")) != 2:
		push_error("Selecting a recipe chip should update the active choice.")
		quit(1)
		return
	manager.set("current_step", 1)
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
	hud.call("_show_full_map")
	var phone_frame: Control = hud.get("_phone_frame")
	if not is_equal_approx(phone_frame.anchor_left, 0.0) or not is_equal_approx(phone_frame.anchor_right, 1.0):
		push_error("The map should expand to the full screen from the phone app drawer.")
		quit(1)
		return
	var map_board: Control = hud.get("_map_board")
	await process_frame
	var map_floor := Rect2(Vector2(16, 16), map_board.size - Vector2(32, 32))
	var milk_position: Vector3 = station_positions["milk"]
	var map_point := map_floor.position + Vector2(
		(milk_position.x + 7.0) / 14.0 * map_floor.size.x,
		(milk_position.z + 7.0) / 14.0 * map_floor.size.y
	)
	var map_touch := InputEventScreenTouch.new()
	map_touch.position = map_board.get_global_transform_with_canvas() * map_point
	map_touch.pressed = true
	map_board.call("_gui_input", map_touch)
	if player.global_position.distance_to(milk_position) > 0.01 or phone_overlay.visible:
		push_error("Selecting a station on the full-screen map should teleport and close the phone.")
		quit(1)
		return
	print("Landscape HUD, pickup toggle, auto-movement, phone map, and teleport passed.")
	quit()
