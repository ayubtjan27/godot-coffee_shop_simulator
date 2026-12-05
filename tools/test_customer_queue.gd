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

	print("Queued customer orders persist through promotion.")
	quit()
