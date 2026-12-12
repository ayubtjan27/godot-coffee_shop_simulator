extends Node

signal changed
signal minute_advanced(minute: int)

const EQUIPMENT := preload("res://avatar/equipment_data.gd")
const BARTENDER_SCHEDULE := preload("res://global/bartender_schedule.gd")
const SAVE_NAME := "roleplay_profile"
const SCHEMA_VERSION := 1
const CAMERA_MODES := ["first_person_hands", "second_person_back", "third_person_follow"]
const CAFE_JOB := "bartender"
const CITY_ZONE := "city_district"
const HUB_ZONE := "starter_hub"
const CAFE_ZONE := "coffee_shop_district"

var player_level: int = 1
var player_xp: int = 0
var bartender_level: int = 1
var bartender_xp: int = 0
var is_bartender_contract_signed: bool = false
var has_checkpoint: bool = false
var last_zone_id: String = HUB_ZONE
var last_position: Vector3 = Vector3.ZERO
var last_rotation: float = 0.0
var camera_mode: String = "third_person_follow"
var equipment: Dictionary = EQUIPMENT.initial()
var world_minute: int = 540
var world_day: int = 0
var bartender_employed: bool = false
var bartender_shift: int = 0
var bartender_first_shift: Vector2i = Vector2i.ZERO
var bartender_chosen_at: int = 0
var bartender_last_opened_shift: int = -1441
var bartender_tutorial_orders: int = 0
var bartender_orientation_pending: bool = false
var _clock_fraction: float = 0.0
var _clock_sample: int = 0
var _revision: int = 0
var _slot_active: int = 0
var _saved_fields: Dictionary = {}
var _save_name: String = SAVE_NAME


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--roleplay-test" in args and OS.has_feature("editor"):
		_save_name = "roleplay_verification"
		if "--verify-fresh" in args:
			return
	reload()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if not WorldManager.active_zone.is_empty() and _clock_sample > 0:
		advance_clock(float(now - _clock_sample) / 1000000.0)
	_clock_sample = now


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]:
		_clock_sample = 0


func advance_clock(real_seconds: float) -> void:
	_clock_fraction += real_seconds
	while _clock_fraction >= 1.0:
		_clock_fraction -= 1.0
		world_minute = (world_minute + 1) % 1440
		if world_minute == 0:
			world_day += 1
		minute_advanced.emit(world_minute)


func formatted_time() -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d" % [world_minute / 60, world_minute % 60]


func reload() -> void:
	var best: Dictionary = {}
	for slot: int in range(2):
		var save := ConfigFile.new()
		if save.load(_path(slot)) != OK:
			continue
		if save.get_value("snapshot", "version", 0) != SCHEMA_VERSION:
			continue
		var candidate: Variant = save.get_value("snapshot", "fields", {})
		var revision: int = int(save.get_value("snapshot", "revision", 0))
		if candidate is Dictionary and _valid(candidate) and revision > _revision:
			best = candidate
			_revision = revision
			_slot_active = slot
	if not best.is_empty():
		_apply(best)
		_saved_fields = best


func checkpoint(zone: String, position: Vector3, yaw: float) -> Error:
	var fields: Dictionary = _fields()
	fields.merge({
		"has_checkpoint": true, "last_zone_id": zone,
		"last_position": position, "last_rotation": yaw,
	}, true)
	return _commit(fields)


func sign_bartender_contract(zone: String, position: Vector3, yaw: float) -> Error:
	if bartender_employed:
		return OK
	var fields: Dictionary = _fields()
	fields.merge({
		"has_checkpoint": true, "last_zone_id": zone,
		"last_position": position, "last_rotation": yaw,
		"is_bartender_contract_signed": true,
		"bartender_employed": true,
		"bartender_shift": 0,
		"bartender_first_shift": [0, 0],
		"bartender_orientation_pending": true,
	}, true)
	return _commit(fields)


func absolute_world_minute() -> int:
	return world_day * 1440 + world_minute


func skip_to_world_minute(target: int) -> void:
	if target <= absolute_world_minute():
		return
	@warning_ignore("integer_division")
	world_day = target / 1440
	world_minute = target % 1440
	_clock_fraction = 0.0
	save_snapshot()
	minute_advanced.emit(world_minute)


func set_bartender_shift(shift: int) -> Error:
	if not bartender_employed or shift < 1 or shift > 3:
		return ERR_INVALID_PARAMETER
	var window: Vector2i = BARTENDER_SCHEDULE.first_window(shift, absolute_world_minute())
	var fields: Dictionary = _fields()
	fields["bartender_shift"] = shift
	fields["bartender_chosen_at"] = absolute_world_minute()
	fields["bartender_first_shift"] = [window.x, window.y]
	fields["bartender_orientation_pending"] = false
	return _commit(fields)


