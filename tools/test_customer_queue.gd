extends SceneTree


class MockCustomer extends Node3D:
	var order: Dictionary = {}
	var state := ""

	func assign_order(next_order: Dictionary, _target: Vector3, next_state: String) -> void:
		order = next_order
		state = next_state

	func move_to(_target: Vector3, next_state: String) -> void:
		state = next_state


func _initialize() -> void:
	call_deferred("_test_customer_queue")


func _test_customer_queue() -> void:
	var manager_script := load("res://scripts/game_manager.gd") as GDScript
	var manager := manager_script.new() as Node
	manager.name = "GameManager"
	root.add_child(manager)
	await process_frame
	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	root.add_child(hud)
	await process_frame

	var first := MockCustomer.new()
	var second := MockCustomer.new()
	root.add_child(first)
	root.add_child(second)
	manager.call("register_customer", first)
	manager.call("register_customer", second)
	await process_frame

	var first_order: Dictionary = manager.get("current_order")
	if first_order.is_empty() or first.order != first_order or first.state != "counter":
		push_error("The active customer should receive an order and move to the counter.")
		quit(1)
		return
	if second.order.is_empty() or second.state != "queue":
		push_error("Queued customers should receive an order before reaching the counter.")
		quit(1)
		return
	if manager.get("queued_customers").size() != 1:
		push_error("The second customer should remain in the queue.")
		quit(1)
		return
	var queue_list: VBoxContainer = hud.get("_queue_list")
	if queue_list.get_child_count() != 1:
		push_error("The HUD task list should display the queued customer's order.")
		quit(1)
		return
	hud.call("_show_queued_task", second)
	var feedback_label: Label = hud.get("_feedback_label")
	if not feedback_label.text.contains(str(second.order.get("drink", ""))):
		push_error("Selecting a queued task should show a concise order summary.")
		quit(1)
		return

	manager.set("active_customer", null)
	manager.call("_promote_customer")
	var promoted_order: Dictionary = manager.get("current_order")
	if manager.get("active_customer") != second or promoted_order != second.order:
		push_error("Promoting a queued customer should retain that customer's original order.")
		quit(1)
		return
	if manager.get("queued_customers").size() != 0:
		push_error("The promoted customer should be removed from the queue.")
		quit(1)
		return

	var customer_scene := load("res://scenes/characters/customer.tscn") as PackedScene
	var dining_customer := customer_scene.instantiate() as CharacterBody3D
	dining_customer.position = Vector3(5.15, 0, 0.45)
	root.add_child(dining_customer)
	await process_frame
	var mezzanine_seat := Vector3(3.4, 3.2, -4.8)
	dining_customer.call("move_to", mezzanine_seat, "seat")
	var dining_route: Array = dining_customer.get("_route_waypoints")
	if (
		dining_route.size() != 8
		or dining_route[0].distance_to(Vector3(4.25, 0.0, 2.45)) > 0.1
		or dining_route[1].distance_to(Vector3(4.25, 1.65, -1.25)) > 0.1
		or dining_route[2].distance_to(Vector3(2.2, 3.2, -1.25)) > 0.1
		or dining_route[3].distance_to(Vector3(1.7, 3.2, -1.25)) > 0.1
		or dining_route[4].distance_to(Vector3(1.7, 3.2, -2.65)) > 0.1
		or dining_route[5].distance_to(Vector3(3.4, 3.2, -2.65)) > 0.1
		or dining_route[6].distance_to(Vector3(3.4, 3.2, -3.2)) > 0.1
		or dining_route[7].distance_to(mezzanine_seat) > 0.1
	):
		push_error("Dine-in customers should use the stairs and open aisle to reach mezzanine seats.")
		quit(1)
		return

	print("Queued orders persist, and dine-in customers receive upstairs stair routes.")
	quit()
