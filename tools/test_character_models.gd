extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var barista_root := Node3D.new()
	root.add_child(barista_root)
	var barista_animation := CharacterVisual.build(barista_root, true, 1)
	if barista_animation == null:
		push_error("Barista model did not load.")
		quit(1)
		return
	await process_frame
	if barista_animation.current_animation != "HumanArmature|Man_Idle":
		push_error("Barista idle animation did not start.")
		quit(1)
		return
	var apron := barista_root.get_node_or_null("GreenApron") as MeshInstance3D
	if apron == null:
		push_error("Barista apron was not created.")
		quit(1)
		return
	var body := barista_root.find_child("BaseHuman", true, false) as MeshInstance3D
	if body == null:
		push_error("Barista body mesh was not found.")
		quit(1)
		return
	var has_green_shirt := false
	for surface in range(body.mesh.get_surface_count()):
		var material := body.get_surface_override_material(surface) as StandardMaterial3D
		if material != null and material.albedo_color == CharacterVisual.UNIFORM_GREEN:
			has_green_shirt = true
	if not has_green_shirt:
		push_error("Barista shirt was not recolored green.")
		quit(1)
		return
	CharacterVisual.set_sitting(barista_animation, true)
	if barista_animation.current_animation != "HumanArmature|Man_Sitting":
		push_error("The barista should use the authored seated pose.")
		quit(1)
		return
	CharacterVisual.set_sitting(barista_animation, false)
	if barista_animation.current_animation != "HumanArmature|Man_Idle":
		push_error("Standing up should restore the barista idle pose.")
		quit(1)
		return
	CharacterVisual.set_walking(barista_animation, true)
	if barista_animation.current_animation != "HumanArmature|Man_Walk":
		push_error("Barista walk animation did not start.")
		quit(1)
		return

	for seed_value in range(1, 9):
		var customer_root := Node3D.new()
		root.add_child(customer_root)
		var customer_animation := CharacterVisual.build(customer_root, false, seed_value)
		if customer_animation == null:
			push_error("Customer model did not load for seed %d." % seed_value)
			quit(1)
			return
		var idle_animation := (
			"HumanArmature|Man_Idle"
			if customer_animation.has_animation("HumanArmature|Man_Idle")
			else "HumanArmature|Female_Idle"
		)
		if customer_animation.current_animation != idle_animation:
			push_error("Customer idle animation did not start for seed %d." % seed_value)
			quit(1)
			return
		CharacterVisual.set_walking(customer_animation, true)
		var walk_animation := idle_animation.replace("_Idle", "_Walk")
		if customer_animation.current_animation != walk_animation:
			push_error("Customer walk animation did not start for seed %d." % seed_value)
			quit(1)
			return
		print("Customer seed %d: %s" % [seed_value, idle_animation])
	print("Character models, outfit materials, and idle/walk animations passed.")
	quit()
