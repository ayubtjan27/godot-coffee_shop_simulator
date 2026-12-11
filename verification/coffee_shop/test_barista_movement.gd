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

	var barista_scene := load("res://modules/coffee_shop/scenes/characters/barista.tscn") as PackedScene
	var barista := barista_scene.instantiate() as CharacterBody3D
	root.add_child(barista)
	await physics_frame
	await physics_frame

	var distance_travelled := 0.0
	var previous_position := barista.global_position
	var animation_player := barista.get("_animation_player") as AnimationPlayer
	var sample_count := 72
	for sample in range(sample_count):
		var angle := TAU * float(sample) / float(sample_count)
		barista.call("set_move_input", Vector2(cos(angle), sin(angle)))
		for _frame in range(2):
			await physics_frame
			distance_travelled += previous_position.distance_to(barista.global_position)
			previous_position = barista.global_position
			if (
				not barista.is_on_floor()
				or absf(barista.global_position.y) > 0.03
				or absf(barista.velocity.y) > 0.01
			):
				push_error("The barista must stay grounded through a continuous 360-degree joystick turn.")
				quit(1)
				return
			var visual_root := barista.get_node("CharacterVisual") as Node3D
			if absf(visual_root.position.y) > 0.001:
				push_error("The barista visual must not bob above the floor while walking.")
				quit(1)
				return
			var horizontal_speed := Vector2(barista.velocity.x, barista.velocity.z).length()
			if horizontal_speed > 0.12:
				var expected_animation_scale := clampf(horizontal_speed / float(barista.get("walk_speed")), 0.15, 1.0)
				if (
					animation_player.current_animation != "HumanArmature|Man_Walk"
					or absf(animation_player.speed_scale - expected_animation_scale) > 0.01
				):
					push_error(
						"Walking animation mismatch at sample %d: %s, scale %.3f, expected %.3f, speed %.3f"
						% [
							sample,
							animation_player.current_animation,
							animation_player.speed_scale,
							expected_animation_scale,
							horizontal_speed,
						]
					)
					quit(1)
					return
			elif animation_player.current_animation != "HumanArmature|Man_Idle":
				push_error("The barista should stop walking animation when horizontal movement stalls.")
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

	print("Barista stayed grounded through a continuous 360-degree joystick turn.")
	quit()
