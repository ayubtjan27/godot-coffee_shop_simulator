extends Node

signal cafe_sync_due

const TOKEN_FILE := "user://roleplay_cloud.cfg"
const RETRY_SECONDS := 18.0

var _endpoint: String = ""
var _token: String = ""
var _request: HTTPRequest
var _timer: Timer
var _acknowledged_revision: int = 0
var _upload_revision: int = 0
var _restore_pending: bool = false
var _busy: bool = false


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has("--roleplay-test"):
		return
	_endpoint = OS.get_environment("ROLEPLAY_PROFILE_ENDPOINT").strip_edges()
	if _endpoint.is_empty():
		_endpoint = str(ProjectSettings.get_setting("roleplay/cloud/profile_endpoint", "")).strip_edges()
	if not _endpoint.begins_with("https://"):
		return
	if not _load_or_create_token():
		return
	_request = HTTPRequest.new()
	_request.timeout = 8.0
	_request.body_size_limit = 16384
	_request.max_redirects = 0
	_request.request_completed.connect(_finished)
	add_child(_request)
	_timer = Timer.new()
	_timer.wait_time = RETRY_SECONDS
	_timer.timeout.connect(_sync)
	_timer.timeout.connect(func() -> void: cafe_sync_due.emit())
	add_child(_timer)
	_timer.start()
	_restore_pending = int(PlayerState.cloud_snapshot()["revision"]) == 0
	call_deferred("_sync")
	call_deferred("_notify_cafe")


func _notify_cafe() -> void:
	cafe_sync_due.emit()


func cafe_sync_enabled() -> bool:
	return is_instance_valid(_request) and PlayerState.is_bartender_contract_signed


func request_cafe_progress(method: int, payload: Dictionary = {}) -> Dictionary:
	if not cafe_sync_enabled():
		return {"code": 0, "body": {}}
	var request := HTTPRequest.new()
	request.timeout = 8.0
	request.body_size_limit = 8192
	request.max_redirects = 0
	add_child(request)
	var headers := PackedStringArray([
		"Authorization: Bearer " + _token,
		"Content-Type: application/json",
	])
	var body := "" if payload.is_empty() else JSON.stringify(payload)
	if request.request(_endpoint.trim_suffix("/") + "/coffee-shop", headers, method, body) != OK:
		request.queue_free()
		return {"code": 0, "body": {}}
	var result: Array = await request.request_completed
	request.queue_free()
	var bytes: PackedByteArray = result[3]
	var decoded: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	var code := int(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else 0
	return {"code": code, "body": decoded if decoded is Dictionary else {}}


func _load_or_create_token() -> bool:
	var storage := ConfigFile.new()
	if storage.load(TOKEN_FILE) == OK:
		_token = str(storage.get_value("profile", "token", ""))
		if _token.length() == 64 and _token.is_valid_hex_number(false):
			return true
	var secret: PackedByteArray = Crypto.new().generate_random_bytes(32)
	if secret.size() != 32:
		return false
	_token = secret.hex_encode()
	storage.set_value("profile", "token", _token)
	return storage.save(TOKEN_FILE) == OK


func _sync() -> void:
	if _busy:
		return
	var snapshot: Dictionary = PlayerState.cloud_snapshot()
	var headers := PackedStringArray([
		"Authorization: Bearer " + _token,
		"Content-Type: application/json",
	])
	var result: Error
	if _restore_pending and int(snapshot["revision"]) == 0:
		_upload_revision = 0
		result = _request.request(_endpoint, headers)
	elif int(snapshot["revision"]) > _acknowledged_revision:
		_restore_pending = false
		_upload_revision = int(snapshot["revision"])
		result = _request.request(_endpoint, headers, HTTPClient.METHOD_PUT, JSON.stringify(snapshot))
	else:
		return
	_busy = result == OK


func _finished(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		return
	if _upload_revision == 0:
		if code == 404:
			_restore_pending = false
		elif code == 200 and WorldManager.active_zone.is_empty():
			var snapshot: Variant = JSON.parse_string(body.get_string_from_utf8())
			if snapshot is Dictionary and PlayerState.restore_cloud_snapshot(snapshot) == OK:
				_acknowledged_revision = int(snapshot["revision"])
				_restore_pending = false
	elif code == 200:
		_acknowledged_revision = _upload_revision
		cafe_sync_due.emit()

