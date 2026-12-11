extends SceneTree


class MockCustomer extends Node3D:
	var order: Dictionary = {}
	var state := ""
	var customer_name := ""
	var waiting_minutes := 0

	func assign_order(next_order: Dictionary, _target: Vector3, next_state: String) -> void:
		order = next_order
		state = next_state

	func set_guest_name(next_name: String) -> void:
		customer_name = next_name

	func begin_waiting(maximum_minutes: int) -> void:
		waiting_minutes = maximum_minutes

	func move_to(_target: Vector3, next_state: String) -> void:
		state = next_state


func _initialize() -> void:
	call_deferred("_test_customer_queue")


func _test_customer_queue() -> void:
	seed(1)
	var manager_script := load("res://modules/coffee_shop/scripts/game_manager.gd") as GDScript
	var manager := manager_script.new() as Node
	manager.name = "GameManager"
	root.add_child(manager)
	await process_frame
	var hud_scene := load("res://modules/coffee_shop/ui/hud.tscn") as PackedScene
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

	if manager.get("active_customer") != first or first.state != "counter":
		push_error("The first customer should be guided to the cashier.")
		quit(1)
		return
	if manager.get("queued_customers").size() != 1 or second.state != "queue":
		push_error("Additional customers should wait in a FIFO queue.")
		quit(1)
		return
	manager.call("_on_customer_at_counter", first)
	var first_order: Dictionary = manager.get("current_order")
	if first_order.is_empty() or first.order != first_order or first.state != "waiting":
		push_error("The active customer should receive an order upon reaching the counter.")
		quit(1)
		return
	hud.call("_update_queue_list")
	var queue_list := hud.get("_queue_list") as VBoxContainer
	if queue_list.get_child_count() != 1:
		push_error("The HUD task list should display the queued customer's order.")
		quit(1)
		return
	hud.call("_show_queued_task", second)
	var feedback_label: Label = hud.get("_feedback_label")
	if not feedback_label.text.contains(second.customer_name):
		push_error("Selecting a queued customer should show a concise queue summary.")
		quit(1)
		return

	manager.set("active_customer", null)
	manager.call("_promote_customer")
	manager.call("_on_customer_at_counter", second)
	var promoted_order: Dictionary = manager.get("current_order")
	if manager.get("active_customer") != second or promoted_order.is_empty() or promoted_order != second.order:
		push_error("Promoting a queued customer should create and assign its order at the counter.")
		quit(1)
		return
	if manager.get("queued_customers").size() != 0:
		push_error("The promoted customer should be removed from the queue.")
		quit(1)
		return

	var customer_scene := load("res://modules/coffee_shop/scenes/characters/customer.tscn") as PackedScene
	var dining_customer := customer_scene.instantiate() as CharacterBody3D
	dining_customer.position = Vector3(5.15, 0, 0.45)
	root.add_child(dining_customer)
	await process_frame
	var mezzanine_seat := Vector3(0.8, 3.2, -4.08)
	dining_customer.call("move_to", mezzanine_seat, "seat")
	var dining_route: Array = dining_customer.get("_route_waypoints")
	if (
		dining_route.size() != 8
		or dining_route[0].distance_to(Vector3(6.11, 0.02, 4.0)) > 0.1
		or dining_route[1].distance_to(Vector3(6.11, 0.0, 1.35)) > 0.1
		or dining_route[2].distance_to(Vector3(6.11, 1.6, -2.11)) > 0.1
		or dining_route[3].distance_to(Vector3(2.65, 3.2, -2.11)) > 0.1
		or dining_route[7].distance_to(mezzanine_seat) > 0.1
	):
		push_error("Dine-in customers should use the cafe stairs and aisle to reach mezzanine seats.")
		quit(1)
		return

	print("Queued orders persist, and dine-in customers receive upstairs stair routes.")
	quit()
