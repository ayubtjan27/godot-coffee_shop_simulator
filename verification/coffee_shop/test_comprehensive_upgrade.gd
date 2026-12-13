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
	# 1. Verify the shared schema and Blender 5.3 exports.
	var shared_schema: String = ProjectSettings.globalize_path("res://../../database/02_job_coffee_shop_db.sql")
	if not FileAccess.file_exists(shared_schema):
		_fail("Shared Coffee Shop schema is missing: %s" % shared_schema)
		return
	for glb_path in [
		"res://modules/coffee_shop/assets/models/pos_2026.glb",
		"res://modules/coffee_shop/assets/models/coffee_maker.glb",
		"res://modules/coffee_shop/assets/models/milk_steamer.glb",
		"res://modules/coffee_shop/assets/models/syrup_station.glb",
		"res://modules/coffee_shop/assets/models/sugar_station.glb",
		"res://modules/coffee_shop/assets/models/ice_station.glb",
		"res://modules/coffee_shop/assets/models/mixer_finishing.glb",
		"res://modules/coffee_shop/assets/models/dinein_cups.glb",
		"res://modules/coffee_shop/assets/models/pickup_table.glb",
		"res://modules/coffee_shop/assets/models/chair_lounge.glb",
		"res://modules/coffee_shop/assets/models/chair_stool.glb",
		"res://modules/coffee_shop/assets/models/pickup_cup_dinein.glb",
		"res://modules/coffee_shop/assets/models/pickup_cup_takeaway.glb",
		"res://modules/coffee_shop/assets/models/pickup_bag_takeaway.glb",
	]:
		if not ResourceLoader.exists(glb_path):
			_fail("Blender 5.3 GLB asset missing or unimported: %s" % glb_path)
			return

	# Check embedded SeatAnchor in chair_lounge.glb and chair_stool.glb
	var lounge_glb := (load("res://modules/coffee_shop/assets/models/chair_lounge.glb") as PackedScene).instantiate()
	var stool_glb := (load("res://modules/coffee_shop/assets/models/chair_stool.glb") as PackedScene).instantiate()
	if lounge_glb.find_child("SeatAnchor", true, false) == null or stool_glb.find_child("SeatAnchor", true, false) == null:
		_fail("Blender 5.3 chair_lounge.glb and chair_stool.glb must include SeatAnchor nodes.")
		return
	lounge_glb.free()
	stool_glb.free()

	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://modules/coffee_shop/scripts/game_manager.gd") as GDScript).new()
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
	var generated_steps: Array = shared_order_a.get("steps", [])
	if generated_steps.is_empty() or str(generated_steps[0].get("kind", "")) != "cup_pickup":
		_fail("Brewing should begin by collecting the correct cup from the cup rack.")
		return
	shared_order_a["drink"] = "Cafe Latte"
	shared_order_a["recipe_code"] = "LATTE_ART"
	shared_order_a["shots"] = 2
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

	# Complete brewing steps in 1 click per step (multi-count shots/sugar/ice loop automatically without second click).
	var steps: Array = manager.get("current_order").get("steps", [])
	var step_attempts := 0
	var espresso_attempts := 0
	var espresso_stock_before := -1
	while int(manager.get("current_step")) < steps.size() and step_attempts < steps.size() + 2:
		var current_step_index := int(manager.get("current_step"))
		var step: Dictionary = steps[current_step_index]
		var ch: Dictionary = {}
		var ck := str(step.get("choice", ""))
		if not ck.is_empty():
			ch[ck] = manager.get("current_order").get(ck)
		if str(step.get("kind", "")) == "espresso":
			if espresso_stock_before < 0:
				espresso_stock_before = int(manager.get("coffee_stock"))
			espresso_attempts += 1
		manager.call("perform_next_step", ch)
		step_attempts += 1
	if manager.get("stage") != "ready":
		_fail("Completing all recipe steps should reach stage 'ready'.")
		return
	var expected_shots := int(manager.get("current_order").get("shots", 1))
	if espresso_attempts != 1:
		_fail("Selecting Single or Double shot should complete in 1 click without requiring a second click.")
		return
	if espresso_stock_before - int(manager.get("coffee_stock")) < expected_shots * 2:
		_fail("Multi-shot espresso should consume full coffee stock for every matching batch order in 1 click.")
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

	manager.get("active_batch_indices").append(0)
	manager.set("stage", "brewing")
	manager.set("current_step", 0)
	manager.set("current_order", {
		"steps": [
			{"kind": "sugar", "choice": "sugar_level", "stock": "sugar", "label": "Tambah es."},
			{"kind": "ice", "choice": "ice_level", "stock": "ice", "label": "Aduk kopi."},
		],
		"sugar_level": 2,
		"ice_level": 2,
	})
	var sugar_before := int(manager.get("sugar_stock"))
	manager.call("perform_next_step", {"sugar_level": 2})
	if int(manager.get("current_step")) != 1 or int(manager.get("sugar_stock")) != sugar_before - 2:
		_fail("A two-dose sugar choice should complete in 1 click and consume 2 sugar stock.")
		return
	var ice_before := int(manager.get("ice_stock"))
	manager.call("perform_next_step", {"ice_level": 2})
	if int(manager.get("current_step")) != 2 or int(manager.get("ice_stock")) != ice_before - 2:
		_fail("A two-dose ice choice should complete in 1 click and consume 2 ice stock.")
		return
	manager.get("active_batch_indices").clear()
	manager.set("stage", "brewing")
	manager.set("current_step", 0)
	manager.set("current_order", {
		"steps": [{"kind": "sugar", "choice": "sugar_level", "stock": "sugar", "label": "Selesaikan racikan."}],
		"sugar_level": 0,
	})
	sugar_before = int(manager.get("sugar_stock"))
	manager.call("perform_next_step", {"sugar_level": 0})
	if int(manager.get("current_step")) != 1 or int(manager.get("sugar_stock")) != sugar_before:
		_fail("A zero-sugar choice should skip pouring and consume no stock.")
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
	var cafe := (load("res://modules/coffee_shop/scenes/main_cafe.tscn") as PackedScene).instantiate()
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
		"IceStationModel",
		"MixerFinishingModel",
		"DineInCupsRackModel",
		"PickupTableModel",
	]:
		if env.get_node_or_null(model_node) == null:
			_fail("3D bar station model missing from CafeInterior: %s" % model_node)
			return

	# Verify Front Barista Apron (no box stuck on player's back)
	var player_apron := barista.get_node_or_null("CharacterVisual/GreenApron") as Node3D
	if player_apron == null or player_apron.position.z <= 0.0:
		_fail("Barista GreenApron must be mounted cleanly on the front (+Z) of the torso, never on the back.")
		return

	# Verify Meja Pick-Up 3D Dine-In Cup and Takeaway Brown Carrier Bag
	manager.get("pickup_orders").append({
		"customer": null,
		"order": {"customer_name": "Citra", "drink": "Cafe Latte", "serving": "dine_in"},
		"started": false,
		"remaining": 5.0,
		"elapsed": 0.0,
	})
	manager.get("pickup_orders").append({
		"customer": null,
		"order": {"customer_name": "Dimas", "drink": "Americano", "serving": "takeaway"},
		"started": false,
		"remaining": 5.0,
		"elapsed": 0.0,
	})
	env.call("_refresh_pickup_cups")
	var pickup_cups_root := env.get_node("PickupCupsRoot") as Node3D
	if pickup_cups_root.get_node_or_null("ServedDineInCup_0") == null or pickup_cups_root.get_node_or_null("ServedTakeawayBrownBag_1") == null:
		_fail("Meja Pick-Up must render 3D cup for Dine-in and proper brown coffee carrier bag for Takeaway.")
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

	# Verify FPP hands, legacy SPP migration, TPP follow framing, and zoom controls.
	hud.call("_select_camera_view_mode", "first_person_hands")
	var human_mesh := barista.get_node("CharacterVisual/HumanModel") as Node3D
	var fpp_hands := barista.get_node("CameraPivot/ThirdPersonCamera/FirstPersonHands") as Node3D
	if fpp_hands.get_node_or_null("RightBaristaHand/FPPHeldCup") == null:
		_fail("The FPP coffee cup should be held by the right hand.")
		return
	if human_mesh.visible or not fpp_hands.visible:
		_fail("First Person (Hands / Eyes) mode must hide full avatar body and show FirstPersonHands.")
		return

	hud.call("_select_camera_view_mode", "third_person_back")
	if not human_mesh.visible or fpp_hands.visible:
		_fail("Second Person Perspective mode must restore the avatar body and hide FPP hands.")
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

	hud.call("_select_camera_view_mode", "third_person_follow")
	if float(barista.get("_camera_distance")) < 2.2 or float(barista.get("_camera_distance")) > 2.9:
		_fail("Third Person Perspective should use a close full-body rear-follow distance.")
		return

	# Verify natural vertical & horizontal orbit locked to the character's face across FPP, SPP, and TPP (Monster Hunter Outlanders style)
	for cam_mode in ["first_person_hands", "second_person_back", "third_person_follow"]:
		barista.call("set_camera_view_mode", cam_mode)
		var cam3d := barista.get_node("CameraPivot/ThirdPersonCamera") as Camera3D
		var forward_y_before := (-cam3d.global_transform.basis.z).y
		barista.call("_orbit_camera", Vector2(0.0, -45.0))
		var forward_y_up := (-cam3d.global_transform.basis.z).y
		barista.call("_orbit_camera", Vector2(0.0, 90.0))
		var forward_y_down := (-cam3d.global_transform.basis.z).y
		if forward_y_up <= forward_y_before or forward_y_down >= forward_y_up:
			_fail("Vertical camera axis must look UP on negative delta.y and DOWN on positive delta.y in mode %s." % cam_mode)
			return

	# Verify SPP & TPP face-locked pivot remains centered during zoom in/out and NO duplicate 4-hand overlay exists
	barista.call("set_camera_view_mode", "third_person_follow")
	var pivot_before_zoom := (barista.get_node("CameraPivot") as Node3D).global_position
	barista.call("zoom_camera", -0.45)
	var pivot_after_zoom := (barista.get_node("CameraPivot") as Node3D).global_position
	if pivot_before_zoom.distance_to(pivot_after_zoom) > 0.005:
		_fail("Zooming in/out in SPP/TPP must keep the camera pivot locked on the character's face.")
		return
	if barista.find_child("ThirdPersonActionHands", true, false) != null:
		_fail("SPP/TPP modes must NOT spawn duplicate extra arm meshes (strictly 2 hands only).")
		return
	var dialogue_script_check := load("res://modules/coffee_shop/scripts/customer_dialogue_bank.gd")
	if dialogue_script_check == null or (dialogue_script_check.call("get_interactive_dialogues") as Array).size() < 50:
		_fail("CustomerDialogueBank must provide at least 50 branching interactive dialogues.")
		return
	var speech: PanelContainer = hud.find_child("DialogueStrip", true, false) as PanelContainer
	var portrait: SubViewportContainer = hud.find_child("SpeakerPortrait", true, false) as SubViewportContainer
	var choices: PanelContainer = hud.find_child("DialogueChoices", true, false) as PanelContainer
	if speech == null or portrait == null or choices == null:
		_fail("The customer HUD must use the shared speech strip, portrait, and choices.")
		return
	if (absf(speech.anchor_bottom - speech.anchor_top - .20) > .015 or portrait.anchor_bottom > speech.anchor_top
			or choices.anchor_left != 1.0 or choices.anchor_top < .116):
		_fail("The dialogue must use a bottom strip, aligned portrait, and choices below the top-right navigation.")
		return
	if env.find_child("Win11SalesChartBar_0", true, false) == null or env.find_child("Win11SystemTray", true, false) == null:
		_fail("Cashier monitor must include Windows 11 POS sales chart bars and system tray.")
		return

	# Verify Exclusive Settings Subpages (no leaked sibling options, no duplicate pickers, scrollable, Close button, Save returns to main settings)
	hud.call("_toggle_settings")
	if hud.get("_settings_overlay").find_child("SettingsCloseButton", true, false) == null:
		_fail("Main settings popup must provide a top-right Close button.")
		return
	hud.call("_show_camera_settings")
	hud.call("_show_camera_settings")
	var settings_root: VBoxContainer = hud.get("_settings_content")
	var picker_matches := settings_root.find_children("CameraModePicker", "OptionButton", true, false)
	if picker_matches.size() != 1:
		_fail("Opening Camera & Viewpoint repeatedly must render exactly 1 CameraModePicker (got %d)." % picker_matches.size())
		return
	if settings_root.find_child("SettingsSubpageScroll", true, false) == null:
		_fail("Settings subpage must wrap its content inside a vertical ScrollContainer.")
		return
	for btn_node in settings_root.find_children("*", "Button", true, false):
		var btxt := (btn_node as Button).text
		if btxt in ["Pengaturan kontrol", "Bantuan", "Dukung pengembangan", "Simpan & Keluar"]:
			_fail("Active Camera & Viewpoint subpage must not leak main settings menu button: %s" % btxt)
			return
	hud.call("_save_camera_settings")
	await process_frame
	if str(hud.get("_settings_active_page")) != "menu":
		_fail("Pressing Simpan Perubahan in Camera settings should save and return to the main Settings menu.")
		return
	var close_btn := settings_root.find_child("SettingsCloseButton", true, false) as Button
	close_btn.emit_signal("pressed")
	if (hud.get("_settings_overlay") as Control).visible:
		_fail("Top-right Settings Close button must dismiss the settings popup.")
		return

	# Verify Reordered Bar Layout & Brewing Step Sequence:
	# Cashier -> Cup Rack -> Espresso -> Syrup/Sugar -> Milk -> Ice -> Mixing -> Pickup (Choose Serving -> Place Cup -> Call Name & Drink)
	var st_pos_map: Dictionary = manager.get_script().get_script_constant_map()["STATION_POSITIONS"]
	if not (
		st_pos_map["cashier"].x < st_pos_map["cup_rack"].x
		and st_pos_map["cup_rack"].x < st_pos_map["espresso"].x
		and st_pos_map["espresso"].x < st_pos_map["sugar"].x
		and st_pos_map["sugar"].x < st_pos_map["milk"].x
		and st_pos_map["milk"].x < st_pos_map["ice"].x
		and st_pos_map["ice"].x < st_pos_map["mixing"].x
		and st_pos_map["mixing"].x < st_pos_map["pickup"].x
	):
		_fail("Physical bar station X coordinates must follow: Cashier -> Cup Rack -> Coffee Maker -> Sugar -> Milk -> Ice -> Finishing -> Pickup.")
		return
	var sample_latte: Dictionary = manager.call("_create_order", "Rina")
	var sample_kinds: Array[String] = []
	for st_item in sample_latte.get("steps", []):
		sample_kinds.append(str(st_item.get("kind", "")))
	var sugar_idx := sample_kinds.find("sugar")
	var milk_idx := sample_kinds.find("milk")
	var ice_idx := sample_kinds.find("ice")
	var mix_idx := sample_kinds.find("mix")
	if sample_kinds[0] != "cup_pickup" or sample_kinds[1] != "beans" or sample_kinds[2] != "espresso":
		_fail("Brewing sequence must start with Cup Pickup -> Beans -> Espresso.")
		return
	if milk_idx >= 0 and sugar_idx > milk_idx:
		_fail("Sugar step must come before Milk step in the updated brewing sequence.")
		return
	if (milk_idx >= 0 and ice_idx < milk_idx) or ice_idx > mix_idx:
		_fail("Ice/Rock-Sugar step must come after Milk and before Finishing/Mixing.")
		return

	# Verify Outdoor-Only Rain Bounds & 5 Time-of-Day Lighting Phases (Subuh, Pagi Hari, Siang Hari, Sore Hari, Malam Hari)
	for emitter_node in cafe.get("_rain_zones"):
		var em := emitter_node as GPUParticles3D
		var pmat := em.process_material as ParticleProcessMaterial
		var min_box := em.position - pmat.emission_box_extents
		var max_box := em.position + pmat.emission_box_extents
		var overlaps_indoor_x := max_box.x > -19.0 and min_box.x < 7.0
		var overlaps_indoor_z := max_box.z > -7.0 and min_box.z < 5.0
		if overlaps_indoor_x and overlaps_indoor_z:
			_fail("Rain emitter %s overlaps indoor building bounds (%s..%s)!" % [em.name, min_box, max_box])
			return
	var expected_phases := {
		5 * 60: "Subuh",
		8 * 60: "Pagi Hari",
		13 * 60: "Siang Hari",
		16 * 60 + 30: "Sore Hari",
		21 * 60: "Malam Hari",
	}
	var sun_node := cafe.get_node("Soft afternoon sun") as DirectionalLight3D
	var noon_energy := 0.0
	var night_energy := 0.0
	for test_mins in expected_phases:
		manager.set("world_time_minutes", test_mins)
		cafe.call("_update_daylight")
		var got_phase := str(cafe.call("get_time_of_day_phase", test_mins))
		if got_phase != expected_phases[test_mins]:
			_fail("Expected time phase %s at %d mins, got %s." % [expected_phases[test_mins], test_mins, got_phase])
			return
		if got_phase == "Siang Hari":
			noon_energy = sun_node.light_energy
		elif got_phase == "Malam Hari":
			night_energy = sun_node.light_energy
	if noon_energy <= night_energy * 2.5:
		_fail("Daylight energy at Siang Hari (%.2f) must be substantially brighter than Malam Hari (%.2f)." % [noon_energy, night_energy])
		return
	manager.set("world_time_minutes", 9 * 60)
	cafe.call("_update_daylight")

	# Verify FPP door hand gesture: right hand when empty, left hand when right hand holds cup
	barista.call("set_camera_view_mode", "first_person_hands")
	manager.set("stage", "waiting")
	manager.set("current_order", {})
	barista.call("_update_held_cup", 0.016)
	barista.set("_door_gesture_timer", 0.0)
	barista.call("trigger_door_hand_gesture")
	if bool(barista.get("_door_gesture_use_left")):
		_fail("When not holding a cup, the right hand should move to open doors.")
		return
	manager.set("stage", "ready")
	barista.call("_update_held_cup", 0.016)
	barista.set("_door_gesture_timer", 0.0)
	barista.call("trigger_door_hand_gesture")
	if not bool(barista.get("_door_gesture_use_left")):
		_fail("When the right hand is holding a cup, the left hand must open doors.")
		return
	manager.set("stage", "waiting")

	# Verify Academy Room: walkable for player sightseeing, zero player interactions inside
	if bool(manager.call("can_bartender_use_station", "academy")) or bool(manager.call("can_bartender_use_station", "self_service")):
		_fail("Academy and Self-Service workstations must remain non-interactive for the player.")
		return
	hud.call("_teleport_to_area", "academy_zone")
	if barista.global_position.x > -7.5:
		_fail("Player must be allowed to enter and explore the Coffee Academy room.")
		return
	hud.call("_open_academy_modal")
	if (hud.get("_academy_modal") as Control).visible:
		_fail("No crafting/interaction modal should open for the player inside Academy.")
		return

	# Verify Automatic 2-Way Mall Sliding Glass Doors open when approached and close when clear
	barista.call("teleport_to", Vector3(0.0, 0.0, 4.75))
	for _df in range(25):
		env.call("_update_automatic_sliding_doors", 0.05)
	var doors_list: Array = env.get("_auto_sliding_doors")
	if doors_list.size() < 3 or float(doors_list[0]["open_ratio"]) < 0.75:
		_fail("Automatic 2-way sliding glass door must slide open when an actor approaches its motion sensor.")
		return

	# Verify Dynamic Rain System (Gerimis, Hujan Deras, Hujan Badai) and Customer Jacket + Umbrella Folding
	for weather_mode in ["Gerimis", "Hujan Deras", "Hujan Badai"]:
		cafe.call("_set_weather", weather_mode)
		var rain_particles := cafe.get_node("Garden Rain") as GPUParticles3D
		if not rain_particles.emitting:
			_fail("Rain particles must emit during %s." % weather_mode)
			return
	var rain_guest := (load("res://modules/coffee_shop/scenes/characters/customer.tscn") as PackedScene).instantiate() as CharacterBody3D
	rain_guest.position = Vector3(0.0, 0.0, 6.2)
	cafe.add_child(rain_guest)
	await process_frame
	rain_guest.call("set_weather_arrival_gear", "Hujan Deras")
	var guest_umb := rain_guest.get_node_or_null("CharacterVisual/CustomerUmbrella") as Node3D
	if guest_umb == null or not (guest_umb.get_node("OpenCanopy") as Node3D).visible:
		_fail("Rainy weather customers arriving outdoors must wear rain gear and hold an open umbrella.")
		return
	rain_guest.global_position = Vector3(0.0, 0.0, 2.5)
	for _uf in range(30):
		rain_guest.call("_update_umbrella_transition", 0.05)
	if (guest_umb.get_node("OpenCanopy") as Node3D).visible or not (guest_umb.get_node("FoldedCanopyStick") as Node3D).visible:
		_fail("Upon entering indoors, customers must close and fold their umbrella into a stick.")
		return
	rain_guest.free()
	cafe.call("_set_weather", "Cerah")

	# Verify Queue Detail Modal, Expandable Queue Card, & Live Header Preview
	var q_guest := QueueMockCustomer.new()
	q_guest.customer_name = "Nadia"
	q_guest.set_meta("preview_order", manager.call("_create_order", "Nadia"))
	root.add_child(q_guest)
	manager.get("queued_customers").append(q_guest)
	if not bool(hud.get("_queue_expanded")):
		hud.call("_toggle_queue")
	hud.call("_show_queued_task", q_guest)
	var q_modal := hud.get("_queue_detail_modal") as Control
	var order_hdr_lbl := hud.get("_order_name") as Label
	if q_modal == null or not q_modal.visible or not order_hdr_lbl.text.contains("Nadia"):
		_fail("Selecting a queued customer must update the top order card preview and open the order detail modal.")
		return
	q_modal.visible = false
	hud.call("_toggle_queue")
	manager.get("queued_customers").clear()
	q_guest.free()

	# Verify 10-Point Revamp: 180° Sensor Landscape, Win11 Cashier Order OS, FPP Finger Grip & Pos Accept, Compact Recipe Strip, 3D World Station Popup, Top-Left FeedbackPanel, Samsung 4-Column Phone, Bottom-Right 5-Button Dock, Top Navbar VIP Badge, 100+ Customer Messages, Passing Hand-Wave "Hiiii", & Contextual Customer Chat!
	if int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) != 4:
		_fail("Project handheld orientation must be 4 (SCREEN_SENSOR_LANDSCAPE) for 180-degree landscape flip without OS auto-rotate.")
		return
	if env.find_child("Win11OrderOSWindow", true, false) == null or env.find_child("EspressoLiquidDripFX", true, false) == null:
		_fail("Cashier monitor must render Windows 11 CoffeeOrder OS and Espresso Maker must include EspressoLiquidDripFX.")
		return
	barista.call("set_camera_view_mode", "first_person_hands")
	barista.call("play_barista_station_gesture", "pos_accept", 0.9)
	barista.call("_update_held_cup", 0.05)
	if barista.find_child("FPPRightPortafilter", true, false) == null or (barista.get("_fpp_right_grip_fingers") as Array).size() < 4:
		_fail("FPP hands must include articulated grip fingers and portafilter prop for realistic coffee preparation.")
		return
	var feedback_box := hud.get_node_or_null("SafeArea/FeedbackPanel") as Control
	if feedback_box == null or feedback_box.anchor_top > 0.22 or feedback_box.anchor_left < 0.26:
		_fail("FeedbackPanel must be relocated to top-left right beside the order card underneath the Top Navbar.")
		return
	if hud.find_child("SupporterBadge", true, false) == null or hud.find_child("BottomRightMenuDock", true, false) == null or hud.find_child("WorldStationPopup", true, false) == null:
		_fail("HUD must include Top Navbar SupporterBadge, BottomRightMenuDock (5 buttons), and WorldStationPopup.")
		return
	var dock_box := hud.find_child("BottomRightMenuDock", true, false) as HBoxContainer
	if dock_box.get_child_count() != 5:
		_fail("Bottom-right quick dock must contain 5 iconic menu buttons.")
		return
	hud.call("_toggle_phone")
	var phone_grid := hud.find_child("PhoneAppGrid", true, false) as GridContainer
	if phone_grid == null or phone_grid.columns != 4 or hud.find_child("SamsungBottomNavBar", true, false) == null:
		_fail("Samsung smartphone popup must use a 4-column All Applications grid and bottom navigation bar.")
		return
	hud.call("_close_phone")

	var dialogue_script := load("res://modules/coffee_shop/scripts/customer_dialogue_bank.gd")
	if dialogue_script == null or int(dialogue_script.call("get_total_message_count")) < 100:
		_fail("CustomerDialogueBank must provide at least 100 unique random customer & NPC messages.")
		return

	# Verify Passing-By Customer Greeting Bubble + Hand Wave ("Hiiii") & Contextual Chat
	var social_guest := (load("res://modules/coffee_shop/scenes/characters/customer.tscn") as PackedScene).instantiate() as CharacterBody3D
	social_guest.position = Vector3(1.45, 0.02, 2.0)
	cafe.add_child(social_guest)
	await process_frame
	social_guest.call("set_guest_name", "Bima")
	barista.call("teleport_to", Vector3(1.45, 0.0, 2.8))
	var chat_reply := str(social_guest.call("interact_with_barista", "Sore Hari"))
	var wave_arm := social_guest.find_child("GreetingWaveArm", true, false) as Node3D
	if chat_reply.is_empty() or wave_arm == null or not wave_arm.visible:
		_fail("Customer passing/chatting with barista must wave hand ('Hiiii') and reply contextually.")
		return
	social_guest.free()

	# Verify Anti-Stuck Customer Pathfinding from Entrance to Cashier (#1)
	barista.call("teleport_to", Vector3(-2.2, 0.0, -2.65))
	var nav_customer := (load("res://modules/coffee_shop/scenes/characters/customer.tscn") as PackedScene).instantiate() as CharacterBody3D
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

	print("Comprehensive verification passed: cup pickup, repeated espresso/sugar/ice actions, FPP/SPP/TPP cameras, POS batches, and 3D cafe flow.")
	cafe.queue_free()
	await process_frame
	quit()