func reopen_missed_bartender_shift(now: int, scheduled: Vector2i) -> void:
	if now < scheduled.y or scheduled.x <= bartender_last_opened_shift:
		return
	var window: Vector2i = BARTENDER_SCHEDULE.first_window(bartender_shift, now)
	var fields: Dictionary = _fields()
	fields["bartender_first_shift"] = [window.x, window.y]
	fields["bartender_chosen_at"] = now
	_commit(fields)


func record_bartender_shift_opening(start: int) -> void:
	if start == bartender_last_opened_shift:
		return
	var fields: Dictionary = _fields()
	fields["bartender_last_opened_shift"] = start
	_commit(fields)


func end_bartender_contract() -> Error:
	if not bartender_employed:
		return OK
	var fields: Dictionary = _fields()
	fields["bartender_employed"] = false
	fields["bartender_shift"] = 0
	fields["bartender_first_shift"] = [0, 0]
	fields["bartender_orientation_pending"] = false
	return _commit(fields)


func complete_bartender_tutorial_order() -> void:
	if not bartender_employed or bartender_tutorial_orders >= 3:
		return
	var fields: Dictionary = _fields()
	fields["bartender_tutorial_orders"] = bartender_tutorial_orders + 1
	_commit(fields)


func set_camera_mode(mode: String) -> void:
	if mode not in CAMERA_MODES or mode == camera_mode:
		return
	var fields: Dictionary = _fields()
	fields["camera_mode"] = mode
	_commit(fields)


func set_equipment(next: Dictionary) -> Error:
	var fields: Dictionary = _fields()
	fields["equipment"] = next.duplicate(true)
	return _commit(fields)


func save_snapshot() -> Error:
	return _commit(_fields())


func cloud_snapshot() -> Dictionary:
	var fields: Dictionary = _fields()
	fields["last_position"] = [last_position.x, last_position.y, last_position.z]
	return {"schema_version": SCHEMA_VERSION, "revision": _revision, "fields": fields}


func can_restore_cloud_snapshot(snapshot: Dictionary, replace_existing: bool = false) -> bool:
	return not _cloud_fields(snapshot, replace_existing).is_empty()


func restore_cloud_snapshot(snapshot: Dictionary, replace_existing: bool = false) -> Error:
	var fields: Dictionary = _cloud_fields(snapshot, replace_existing)
	if fields.is_empty():
		return ERR_INVALID_DATA
	var result: Error = _commit(fields, int(snapshot["revision"]))
	if result == OK:
		_clock_fraction = 0.0
	return result


func _cloud_fields(snapshot: Dictionary, replace_existing: bool) -> Dictionary:
	if snapshot.get("schema_version") != SCHEMA_VERSION or not snapshot.get("fields") is Dictionary:
		return {}
	var revision: int = int(snapshot.get("revision", 0))
	if (not replace_existing and _revision > 0) or revision <= 0 or revision >= 2147483647:
		return {}
	var fields: Dictionary = snapshot["fields"].duplicate(true)
	var position: Variant = fields.get("last_position")
	var rotation_value: Variant = fields.get("last_rotation")
	if not position is Array or position.size() != 3 or not (rotation_value is int or rotation_value is float):
		return {}
	for component: Variant in position:
		if not (component is float or component is int):
			return {}
	fields["last_position"] = Vector3(position[0], position[1], position[2])
	fields["last_rotation"] = float(rotation_value)
	if replace_existing and is_bartender_contract_signed and not fields.get("is_bartender_contract_signed", false):
		return {}
	if replace_existing and has_checkpoint and not fields.get("has_checkpoint", false):
		return {}
	return fields if _valid(fields) else {}


func record_job_xp(amount: int) -> void:
	if not is_bartender_contract_signed or amount <= 0:
		return
	var fields: Dictionary = _fields()
	var job_xp: int = bartender_xp + amount
	var global_xp: int = player_xp + amount
	var job_level: int = bartender_level
	var global_level: int = player_level
	while job_xp >= floori(120.0 * pow(job_level, 1.35)):
		job_xp -= floori(120.0 * pow(job_level, 1.35))
		job_level += 1
	while global_xp >= floori(1000.0 * pow(global_level, 2.2)):
		global_xp -= floori(1000.0 * pow(global_level, 2.2))
		global_level += 1
	fields.merge({
		"bartender_xp": job_xp, "bartender_level": job_level,
		"player_xp": global_xp, "player_level": global_level,
	}, true)
	_commit(fields)


