extends Node

signal state_changed
signal order_changed
signal feedback_changed(message: String)
signal customer_served(customer: Node3D)
signal customer_at_pickup(customer: Node3D)

const API_BASE_URL := "https://backend-coffeeshopsimulator.vercel.app/api"
const STATION_POSITIONS := {
	"cashier": Vector3(-2.2, 0, -2.45),
	"espresso": Vector3(-0.65, 0, -2.4),
	"milk": Vector3(0.65, 0, -2.4),
	"syrup": Vector3(2.25, 0, -2.4),
	"mixing": Vector3(3.65, 0, -2.4),
	"pickup": Vector3(5.15, 0, -2.4),
}
const STATION_LABELS := {
	"cashier": "Kasir",
	"espresso": "Mesin espresso",
	"milk": "Steamer susu",
	"syrup": "Sirup & bahan",
	"mixing": "Mixing & finishing",
	"pickup": "Meja pickup",
}
const DRINKS := [
	{
		"name": "Kopi Gula Aren",
		"price": 28000,
		"syrup": true,
		"milk": true,
		"iced": true,
	},
	{
		"name": "Cappuccino",
		"price": 30000,
		"syrup": false,
		"milk": true,
		"iced": false,
	},
	{
		"name": "Americano",
		"price": 24000,
		"syrup": false,
		"milk": false,
		"iced": true,
	},
]
const LOCAL_SAVE_PATH := "user://coffee_shop_save.cfg"

var cash := 150000
var reputation := 60
var cups_sold := 0
var stamina := 100
var max_stamina := 100
var business_level := 1
var player_level := 1
var day_count := 1
var shop_is_open := true
var coffee_stock := 24
var milk_stock := 18
var syrup_stock := 18
var sugar_stock := 30
var ice_stock := 30

var stage := "waiting"
var current_order: Dictionary = {}
var current_step := 0
var mistakes := 0
var active_customer: Node3D
var queued_customers: Array[Node3D] = []
var pickup_orders: Array[Dictionary] = []
var cashier_position := Vector3(-2.2, 0, 0.45)
var seat_position := Vector3(3.2, 0, 2.4)
var exit_position := Vector3(0, 0, 4.2)
var pickup_position := Vector3(5.15, 0, 0.45)
var api_player_id := 0
var _profile_loaded := false
var _save_in_flight := false
var _save_pending := false
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	customer_at_pickup.connect(_on_customer_at_pickup)
	_load_local_progress()
	api_player_id = _read_player_id()
	if api_player_id > 0:
		_load_profile()


func _process(delta: float) -> void:
	for index in range(pickup_orders.size() - 1, -1, -1):
		var pickup: Dictionary = pickup_orders[index]
		if not bool(pickup.get("started", false)):
			continue
		pickup["remaining"] = maxf(0.0, float(pickup.get("remaining", 0.0)) - delta)
		pickup["elapsed"] = float(pickup.get("elapsed", 0.0)) + delta
		if float(pickup["remaining"]) <= 0.0:
			_complete_pickup(index)


func _read_player_id() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--player-id="):
			var parsed := argument.trim_prefix("--player-id=").to_int()
			if parsed > 0:
				return parsed
	return 0


func _load_profile() -> void:
	var response := await _request_json(
		"%s/biodata/%d" % [API_BASE_URL, api_player_id],
		HTTPClient.METHOD_GET
	)
	if not response.get("ok", false):
		_report("Cloud profile load failed: %s" % response.get("error", "unknown error"))
		return
	var payload: Dictionary = response.get("data", {})
	var profile: Dictionary = payload.get("data", {})
	if profile.is_empty():
		_report("Cloud profile response did not contain biodata.")
		return
	cash = int(profile.get("cash", cash))
	reputation = int(profile.get("reputation", reputation))
	cups_sold = int(profile.get("cups_sold", cups_sold))
	stamina = int(profile.get("stamina", stamina))
	max_stamina = int(profile.get("max_stamina", max_stamina))
	business_level = int(profile.get("business_level", business_level))
	player_level = int(profile.get("player_level", profile.get("level", player_level)))
	day_count = int(profile.get("day_count", day_count))
	shop_is_open = bool(profile.get("is_open", shop_is_open))
	_profile_loaded = true
	state_changed.emit()
	_report("Cloud profile loaded.")


