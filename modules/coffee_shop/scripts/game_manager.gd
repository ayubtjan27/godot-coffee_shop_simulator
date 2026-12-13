extends Node

const POS_2026_SCRIPT = preload("res://modules/coffee_shop/scripts/pos_2026_system.gd")
const PG_BRIDGE_SCRIPT = preload("res://modules/coffee_shop/scripts/postgres_data_bridge.gd")

signal state_changed
signal order_changed
signal feedback_changed(message: String)
signal customer_served(customer: Node3D)
signal customer_at_pickup(customer: Node3D)
signal customer_at_counter(customer: Node3D)
signal profile_changed
signal camera_settings_changed
signal missions_changed
signal pickup_called(customer_names: PackedStringArray, drink_name: String)
signal pos_updated
signal station_mechanic_triggered(kind: String, payload: Dictionary)

const API_BASE_URL := "https://backend-coffeeshopsimulator.vercel.app/api"
const STATION_POSITIONS := {
	"cashier": Vector3(-2.20, 0, -2.65),
	"cup_rack": Vector3(-1.32, 0, -2.65),
	"espresso": Vector3(-0.35, 0, -2.65),
	"syrup": Vector3(0.58, 0, -2.65),
	"sugar": Vector3(1.22, 0, -2.65),
	"milk": Vector3(1.98, 0, -2.65),
	"ice": Vector3(2.74, 0, -2.65),
	"mixing": Vector3(3.45, 0, -2.65),
	"pickup": Vector3(5.15, 0, -2.65),
	"academy": Vector3(-13.0, 0, -2.35),
	"self_service": Vector3(-13.2, 0, 0.25),
}
const STATION_LABELS := {
	"cashier": "Kasir",
	"cup_rack": "Tempat gelas & cup",
	"espresso": "Mesin kopi espresso",
	"syrup": "Dispenser sirup",
	"sugar": "Stasiun gula",
	"milk": "Steamer susu",
	"ice": "Stasiun es & gula batu",
	"mixing": "Proses finishing & mixing",
	"pickup": "Meja pickup",
	"academy": "Akademi Kopi (Pelanggan)",
	"self_service": "Bar Mandiri (Pelanggan)",
}
const STATION_ROLES := {
	"cashier": "bartender",
	"espresso": "bartender",
	"milk": "bartender",
	"syrup": "bartender",
	"sugar": "bartender",
	"ice": "bartender",
	"mixing": "bartender",
	"cup_rack": "bartender",
	"pickup": "bartender",
	"academy": "customer",
	"self_service": "customer",
}
const ZONE_DESTINATIONS := {
	"main_hall": Vector3(0.0, 0.0, 2.8),
	"store_manager": Vector3(-4.85, 0.0, -0.55),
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
	"store_manager": "Kepala Toko",
	"mezzanine": "Lantai 2 Mezzanine",
	"academy": "Coffee Academy",
	"self_service": "Bar Mandiri",
	"patio": "Patio",
	"garden": "Taman",
	"main_gate": "Gerbang Utama",
	"main_road": "Jalan Utama",
	"parking": "Parkiran",
}
const DRINKS := PG_BRIDGE_SCRIPT.SEED_DRINK_RECIPES
const LOCAL_SAVE_PATH := "user://coffee_shop_save.cfg"
const MAX_BATCH_ORDERS := 4
const CAFE_PROGRESS_FIELDS := [
	"cash", "reputation", "cups_sold", "player_exp", "business_exp", "gross_revenue",
	"total_buyers", "stamina", "max_stamina", "business_level", "player_level",
	"bar_upgrade_level", "day_count",
]

var cash := 150000
var reputation := 60
var cups_sold := 0
var player_exp := 0
var business_exp := 0
var gross_revenue := 0
var total_buyers := 0
var stamina := 100
var max_stamina := 100
var business_level := 1
var player_level := 1
var bar_upgrade_level := 1
var is_vip_supporter := true
var supporter_tier_label := "VIP SUPPORTER"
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
var current_espresso_shot := 0
var current_recipe_action_progress := 0
var awaiting_pickup_call := false
var last_served_ready_for_cashier := false
var _pending_pickup_call_entries: Array[Dictionary] = []
var _pending_pickup_call_drink := ""
var mistakes := 0
var order_patience := 1.0
var _order_elapsed := 0.0
const ORDER_PATIENCE_DURATION := 220.0
var active_customer: Node3D
var queued_customers: Array[Node3D] = []
var batch_orders: Array[Dictionary] = []
var active_batch_indices: Array[int] = []
var pickup_orders: Array[Dictionary] = []
var cashier_position := Vector3(-2.2, 0, 0.45)
var seat_position := Vector3(3.2, 0, 2.4)
var exit_position := Vector3(0, 0, 4.2)
var pickup_position := Vector3(5.15, 0, 0.45)
var store_manager_position := Vector3(-5.25, 0.0, -0.95)

var pos_system: RefCounted = POS_2026_SCRIPT.new()
var coffee_stations: Array = PG_BRIDGE_SCRIPT.SEED_COFFEE_STATIONS.duplicate(true)
var store_manager: Dictionary = PG_BRIDGE_SCRIPT.DEFAULT_STORE_MANAGER.duplicate(true)
var daily_missions: Array[Dictionary] = []
var current_mission := "Selesaikan 5 gelas kopi sesuai pesanan dari Kepala Toko"
var active_mission_code := "MSN_STORE_001"
var mission_progress := 0
var mission_target := 5
var camera_settings: Dictionary = PG_BRIDGE_SCRIPT.DEFAULT_CAMERA_SETTINGS.duplicate(true)

var api_player_id := 0
var business_listing_id := 0
var player_code := ""
var display_name := "Raka Pratama"
var business_name := "Kopi Senja Corner"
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
var _last_save_success := false
var _request_in_flight := false
var _http: HTTPRequest
signal _request_finished
signal _roleplay_sync_finished
var _roleplay_revision := 0
var _roleplay_unsaved := false
var _roleplay_upload: Dictionary = {}
var _roleplay_checked := false
var _roleplay_syncing := false
var _roleplay_sync_result := false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	daily_missions = PG_BRIDGE_SCRIPT.build_daily_missions_for_day(day_count)
	_sync_primary_mission_summary()
	customer_at_pickup.connect(_on_customer_at_pickup)
	customer_at_counter.connect(_on_customer_at_counter)
	_load_local_progress()
	if daily_missions.is_empty():
		daily_missions = PG_BRIDGE_SCRIPT.build_daily_missions_for_day(day_count)
		_sync_primary_mission_summary()
	api_player_id = _read_player_id()
	if api_player_id > 0:
		_load_profile()
	call_deferred("_connect_roleplay_cafe")


func _connect_roleplay_cafe() -> void:
	RoleplayCloud.cafe_sync_due.connect(sync_roleplay_cafe)
	sync_roleplay_cafe()


func _roleplay_cafe_enabled() -> bool:
	return RoleplayCloud.cafe_sync_enabled() and (api_player_id <= 0 or not RoleplayCloud.username.is_empty())


func sync_roleplay_cafe() -> bool:
	if not _roleplay_cafe_enabled():
		return false
	if _roleplay_syncing:
		await _roleplay_sync_finished
		return _roleplay_sync_result
	if _roleplay_checked and not _roleplay_unsaved and _roleplay_upload.is_empty():
		return true
	_roleplay_syncing = true
	_roleplay_sync_result = await _reconcile_roleplay_cafe()
	_roleplay_syncing = false
	_roleplay_sync_finished.emit()
	return _roleplay_sync_result


