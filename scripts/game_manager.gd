extends Node

signal state_changed
signal order_changed
signal feedback_changed(message: String)
signal customer_served(customer: Node3D)
signal customer_at_pickup(customer: Node3D)
signal customer_at_counter(customer: Node3D)
signal profile_changed

const API_BASE_URL := "https://backend-coffeeshopsimulator.vercel.app/api"
const STATION_POSITIONS := {
	"cashier": Vector3(-2.2, 0, -2.65),
	"espresso": Vector3(-0.65, 0, -2.65),
	"milk": Vector3(0.65, 0, -2.65),
	"syrup": Vector3(2.25, 0, -2.65),
	"mixing": Vector3(3.65, 0, -2.65),
	"pickup": Vector3(5.15, 0, -2.65),
	"academy": Vector3(-13.0, 0, -2.35),
	"self_service": Vector3(-13.2, 0, 0.25),
}
const STATION_LABELS := {
	"cashier": "Kasir",
	"espresso": "Mesin espresso",
	"milk": "Steamer susu",
	"syrup": "Sirup & bahan",
	"mixing": "Mixing & finishing",
	"pickup": "Meja pickup",
	"academy": "Akademi Kopi",
	"self_service": "Bar Mandiri",
}
const ZONE_DESTINATIONS := {
	"main_hall": Vector3(0.0, 0.0, 2.8),
	"mezzanine": Vector3(-0.5, 3.2, -3.4),
	"academy": Vector3(-13.0, 0.0, -2.35),
	"self_service": Vector3(-13.2, 0.0, 0.25),
	"patio": Vector3(-1.5, 0.0, 8.6),
	"garden": Vector3(-2.0, 0.0, 15.2),
	"main_gate": Vector3(8.8, 0.0, 6.2),
	"main_road": Vector3(11.9, 0.0, 4.0),
	"parking": Vector3(-2.5, 0.0, -13.5),
}
const ZONE_LABELS := {
	"main_hall": "Main Hall",
	"mezzanine": "Lantai 2 Mezzanine",
	"academy": "Coffee Academy",
	"self_service": "Bar Mandiri",
	"patio": "Patio",
	"garden": "Taman",
	"main_gate": "Gerbang Utama",
	"main_road": "Jalan Utama",
	"parking": "Parkiran",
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
var world_time_minutes := 9 * 60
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
var order_patience := 1.0
var _order_elapsed := 0.0
const ORDER_PATIENCE_DURATION := 150.0
var active_customer: Node3D
var queued_customers: Array[Node3D] = []
var pickup_orders: Array[Dictionary] = []
var cashier_position := Vector3(-2.2, 0, 0.45)
var seat_position := Vector3(3.2, 0, 2.4)
var exit_position := Vector3(0, 0, 4.2)
var pickup_position := Vector3(5.15, 0, 0.45)
var api_player_id := 0
var player_code := ""
var display_name := "Barista"
var business_name := "Coffee Shop"
var player_bio := ""
var business_tagline := ""
var district_zone := "taman_kota"
var seating_capacity := 8
var skin_tone := "warm_tan"
var custom_hair_color := "#2B1B17"
var custom_shirt_color := "#E67E22"
var active_profile: Dictionary = {}
var _profile_loaded := false
var _save_in_flight := false
var _save_pending := false
var _request_in_flight := false
var _http: HTTPRequest
signal _request_finished


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	customer_at_pickup.connect(_on_customer_at_pickup)
	customer_at_counter.connect(_on_customer_at_counter)
	_load_local_progress()
	api_player_id = _read_player_id()
	if api_player_id > 0:
		_load_profile()


func _process(delta: float) -> void:
	if not current_order.is_empty():
		_order_elapsed += delta
		order_patience = clampf(1.0 - (_order_elapsed / ORDER_PATIENCE_DURATION) * 0.85, 0.15, 1.0)
	else:
		_order_elapsed = 0.0
		order_patience = 1.0
	for index in range(pickup_orders.size() - 1, -1, -1):
		var pickup: Dictionary = pickup_orders[index]
		if not bool(pickup.get("started", false)):
			continue
		pickup["remaining"] = maxf(0.0, float(pickup.get("remaining", 0.0)) - delta)
		pickup["elapsed"] = float(pickup.get("elapsed", 0.0)) + delta
		if float(pickup["remaining"]) <= 0.0:
			_complete_pickup(index)


func advance_game_minute() -> void:
	world_time_minutes += 1
	var expired_customers: Array[Node3D] = []
	if is_instance_valid(active_customer) and active_customer.has_method("advance_wait_minute"):
		if active_customer.call("advance_wait_minute"):
			expired_customers.append(active_customer)
	for customer in queued_customers.duplicate():
		if is_instance_valid(customer) and customer.has_method("advance_wait_minute"):
			if customer.call("advance_wait_minute"):
				expired_customers.append(customer)
	for customer in expired_customers:
		if customer == active_customer:
			active_customer = null
			current_order = {}
			current_step = 0
			mistakes = 0
			_order_elapsed = 0.0
			order_patience = 1.0
			stage = "waiting"
		else:
			queued_customers.erase(customer)
		_report("Pelanggan pergi karena menunggu lebih dari batas waktunya.")
	if not expired_customers.is_empty():
		_reposition_queue()
		_promote_customer()
		order_changed.emit()
		state_changed.emit()
	if world_time_minutes >= 24 * 60:
		world_time_minutes = 0
		day_count += 1
		state_changed.emit()


func _read_player_id() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--player-id="):
			var parsed := argument.trim_prefix("--player-id=").to_int()
			if parsed > 0:
				return parsed
	var config := ConfigFile.new()
	if config.load(LOCAL_SAVE_PATH) == OK:
		return maxi(0, int(config.get_value("cloud", "player_id", 0)))
	return 0


func _load_profile() -> void:
	var response := await _request_json(
		"%s/biodata/%d" % [API_BASE_URL, api_player_id],
		HTTPClient.METHOD_GET
	)
	if not response.get("ok", false):
		_report("Cloud profile load failed: %s" % response.get("error", "unknown error"))
		return
	var profile := _response_data_object(response)
	if profile.is_empty():
		_report("Cloud profile response did not contain biodata.")
		return
	_apply_profile(profile)
	_report("Cloud profile loaded.")


func _apply_profile(profile: Dictionary) -> void:
	active_profile = profile.duplicate(true)
	player_code = str(profile.get("player_code", player_code))
	display_name = str(profile.get("display_name", display_name))
	business_name = str(profile.get("business_name", business_name))
	player_bio = str(profile.get("bio", player_bio))
	business_tagline = str(profile.get("tagline", business_tagline))
	district_zone = str(profile.get("district_zone", district_zone))
	seating_capacity = int(profile.get("seating_capacity", seating_capacity))
	skin_tone = str(profile.get("skin_tone", skin_tone))
	custom_hair_color = str(profile.get("custom_hair_color", custom_hair_color))
	custom_shirt_color = str(profile.get("custom_shirt_color", custom_shirt_color))
	cash = _to_int(profile.get("cash", profile.get("balance", cash)), cash)
	reputation = int(profile.get("reputation", reputation))
	cups_sold = int(profile.get("cups_sold", cups_sold))
	stamina = int(profile.get("stamina", stamina))
	max_stamina = int(profile.get("max_stamina", max_stamina))
	business_level = int(profile.get("business_level", business_level))
	player_level = int(profile.get("player_level", profile.get("level", player_level)))
	day_count = int(profile.get("day_count", day_count))
	shop_is_open = bool(profile.get("is_open", shop_is_open))
	_profile_loaded = true
	var cache_error := _save_local_progress()
	if cache_error != OK:
		push_error("Cloud profile cache failed: %s" % error_string(cache_error))
		_report("Cloud profile loaded, but the local cache could not be saved: %s" % error_string(cache_error))
	state_changed.emit()
	profile_changed.emit()


func load_cloud_profiles() -> Dictionary:
	var biodata_response := await _request_json(
		"%s/biodata?category=coffee_shop" % API_BASE_URL,
		HTTPClient.METHOD_GET
	)
	if not biodata_response.get("ok", false):
		return {"ok": false, "error": str(biodata_response.get("error", "Could not load cloud profiles."))}
	var businesses_response := await _request_json(
		"%s/businesses" % API_BASE_URL,
		HTTPClient.METHOD_GET
	)
	return {
		"ok": true,
		"profiles": _response_data_array(biodata_response),
		"businesses": _response_data_array(businesses_response) if businesses_response.get("ok", false) else [],
		"business_error": "" if businesses_response.get("ok", false) else str(businesses_response.get("error", "Could not load businesses.")),
	}


func select_cloud_profile(profile_id: int) -> Dictionary:
	if profile_id <= 0:
		return {"ok": false, "error": "Select a valid cloud profile."}
	var response := await _request_json(
		"%s/biodata/%d" % [API_BASE_URL, profile_id],
		HTTPClient.METHOD_GET
	)
	if not response.get("ok", false):
		return {"ok": false, "error": str(response.get("error", "Could not load cloud profile."))}
	var profile := _response_data_object(response)
	if profile.is_empty():
		return {"ok": false, "error": "Cloud profile response did not contain biodata."}
	api_player_id = profile_id
	_apply_profile(profile)
	_report("Cloud profile selected: %s." % display_name)
	return {"ok": true, "profile": active_profile.duplicate(true)}


func create_cloud_profile(fields: Dictionary) -> Dictionary:
	var biodata_payload := build_biodata_payload(fields)
	if str(biodata_payload["display_name"]).is_empty() or str(biodata_payload["business_name"]).is_empty():
		return {"ok": false, "error": "Nama barista dan nama coffee shop wajib diisi."}

	var biodata_response := await _request_json(
		"%s/biodata" % API_BASE_URL,
		HTTPClient.METHOD_POST,
		biodata_payload
	)
	if not biodata_response.get("ok", false):
		return {"ok": false, "error": str(biodata_response.get("error", "Could not create biodata."))}
	var profile := _response_data_object(biodata_response)
	var profile_id := int(profile.get("id", 0))
	if profile_id <= 0:
		return {"ok": false, "error": "Biodata was created, but the server did not return its ID."}
	var profile_defaults := {
		"player_code": "",
		"level": 1,
		"reputation": 10,
		"cash": biodata_payload["initial_cash"],
		"cups_sold": 0,
		"stamina": 100,
		"max_stamina": 100,
		"business_level": 1,
		"player_level": 1,
		"day_count": 1,
		"is_open": true,
	}
	for field in profile_defaults:
		if not profile.has(field):
			profile[field] = profile_defaults[field]
	for field in biodata_payload:
		if not profile.has(field):
			profile[field] = biodata_payload[field]

	api_player_id = profile_id
	_apply_profile(profile)
	var businesses_response := await _request_json(
		"%s/businesses" % API_BASE_URL,
		HTTPClient.METHOD_GET
	)
	if not businesses_response.get("ok", false):
		_report("Biodata created; business listing check failed: %s" % businesses_response.get("error", "unknown error"))
		return {"ok": false, "partial": true, "error": "Profil dibuat, tetapi daftar bisnis tidak bisa diperiksa: %s" % businesses_response.get("error", "unknown error")}

	var business_id := 0
	for business in _response_data_array(businesses_response):
		if int(business.get("biodata_id", 0)) == profile_id:
			business_id = int(business.get("id", 0))
			break
	if business_id <= 0:
		var business_payload := build_business_payload(profile_id, fields)
		var business_response := await _request_json(
			"%s/businesses" % API_BASE_URL,
			HTTPClient.METHOD_POST,
			business_payload
		)
		if not business_response.get("ok", false):
			_report("Biodata created; business listing save failed: %s" % business_response.get("error", "unknown error"))
			return {"ok": false, "partial": true, "error": "Profil dibuat, tetapi data bisnis gagal disimpan: %s" % business_response.get("error", "unknown error")}
		var created_business := _response_data_object(business_response)
		business_id = int(created_business.get("id", 0))
	profile["business_listing_id"] = business_id
	_apply_profile(profile)
	_report("Cloud profile created: %s." % display_name)
	return {"ok": true, "profile": active_profile.duplicate(true)}


func build_biodata_payload(fields: Dictionary) -> Dictionary:
	return {
		"display_name": str(fields.get("display_name", "")).strip_edges(),
		"business_name": str(fields.get("business_name", "")).strip_edges(),
		"category_code": "coffee_shop",
		"bio": str(fields.get("bio", "")).strip_edges(),
		"skin_tone": str(fields.get("skin_tone", "warm_tan")).strip_edges(),
		"custom_hair_color": str(fields.get("custom_hair_color", "#2B1B17")).strip_edges(),
		"custom_shirt_color": str(fields.get("custom_shirt_color", "#E67E22")).strip_edges(),
		"tagline": str(fields.get("tagline", "")).strip_edges(),
		"district_zone": str(fields.get("district_zone", "taman_kota")).strip_edges(),
		"seating_capacity": maxi(1, int(fields.get("seating_capacity", 8))),
		"initial_cash": maxi(0, int(fields.get("initial_cash", 150000))),
	}


func build_business_payload(profile_id: int, fields: Dictionary) -> Dictionary:
	return {
		"biodata_id": profile_id,
		"business_name": str(fields.get("business_name", "")).strip_edges(),
		"category_code": "coffee_shop",
		"tagline": str(fields.get("tagline", "")).strip_edges(),
		"district_zone": str(fields.get("district_zone", "taman_kota")).strip_edges(),
		"seating_capacity": maxi(1, int(fields.get("seating_capacity", 8))),
		"is_open": true,
		"popularity": 5,
	}


func _response_data_object(response: Dictionary) -> Dictionary:
	var envelope: Variant = response.get("data", {})
	if not envelope is Dictionary:
		return {}
	var data: Variant = envelope.get("data", {})
	if data is Array:
		return data[0] if not data.is_empty() and data[0] is Dictionary else {}
	if data is Dictionary and data.has("data"):
		data = data["data"]
	return data if data is Dictionary else {}


func _response_data_array(response: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var envelope: Variant = response.get("data", {})
	if not envelope is Dictionary:
		return result
	var data: Variant = envelope.get("data", [])
	if data is Array:
		for item in data:
			if item is Dictionary:
				result.append(item)
	elif data is Dictionary and data.get("data") is Array:
		for item in data["data"]:
			if item is Dictionary:
				result.append(item)
	return result


func _request_json(url: String, method: int, payload: Variant = null) -> Dictionary:
	while _request_in_flight:
		await _request_finished
	_request_in_flight = true
	var headers := PackedStringArray(["Accept: application/json"])
	var body := ""
	if payload != null:
		headers.append("Content-Type: application/json")
		body = JSON.stringify(payload)
	var error := _http.request(url, headers, method, body)
	if error != OK:
		_request_in_flight = false
		_request_finished.emit()
		return {"ok": false, "error": "HTTP request could not start (%s)." % error_string(error)}
	var result: Array = await _http.request_completed
	_request_in_flight = false
	_request_finished.emit()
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
	customer.call("set_guest_name", _random_customer_name())
	if randf() < 0.14:
		customer.call("start_self_service", Vector3(-12.2, 0.02, 4.7))
		order_changed.emit()
		return
	customer.call("begin_waiting", randi_range(12, 30))
	if active_customer == null:
		_activate_customer(customer)
	else:
		queued_customers.append(customer)
		var queue_index := queued_customers.size() - 1
		var queue_position := cashier_position + Vector3(0.95, 0, 0.85 + queue_index * 0.9)
		customer.call("move_to", queue_position, "queue")
		_reposition_queue()
	order_changed.emit()


func _activate_customer(customer: Node3D) -> void:
	active_customer = customer
	current_order = {}
	current_step = 0
	mistakes = 0
	stage = "waiting"
	customer.call("move_to", cashier_position, "counter")
	order_changed.emit()
	state_changed.emit()
	_report("Pelanggan berjalan menuju kasir.")


func _on_customer_at_counter(customer: Node3D) -> void:
	if customer != active_customer or not current_order.is_empty():
		return
	current_order = _create_order()
	customer.call("assign_order", current_order, customer.global_position, "waiting")
	order_changed.emit()
	state_changed.emit()
	_report("%s tiba di kasir dan memesan %s." % [
		current_order.get("customer_name", "Pelanggan"),
		current_order.get("drink", "kopi"),
	])


func complete_customer_self_service(customer: Node3D) -> void:
	if not is_instance_valid(customer):
		return
	const SELF_SERVICE_PRICE := 22000
	if coffee_stock <= 0:
		_report("Stok biji kopi habis; pelanggan self-service tidak dapat membayar.")
		return
	coffee_stock -= 1
	cash += SELF_SERVICE_PRICE
	cups_sold += 1
	state_changed.emit()
	order_changed.emit()
	_report("%s menyelesaikan self-service. Saldo bertambah Rp 22.000." % customer.get("customer_name"))
	save_progress()


func complete_five_step_craft(mode_label: String = "Akademi Kopi") -> void:
	if not current_order.is_empty() and is_instance_valid(active_customer):
		if stage == "waiting":
			stage = "accepted"
		_consume_stock("coffee", 1)
		var steps: Array = current_order.get("steps", [])
		current_step = steps.size()
		stage = "ready"
		order_changed.emit()
		state_changed.emit()
		_report("%s: 5 tahap peracikan %s selesai! Pilih sajian di meja pickup." % [
			mode_label,
			current_order.get("drink", "Kopi"),
		])
		return
	cash += 12000
	reputation = clampi(reputation + 2, 0, 100)
	cups_sold += 1
	state_changed.emit()
	order_changed.emit()
	_report("%s: Sesi racik 5 tahap selesai! +Rp 12.000 & Reputasi +2." % mode_label)
	save_progress()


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
	if stage != "waiting" or active_customer == null or current_order.is_empty():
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
	_activate_customer(next_customer)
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
	world_time_minutes = clampi(int(config.get_value("profile", "world_time_minutes", world_time_minutes)), 0, 1439)
	shop_is_open = bool(config.get_value("profile", "shop_is_open", shop_is_open))
	api_player_id = int(config.get_value("cloud", "player_id", api_player_id))
	player_code = str(config.get_value("cloud", "player_code", player_code))
	display_name = str(config.get_value("cloud", "display_name", display_name))
	business_name = str(config.get_value("cloud", "business_name", business_name))
	player_bio = str(config.get_value("cloud", "bio", player_bio))
	business_tagline = str(config.get_value("cloud", "tagline", business_tagline))
	district_zone = str(config.get_value("cloud", "district_zone", district_zone))
	seating_capacity = int(config.get_value("cloud", "seating_capacity", seating_capacity))
	skin_tone = str(config.get_value("cloud", "skin_tone", skin_tone))
	custom_hair_color = str(config.get_value("cloud", "custom_hair_color", custom_hair_color))
	custom_shirt_color = str(config.get_value("cloud", "custom_shirt_color", custom_shirt_color))
	if api_player_id > 0:
		active_profile = {
			"id": api_player_id,
			"player_code": player_code,
			"display_name": display_name,
			"business_name": business_name,
			"bio": player_bio,
			"tagline": business_tagline,
			"district_zone": district_zone,
			"seating_capacity": seating_capacity,
			"skin_tone": skin_tone,
			"custom_hair_color": custom_hair_color,
			"custom_shirt_color": custom_shirt_color,
		}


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
	config.set_value("profile", "world_time_minutes", world_time_minutes)
	config.set_value("profile", "shop_is_open", shop_is_open)
	config.set_value("cloud", "player_id", api_player_id)
	config.set_value("cloud", "player_code", player_code)
	config.set_value("cloud", "display_name", display_name)
	config.set_value("cloud", "business_name", business_name)
	config.set_value("cloud", "bio", player_bio)
	config.set_value("cloud", "tagline", business_tagline)
	config.set_value("cloud", "district_zone", district_zone)
	config.set_value("cloud", "seating_capacity", seating_capacity)
	config.set_value("cloud", "skin_tone", skin_tone)
	config.set_value("cloud", "custom_hair_color", custom_hair_color)
	config.set_value("cloud", "custom_shirt_color", custom_shirt_color)
	return config.save(path)


func _to_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float:
		return int(value)
	var parsed := float(str(value))
	return int(parsed) if is_finite(parsed) else fallback