func _request_json(url: String, method: int, payload: Variant = null) -> Dictionary:
	var headers := PackedStringArray(["Accept: application/json"])
	var body := ""
	if payload != null:
		headers.append("Content-Type: application/json")
		body = JSON.stringify(payload)
	var error := _http.request(url, headers, method, body)
	if error != OK:
		return {"ok": false, "error": "HTTP request could not start (%s)." % error_string(error)}
	var result: Array = await _http.request_completed
	var request_result: int = result[0]
	var status_code: int = result[1]
	var response_body: PackedByteArray = result[3]
	if request_result != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "Network request failed (%s)." % request_result}
	var decoded: Variant = JSON.parse_string(response_body.get_string_from_utf8())
	if status_code < 200 or status_code >= 300:
		var detail := "HTTP %d" % status_code
		if decoded is Dictionary:
			detail = str(decoded.get("message", detail))
		return {"ok": false, "error": detail}
	if not decoded is Dictionary:
		return {"ok": false, "error": "Server returned invalid JSON."}
	if decoded.get("status", "ok") != "ok":
		return {"ok": false, "error": str(decoded.get("message", "API request failed."))}
	return {"ok": true, "data": decoded}


func register_customer(customer: Node3D) -> void:
	if not shop_is_open:
		customer.queue_free()
		return
	var customer_order := _create_order()
	if active_customer == null:
		customer.call("assign_order", customer_order, cashier_position, "counter")
		_activate_customer(customer, customer_order)
	else:
		queued_customers.append(customer)
		var queue_index := queued_customers.size() - 1
		var queue_position := cashier_position + Vector3(0.95, 0, 0.85 + queue_index * 0.9)
		customer.call("assign_order", customer_order, queue_position, "queue")
		_reposition_queue()
	order_changed.emit()


func _activate_customer(customer: Node3D, customer_order: Dictionary) -> void:
	active_customer = customer
	current_order = customer_order.duplicate(true)
	current_step = 0
	mistakes = 0
	stage = "waiting"
	customer.call("move_to", cashier_position, "counter")
	order_changed.emit()
	state_changed.emit()
	_report("%s has arrived at the counter." % current_order.get("customer_name", "Customer"))


func _create_order() -> Dictionary:
	var drink: Dictionary = DRINKS[randi_range(0, DRINKS.size() - 1)].duplicate()
	var steps: Array[Dictionary] = [
		{"kind": "beans", "label": "Choose the coffee beans.", "choice": "coffee_bean", "stock": ""},
		{"kind": "espresso", "label": "Grind and pull the espresso shot.", "choice": "shots", "stock": "coffee"},
	]
	if drink["milk"]:
		steps.append({"kind": "milk_type", "label": "Choose the requested milk.", "choice": "milk_type", "stock": ""})
		steps.append({"kind": "milk", "label": "Steam milk to the requested temperature.", "choice": "milk_temp", "stock": "milk"})
	if drink["syrup"]:
		steps.append({"kind": "syrup", "label": "Pump the requested syrup.", "choice": "syrup_pumps", "stock": "syrup"})
	steps.append({"kind": "sugar", "label": "Add the requested sugar.", "choice": "sugar_level", "stock": "sugar"})
	if drink["iced"]:
		steps.append({"kind": "ice", "label": "Add the requested ice.", "choice": "ice_level", "stock": "ice"})
	steps.append({"kind": "mix", "label": "Mix and finish the drink.", "choice": "", "stock": ""})

	var order := {
		"customer_name": _random_customer_name(),
		"drink": drink["name"],
		"price": drink["price"],
		"steps": steps,
		"coffee_bean": ["House Blend", "Single Origin"][randi_range(0, 1)],
		"shots": randi_range(1, 2),
		"syrup_pumps": randi_range(1, 3) if drink["syrup"] else 0,
		"milk_type": ["Full cream", "Oat", "Soy"][randi_range(0, 2)] if drink["milk"] else "",
		"milk_temp": [55, 60, 65][randi_range(0, 2)] if drink["milk"] else 0,
		"sugar_level": randi_range(0, 2),
		"ice_level": randi_range(0, 2) if drink["iced"] else 0,
		"serving": ["dine_in", "takeaway"][randi_range(0, 1)],
	}
	order["notes"] = _format_order_notes(order)
	return order


func _random_customer_name() -> String:
	var names := ["Alya", "Bima", "Citra", "Dimas", "Nadia", "Raka", "Sinta"]
	return names[randi_range(0, names.size() - 1)]


func _format_order_notes(order: Dictionary) -> String:
	var notes := "%s — %s, %d shot" % [
		order["drink"],
		order["coffee_bean"],
		order["shots"],
	]
	if order["syrup_pumps"] > 0:
		notes += ", %d pump syrup" % order["syrup_pumps"]
	if order["milk_temp"] > 0:
		notes += ", %s %d°C" % [order["milk_type"], order["milk_temp"]]
	notes += ", sugar %d, ice %d, %s" % [
		order["sugar_level"],
		order["ice_level"],
		"Dine-in" if order["serving"] == "dine_in" else "Take-away",
	]
	return notes