func _reconcile_roleplay_cafe() -> bool:
	if _roleplay_upload.is_empty() and not _roleplay_checked:
		var response: Dictionary = await RoleplayCloud.request_cafe_progress(HTTPClient.METHOD_GET)
		if not _roleplay_cafe_enabled():
			return false
		var body: Dictionary = response["body"]
		if response["code"] == 200:
			if not _roleplay_unsaved:
				if not _restore_roleplay_cafe(body):
					return false
		elif response["code"] == 404 and body.get("error") == "coffee_shop_progress_missing":
			_roleplay_revision = 0
			_roleplay_unsaved = true
		else:
			return false
		_roleplay_checked = true
	while _roleplay_unsaved or not _roleplay_upload.is_empty():
		if _roleplay_upload.is_empty():
			_roleplay_upload = {"base_revision": _roleplay_revision, "progress": _cafe_progress()}
		if _save_local_progress() != OK:
			return false
		var sent: Dictionary = _roleplay_upload
		var response: Dictionary = await RoleplayCloud.request_cafe_progress(HTTPClient.METHOD_PUT, sent)
		if not _roleplay_cafe_enabled():
			return false
		if response["code"] != 200 or int(response["body"].get("revision", 0)) != int(sent["base_revision"]) + 1:
			if response["code"] == 409:
				_report("Versi cloud kedai berbeda. Progres perangkat masih tersimpan di perangkat ini.")
			return false
		_roleplay_revision = int(response["body"]["revision"])
		_roleplay_upload = {}
		_roleplay_unsaved = sent["progress"] != _cafe_progress()
		if _save_local_progress() != OK:
			return false
		_roleplay_checked = true
	return true


func _cafe_progress() -> Dictionary:
	var progress := {"is_open": shop_is_open}
	for field: String in CAFE_PROGRESS_FIELDS:
		progress[field] = get(field)
	return progress


func cloud_cafe_revision() -> int:
	return _roleplay_revision


func cloud_cafe_snapshot() -> Dictionary:
	return {"revision": _roleplay_revision, "progress": _cafe_progress()}


func cloud_cafe_valid(save: Dictionary, allow_local: bool = false) -> bool:
	if not save.get("progress") is Dictionary:
		return false
	var revision: int = int(save.get("revision", -1))
	if revision < 0 or (revision == 0 and not allow_local):
		return false
	var progress: Dictionary = save["progress"]
	if not progress.get("is_open") is bool:
		return false
	for field: String in CAFE_PROGRESS_FIELDS:
		var value: Variant = progress.get(field)
		if not (value is int or value is float) or not is_finite(float(value)) or value < 0 or value != int(value):
			return false
	return true


func apply_cloud_cafe(save: Dictionary, sync_restored_progress: bool = false) -> bool:
	if not cloud_cafe_valid(save, true):
		return false
	var previous: Dictionary = cloud_cafe_snapshot()
	var previous_upload: Dictionary = _roleplay_upload
	var previous_unsaved: bool = _roleplay_unsaved
	_roleplay_upload = {}
	_roleplay_unsaved = sync_restored_progress
	if _restore_roleplay_cafe(save, true):
		_roleplay_checked = true
		return true
	_roleplay_upload = previous_upload
	_roleplay_unsaved = previous_unsaved
	_restore_roleplay_cafe(previous, true)
	return false


func _restore_roleplay_cafe(save: Dictionary, allow_local: bool = false) -> bool:
	var revision := int(save.get("revision", 0))
	if revision < 0 or (revision == 0 and not allow_local) or not save.get("progress") is Dictionary:
		return false
	var progress: Dictionary = save["progress"]
	if not progress.get("is_open") is bool:
		return false
	for field: String in CAFE_PROGRESS_FIELDS:
		if not (progress.get(field) is float or progress.get(field) is int):
			return false
	var previous_day := day_count
	for field: String in CAFE_PROGRESS_FIELDS:
		set(field, int(progress[field]))
	shop_is_open = progress["is_open"]
	if previous_day != day_count:
		daily_missions = PG_BRIDGE_SCRIPT.build_daily_missions_for_day(day_count)
		_sync_primary_mission_summary()
	_roleplay_revision = revision
	state_changed.emit()
	return _save_local_progress() == OK


func _process(delta: float) -> void:
	if active_customer != null and not is_instance_valid(active_customer):
		active_customer = null
		if stage == "waiting" and current_order.is_empty() and batch_orders.is_empty():
			_promote_customer()
	if not current_order.is_empty():
		_order_elapsed += delta
		var timeout_sec := maxf(90.0, float(current_order.get("order_timeout_sec", ORDER_PATIENCE_DURATION)))
		order_patience = clampf(1.0 - (_order_elapsed / timeout_sec) * 0.85, 0.15, 1.0)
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


func can_bartender_use_station(station_id: String) -> bool:
	return str(STATION_ROLES.get(station_id, "bartender")) == "bartender"


func can_bartender_enter_zone(zone_id: String) -> bool:
	return zone_id != "self_service"


func set_camera_view_mode(view_mode: String) -> void:
	var normalized_mode := _normalize_camera_view_mode(view_mode)
	if normalized_mode.is_empty():
		return
	camera_settings["view_mode"] = normalized_mode
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		PlayerState.set_camera_mode(normalized_mode)
	camera_settings_changed.emit()
	record_mission_progress("zoom_view_check", 1)
	_save_local_progress()


func update_camera_zoom_settings(fields: Dictionary) -> void:
	for key in [
		"view_mode",
		"zoom_distance",
		"min_zoom",
		"max_zoom",
		"pinch_sensitivity",
		"wheel_sensitivity",
		"look_sensitivity",
	]:
		if fields.has(key):
			camera_settings[key] = fields[key]
	if fields.has("view_mode"):
		var normalized_mode := _normalize_camera_view_mode(str(fields["view_mode"]))
		if not normalized_mode.is_empty():
			camera_settings["view_mode"] = normalized_mode
			if WorldManager.active_zone == PlayerState.CAFE_ZONE:
				PlayerState.set_camera_mode(normalized_mode)
	camera_settings["min_zoom"] = clampf(float(camera_settings.get("min_zoom", 0.60)), 0.45, 2.0)
	camera_settings["max_zoom"] = clampf(float(camera_settings.get("max_zoom", 8.50)), 2.4, 12.0)
	camera_settings["zoom_distance"] = clampf(
		float(camera_settings.get("zoom_distance", 1.50)),
		float(camera_settings["min_zoom"]),
		float(camera_settings["max_zoom"])
	)
	camera_settings["look_sensitivity"] = clampf(float(camera_settings.get("look_sensitivity", 0.008)), 0.003, 0.02)
	camera_settings_changed.emit()
	_save_local_progress()


func _normalize_camera_view_mode(view_mode: String) -> String:
	match view_mode:
		"first_person_hands":
			return "first_person_hands"
		"second_person_back", "third_person_back":
			return "second_person_back"
		"third_person_follow", "five_person_wide":
			return "third_person_follow"
	return ""


