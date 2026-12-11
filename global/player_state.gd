extends Node

signal changed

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
	if is_bartender_contract_signed:
		return OK
	var fields: Dictionary = _fields()
	fields.merge({
		"has_checkpoint": true, "last_zone_id": zone,
		"last_position": position, "last_rotation": yaw,
		"is_bartender_contract_signed": true,
	}, true)
	return _commit(fields)


func set_camera_mode(mode: String) -> void:
	if mode not in CAMERA_MODES or mode == camera_mode:
		return
	var fields: Dictionary = _fields()
	fields["camera_mode"] = mode
	_commit(fields)


func cloud_snapshot() -> Dictionary:
	var fields: Dictionary = _fields()
	fields["last_position"] = [last_position.x, last_position.y, last_position.z]
	return {"schema_version": SCHEMA_VERSION, "revision": _revision, "fields": fields}


func restore_cloud_snapshot(snapshot: Dictionary) -> Error:
	if snapshot.get("schema_version") != SCHEMA_VERSION or not snapshot.get("fields") is Dictionary:
		return ERR_INVALID_DATA
	var revision: int = int(snapshot.get("revision", 0))
	if _revision > 0 or revision <= 0 or revision > 2147483647:
		return ERR_INVALID_DATA
	var fields: Dictionary = snapshot["fields"].duplicate()
	var position: Variant = fields.get("last_position")
	if not position is Array or position.size() != 3:
		return ERR_INVALID_DATA
	for component: Variant in position:
		if not (component is float or component is int):
			return ERR_INVALID_DATA
	fields["last_position"] = Vector3(position[0], position[1], position[2])
	return _commit(fields, revision)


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
	if fields == _saved_fields:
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
	}


func _valid(fields: Dictionary) -> bool:
	var position: Variant = fields.get("last_position")
	var yaw: Variant = fields.get("last_rotation")
	var zone: Variant = fields.get("last_zone_id")
	if not position is Vector3 or not position.is_finite() or not yaw is float or not is_finite(yaw):
		return false
	if zone not in [HUB_ZONE, CITY_ZONE, CAFE_ZONE] or fields.get("camera_mode") not in CAMERA_MODES:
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

