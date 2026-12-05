extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.position.y = -0.1
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(12, 0.2, 12)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)

	var barista_scene := load("res://scenes/characters/barista.tscn") as PackedScene
	var barista := barista_scene.instantiate() as CharacterBody3D
	root.add_child(barista)
	await physics_frame
	await physics_frame

	var directions := [
		Vector2(-1, 0),
		Vector2(-1, -1),
		Vector2(0, -1),
		Vector2(1, -1),
		Vector2(1, 0),
		Vector2(1, 1),
		Vector2(0, 1),
		Vector2(-1, 1),
	]
	var distance_travelled := 0.0
	var previous_position := barista.global_position
	for direction in directions:
		barista.call("set_move_input", direction)
		for _frame in range(12):
			await physics_frame
			distance_travelled += previous_position.distance_to(barista.global_position)
			previous_position = barista.global_position
			if not barista.is_on_floor() or absf(barista.global_position.y) > 0.03:
				push_error("The barista must stay grounded while the joystick changes direction.")
				quit(1)
				return
			var visual_root := barista.get_node("CharacterVisual") as Node3D
			if absf(visual_root.position.y) > 0.001:
				push_error("The barista visual must not bob above the floor while walking.")
				quit(1)
				return

	barista.call("set_move_input", Vector2.ZERO)
	for _frame in range(12):
		await physics_frame
		if not barista.is_on_floor() or absf(barista.global_position.y) > 0.03:
			push_error("The barista must remain grounded while slowing to a stop.")
			quit(1)
			return

	if distance_travelled < 1.0:
		push_error("The barista should keep moving smoothly through all joystick directions.")
		quit(1)
		return

	print("Barista stayed grounded through a full joystick rotation.")
	quit()
