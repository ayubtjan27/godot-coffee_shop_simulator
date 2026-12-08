extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://scripts/game_manager.gd") as GDScript).new()
		manager.name = "GameManager"
		root.add_child(manager)

	var cafe_scene := load("res://scenes/main_cafe.tscn") as PackedScene
	var cafe := cafe_scene.instantiate()
	root.add_child(cafe)
	for _frame in range(10):
		await physics_frame

	var environment := cafe.get_node("CafeInterior") as Node3D
	var player := cafe.get_node("PlayerBarista") as CharacterBody3D
	for node_name in [
		"Academy commercial espresso machine",
		"Self-service bean-to-cup machine",
		"Academy coffee flavor wheel",
		"Coffee shop illuminated gate monument",
		"Rear parking lot asphalt",
		"Parking to road asphalt apron",
		"North side landscaped garden lawn",
		"East-side public road",
		"Main Hall high ceiling and rooftop deck",
		"Rooftop cafe table 0",
		"Rooftop graphite guard post",
	]:
		if environment.get_node_or_null(node_name) == null:
			push_error("A requested integrated world zone is missing: %s." % node_name)
			quit(1)
			return

	for target in [
		Vector3(-20.0, 0.02, 0.0),
		Vector3(-12.2, 0.02, 6.4),
		Vector3(0.0, 0.02, 23.0),
		Vector3(-8.0, 0.02, -18.0),
		Vector3(13.0, 0.02, -26.0),
		Vector3(0.0, 7.19, 0.0),
	]:
		var path := NavigationServer3D.map_get_path(
			(cafe.get_node("CustomerNavigation") as NavigationRegion3D).get_navigation_map(),
			Vector3(0, 0.02, 3.8),
			target,
			true
		)
		if path.size() < 2:
			push_error("The navigation network should connect the cafe entrance to %s." % target)
			quit(1)
			return

	player.call("teleport_to", Vector3(0, 0, 3.8))
	player.call("set_move_target", Vector3(-19.0, 0.02, 0.0), 0.55)
	var reached_academy := false
	for _frame in range(1200):
		await physics_frame
		if player.global_position.distance_to(Vector3(-19.0, 0.02, 0.0)) < 0.65:
			reached_academy = true
			break
	if not reached_academy:
		push_error(
			"The barista should walk through the side entrance into the Coffee Academy: position=%s waypoint=%s index=%s direct=%s."
			% [
				player.global_position,
				player.get("_auto_waypoints")[player.get("_auto_waypoint_index")],
				player.get("_auto_waypoint_index"),
				player.get("_auto_direct_waypoints"),
			]
		)
		quit(1)
		return
	if str(environment.call("get_academy_interaction", player.global_position)) != "academy":
		push_error("The Coffee Academy should offer its contextual brewing interaction.")
		quit(1)
		return

	var rooftop_seat: Dictionary = {}
	for seat in environment.get("_seat_spots"):
		if str(seat.get("zone", "")) == "rooftop":
			rooftop_seat = seat
			break
	if rooftop_seat.is_empty():
		push_error("The rooftop should register usable dine-in seats.")
		quit(1)
		return
	player.call("teleport_to", Vector3(0.0, 0.02, 3.8))
	player.call("set_move_target", rooftop_seat["stand_position"], 0.55)
	var reached_rooftop := false
	for _frame in range(1800):
		await physics_frame
		if player.global_position.distance_to(rooftop_seat["stand_position"]) < 0.75:
			reached_rooftop = true
			break
	if not reached_rooftop or player.global_position.y < 7.0:
		var rooftop_collision_details := ""
		for collision_index in range(player.get_slide_collision_count()):
			var collision := player.get_slide_collision(collision_index)
			rooftop_collision_details += "%s @ %s normal=%s; " % [
				collision.get_collider().name,
				collision.get_collider().global_position,
				collision.get_normal(),
			]
		push_error(
			"The barista should walk from the main entrance to a rooftop seat: position=%s target=%s waypoint=%s index=%s direct=%s velocity=%s collisions=%s."
			% [
				player.global_position,
				rooftop_seat["stand_position"],
				player.get("_auto_waypoints")[player.get("_auto_waypoint_index")] if bool(player.get("_auto_move_active")) else Vector3.ZERO,
				player.get("_auto_waypoint_index"),
				player.get("_auto_direct_waypoints"),
				player.velocity,
				rooftop_collision_details,
			]
		)
		quit(1)
		return
	var customer_scene := load("res://scenes/characters/customer.tscn") as PackedScene
	var customer := customer_scene.instantiate() as CharacterBody3D
	customer.position = Vector3(0.0, 0.02, 3.8)
	player.call("teleport_to", Vector3(-18.0, 0.02, 0.0))
	cafe.add_child(customer)
	await physics_frame
	customer.call("move_to", rooftop_seat["stand_position"], "rooftop_test")
	var customer_reached_rooftop := false
	for _frame in range(2400):
		await physics_frame
		if customer.global_position.distance_to(rooftop_seat["stand_position"]) < 0.75:
			customer_reached_rooftop = true
			break
	if not customer_reached_rooftop or customer.global_position.y < 7.0:
		var customer_collisions := ""
		for collision_index in range(customer.get_slide_collision_count()):
			var collision := customer.get_slide_collision(collision_index)
			customer_collisions += "%s @ %s normal=%s; " % [
				collision.get_collider().name,
				collision.get_collider().global_position,
				collision.get_normal(),
			]
		push_error(
			"Customer AI should climb to rooftop dine-in seats: position=%s target=%s waypoint=%s index=%s velocity=%s collisions=%s."
			% [
				customer.global_position,
				rooftop_seat["stand_position"],
				customer.get("_move_target"),
				customer.get("_route_waypoint_index"),
				customer.velocity,
				customer_collisions,
			]
		)
		quit(1)
		return
	for step in range(5):
		if str(environment.call("advance_academy_step")).is_empty():
			push_error("Each of the five coffee preparation steps should provide guidance.")
			quit(1)
			return
	if int(environment.call("get_academy_step")) != 4 or str(environment.call("get_academy_step_label")) != "5/5 • Latte Art selesai":
		push_error("The academy/self-service sequence should complete after five guided steps.")
		quit(1)
		return

	var road_target := Vector3(13.0, 0.02, 0.0)
	player.call("teleport_to", Vector3(-8.0, 0.02, -18.0))
	await physics_frame
	player.call("set_move_target", road_target, 0.75)
	var reached_road := false
	var fall_position := Vector3.ZERO
	for _frame in range(1800):
		await physics_frame
		if player.global_position.y < -0.5 and fall_position == Vector3.ZERO:
			fall_position = player.global_position
		if player.global_position.distance_to(road_target) <= 1.0:
			reached_road = true
			break
	if not reached_road or player.global_position.y < -0.5:
		push_error(
			(
				"The barista should walk from the parking asphalt to the main road without falling: "
				+ 				"position=%s target=%s fall_position=%s on_floor=%s waypoint=%s waypoint_index=%s auto_move=%s direct=%s velocity=%s."
			)
			% [
				player.global_position,
				road_target,
				fall_position,
				player.is_on_floor(),
				player.get("_auto_waypoints")[player.get("_auto_waypoint_index")] if bool(player.get("_auto_move_active")) else Vector3.ZERO,
				player.get("_auto_waypoint_index"),
				player.get("_auto_move_active"),
				player.get("_auto_direct_waypoints"),
				player.velocity,
			]
		)
		quit(1)
		return

	var distant_target := Vector3(100.0, 0.02, 100.0)
	player.call("set_move_target", distant_target, 0.75)
	if player.global_position.distance_to(distant_target) > 0.01 or bool(player.get("_auto_move_active")):
		push_error("Auto-walk destinations farther than 50 m should teleport instantly.")
		quit(1)
		return
	player.call("respawn")
	if player.global_position.distance_to(Vector3(0.0, 0.02, 4.1)) > 0.01:
		push_error("Respawn should return the barista to the safe main entrance.")
		quit(1)
		return
	player.call("teleport_to", Vector3(4.0, -2.5, 0.0))
	await physics_frame
	if player.global_position.distance_to(Vector3(0.0, 0.02, 4.1)) > 0.01:
		push_error("Falling below the world should automatically respawn the barista.")
		quit(1)
		return

	print("The Academy, rooftop, garden, parking, and gate are connected; player and customer reach rooftop dining.")
	quit()