func accept_customer() -> void:
	if stage != "waiting" or active_customer == null:
		_report("There is no customer ready to order.")
		return
	stage = "accepted"
	order_changed.emit()
	_report("Order accepted. Follow the notes, then start brewing.")


func start_brewing() -> void:
	if stage != "accepted":
		_report("Accept the customer order before brewing.")
		return
	stage = "brewing"
	current_step = 0
	order_changed.emit()
	_report("Brewing started. Complete each recipe step in order.")


func perform_next_step(choices: Dictionary) -> void:
	if stage != "brewing":
		_report("No active drink is being prepared.")
		return
	var steps: Array = current_order.get("steps", [])
	if current_step >= steps.size():
		stage = "ready"
		order_changed.emit()
		return
	var step: Dictionary = steps[current_step]
	var choice_key: String = step["choice"]
	if not choice_key.is_empty() and (
		not choices.has(choice_key)
		or str(choices[choice_key]) != str(current_order[choice_key])
	):
		mistakes += 1
		_report("That choice does not match the order. Correct it and retry this step.")
		return
	var stock_key: String = step["stock"]
	var quantity := 1
	if step["kind"] == "espresso":
		quantity = int(current_order["shots"])
	elif step["kind"] == "syrup":
		quantity = int(current_order["syrup_pumps"])
	elif step["kind"] in ["sugar", "ice"]:
		quantity = maxi(1, int(current_order["%s_level" % step["kind"]]))
	if not stock_key.is_empty() and not _consume_stock(stock_key, quantity):
		_report("Out of %s. Buy supplies before continuing." % stock_key)
		return
	current_step += 1
	if current_step >= steps.size():
		stage = "ready"
		_report("Drink complete. Check the serving style, then serve at pickup.")
	else:
		_report(str(steps[current_step]["label"]))
	order_changed.emit()
	state_changed.emit()


func serve_order(serving: String) -> void:
	if stage != "ready":
		_report("Finish every recipe step before serving.")
		return
	if serving != current_order.get("serving", ""):
		mistakes += 1
		_report("Serving style is incorrect. Check the customer note and try again.")
		return
	var customer := active_customer
	pickup_orders.append({
		"customer": customer,
		"order": current_order.duplicate(true),
		"mistakes": mistakes,
		"remaining": 0.0,
		"elapsed": 0.0,
		"started": false,
		"recall_used": false,
	})
	if is_instance_valid(customer) and customer.has_method("call_to_pickup"):
		var pickup_slot := pickup_orders.size() - 1
		var horizontal_offset := float(pickup_slot % 3 - 1) * 0.55
		customer.call("call_to_pickup", pickup_position + Vector3(horizontal_offset, 0, 0))
	active_customer = null
	current_order = {}
	stage = "waiting"
	order_changed.emit()
	state_changed.emit()
	_report("Minuman dipanggil untuk %s. Menunggu di meja pickup." % pickup_orders[-1]["order"].get("customer_name", "Pelanggan"))
	_promote_customer()


func _on_customer_at_pickup(customer: Node3D) -> void:
	for pickup in pickup_orders:
		if pickup.get("customer") != customer:
			continue
		pickup["started"] = true
		pickup["remaining"] = randf_range(3.0, 9.0)
		pickup["elapsed"] = 0.0
		order_changed.emit()
		return


func recall_pickup(index: int) -> void:
	if index < 0 or index >= pickup_orders.size():
		_report("Pesanan pickup sudah tidak tersedia.")
		return
	var pickup: Dictionary = pickup_orders[index]
	if not bool(pickup.get("started", false)):
		_report("Pelanggan masih berjalan menuju meja pickup.")
		return
	if bool(pickup.get("recall_used", false)):
		_report("Panggilan ulang untuk pesanan ini sudah digunakan.")
		return
	if float(pickup.get("elapsed", 0.0)) < 3.0:
		_report("Tunggu sebentar sebelum memanggil ulang.")
		return
	pickup["recall_used"] = true
	pickup["remaining"] = minf(float(pickup.get("remaining", 0.0)), 1.5)
	order_changed.emit()
	_report("Panggilan ulang: %s, pesanan siap di pickup." % pickup.get("order", {}).get("customer_name", "Pelanggan"))