func record_mission_progress(target_type: String, delta_amount: int = 1) -> void:
	if delta_amount <= 0:
		return
	var changed := false
	for mission in daily_missions:
		if str(mission.get("target_type", "")) != target_type:
			continue
		if bool(mission.get("is_completed", false)):
			continue
		var target_cnt := maxi(1, int(mission.get("target_count", 1)))
		var next_cnt := mini(target_cnt, int(mission.get("current_count", 0)) + delta_amount)
		if next_cnt != int(mission.get("current_count", 0)):
			mission["current_count"] = next_cnt
			changed = true
			if next_cnt >= target_cnt:
				mission["is_completed"] = true
				_report("Misi Kepala Toko selesai: %s! Klaim hadiah pada %s." % [
					mission.get("title", "Misi Harian"),
					store_manager.get("manager_name", "Kepala Toko"),
				])
	if changed:
		_sync_primary_mission_summary()
		missions_changed.emit()
		state_changed.emit()
		_save_local_progress()


func claim_daily_mission(mission_code: String) -> Dictionary:
	for mission in daily_missions:
		if str(mission.get("mission_code", "")) != mission_code:
			continue
		if not bool(mission.get("is_completed", false)):
			return {"ok": false, "error": "Misi belum selesai."}
		if not str(mission.get("claimed_at", "")).is_empty():
			return {"ok": false, "error": "Hadiah misi ini sudah diklaim."}
		var reward_cash := int(mission.get("reward_cash", 0))
		var reward_exp := int(mission.get("reward_exp", 0))
		var reward_rep := int(mission.get("reward_reputation", 0))
		cash += reward_cash
		_grant_player_exp(reward_exp)
		reputation = clampi(reputation + reward_rep, 0, 100)
		mission["claimed_at"] = Time.get_datetime_string_from_system(true)
		_sync_primary_mission_summary()
		missions_changed.emit()
		state_changed.emit()
		_report("%s menyerahkan bonus misi %s: +Rp %d, +%d EXP, +%d Reputasi!" % [
			store_manager.get("manager_name", "Kepala Toko"),
			mission.get("title", "Harian"),
			reward_cash,
			reward_exp,
			reward_rep,
		])
		save_progress()
		return {"ok": true, "mission": mission.duplicate(true)}
	return {"ok": false, "error": "Kode misi tidak ditemukan."}


func has_unclaimed_completed_mission() -> bool:
	for mission in daily_missions:
		if bool(mission.get("is_completed", false)) and str(mission.get("claimed_at", "")).is_empty():
			return true
	return false


func _grant_player_exp(amount: int) -> void:
	if amount <= 0:
		return
	if WorldManager.active_zone == PlayerState.CAFE_ZONE:
		PlayerState.record_job_xp(amount)
	player_exp += amount
	business_exp += int(ceil(float(amount) * 0.8))
	while player_exp >= player_level * 100:
		player_exp -= player_level * 100
		player_level += 1
	while business_exp >= business_level * 140:
		business_exp -= business_level * 140
		business_level += 1


func _sync_primary_mission_summary() -> void:
	for mission in daily_missions:
		if str(mission.get("claimed_at", "")).is_empty():
			current_mission = str(mission.get("title", current_mission))
			active_mission_code = str(mission.get("mission_code", active_mission_code))
			mission_progress = int(mission.get("current_count", 0))
			mission_target = maxi(1, int(mission.get("target_count", 1)))
			return
	if not daily_missions.is_empty():
		var last: Dictionary = daily_missions[-1]
		current_mission = "Semua misi Hari %d tuntas!" % day_count
		active_mission_code = str(last.get("mission_code", "MSN_STORE_001"))
		mission_progress = int(last.get("target_count", 1))
		mission_target = maxi(1, int(last.get("target_count", 1)))


func advance_game_minute() -> void:
	world_time_minutes += 1
	var expired_customers: Array[Node3D] = []
	if stage == "waiting" and is_instance_valid(active_customer) and active_customer.has_method("advance_wait_minute"):
		if active_customer.call("advance_wait_minute"):
			expired_customers.append(active_customer)
	for customer in queued_customers.duplicate():
		if is_instance_valid(customer) and customer.has_method("advance_wait_minute"):
			if customer.call("advance_wait_minute"):
				expired_customers.append(customer)
	for customer in expired_customers:
		if customer == active_customer and stage == "waiting":
			if not current_order.is_empty() and current_order.has("order_code"):
				pos_system.call("expire_transaction", str(current_order["order_code"]))
			active_customer = null
			current_order = {}
			current_step = 0
			mistakes = 0
			_order_elapsed = 0.0
			order_patience = 1.0
			stage = "waiting"
		else:
			queued_customers.erase(customer)
		_report("Pelanggan pergi karena batas waktu tunggu antrean habis.")
	if not expired_customers.is_empty():
		_reposition_queue()
		if stage == "waiting" and active_customer == null and batch_orders.is_empty():
			_promote_customer()
		order_changed.emit()
		state_changed.emit()
	if world_time_minutes >= 24 * 60:
		world_time_minutes = 0
		day_count += 1
		daily_missions = PG_BRIDGE_SCRIPT.build_daily_missions_for_day(day_count)
		_sync_primary_mission_summary()
		missions_changed.emit()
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
	if _roleplay_cafe_enabled():
		return
	var response := await _request_json(
		"%s/biodata/%d" % [API_BASE_URL, api_player_id],
		HTTPClient.METHOD_GET
	)
	if _roleplay_cafe_enabled():
		return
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
	business_listing_id = int(profile.get("business_listing_id", business_listing_id))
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
	player_exp = int(profile.get("player_exp", profile.get("exp", player_exp)))
	business_exp = int(profile.get("business_exp", business_exp))
	stamina = int(profile.get("stamina", stamina))
	max_stamina = int(profile.get("max_stamina", max_stamina))
	business_level = int(profile.get("business_level", business_level))
	player_level = int(profile.get("player_level", profile.get("level", player_level)))
	day_count = int(profile.get("day_count", day_count))
	shop_is_open = bool(profile.get("is_open", shop_is_open))
	if profile.get("camera_settings") is Dictionary:
		update_camera_zoom_settings(profile["camera_settings"])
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


func get_queue_slot_position(queue_index: int) -> Vector3:
	if queue_index < 3:
		return cashier_position + Vector3(0.95 + float(queue_index) * 0.92, 0.0, 0.20)
	var aisle_step := queue_index - 3
	return Vector3(1.45, 0.0, -0.15 + float(aisle_step) * 0.90)


func reset_cafe_session() -> void:
	active_customer = null
	queued_customers.clear()
	batch_orders.clear()
	active_batch_indices.clear()
	pickup_orders.clear()
	_pending_pickup_call_entries.clear()
	_pending_pickup_call_drink = ""
	current_order.clear()
	stage = "waiting"
	current_step = 0
	current_espresso_shot = 0
	current_recipe_action_progress = 0
	awaiting_pickup_call = false
	last_served_ready_for_cashier = false
	mistakes = 0
	_order_elapsed = 0.0
	order_patience = 1.0
	shop_is_open = true
	order_changed.emit()
	state_changed.emit()


func _prune_invalid_customers() -> void:
	if active_customer != null and not is_instance_valid(active_customer):
		active_customer = null
	for i in range(queued_customers.size() - 1, -1, -1):
		if not is_instance_valid(queued_customers[i]):
			queued_customers.remove_at(i)


