extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var manager := root.get_node_or_null("GameManager")
	if manager == null:
		manager = (load("res://modules/coffee_shop/scripts/game_manager.gd") as GDScript).new()
		manager.name = "GameManager"
		root.add_child(manager)

	var cafe := (load("res://modules/coffee_shop/scenes/main_cafe.tscn") as PackedScene).instantiate()
	root.add_child(cafe)
	for _frame in range(8):
		await physics_frame

	var player := cafe.get_node("PlayerBarista") as CharacterBody3D
	var cashier: Vector3 = manager.get_script().get_script_constant_map()["STATION_POSITIONS"]["cashier"]
	player.call("teleport_to", Vector3(0, 0, 4.2))
	for _frame in range(2):
		await physics_frame
	player.call("set_move_target", cashier, 0.45)

	var reached_cashier := false
	for _frame in range(900):
		await physics_frame
		var position := player.global_position
		if absf(position.x) < 4.8 and position.z > -2.2 and position.z < -0.9:
			push_error("The barista route must go around the counter, never through its collision.")
			quit(1)
			return
		if position.distance_to(cashier) <= 0.55:
			reached_cashier = true
			break
	if not reached_cashier:
		push_error(
			"Auto movement should reach the bartender-side cashier station: position=%s target=%s velocity=%s."
			% [player.global_position, cashier, player.velocity]
		)
		quit(1)
		return

	var cafe_environment := cafe.get_node("CafeInterior")
	var seats: Array = cafe_environment.get("_seat_spots")
	var upper_seat: Dictionary = {}
	var ground_seat: Dictionary = {}
	for index in range(seats.size()):
		var seat: Dictionary = seats[index]
		seat["index"] = index
		if float(seat["position"].y) > 1.0 and upper_seat.is_empty():
			upper_seat = seat.duplicate()
		elif float(seat["position"].y) <= 1.0 and ground_seat.is_empty():
			ground_seat = seat.duplicate()

	if ground_seat.is_empty() or upper_seat.is_empty():
		push_error("The cafe should register dine-in seats on both floors.")
		quit(1)
		return

	for seat in [ground_seat, upper_seat]:
		var seat_position: Vector3 = seat["position"]
		var stand_position: Vector3 = seat["stand_position"]
		player.call("teleport_to", stand_position + Vector3(0.65, 0, 0))
		player.call("sit_at", seat)
		await physics_frame
		var collision_shape := player.get_node("CollisionShape3D") as CollisionShape3D
		if collision_shape.disabled:
			push_error("The player collision must remain active during the walk-up to a seat.")
			quit(1)
			return

		var seated := false
		for _frame in range(180):
			await physics_frame
			if bool(player.call("is_sitting")):
				seated = true
				break
		if not seated or player.global_position.distance_to(seat_position) > 0.02:
			push_error(
				"The player should reach and sit at the requested floor: seated=%s position=%s seat=%s."
				% [seated, player.global_position, seat_position]
			)
			quit(1)
			return

		for _frame in range(60):
			await physics_frame
			if player.global_position.distance_to(seat_position) > 0.02:
				push_error("The seated barista must remain anchored on the current floor.")
				quit(1)
				return

		player.call("stand_up")
		for _frame in range(6):
			await physics_frame
		if absf(player.global_position.y - seat_position.y) > 0.05:
			push_error("Standing up must not drop the barista through the floor.")
			quit(1)
			return

	print("The barista routed around the counter and remained supported while sitting on both floors.")
	quit()