func _complete_pickup(index: int) -> void:
	var pickup: Dictionary = pickup_orders[index]
	pickup_orders.remove_at(index)
	var order: Dictionary = pickup.get("order", {})
	var customer: Node3D = pickup.get("customer")
	cash += int(order.get("price", 0))
	cups_sold += 1
	stamina = maxi(0, stamina - 2)
	var stars := clampi(3 - int(pickup.get("mistakes", 0)), 1, 3)
	reputation = clampi(int(round((reputation * max(cups_sold - 1, 0) + stars * 20.0) / cups_sold)), 0, 100)
	if is_instance_valid(customer):
		customer_served.emit(customer)
	order_changed.emit()
	state_changed.emit()
	_report("%s mengambil pesanan. Rating %d/3 bintang." % [order.get("customer_name", "Pelanggan"), stars])
	save_progress()


func set_shop_open(is_open: bool) -> void:
	shop_is_open = is_open
	state_changed.emit()
	if is_open:
		_report("Coffee shop is open.")
		_promote_customer()
	else:
		_report("Coffee shop is closed to new customers.")
	save_progress()


func buy_supplies() -> void:
	const COST := 8000
	if cash < COST:
		_report("Not enough cash to restock the coffee bar.")
		return
	cash -= COST
	coffee_stock += 10
	milk_stock += 8
	syrup_stock += 8
	sugar_stock += 12
	ice_stock += 12
	state_changed.emit()
	_report("Restocked core ingredients for Rp 8.000.")
	save_progress()


func _consume_stock(stock_key: String, quantity: int) -> bool:
	var key := "%s_stock" % stock_key
	var amount := int(get(key))
	if quantity < 0 or amount < quantity:
		return false
	if quantity == 0:
		return true
	set(key, amount - quantity)
	return true


func _promote_customer() -> void:
	if not shop_is_open or active_customer != null or queued_customers.is_empty():
		return
	var next_customer: Node3D = queued_customers.pop_front()
	var next_order: Dictionary = next_customer.get("order")
	_activate_customer(next_customer, next_order)
	_reposition_queue()


func _reposition_queue() -> void:
	for index in range(queued_customers.size()):
		var customer := queued_customers[index]
		if is_instance_valid(customer):
			var queue_position := cashier_position + Vector3(0.95, 0, 0.85 + index * 0.9)
			customer.call("move_to", queue_position, "queue")


func _report(message: String) -> void:
	feedback_changed.emit(message)


func save_progress() -> void:
	var local_error := _save_local_progress()
	if local_error != OK:
		push_error("Local save failed: %s" % error_string(local_error))
		_report("Local save failed: %s" % error_string(local_error))
	else:
		_report("Progress saved on this device.")
	if api_player_id <= 0 or not _profile_loaded:
		return
	if _save_in_flight:
		_save_pending = true
		return
	_save_in_flight = true
	while true:
		_save_pending = false
		var payload := {
			"cash": cash,
			"reputation": reputation,
			"cups_sold": cups_sold,
			"stamina": stamina,
			"max_stamina": max_stamina,
			"business_level": business_level,
			"player_level": player_level,
			"day_count": day_count,
			"is_open": shop_is_open,
		}
		var response := await _request_json(
			"%s/biodata/%d" % [API_BASE_URL, api_player_id],
			HTTPClient.METHOD_PUT,
			payload
		)
		if not response.get("ok", false):
			_report("Cloud save failed: %s" % response.get("error", "unknown error"))
			break
		if not _save_pending:
			break
	_save_in_flight = false


func _load_local_progress() -> void:
	var config := ConfigFile.new()
	var error := config.load(LOCAL_SAVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Local save could not be loaded: %s" % error_string(error))
		_report("Local save could not be loaded: %s" % error_string(error))
		return
	cash = int(config.get_value("profile", "cash", cash))
	reputation = int(config.get_value("profile", "reputation", reputation))
	cups_sold = int(config.get_value("profile", "cups_sold", cups_sold))
	stamina = int(config.get_value("profile", "stamina", stamina))
	max_stamina = int(config.get_value("profile", "max_stamina", max_stamina))
	business_level = int(config.get_value("profile", "business_level", business_level))
	player_level = int(config.get_value("profile", "player_level", player_level))
	day_count = int(config.get_value("profile", "day_count", day_count))
	shop_is_open = bool(config.get_value("profile", "shop_is_open", shop_is_open))


func _save_local_progress(path: String = LOCAL_SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("profile", "cash", cash)
	config.set_value("profile", "reputation", reputation)
	config.set_value("profile", "cups_sold", cups_sold)
	config.set_value("profile", "stamina", stamina)
	config.set_value("profile", "max_stamina", max_stamina)
	config.set_value("profile", "business_level", business_level)
	config.set_value("profile", "player_level", player_level)
	config.set_value("profile", "day_count", day_count)
	config.set_value("profile", "shop_is_open", shop_is_open)
	return config.save(path)