func register_customer(customer: Node3D) -> void:
	_prune_invalid_customers()
	if not shop_is_open:
		customer.queue_free()
		return
	var guest_name := _random_customer_name()
	customer.call("set_guest_name", guest_name)

	# Route a share of real customers exclusively to Self-Service & Coffee Academy
	if customer.has_method("start_self_service") and (is_instance_valid(active_customer) or queued_customers.size() >= 1):
		var roll := randf()
		if roll < 0.14:
			customer.call("start_self_service", Vector3(-13.2, 0.02, 0.35))
			order_changed.emit()
			return
		elif roll < 0.24 and customer.has_method("start_academy_workshop"):
			customer.call("start_academy_workshop", Vector3(-13.1, 0.02, -2.35))
			order_changed.emit()
			return

	var preview_order := _create_order(guest_name)
	customer.set_meta("preview_order", preview_order)
	customer.call("begin_waiting", int(preview_order.get("order_timeout_sec", 200)))

	# While barista is brewing, holding accepted orders, or serving, new customers wait in FIFO queue
	if stage == "waiting" and not is_instance_valid(active_customer) and current_order.is_empty() and batch_orders.is_empty():
		_activate_customer(customer)
	else:
		queued_customers.append(customer)
		var queue_index := queued_customers.size() - 1
		customer.call("move_to", get_queue_slot_position(queue_index), "queue")
		_reposition_queue()
	order_changed.emit()


func get_customer_preview_order(customer: Node3D) -> Dictionary:
	if not is_instance_valid(customer):
		return {}
	var assigned: Variant = customer.get("order")
	if assigned is Dictionary and not (assigned as Dictionary).is_empty():
		return assigned
	if customer.has_meta("preview_order"):
		var preview: Variant = customer.get_meta("preview_order")
		if preview is Dictionary:
			return preview
	return {}


func _activate_customer(customer: Node3D) -> void:
	active_customer = customer
	current_order = {}
	current_step = 0
	mistakes = 0
	_order_elapsed = 0.0
	stage = "waiting"
	customer.call("move_to", cashier_position, "counter")
	order_changed.emit()
	state_changed.emit()
	_report("Pelanggan berjalan menuju kasir.")


func _on_customer_at_counter(customer: Node3D) -> void:
	if customer != active_customer or not current_order.is_empty() or stage != "waiting" or not batch_orders.is_empty():
		return
	if customer.has_meta("preview_order") and customer.get_meta("preview_order") is Dictionary:
		current_order = (customer.get_meta("preview_order") as Dictionary).duplicate(true)
	else:
		var cname := str(customer.get("customer_name")) if not str(customer.get("customer_name")).is_empty() else _random_customer_name()
		current_order = _create_order(cname)
	customer.call("assign_order", current_order, customer.global_position, "waiting")
	if customer.has_method("begin_waiting"):
		customer.call("begin_waiting", int(current_order.get("order_timeout_sec", 200)))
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
	gross_revenue += SELF_SERVICE_PRICE
	total_buyers += 1
	cups_sold += 1
	state_changed.emit()
	order_changed.emit()
	_report("%s menyelesaikan Bar Mandiri (Self-Service). +Rp 22.000." % customer.get("customer_name"))
	save_progress()


func complete_customer_academy_workshop(customer: Node3D) -> void:
	if not is_instance_valid(customer):
		return
	const ACADEMY_WORKSHOP_FEE := 35000
	if coffee_stock <= 0:
		return
	coffee_stock -= 1
	cash += ACADEMY_WORKSHOP_FEE
	gross_revenue += ACADEMY_WORKSHOP_FEE
	total_buyers += 1
	reputation = clampi(reputation + 1, 0, 100)
	state_changed.emit()
	order_changed.emit()
	_report("%s merampungkan sesi Coffee Academy Pelanggan. +Rp 35.000 & Reputasi +1." % customer.get("customer_name"))
	save_progress()


func complete_five_step_craft(_mode_label: String = "Akademi Kopi") -> void:
	_report("Zona Coffee Academy & Self-Service dikhususkan bagi pelanggan.")


func _create_order(preferred_customer_name: String = "") -> Dictionary:
	var drink: Dictionary = DRINKS[randi_range(0, DRINKS.size() - 1)].duplicate(true)
	var serving_mode: String = ["dine_in", "takeaway"][randi_range(0, 1)]
	var is_iced := bool(drink.get("iced", false))
	var cup_desc := "cangkir keramik bergagang (Dine-in Hot)"
	if serving_mode == "dine_in" and is_iced:
		cup_desc = "gelas kaca bening tanpa gagang (Dine-in Ice)"
	elif serving_mode == "takeaway" and is_iced:
		cup_desc = "cup plastik dingin (Takeaway Ice)"
	elif serving_mode == "takeaway" and not is_iced:
		cup_desc = "cup panas kokoh bergagang (Takeaway Hot)"
	var steps: Array[Dictionary] = [
		{
			"kind": "cup_pickup",
			"label": "Ambil %s di Tempat Gelas." % cup_desc,
			"choice": "",
			"stock": "",
		},
		{"kind": "beans", "label": "Taruh gelas & masukkan biji kopi ke Mesin Kopi.", "choice": "coffee_bean", "stock": ""},
		{"kind": "espresso", "label": "Ekstraksi shot espresso ke gelas kecil lalu tuang.", "choice": "shots", "stock": "coffee"},
	]
	if bool(drink.get("syrup", false)):
		steps.append({"kind": "syrup", "label": "Takar pompa sirup pemanis.", "choice": "syrup_pumps", "stock": "syrup"})
	steps.append({"kind": "sugar", "label": "Tuang takaran gula di Stasiun Gula.", "choice": "sugar_level", "stock": "sugar"})
	if bool(drink.get("milk", false)):
		steps.append({"kind": "milk_type", "label": "Taruh gelas & pilih jenis susu ke milk jug.", "choice": "milk_type", "stock": ""})
		steps.append({"kind": "milk", "label": "Steam susu ber-uap lalu tuang gradasi ke gelas.", "choice": "milk_temp", "stock": "milk"})
	steps.append({"kind": "ice", "label": "Takar di Stasiun Es & Gula Batu.", "choice": "ice_level", "stock": "ice"})
	steps.append({"kind": "mix", "label": "Aduk isi gelas & selesaikan Proses Finishing.", "choice": "", "stock": ""})

	var cname := preferred_customer_name if not preferred_customer_name.is_empty() else _random_customer_name()
	var timeout_sec := maxi(160, int(drink.get("order_timeout_sec", 210)))
	var order := {
		"customer_name": cname,
		"drink": str(drink["name"]),
		"recipe_code": str(drink.get("code", "GULA_AREN")),
		"price": int(drink["price"]),
		"prep_time_sec": int(drink.get("prep_time_sec", 20)),
		"order_timeout_sec": timeout_sec,
		"steps": steps,
		"coffee_bean": ["House Blend", "Single Origin"][randi_range(0, 1)],
		"shots": randi_range(1, 2),
		"syrup_pumps": randi_range(1, 3) if bool(drink.get("syrup", false)) else 0,
		"milk_type": ["Full cream", "Oat", "Soy"][randi_range(0, 2)] if bool(drink.get("milk", false)) else "",
		"milk_temp": [55, 60, 65][randi_range(0, 2)] if bool(drink.get("milk", false)) else 0,
		"sugar_level": randi_range(1, 2) if bool(drink.get("sugar", false)) else randi_range(0, 2),
		"ice_level": randi_range(1, 2) if bool(drink.get("iced", false)) else 0,
		"serving": serving_mode,
	}
	order["notes"] = _format_order_notes(order)
	return order