func _commit(fields: Dictionary, remote_revision: int = 0) -> Error:
	if fields == _saved_fields and remote_revision <= _revision:
		return OK
	if not _valid(fields):
		return ERR_INVALID_DATA
	var save := ConfigFile.new()
	save.set_value("snapshot", "version", SCHEMA_VERSION)
	var revision: int = maxi(_revision + 1, remote_revision)
	save.set_value("snapshot", "revision", revision)
	save.set_value("snapshot", "fields", fields)
	var slot: int = 1 - _slot_active
	var result: Error = save.save(_path(slot))
	if result != OK:
		return result
	_revision = revision
	_slot_active = slot
	_saved_fields = fields
	_apply(fields)
	changed.emit()
	return OK


func _path(slot: int) -> String:
	return "user://%s_%s.cfg" % [_save_name, slot]


func _fields() -> Dictionary:
	return {
		"player_level": player_level,
		"player_xp": player_xp,
		"bartender_level": bartender_level,
		"bartender_xp": bartender_xp,
		"is_bartender_contract_signed": is_bartender_contract_signed,
		"has_checkpoint": has_checkpoint,
		"last_zone_id": last_zone_id,
		"last_position": last_position,
		"last_rotation": last_rotation,
		"camera_mode": camera_mode,
		"world_minute": world_minute,
		"world_day": world_day,
		"bartender_employed": bartender_employed,
		"bartender_shift": bartender_shift,
		"bartender_chosen_at": bartender_chosen_at,
		"bartender_last_opened_shift": bartender_last_opened_shift,
		"bartender_first_shift": [bartender_first_shift.x, bartender_first_shift.y],
		"bartender_tutorial_orders": bartender_tutorial_orders,
		"bartender_orientation_pending": bartender_orientation_pending,
		"equipment": equipment.duplicate(true),
	}


func _valid(fields: Dictionary) -> bool:
	var position: Variant = fields.get("last_position")
	var yaw: Variant = fields.get("last_rotation")
	var zone: Variant = fields.get("last_zone_id")
	if not position is Vector3 or not position.is_finite() or not yaw is float or not is_finite(yaw):
		return false
	if zone not in [HUB_ZONE, CITY_ZONE, CAFE_ZONE] or fields.get("camera_mode") not in CAMERA_MODES:
		return false
	if fields.has("equipment") and not EQUIPMENT.valid(fields["equipment"]):
		return false
	if zone == CAFE_ZONE:
		return fields.get("is_bartender_contract_signed", false) == true and absf(position.x) < 80 and absf(position.z) < 80 and position.y > -1 and position.y < 9
	return absf(position.x) <= 598.0 and absf(position.z) <= 598.0 and position.y > -1 and position.y < 30


func _apply(fields: Dictionary) -> void:
	player_level = maxi(1, int(fields.get("player_level", 1)))
	player_xp = maxi(0, int(fields.get("player_xp", 0)))
	bartender_level = maxi(1, int(fields.get("bartender_level", 1)))
	bartender_xp = maxi(0, int(fields.get("bartender_xp", 0)))
	is_bartender_contract_signed = bool(fields.get("is_bartender_contract_signed", false))
	has_checkpoint = bool(fields.get("has_checkpoint", false))
	last_zone_id = fields["last_zone_id"]
	last_position = fields["last_position"]
	last_rotation = fields["last_rotation"]
	camera_mode = fields["camera_mode"]
	if fields.has("equipment"):
		equipment = (fields["equipment"] as Dictionary).duplicate(true)
	world_minute = clampi(int(fields.get("world_minute", world_minute)), 0, 1439)
	world_day = maxi(0, int(fields.get("world_day", world_day)))
	bartender_employed = bool(fields.get("bartender_employed", is_bartender_contract_signed))
	bartender_chosen_at = maxi(0, int(fields.get("bartender_chosen_at", 0)))
	bartender_last_opened_shift = int(fields.get("bartender_last_opened_shift", -1441))
	bartender_shift = clampi(int(fields.get("bartender_shift", 0)), 0, 3)
	var first: Variant = fields.get("bartender_first_shift", [0, 0])
	bartender_first_shift = Vector2i(int(first[0]), int(first[1])) if first is Array and first.size() == 2 else Vector2i.ZERO
	bartender_tutorial_orders = clampi(int(fields.get("bartender_tutorial_orders", 0)), 0, 3)
	bartender_orientation_pending = bool(fields.get("bartender_orientation_pending", false))

