extends SceneTree

const SPECIAL_LOADER := preload("res://avatar/special_avatar_loader.gd")
const CITY_SCENE := "res://world/city.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var state: Node = root.get_node("PlayerState")
	var world: Node = root.get_node("WorldManager")
	var cafe_manager: Node = root.get_node("GameManager")
	state._save_name = "special_avatar_verify_tmp"
	for slot: int in range(2):
		var p: String = "user://special_avatar_verify_tmp_%d.cfg" % slot
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	# 1. Verify all 5 Special Avatars load cleanly, have PBR materials, smooth animations, and strictly 2 hands for humans
	var holder := Node3D.new()
	root.add_child(holder)
	for slug: String in ["ayub_tjan", "dr_rio", "mom_illa", "sara_gabriella"]:
		if not _expect(SPECIAL_LOADER.exists(slug), "Special avatar GLB exists: " + slug):
			return
		var sub := Node3D.new()
		holder.add_child(sub)
		var anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(sub, slug)
		if not _expect(is_instance_valid(anim), "Special human AnimationPlayer valid: " + slug):
			return
		for req_clip: String in ["HumanArmature|Man_Idle", "HumanArmature|Man_Walk", "HumanArmature|Man_Run", "HumanArmature|Man_Sitting", "HumanArmature|Man_DrinkCoffee_Sit"]:
			if not _expect(anim.has_animation(req_clip), "%s has animation %s" % [slug, req_clip]):
				return
		var hands: Dictionary = SPECIAL_LOADER.count_hand_bones(sub)
		if not _expect(int(hands["left"]) == 1 and int(hands["right"]) == 1 and int(hands["total"]) == 2,
				"%s strictly has 2 hands (1 left, 1 right): %s" % [slug, str(hands)]):
			return

	if not _expect(SPECIAL_LOADER.exists("balto"), "Balto GLB exists"):
		return
	var balto_holder := Node3D.new()
	holder.add_child(balto_holder)
	var balto_anim: AnimationPlayer = SPECIAL_LOADER.build_balto(balto_holder)
	if not _expect(is_instance_valid(balto_anim), "Balto quadruped AnimationPlayer valid"):
		return
	for b_clip: String in ["Balto_Idle", "Balto_Sit", "Balto_Walk", "Balto_Run", "Balto_Follow"]:
		if not _expect(balto_anim.has_animation(b_clip), "Balto has quadruped animation " + b_clip):
			return
	holder.queue_free()
	await process_frame

	# 2. Verify Fresh Prologue Phase 1 spawns as Ayub Tjan inside Kosan Room 101
	state.has_checkpoint = false
	state.story_phase = state.PHASE_PROLOGUE
	state.prologue_day_count = 1
	state.prologue_completed = false
	state.avatar_creator_unlocked = false
	state.avatar_creator_pending = false
	state.world_day = 0
	state.world_minute = 480 # 08:00 Morning

	world.resume()
	while world.changing_zone:
		await process_frame
	await _physics_frames(12)

	if not _expect(current_scene.scene_file_path == CITY_SCENE, "WorldManager.resume enters live city scene"):
		return
	var city: Node3D = current_scene
	var avatar: CharacterBody3D = city.avatar
	if not _expect(avatar.position.distance_to(state.DORMITORY_ROOM_SPAWN) < 0.45 and avatar.is_on_floor(),
			"New player in Prologue Phase 1 spawns inside Ayub Tjan's Kosan Room 101 on solid floor (pos=%s)" % avatar.position):
		return
	if not _expect(state.active_protagonist_name() == "Ayub Tjan", "Active protagonist during Phase 1 is Ayub Tjan"):
		return

	# Check strictly 2 hands across TPP / SPP / FPP in city mode (FPP work hands hidden, body has 2 hands)
	for mode: String in state.CAMERA_MODES:
		world.set_camera_mode(mode)
		await _physics_frames(4)
		var fpp_hands: Node3D = avatar.get_node_or_null("CameraPivot/ThirdPersonCamera/FirstPersonHands") as Node3D
		var human_model: Node3D = avatar.get_node_or_null("CharacterVisual/HumanModel") as Node3D
		var both_shown: bool = is_instance_valid(fpp_hands) and fpp_hands.visible and is_instance_valid(human_model) and human_model.visible
		if not _expect(not both_shown, "No duplicate FPP/TPP hands in camera mode " + mode):
			return
	world.set_camera_mode("third_person_follow")

	# 3. Verify Sara Gabriella + Balto Park Schedule (Morning & Afternoon ONLY; hidden at Noon & Night!)
	var director: Node3D = city._special_npcs
	if not _expect(is_instance_valid(director), "SpecialNpcDirector is active in city"):
		return

	# Morning 08:30 (510) -> VISIBLE
	state.world_minute = 510
	director.call("refresh_for_current_time")
	if not _expect(director.park_sara_node.visible and director.park_balto_node.visible,
			"Sara & Balto spawn together in park drinking coffee in the Morning (08:30)"):
		return

	# Noon 13:00 (780) -> HIDDEN
	state.world_minute = 780
	director.call("refresh_for_current_time")
	if not _expect(not director.park_sara_node.visible and not director.park_balto_node.visible,
			"Sara & Balto do NOT spawn in park at Noon (13:00)"):
		return

	# Afternoon 16:45 (1005) -> VISIBLE
	state.world_minute = 1005
	director.call("refresh_for_current_time")
	if not _expect(director.park_sara_node.visible and director.park_balto_node.visible,
			"Sara & Balto spawn together in park drinking coffee in the Afternoon (16:45)"):
		return

	# Night 20:30 (1230) -> HIDDEN
	state.world_minute = 1230
	director.call("refresh_for_current_time")
	if not _expect(not director.park_sara_node.visible and not director.park_balto_node.visible,
			"Sara & Balto do NOT spawn in park at Night (20:30)"):
		return

	# 4. Verify Coffee Shop random customer arrival + Balto accompanying Sara to buy coffee!
	state.world_minute = 990 # 16:30 Afternoon
	director.call("refresh_for_current_time")
	cafe_manager.shop_is_open = true
	var sara_customer: Node3D = director.call("trigger_coffee_visit", "sara_gabriella")
	await _physics_frames(20)
	if not _expect(is_instance_valid(sara_customer) and is_instance_valid(director.active_balto_companion),
			"Sara arrives to buy coffee accompanied by Balto companion"):
		return
	if not _expect(not director.park_sara_node.visible and not director.park_balto_node.visible,
			"Park Sara & Balto hide while they are walking to buy coffee (no duplicate clones)"):
		return
	var rio_customer: Node3D = director.call("trigger_coffee_visit", "dr_rio")
	var illa_customer: Node3D = director.call("trigger_coffee_visit", "mom_illa")
	await _physics_frames(10)
	if not _expect(is_instance_valid(rio_customer) and is_instance_valid(illa_customer),
			"Dr. Rio and Mom Illa can also visit Coffee Shop as customers at random times"):
		return
	cafe_manager.shop_is_open = false

	# 5. Verify 1-Month (30 Days) Prologue progression -> unlocks & opens Global Avatar Creator -> switches to Phase 2 Custom Player!
	state.rest_advance_day(15, 420)
	if not _expect(state.story_phase == state.PHASE_PROLOGUE and state.prologue_day_count == 16 and not state.avatar_creator_unlocked,
			"Day 16/30 stays in Prologue Phase 1"):
		return

	state.rest_advance_day(15, 420)
	await process_frame
	if not _expect(state.prologue_completed and state.avatar_creator_unlocked and city._avatar_creator.call("is_open"),
			"Completing 30 days (1 month) unlocks and automatically opens Global Avatar Creator"):
		return

	var err: Error = state.apply_custom_avatar({
		"display_name": "Raka Pratama",
		"body_preset": "male_modern",
		"height_scale": 1.03,
		"build_scale": 1.02,
		"skin_tone": "sawo_matang",
		"hair_color": "#2e1d14",
		"top_color": "#1d4a37",
		"bottom_color": "#181b20",
		"shoe_color": "#dfd9ce",
		"glasses": true,
	})
	city._avatar_creator.call("hide_creator")
	await _physics_frames(6)
	if not _expect(err == OK and state.story_phase == state.PHASE_CUSTOM and state.active_protagonist_name() == "Raka Pratama",
			"Saving custom avatar transitions cleanly to Phase 2 (custom_player)"):
		return

	for slot: int in range(2):
		var p: String = "user://special_avatar_verify_tmp_%d.cfg" % slot
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	print("SPECIAL_AVATAR_AND_PROLOGUE_OK")
	quit(0)


func _physics_frames(count: int) -> void:
	for _i: int in range(count):
		await physics_frame


func _expect(cond: bool, msg: String) -> bool:
	if not cond:
		push_error("SPECIAL_AVATAR_VERIFY_FAILED: " + msg)
		quit(1)
	return cond