func _random_customer_name() -> String:
	var names := ["Alya", "Bima", "Citra", "Dimas", "Nadia", "Raka", "Sinta", "Fajar", "Laras", "Reza"]
	return names[randi_range(0, names.size() - 1)]


func _format_order_notes(order: Dictionary) -> String:
	var notes := "%s — %s, %d shot" % [
		order["drink"],
		order["coffee_bean"],
		order["shots"],
	]
	if int(order.get("syrup_pumps", 0)) > 0:
		notes += ", %d pump syrup" % int(order["syrup_pumps"])
	if int(order.get("milk_temp", 0)) > 0:
		notes += ", %s %d°C" % [order["milk_type"], int(order["milk_temp"])]
	notes += ", sugar %d, ice %d, %s" % [
		int(order.get("sugar_level", 0)),
		int(order.get("ice_level", 0)),
		"Dine-in" if order.get("serving", "dine_in") == "dine_in" else "Take-away",
	]
	return notes


func accept_customer() -> void:
	if stage != "waiting" or active_customer == null or current_order.is_empty():
		_report("Belum ada pelanggan siap pesan di kasir.")
		return
	var tx: Dictionary = pos_system.call(
		"create_transaction",
		current_order,
		business_name,
		display_name,
		world_time_minutes
	)
	current_order["order_code"] = tx.get("order_code", "")
	current_order["payment_method"] = tx.get("payment_method", "QRIS 2026 Instant")
	current_order["payment_status"] = tx.get("payment_status", "AUTHORIZED_HOLD")
	batch_orders = [{
		"customer": active_customer,
		"order": current_order.duplicate(true),
	}]
	active_batch_indices = [0]
	_order_elapsed = 0.0
	awaiting_pickup_call = false
	last_served_ready_for_cashier = false
	stage = "accepted"
	station_mechanic_triggered.emit("pos_accept", {"order": current_order.duplicate(true)})
	pos_updated.emit()
	order_changed.emit()
	state_changed.emit()
	_report("Order #%s (%s) diterima di Kasir. Ambil order lagi atau lanjut ambil gelas." % [
		current_order["order_code"],
		current_order["payment_method"],
	])


func can_take_another_order() -> bool:
	return stage == "accepted" and not queued_customers.is_empty() and batch_orders.size() < MAX_BATCH_ORDERS


func take_another_order() -> void:
	if stage != "accepted":
		_report("Terima pesanan aktif di kasir terlebih dahulu.")
		return
	if batch_orders.size() >= MAX_BATCH_ORDERS:
		_report("Kapasitas tiket batch kasir penuh (%d pesanan)." % MAX_BATCH_ORDERS)
		return
	if queued_customers.is_empty():
		_report("Tidak ada pelanggan lain di antrean saat ini.")
		return
	var next_customer: Node3D = queued_customers.pop_front()
	_reposition_queue()
	if not is_instance_valid(next_customer):
		order_changed.emit()
		return
	var next_order := get_customer_preview_order(next_customer).duplicate(true)
	if next_order.is_empty():
		var cname := str(next_customer.get("customer_name")) if not str(next_customer.get("customer_name")).is_empty() else _random_customer_name()
		next_order = _create_order(cname)
	var tx: Dictionary = pos_system.call(
		"create_transaction",
		next_order,
		business_name,
		display_name,
		world_time_minutes
	)
	next_order["order_code"] = tx.get("order_code", "")
	next_order["payment_method"] = tx.get("payment_method", "QRIS 2026 Instant")
	next_order["payment_status"] = tx.get("payment_status", "AUTHORIZED_HOLD")

	var wait_slot := batch_orders.size()
	var wait_pos := Vector3(1.85 + float(wait_slot % 3) * 0.68, 0.0, -0.50)
	next_customer.call("assign_order", next_order, wait_pos, "waiting")
	if next_customer.has_method("begin_waiting"):
		next_customer.call("begin_waiting", int(next_order.get("order_timeout_sec", 220)))
	batch_orders.append({
		"customer": next_customer,
		"order": next_order.duplicate(true),
	})
	_refresh_matching_batch_indices()
	pos_updated.emit()
	order_changed.emit()
	state_changed.emit()
	var same_count := get_same_drink_batch_count()
	if same_count >= 2:
		_report("Order %s (%s) masuk POS 2026! %dx %s siap di-Batch Brew sekaligus!" % [
			next_order.get("customer_name", "Pelanggan"),
			next_order.get("drink", "Kopi"),
			same_count,
			current_order.get("drink", "Kopi"),
		])
	else:
		_report("Order tambahan diterima (%s • %s). Total tiket diambil: %d." % [
			next_order.get("customer_name", "Pelanggan"),
			next_order.get("drink", "Kopi"),
			batch_orders.size(),
		])


func _refresh_matching_batch_indices() -> void:
	active_batch_indices.clear()
	if batch_orders.is_empty():
		return
	var target_drink := str(current_order.get("drink", batch_orders[0]["order"].get("drink", "")))
	for idx in range(batch_orders.size()):
		var entry_drink := str(batch_orders[idx]["order"].get("drink", ""))
		if entry_drink == target_drink:
			active_batch_indices.append(idx)


func get_same_drink_batch_count() -> int:
	if batch_orders.is_empty():
		return 1 if not current_order.is_empty() else 0
	var target_drink := str(current_order.get("drink", batch_orders[0]["order"].get("drink", "")))
	var count := 0
	for entry in batch_orders:
		if str(entry["order"].get("drink", "")) == target_drink:
			count += 1
	return maxi(1, count)


func can_batch_brew_same_drink() -> bool:
	return get_same_drink_batch_count() >= 2


func start_brewing() -> void:
	if stage != "accepted":
		_report("Terima pesanan di kasir sebelum meracik.")
		return
	_refresh_matching_batch_indices()
	var batch_key := ""
	if active_batch_indices.size() >= 2:
		batch_key = "BATCH_%s_%d" % [str(current_order.get("recipe_code", "COFFEE")), world_time_minutes]
	for idx in active_batch_indices:
		if idx >= 0 and idx < batch_orders.size():
			var code := str(batch_orders[idx]["order"].get("order_code", ""))
			if not code.is_empty():
				pos_system.call("mark_brewing", code, batch_key)
				batch_orders[idx]["order"]["payment_status"] = "BREWING_IN_PROGRESS"
	stage = "brewing"
	current_step = 0
	current_espresso_shot = 0
	current_recipe_action_progress = 0
	awaiting_pickup_call = false
	last_served_ready_for_cashier = false
	pos_updated.emit()
	order_changed.emit()
	if active_batch_indices.size() >= 2:
		_report("Batch Brewing aktif (%dx %s sekaligus)! Ikuti langkah resep secara berurutan." % [
			active_batch_indices.size(),
			current_order.get("drink", "Kopi"),
		])
	else:
		_report("Peracikan dimulai. Selesaikan tiap stasiun bar sesuai resep.")


