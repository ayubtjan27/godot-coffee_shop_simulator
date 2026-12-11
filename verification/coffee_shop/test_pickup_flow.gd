extends SceneTree


class MockCustomer extends Node3D:
	var called_to_pickup := false

	func call_to_pickup(_target: Vector3) -> void:
		called_to_pickup = true


var _served_customer: Node3D


func _initialize() -> void:
	call_deferred("_test_pickup_flow")


func _test_pickup_flow() -> void:
	var manager_script := load("res://modules/coffee_shop/scripts/game_manager.gd") as GDScript
	var manager := manager_script.new() as Node
	root.add_child(manager)
	await process_frame
	manager.set("cash", 1000)
	manager.set("reputation", 60)
	manager.set("cups_sold", 0)
	manager.set("mistakes", 0)
	manager.set("current_order", {
		"customer_name": "Alya",
		"drink": "Cappuccino",
		"price": 30000,
		"serving": "dine_in",
	})
	manager.set("stage", "ready")
	var customer := MockCustomer.new()
	root.add_child(customer)
	manager.set("active_customer", customer)
	manager.connect("customer_served", _on_customer_served)

	manager.call("serve_order", "takeaway")
	if manager.get("pickup_orders").size() != 0 or manager.get("cash") != 1000:
		push_error("Incorrect serving style must not create a pickup order or pay the player.")
		quit(1)
		return

	manager.call("serve_order", "dine_in")
	if manager.get("pickup_orders").size() != 1 or manager.get("cash") != 1000:
		push_error("Serving should queue the drink and defer payment until pickup.")
		quit(1)
		return
	if not customer.called_to_pickup:
		push_error("Customer was not routed to the pickup counter.")
		quit(1)
		return

	var pickup_orders: Array = manager.get("pickup_orders")
	if bool(pickup_orders[0]["started"]):
		push_error("Pickup timer should not begin before the customer reaches the counter.")
		quit(1)
		return
	manager.call("recall_pickup", 0)
	if bool(pickup_orders[0]["recall_used"]):
		push_error("Pickup cannot be recalled before the initial wait.")
		quit(1)
		return

	manager.call("_on_customer_at_pickup", customer)
	if not bool(pickup_orders[0]["started"]):
		push_error("Pickup timer should start once the customer arrives.")
		quit(1)
		return
	if float(pickup_orders[0]["remaining"]) < 3.0 or float(pickup_orders[0]["remaining"]) > 9.0:
		push_error("Pickup wait must be randomized between 3 and 9 seconds.")
		quit(1)
		return

	pickup_orders[0]["elapsed"] = 3.1
	pickup_orders[0]["remaining"] = 5.0
	manager.call("recall_pickup", 0)
	if not bool(pickup_orders[0]["recall_used"]):
		push_error("Pickup recall should be available after the wait threshold.")
		quit(1)
		return
	if float(pickup_orders[0]["remaining"]) > 1.5:
		push_error("Pickup recall should bring the customer back promptly.")
		quit(1)
		return

	manager.call("_complete_pickup", 0)
	if manager.get("cash") != 31000 or manager.get("cups_sold") != 1:
		push_error("Successful pickup should complete the sale.")
		quit(1)
		return
	if manager.get("reputation") != 40:
		push_error("Incorrect serving style should affect the pickup rating.")
		quit(1)
		return
	if _served_customer != customer:
		push_error("Customer should finish the dine-in flow after collecting the drink.")
		quit(1)
		return
	print("Pickup timing, serving validation, recall, and transaction flow passed.")
	quit()


func _on_customer_served(customer: Node3D) -> void:
	_served_customer = customer
