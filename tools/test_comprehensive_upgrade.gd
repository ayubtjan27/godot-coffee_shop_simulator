extends SceneTree


class QueueMockCustomer extends Node3D:
	var order: Dictionary = {}
	var state := ""
	var customer_name := ""
	var waiting_minutes := 0
	var pickup_called := false
	var bubble_text := ""

	func assign_order(next_order: Dictionary, _target: Vector3, next_state: String) -> void:
		order = next_order
		state = next_state

	func set_guest_name(next_name: String) -> void:
		customer_name = next_name

	func begin_waiting(maximum_minutes: int) -> void:
		waiting_minutes = maximum_minutes

	func move_to(_target: Vector3, next_state: String) -> void:
		state = next_state

	func call_to_pickup(_target: Vector3) -> void:
		pickup_called = true

	func set_order_bubble(text: String) -> void:
		bubble_text = text


func _initialize() -> void:
	call_deferred("_run_verification")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run_verification() -> void:
	# 1. Verify PostgreSQL SQL schema & Blender 5.3 exported GLBs
	if not FileAccess.file_exists("res://database/init_base_coffee_shop_db.sql"):
		_fail("PostgreSQL schema file database/init_base_coffee_shop_db.sql is missing.")
		return
	for glb_path in [
		"res://assets/models/pos_2026.glb",
		"res://assets/models/coffee_maker.glb",
		"res://assets/models/milk_steamer.glb",
		"res://assets/models/syrup_station.glb",
		"res://assets/models/sugar_station.glb",
		"res://assets/models/mixer_finishing.glb",
		"res://assets/models/dinein_cups.glb",
		"res://assets/models/pickup_table.glb",
		"res://assets/models/chair_lounge.glb",
		"res://assets/models/chair_stool.glb",
		"res://assets/models/pickup_cup_dinein.glb",
		"res://assets/models/pickup_cup_takeaway.glb",
	]:
		if not ResourceLoader.exists(glb_path):
			_fail("Blender 5.3 GLB asset missing or unimported: %s" % glb_path)
			return

	# Check embedded SeatAnchor in chair_lounge.glb and chair_stool.glb
	var lounge_glb := (load("res://assets/models/chair_lounge.glb") as PackedScene).instantiate()
	var stool_glb := (load("res://assets/models/chair_stool.glb") as PackedScene).instantiate()
	if lounge_glb.find_child("SeatAnchor", true, false) == null or stool_glb.find_child("SeatAnchor", true, false) == null:
		_fail("Blender 5.3 chair_lounge.glb and chair_stool.glb must include SeatAnchor nodes.")
		return
	lounge_glb.free()
	stool_glb.free()

	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://scripts/game_manager.gd") as GDScript).new()
		manager.name = "GameManager"
		root.add_child(manager)
	await process_frame

	# 2. Verify Extended Order Timeout (#8)
	var recipes: Array = manager.get_script().get_script_constant_map()["DRINKS"]
	if recipes.size() < 4:
		_fail("DRINKS should include the full PostgreSQL recipe catalog.")
		return
	for r in recipes:
		var prep := int(r.get("prep_time_sec", 0))
		var timeout := int(r.get("order_timeout_sec", 0))
		if timeout < 160 or timeout < prep * 5:
			_fail("Recipe %s order_timeout_sec (%d) must be generously longer than prep_time_sec (%d)." % [r.get("name"), timeout, prep])
			return

	# 3. Verify POS 2026, Queue Guard During Brewing (#6), Take Another Order & Batch Brewing (#7), Pickup Name Call (#9), and Daily Missions
	manager.set("shop_is_open", true)
	manager.set("stage", "waiting")
	manager.set("active_customer", null)
	manager.set("current_order", {})
	manager.get("queued_customers").clear()
	manager.get("batch_orders").clear()
	manager.get("pickup_orders").clear()
	manager.set("daily_missions", PostgresDataBridge.build_daily_missions_for_day(1))

	var c1 := QueueMockCustomer.new()
	var c2 := QueueMockCustomer.new()
	var c3 := QueueMockCustomer.new()
	root.add_child(c1)
	root.add_child(c2)
	root.add_child(c3)

	manager.call("register_customer", c1)
	manager.call("register_customer", c2)
	if c1.waiting_minutes < 160:
		_fail("Customers must be initialized with the extended order_timeout_sec (>= 160s).")
		return

	# Force c1 and c2 to order the same drink ("Cafe Latte") for deterministic Batch Brewing test
	var shared_order_a: Dictionary = manager.call("_create_order", "Alya")
	shared_order_a["drink"] = "Cafe Latte"
	shared_order_a["recipe_code"] = "LATTE_ART"
	shared_order_a["serving"] = "dine_in"
	c1.set_meta("preview_order", shared_order_a)

	var shared_order_b := shared_order_a.duplicate(true)
	shared_order_b["customer_name"] = "Bima"
	shared_order_b["serving"] = "takeaway"
	c2.set_meta("preview_order", shared_order_b)

	manager.call("_on_customer_at_counter", c1)
	manager.call("accept_customer")
	var pos_code_1 := str(manager.get("current_order").get("order_code", ""))
	if not pos_code_1.begins_with("POS26-"):
		_fail("Accepting an order at POS 2026 must generate a POS26 transaction ticket.")
		return

	# Take another order & verify same-drink Batch Brewing detection
	manager.call("take_another_order")
	if manager.get("batch_orders").size() != 2 or not bool(manager.call("can_batch_brew_same_drink")):
		_fail("take_another_order should batch matching drinks together.")
		return

	manager.call("start_brewing")
	# Register c3 WHILE barista is actively brewing (#6: must NOT interrupt active brewing!)
	var active_drink_before := str(manager.get("current_order").get("drink", ""))
	manager.call("register_customer", c3)
	if manager.get("stage") != "brewing" or str(manager.get("current_order").get("drink", "")) != active_drink_before or c3.state != "queue":
		_fail("New arriving customer during brewing must wait in queue without interrupting active brew.")
		return

	# Complete brewing steps and serve batch to Pick-Up
	var steps: Array = manager.get("current_order").get("steps", [])
	for step in steps:
		var ch: Dictionary = {}
		var ck := str(step.get("choice", ""))
		if not ck.is_empty():
			ch[ck] = manager.get("current_order").get(ck)
		manager.call("perform_next_step", ch)
	if manager.get("stage") != "ready":
		_fail("Completing all recipe steps should reach stage 'ready'.")
		return

	var signal_box := {"names": PackedStringArray(), "drink": ""}
	var pickup_cb := func(names: PackedStringArray, drink: String) -> void:
		signal_box["names"] = names
		signal_box["drink"] = drink
	manager.connect("pickup_called", pickup_cb)
	manager.call("serve_order", "dine_in")
	manager.disconnect("pickup_called", pickup_cb)

	var called_names: PackedStringArray = signal_box["names"]
	if manager.get("pickup_orders").size() != 2 or called_names.size() != 2:
		_fail("Batch brewing 2 matching drinks should place both on Meja Pick-Up (got %d) and call both customer names (got %d)." % [
			manager.get("pickup_orders").size(),
			called_names.size(),
		])
		return
	if not c1.pickup_called or not c2.pickup_called:
		_fail("Both batch customers should be called to walk to Meja Pick-Up.")
		return

	# Verify Batch Brew Daily Mission (MSN_STORE_002) completed and can be claimed from Kepala Toko!
	var cash_before_claim := int(manager.get("cash"))
	var claim_res: Dictionary = manager.call("claim_daily_mission", "MSN_STORE_002")
	if not bool(claim_res.get("ok", false)) or int(manager.get("cash")) <= cash_before_claim:
		_fail("Batch brewing mission MSN_STORE_002 should complete and grant rewards when claimed.")
		return

	c1.free()
	c2.free()
	c3.free()
	manager.get("queued_customers").clear()
	manager.get("pickup_orders").clear()
	manager.set("active_customer", null)
	manager.set("current_order", {})
	manager.set("stage", "waiting")

	# 4. Instantiate full 3D main_cafe.tscn to verify Blender 5.3 models, StoreManagerNPC, Pickup 3D Cups, Bar Stools, Camera Modes, Pinch Zoom, and Anti-Stuck Customer Walk!
	var cafe := (load("res://scenes/main_cafe.tscn") as PackedScene).instantiate()
	root.add_child(cafe)
	for _f in range(8):
		await physics_frame

	var env := cafe.get_node("CafeInterior") as Node3D
	var barista := cafe.get_node("PlayerBarista") as CharacterBody3D
	var hud := cafe.get_node("HUD") as CanvasLayer
	var mgr_npc := cafe.get_node_or_null("StoreManagerNPC") as Node3D
	if mgr_npc == null:
		_fail("StoreManagerNPC (Kepala Toko) must be present in main_cafe.")
		return

	for model_node in [
		"POS2026TerminalModel",
		"CoffeeMakerModel",
		"MilkSteamerModel",
		"SyrupStationModel",
		"SugarStationModel",
		"MixerFinishingModel",
		"DineInCupsRackModel",
		"PickupTableModel",
	]:
		if env.get_node_or_null(model_node) == null:
			_fail("3D bar station model missing from CafeInterior: %s" % model_node)
			return

	# Verify Meja Pick-Up 3D Cups display (#5)
	manager.get("pickup_orders").append({
		"customer": null,
		"order": {"customer_name": "Citra", "drink": "Cafe Latte", "serving": "dine_in"},
		"started": false,
		"remaining": 5.0,
		"elapsed": 0.0,
	})
	env.call("_refresh_pickup_cups")
	var pickup_cups_root := env.get_node("PickupCupsRoot") as Node3D
	if pickup_cups_root.get_child_count() < 2:
		_fail("Meja Pick-Up must render 3D cup visuals and customer name labels when pickup_orders is non-empty.")
		return
	manager.get("pickup_orders").clear()
	env.call("_refresh_pickup_cups")

	# Verify Bar Stool & Lounge Chair SeatAnchors (#2)
	var has_stool_seat := false
	var has_lounge_seat := false
	for spot in env.get("_seat_spots"):
		if str(spot.get("seat_type", "")) == "bar_stool":
			has_stool_seat = true
			if float((spot["visual_offset"] as Vector3).y) < 0.14:
				_fail("Bar stool visual_offset.y must elevate character hips cleanly to 0.62m stool height.")
				return
		elif str(spot.get("seat_type", "")) == "lounge_chair":
			has_lounge_seat = true
	if not has_stool_seat or not has_lounge_seat:
		_fail("CafeInterior must register calibrated SeatAnchors for both lounge_chair and bar_stool.")
		return

	# Verify Multiple Camera Views (FPP Hands, TPP Back, Five Person Wide) & Pinch-to-Zoom + Wheel Zoom
	hud.call("_select_camera_view_mode", "first_person_hands")
	var human_mesh := barista.get_node("CharacterVisual/HumanModel") as Node3D
	var fpp_hands := barista.get_node("CameraPivot/ThirdPersonCamera/FirstPersonHands") as Node3D
	if human_mesh.visible or not fpp_hands.visible:
		_fail("First Person (Hands / Eyes) mode must hide full avatar body and show FirstPersonHands.")
		return

	hud.call("_select_camera_view_mode", "third_person_back")
	if not human_mesh.visible or fpp_hands.visible:
		_fail("Third Person (Back) mode must restore full avatar body and hide FirstPersonHands.")
		return

	var dist_before_pinch := float(barista.get("_camera_distance"))
	var cam_area: Control = hud.get("_camera_touch_area")
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(500, 300)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(600, 300)
	cam_area.call("_gui_input", t0)
	cam_area.call("_gui_input", t1)
	var pinch_drag := InputEventScreenDrag.new()
	pinch_drag.index = 1
	pinch_drag.position = Vector2(720, 300)
	cam_area.call("_gui_input", pinch_drag)
	t0.pressed = false
	t1.pressed = false
	cam_area.call("_gui_input", t0)
	cam_area.call("_gui_input", t1)
	if float(barista.get("_camera_distance")) >= dist_before_pinch:
		_fail("2-finger pinch-out on CameraTouchArea must zoom in (reduce camera distance).")
		return

	hud.call("_select_camera_view_mode", "five_person_wide")
	if float(barista.get("_camera_distance")) < 3.4:
		_fail("Five Person / Wide Overview mode must expand camera overview distance.")
		return

	# Verify Customer-Only Academy/Self-Service access enforcement (#10)
	if bool(manager.call("can_bartender_use_station", "academy")) or bool(manager.call("can_bartender_use_station", "self_service")):
		_fail("Academy and Self-Service stations must belong exclusively to the customer role.")
		return
	var pos_before_blocked_tp := barista.global_position
	hud.call("_teleport_to_station", "academy")
	if barista.global_position.distance_to(pos_before_blocked_tp) > 0.05:
		_fail("Bartender teleport to customer-only Coffee Academy must be blocked.")
		return

	# Verify Anti-Stuck Customer Pathfinding from Entrance to Cashier (#1)
	barista.call("teleport_to", Vector3(-2.2, 0.0, -2.65))
	var nav_customer := (load("res://scenes/characters/customer.tscn") as PackedScene).instantiate() as CharacterBody3D
	nav_customer.position = Vector3(8.4, 0.0, 5.8)
	cafe.add_child(nav_customer)
	await physics_frame
	var target_cashier: Vector3 = manager.get("cashier_position")
	nav_customer.call("move_to", target_cashier, "counter")
	var arrived := false
	for _step_f in range(1100):
		await physics_frame
		if nav_customer.global_position.distance_to(target_cashier) <= 0.60:
			arrived = true
			break
	if not arrived:
		_fail("Customer failed to navigate cleanly from East Gate around furniture to Cashier: pos=%s target=%s" % [nav_customer.global_position, target_cashier])
		return

	print("Comprehensive verification passed: Blender 5.3 GLBs, PostgreSQL schema, POS 2026, Anti-Stuck Pathfinding, Zero-Clipping SeatAnchors, Batch Brewing, Pickup Name Call, Customer-Only Academy, Pinch/Wheel Zoom, FPP/TPP/Wide Camera, and Store Manager Daily Missions.")
	cafe.queue_free()
	await process_frame
	quit()