func perform_next_step(choices: Dictionary) -> void:
	if stage != "brewing":
		_report("Belum ada minuman yang sedang diracik.")
		return
	var steps: Array = current_order.get("steps", [])
	if current_step >= steps.size():
		stage = "ready"
		order_changed.emit()
		return
	var step: Dictionary = steps[current_step]
	var choice_key: String = str(step.get("choice", ""))
	if not choice_key.is_empty() and (
		not choices.has(choice_key)
		or str(choices[choice_key]) != str(current_order.get(choice_key, ""))
	):
		mistakes += 1
		_report("Pilihan belum sesuai catatan resep pelanggan. Periksa kembali dan ulangi.")
		return
	var stock_key: String = str(step.get("stock", ""))
	var quantity := 1
	if step["kind"] == "cup_pickup":
		current_order["cup_collected"] = true
		station_mechanic_triggered.emit("cup_pickup", {"order": current_order.duplicate(true)})
	elif step["kind"] == "beans":
		station_mechanic_triggered.emit("beans", {"order": current_order.duplicate(true)})
	elif step["kind"] == "espresso":
		var shots_required := maxi(1, int(current_order.get("shots", 1)))
		var shot_batch_quantity := maxi(1, active_batch_indices.size()) * shots_required
		if not _consume_stock("coffee", shot_batch_quantity) and not _consume_stock("coffee", shots_required):
			_report("Stok biji kopi habis. Restock bahan terlebih dahulu.")
			return
		current_espresso_shot = shots_required
		station_mechanic_triggered.emit("espresso", {
			"order": current_order.duplicate(true),
			"shot_index": shots_required,
			"shots_required": shots_required,
			"repeat_count": shots_required,
		})
		current_espresso_shot = 0
		stock_key = ""
	elif step["kind"] == "milk_type":
		station_mechanic_triggered.emit("milk_type", {"order": current_order.duplicate(true), "repeat_count": 1})
	elif step["kind"] == "milk":
		station_mechanic_triggered.emit("milk", {"order": current_order.duplicate(true), "repeat_count": 1})
	elif step["kind"] == "syrup":
		quantity = maxi(0, int(current_order.get("syrup_pumps", 1)))
		if quantity > 0:
			station_mechanic_triggered.emit("syrup", {
				"order": current_order.duplicate(true),
				"pumps": quantity,
				"repeat_count": quantity,
			})
	elif step["kind"] in ["sugar", "ice"]:
		quantity = maxi(0, int(current_order.get("%s_level" % step["kind"], 1)))
		if quantity > 0:
			var action_batch_quantity := maxi(1, active_batch_indices.size()) * quantity
			if not _consume_stock(stock_key, action_batch_quantity) and not _consume_stock(stock_key, quantity):
				_report("Stok %s habis. Restock bahan terlebih dahulu." % stock_key)
				return
			station_mechanic_triggered.emit(str(step["kind"]), {
				"order": current_order.duplicate(true),
				"step_index": quantity,
				"total": quantity,
				"repeat_count": quantity,
			})
		current_recipe_action_progress = 0
		stock_key = ""
	elif step["kind"] == "mix":
		station_mechanic_triggered.emit("mix", {"order": current_order.duplicate(true)})
	var batch_mult := maxi(1, active_batch_indices.size())
	if not stock_key.is_empty():
		var total_qty := quantity * batch_mult
		if not _consume_stock(stock_key, total_qty) and not _consume_stock(stock_key, quantity):
			_report("Stok %s habis. Restock bahan terlebih dahulu." % stock_key)
			return
	current_step += 1
	if current_step >= steps.size():
		stage = "ready"
		_report("Racikan selesai! Konfirmasi penyajian lalu letakkan di Meja Pick-Up.")
	else:
		_report(str(steps[current_step].get("label", "Lanjutkan tahapan peracikan.")))
	order_changed.emit()
	state_changed.emit()


func serve_order(serving: String, defer_customer_call: bool = false) -> void:
	if stage != "ready":
		_report("Selesaikan seluruh tahapan resep sebelum menyajikan.")
		return
	if serving != current_order.get("serving", ""):
		mistakes += 1
		_report("Mode penyajian belum sesuai pesanan (Dine-in / Take-away). Cek catatan dan coba lagi.")
		return

	var entries_to_serve: Array[Dictionary] = []
	var remaining_batch: Array[Dictionary] = []
	if not batch_orders.is_empty():
		_refresh_matching_batch_indices()
		for idx in range(batch_orders.size()):
			if active_batch_indices.has(idx):
				entries_to_serve.append(batch_orders[idx])
			else:
				remaining_batch.append(batch_orders[idx])
	else:
		entries_to_serve.append({
			"customer": active_customer,
			"order": current_order.duplicate(true),
		})

	station_mechanic_triggered.emit("serve_pack", {
		"serving": serving,
		"order": current_order.duplicate(true),
	})

	var called_names := PackedStringArray()
	var served_drink := str(current_order.get("drink", "Kopi"))
	_pending_pickup_call_entries.clear()
	_pending_pickup_call_drink = served_drink
	for entry in entries_to_serve:
		var customer: Node3D = entry.get("customer")
		var entry_order: Dictionary = (entry.get("order", {}) as Dictionary).duplicate(true)
		var pickup_slot := pickup_orders.size()
		var order_code := str(entry_order.get("order_code", ""))
		if not order_code.is_empty():
			pos_system.call("sync_to_pickup", order_code, pickup_slot)
			entry_order["payment_status"] = "READY_AT_PICKUP"
		pickup_orders.append({
			"customer": customer,
			"order": entry_order,
			"mistakes": mistakes,
			"remaining": 0.0,
			"elapsed": 0.0,
			"started": false,
			"recall_used": false,
			"slot_index": pickup_slot,
		})
		var cname := str(entry_order.get("customer_name", "Pelanggan"))
		called_names.append(cname)
		_pending_pickup_call_entries.append({
			"customer": customer,
			"name": cname,
			"drink": str(entry_order.get("drink", served_drink)),
			"slot": pickup_slot,
		})
		if not defer_customer_call and is_instance_valid(customer) and customer.has_method("call_to_pickup"):
			var horizontal_offset := float(pickup_slot % 5 - 2) * 0.34
			customer.call("call_to_pickup", pickup_position + Vector3(horizontal_offset, 0, 0))
			if customer.has_method("set_order_bubble"):
				customer.call("set_order_bubble", "%s • %s\nMENUJU PICK-UP" % [cname, served_drink])

	record_mission_progress("brew_cups", entries_to_serve.size())
	if entries_to_serve.size() >= 2:
		record_mission_progress("batch_brew_same_drink", 1)

	batch_orders = remaining_batch
	active_batch_indices.clear()
	mistakes = 0
	current_step = 0
	_order_elapsed = 0.0
	last_served_ready_for_cashier = true

	if defer_customer_call:
		awaiting_pickup_call = true
		stage = "pickup_call"
		pos_updated.emit()
		order_changed.emit()
		state_changed.emit()
		var pack_label := "dikemas ke kantong coklat Takeaway dan " if serving == "takeaway" else ""
		_report("Kopi %sdiletakkan di Meja Pick-Up. Sekarang panggil nama %s (%s)!" % [
			pack_label,
			", ".join(called_names),
			served_drink,
		])
		return

	awaiting_pickup_call = false
	if not batch_orders.is_empty():
		var next_entry: Dictionary = batch_orders[0]
		active_customer = next_entry.get("customer")
		current_order = (next_entry.get("order", {}) as Dictionary).duplicate(true)
		_refresh_matching_batch_indices()
		stage = "accepted"
	else:
		active_customer = null
		current_order = {}
		stage = "waiting"

	pos_updated.emit()
	pickup_called.emit(called_names, served_drink)
	order_changed.emit()
	state_changed.emit()
	var pack_msg := "dikemas ke kantong kopi coklat Takeaway dan " if serving == "takeaway" else ""
	_report("Pesanan %sdiletakkan di Meja Pick-Up! Panggilan: \"Atas nama %s, pesanan %s siap diambil!\"" % [
		pack_msg,
		", ".join(called_names),
		served_drink,
	])
	if stage == "waiting":
		_promote_customer()


