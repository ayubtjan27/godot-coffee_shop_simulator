extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var cafe_scene := load("res://modules/coffee_shop/scenes/main_cafe.tscn") as PackedScene
	var cafe: Node3D = cafe_scene.instantiate()
	root.add_child(cafe)
	for frame: int in range(10):
		await physics_frame
	var environment: Node3D = cafe.get_node("CafeInterior")
	var player: CharacterBody3D = cafe.get_node("PlayerBarista")
	for node_name: String in [
		"Academy espresso machine 0",
		"Bean-to-cup dispenser 0",
		"Academy Coffee Flavor Wheel",
		"Monument sign dark base",
		"Rear parking asphalt lot",
		"Lush green garden lawn",
		"Main Road two-way asphalt",
		"Main Hall ceiling slab",
	]:
		if environment.find_child(node_name, true, false) == null:
			_fail("Missing original cafe environment node %s" % node_name)
			return

	var entrance := Vector3(0, 0.02, 3.8)
	var parking := Vector3(7.7, 0.02, -12.0)
	var patio := Vector3(-1.0, 0.02, 8.6)
	var region: NavigationRegion3D = cafe.get_node("CustomerNavigation")
	for target: Vector3 in [patio, Vector3(-2.0, 0.02, 15.5), parking]:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(
			region.get_navigation_map(), entrance, target, true,
		)
		if path.size() < 2 or path[-1].distance_to(target) > 1.25:
			_fail("Cafe navigation did not reach %s" % target)
			return

	player.call("teleport_to", entrance)
	player.call("set_move_target", patio, 0.65)
	for frame: int in range(1050):
		if player.position.distance_to(patio) < 0.9:
			break
		await physics_frame
	if player.position.distance_to(patio) >= 0.9:
		_fail("The barista could not walk from the main entrance to the patio.")
		return
	print("The migrated Cafe Academy, self-service bar, garden, parking, gate and outdoor navigation passed.")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