func announce_ready_pickup_names() -> void:
	var names := PackedStringArray()
	var drink := _pending_pickup_call_drink
	for item in _pending_pickup_call_entries:
		var customer: Node3D = item.get("customer")
		var cname := str(item.get("name", "Pelanggan"))
		var pslot := int(item.get("slot", 0))
		if not cname.is_empty() and not names.has(cname):
			names.append(cname)
		if drink.is_empty():
			drink = str(item.get("drink", "Kopi"))
		if is_instance_valid(customer) and customer.has_method("call_to_pickup"):
			var horizontal_offset := float(pslot % 5 - 2) * 0.34
			customer.call("call_to_pickup", pickup_position + Vector3(horizontal_offset, 0, 0))
			if customer.has_method("set_order_bubble"):
				customer.call("set_order_bubble", "%s • %s\nMENUJU PICK-UP" % [cname, drink])
	_pending_pickup_call_entries.clear()
	if names.is_empty():
		for pickup in pickup_orders:
			var ord: Dictionary = pickup.get("order", {})
			var cname := str(ord.get("customer_name", ""))
			if not cname.is_empty() and not names.has(cname):
				names.append(cname)
			if drink.is_empty():
				drink = str(ord.get("drink", "Kopi"))
	awaiting_pickup_call = false

	if stage == "pickup_call":
		if not batch_orders.is_empty():
			var next_entry: Dictionary = batch_orders[0]
			active_customer = next_entry.get("customer")
			current_order = (next_entry.get("order", {}) as Dictionary).duplicate(true)
			_refresh_matching_batch_indices()
			stage = "accepted"
		else:
			active_customer = null
			current_order = {}
			stage = "waiting"
		if stage == "waiting":
			_promote_customer()

	if names.is_empty():
		_report("Semua pelanggan di Meja Pick-Up sudah dipanggil.")
		order_changed.emit()
		state_changed.emit()
		return
	var final_drink := drink if not drink.is_empty() else "Kopi"
	pickup_called.emit(names, final_drink)
	_report("Barista memanggil: \"Atas nama %s, pesanan %s siap diambil di Meja Pick-Up!\"" % [
		", ".join(names),
		final_drink,
	])
	order_changed.emit()
	state_changed.emit()


func start_brewing_queued_customer(customer: Node3D) -> bool:
	if not is_instance_valid(customer):
		return false
	if stage in ["brewing", "ready", "pickup_call"]:
		_report("Selesaikan racikan yang sedang berjalan terlebih dahulu.")
		return false
	if customer == active_customer:
		if stage == "waiting":
			if current_order.is_empty():
				current_order = get_customer_preview_order(customer).duplicate(true)
				if current_order.is_empty():
					current_order = _create_order(str(customer.get("customer_name")))
				customer.call("assign_order", current_order, customer.global_position, "waiting")
			accept_customer()
		if stage == "accepted":
			start_brewing()
			return true
		return false
	if not queued_customers.has(customer):
		return false
	queued_customers.erase(customer)
	_reposition_queue()
	if is_instance_valid(active_customer) and stage == "waiting":
		queued_customers.push_front(active_customer)
		_reposition_queue()
		active_customer = null
		current_order = {}
	var chosen_order := get_customer_preview_order(customer).duplicate(true)
	if chosen_order.is_empty():
		var cname := str(customer.get("customer_name")) if not str(customer.get("customer_name")).is_empty() else _random_customer_name()
		chosen_order = _create_order(cname)
	var tx: Dictionary = pos_system.call(
		"create_transaction",
		chosen_order,
		business_name,
		display_name,
		world_time_minutes
	)
	chosen_order["order_code"] = tx.get("order_code", "")
	chosen_order["payment_method"] = tx.get("payment_method", "QRIS 2026 Instant")
	chosen_order["payment_status"] = tx.get("payment_status", "AUTHORIZED_HOLD")
	customer.call("assign_order", chosen_order, Vector3(1.85, 0.0, -0.50), "waiting")
	active_customer = customer
	current_order = chosen_order.duplicate(true)
	if stage == "accepted" and not batch_orders.is_empty():
		batch_orders.push_front({
			"customer": customer,
			"order": chosen_order.duplicate(true),
		})
	else:
		batch_orders = [{
			"customer": customer,
			"order": chosen_order.duplicate(true),
		}]
	stage = "accepted"
	start_brewing()
	return true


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
	var order: Dictionary = pickup.get("order", {})
	var cname := str(order.get("customer_name", "Pelanggan"))
	pickup_called.emit(PackedStringArray([cname]), str(order.get("drink", "Kopi")))
	order_changed.emit()
	_report("Panggilan ulang: %s, pesanan siap di Meja Pick-Up." % cname)


func _complete_pickup(index: int) -> void:
	var pickup: Dictionary = pickup_orders[index]
	pickup_orders.remove_at(index)
	var order: Dictionary = pickup.get("order", {})
	var customer: Node3D = pickup.get("customer")
	var price := int(order.get("price", 0))
	cash += price
	gross_revenue += price
	total_buyers += 1
	cups_sold += 1
	stamina = maxi(0, stamina - 2)
	var stars := clampi(3 - int(pickup.get("mistakes", 0)), 1, 3)
	reputation = clampi(int(round((reputation * max(cups_sold - 1, 0) + stars * 20.0) / cups_sold)), 0, 100)
	_grant_player_exp(12)
	var order_code := str(order.get("order_code", ""))
	if not order_code.is_empty():
		pos_system.call("settle_transaction", order_code, world_time_minutes, stars)
		pos_updated.emit()
	record_mission_progress("pickup_served", 1)
	if is_instance_valid(customer):
		customer_served.emit(customer)
	order_changed.emit()
	state_changed.emit()
	_report("%s mengambil pesanan di Meja Pick-Up (POS Lunas • Rating %d/3 bintang)." % [
		order.get("customer_name", "Pelanggan"),
		stars,
	])
	save_progress()


func set_shop_open(is_open: bool) -> void:
	shop_is_open = is_open
	state_changed.emit()
	if is_open:
		_report("Coffee shop dibuka untuk pelanggan.")
		_promote_customer()
	else:
		_report("Coffee shop ditutup untuk pelanggan baru.")
	save_progress()


func buy_supplies() -> void:
	const COST := 8000
	if cash < COST:
		_report("Saldo belum cukup untuk restock bahan bar kopi.")
		return
	cash -= COST
	coffee_stock += 10
	milk_stock += 8
	syrup_stock += 8
	sugar_stock += 12
	ice_stock += 12
	state_changed.emit()
	_report("Persediaan bahan bar ditambah seharga Rp 8.000.")
	save_progress()


func upgrade_coffee_shop() -> bool:
	var upgrade_cost := 25000 * maxi(1, bar_upgrade_level)
	if cash < upgrade_cost:
		_report("Saldo belum cukup untuk Upgrade Kedai Lv.%d (butuh Rp %d)." % [bar_upgrade_level + 1, upgrade_cost])
		return false
	cash -= upgrade_cost
	bar_upgrade_level += 1
	business_level = maxi(business_level, bar_upgrade_level)
	max_stamina += 12
	stamina = max_stamina
	reputation = clampi(reputation + 5, 0, 100)
	_grant_player_exp(25)
	state_changed.emit()
	_report("Kedai berhasil di-upgrade ke Level %d! Energi penuh & reputasi meningkat." % bar_upgrade_level)
	save_progress()
	return true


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
	_prune_invalid_customers()
	if not shop_is_open or is_instance_valid(active_customer) or stage != "waiting" or not batch_orders.is_empty() or queued_customers.is_empty():
		return
	var next_customer: Node3D = queued_customers.pop_front()
	if not is_instance_valid(next_customer):
		_promote_customer()
		return
	_activate_customer(next_customer)
	_reposition_queue()


func _reposition_queue() -> void:
	for index in range(queued_customers.size()):
		var customer := queued_customers[index]
		if is_instance_valid(customer):
			customer.call("move_to", get_queue_slot_position(index), "queue")


func _report(message: String) -> void:
	feedback_changed.emit(message)


func save_progress() -> bool:
	var roleplay_cafe := _roleplay_cafe_enabled()
	if roleplay_cafe:
		_roleplay_unsaved = true
	var local_error := _save_local_progress()
	if local_error != OK:
		push_error("Local save failed: %s" % error_string(local_error))
		_report("Local save failed: %s" % error_string(local_error))
	if roleplay_cafe:
		var synced := await sync_roleplay_cafe()
		if synced:
			_report("Progres kedai tersimpan ke cloud Roleplay.")
		return synced and local_error == OK
	if api_player_id <= 0 or not _profile_loaded:
		_report("Cloud save unavailable: pilih atau buat profil cloud terlebih dahulu.")
		return false
	if _save_in_flight:
		_save_pending = true
		while _save_in_flight:
			await get_tree().process_frame
		return _last_save_success and local_error == OK
	_save_in_flight = true
	_last_save_success = false
	while true:
		_save_pending = false
		var payload := {
			"cash": cash,
			"reputation": reputation,
			"cups_sold": cups_sold,
			"exp": player_exp,
			"player_exp": player_exp,
			"business_exp": business_exp,
			"stamina": stamina,
			"max_stamina": max_stamina,
			"business_level": business_level,
			"player_level": player_level,
			"day_count": day_count,
			"is_open": shop_is_open,
			"current_mission": current_mission,
			"active_mission_code": active_mission_code,
			"mission_progress": mission_progress,
			"mission_target": mission_target,
			"camera_settings": camera_settings.duplicate(true),
		}
		var response := await _request_json(
			"%s/biodata/%d" % [API_BASE_URL, api_player_id],
			HTTPClient.METHOD_PUT,
			payload
		)
		if not response.get("ok", false):
			_report("Cloud save failed: %s" % response.get("error", "unknown error"))
			break
		_last_save_success = true
		if not _save_pending:
			break
	_save_in_flight = false
	if _last_save_success:
		_report("Progres berhasil disimpan ke cloud.")
	return _last_save_success and local_error == OK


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
	gross_revenue = int(config.get_value("profile", "gross_revenue", gross_revenue))
	total_buyers = int(config.get_value("profile", "total_buyers", total_buyers))
	player_exp = int(config.get_value("profile", "player_exp", player_exp))
	business_exp = int(config.get_value("profile", "business_exp", business_exp))
	stamina = int(config.get_value("profile", "stamina", stamina))
	max_stamina = int(config.get_value("profile", "max_stamina", max_stamina))
	business_level = int(config.get_value("profile", "business_level", business_level))
	player_level = int(config.get_value("profile", "player_level", player_level))
	bar_upgrade_level = maxi(1, int(config.get_value("profile", "bar_upgrade_level", business_level)))
	is_vip_supporter = bool(config.get_value("profile", "is_vip_supporter", is_vip_supporter))
	supporter_tier_label = str(config.get_value("profile", "supporter_tier_label", supporter_tier_label))
	day_count = int(config.get_value("profile", "day_count", day_count))
	world_time_minutes = clampi(int(config.get_value("profile", "world_time_minutes", world_time_minutes)), 0, 1439)
	shop_is_open = bool(config.get_value("profile", "shop_is_open", shop_is_open))
	for cam_key in PG_BRIDGE_SCRIPT.DEFAULT_CAMERA_SETTINGS:
		camera_settings[cam_key] = config.get_value("camera_settings", cam_key, camera_settings[cam_key])
	var saved_missions: Variant = config.get_value("missions", "daily_missions", [])
	var saved_mission_day := int(config.get_value("missions", "day_count", 0))
	if saved_mission_day == day_count and saved_missions is Array and not (saved_missions as Array).is_empty():
		daily_missions.clear()
		for item in saved_missions:
			if item is Dictionary:
				daily_missions.append((item as Dictionary).duplicate(true))
		_sync_primary_mission_summary()
	api_player_id = int(config.get_value("cloud", "player_id", api_player_id))
	business_listing_id = int(config.get_value("cloud", "business_listing_id", business_listing_id))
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
	_roleplay_revision = int(config.get_value("roleplay_cloud", "revision", 0))
	_roleplay_unsaved = bool(config.get_value("roleplay_cloud", "unsaved", false))
	_roleplay_upload = config.get_value("roleplay_cloud", "upload", {})
	if api_player_id > 0:
		active_profile = {
			"id": api_player_id,
			"business_listing_id": business_listing_id,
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
	config.set_value("profile", "gross_revenue", gross_revenue)
	config.set_value("profile", "total_buyers", total_buyers)
	config.set_value("profile", "player_exp", player_exp)
	config.set_value("profile", "business_exp", business_exp)
	config.set_value("profile", "stamina", stamina)
	config.set_value("profile", "max_stamina", max_stamina)
	config.set_value("profile", "business_level", business_level)
	config.set_value("profile", "player_level", player_level)
	config.set_value("profile", "bar_upgrade_level", bar_upgrade_level)
	config.set_value("profile", "is_vip_supporter", is_vip_supporter)
	config.set_value("profile", "supporter_tier_label", supporter_tier_label)
	config.set_value("profile", "day_count", day_count)
	config.set_value("profile", "world_time_minutes", world_time_minutes)
	config.set_value("profile", "shop_is_open", shop_is_open)
	for cam_key in camera_settings:
		config.set_value("camera_settings", cam_key, camera_settings[cam_key])
	config.set_value("missions", "day_count", day_count)
	config.set_value("missions", "daily_missions", daily_missions)
	config.set_value("cloud", "player_id", api_player_id)
	config.set_value("cloud", "business_listing_id", business_listing_id)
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
	config.set_value("roleplay_cloud", "revision", _roleplay_revision)
	config.set_value("roleplay_cloud", "unsaved", _roleplay_unsaved)
	config.set_value("roleplay_cloud", "upload", _roleplay_upload)
	return config.save(path)


func _to_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float:
		return int(value)
	var parsed := float(str(value))
	return int(parsed) if is_finite(parsed) else fallback
