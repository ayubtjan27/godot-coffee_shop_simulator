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
var _cafe_requests: int = 0
var _restoring_account: bool = false
var _link_attempt: Dictionary = {}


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
	_timer.timeout.connect(func() -> void:
		if not operation_busy:
			cafe_sync_due.emit()
	)
	add_child(_timer)
	_timer.start()
	_restore_pending = int(PlayerState.cloud_snapshot()["revision"]) == 0
	call_deferred("_sync")
	call_deferred("_notify_cafe")
	call_deferred("_refresh_cached_account")


func _notify_cafe() -> void:
	cafe_sync_due.emit()


func sync_now() -> void:
	if not is_instance_valid(_request):
		return
	_sync()
	_notify_cafe()


func _refresh_cached_account() -> void:
	var token: String = _token
	var result: Dictionary = await _json_request("/cloud/account", HTTPClient.METHOD_GET)
	if operation_busy or token != _token:
		return
	if result["code"] == 200:
		var info: Dictionary = result["body"]
		var account: String = str(info.get("username", ""))
		if not account.is_empty():
			_store_account(account, token, str(info.get("last_sync", "")))
			_report_account("Akun terhubung kembali.")
	elif not username.is_empty():
		_report_account("Username tersimpan di perangkat. Cloud akan dicoba kembali saat jaringan tersedia.")


func cafe_sync_enabled() -> bool:
	return is_instance_valid(_request) and PlayerState.is_bartender_contract_signed and not _restoring_account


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
	_cafe_requests += 1
	var result: Array = await request.request_completed
	_cafe_requests -= 1
	request.queue_free()
	var bytes: PackedByteArray = result[3]
	var decoded: Variant = _decode_json(bytes)
	var code := int(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else 0
	return {"code": code, "body": decoded if decoded is Dictionary else {}}


func _load_or_create_token() -> bool:
	var storage := ConfigFile.new()
	if storage.load(TOKEN_FILE) == OK:
		_token = str(storage.get_value("profile", "token", ""))
		if _token.length() == 64 and _token.is_valid_hex_number(false):
			username = str(storage.get_value("profile", "username", ""))
			_last_sync = str(storage.get_value("profile", "last_sync", ""))
			return true
	var secret: PackedByteArray = Crypto.new().generate_random_bytes(32)
	if secret.size() != 32:
		return false
	_token = secret.hex_encode()
	storage.set_value("profile", "token", _token)
	return storage.save(TOKEN_FILE) == OK


func _sync() -> void:
	if _busy or operation_busy:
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
			var snapshot: Variant = _decode_json(body)
			if snapshot is Dictionary and PlayerState.restore_cloud_snapshot(snapshot) == OK:
				_acknowledged_revision = int(snapshot["revision"])
				_restore_pending = false
	elif code == 200:
		_acknowledged_revision = _upload_revision
		if not username.is_empty():
			var time_utc: String = Time.get_datetime_string_from_system(true) + "Z"
			if _store_account(username, _token, time_utc):
				account_changed.emit()
		cafe_sync_due.emit()


signal account_changed
signal restore_confirmation_needed
signal link_code_ready(code: String)

const CLOUD_PANEL := preload("res://interface/cloud_panel.gd")

var username: String = ""
var account_message: String = ""
var operation_busy: bool = false
var _last_sync: String = ""
var _pending_account: Dictionary = {}
var _panel: ConfirmationDialog


func open_panel(parent: Node) -> void:
	if is_instance_valid(_panel):
		return
	_panel = CLOUD_PANEL.new()
	parent.add_child(_panel)
	_panel.popup_centered(Vector2i(650, 445))
	_refresh_cached_account()


func last_sync_display() -> String:
	if _last_sync.is_empty():
		return "Belum sinkron"
	var unix_time: int = Time.get_unix_time_from_datetime_string(_last_sync.get_slice(".", 0).trim_suffix("Z"))
	if unix_time <= 0:
		return "Belum sinkron"
	var bias: int = int(Time.get_time_zone_from_system()["bias"])
	return Time.get_datetime_string_from_unix_time(unix_time + bias * 60, true)


func has_pending_account() -> bool:
	return not _pending_account.is_empty()


func link_account(raw_username: String, raw_code: String) -> void:
	if operation_busy:
		return
	var chosen: String = raw_username.strip_edges().to_lower()
	var username_check := RegEx.new()
	username_check.compile("^[a-z0-9_]{3,24}$")
	if username_check.search(chosen) == null:
		_report_account("Gunakan 3–24 huruf, angka, atau garis bawah.")
		return
	var code: String = raw_code.strip_edges().to_lower()
	if not code.is_empty() and (code.length() != 48 or not code.is_valid_hex_number(false)):
		_report_account("Kode tautan tidak valid.")
		return
	_start_operation("Menghubungkan akun…")
	var account_token: String = _token
	if not code.is_empty():
		if _link_attempt.get("username") != chosen or _link_attempt.get("code") != code:
			_link_attempt = {"username": chosen, "code": code, "token": Crypto.new().generate_random_bytes(32).hex_encode()}
		account_token = _link_attempt["token"]
	var result: Dictionary = await _json_request("/cloud/account", HTTPClient.METHOD_POST,
		{"username": chosen, "code": code}, account_token)
	if result["code"] != 200:
		_finish_operation("Untuk username yang sudah terdaftar di perangkat lain, masukkan kode tautan." if result["code"] == 409 else "Layanan akun Cloud belum dapat menghubungkan perangkat.")
		return
	_link_attempt = {}
	var info: Dictionary = result["body"]
	var sync_time: String = str(info.get("last_sync", ""))
	if not code.is_empty():
		_pending_account = {"username": chosen, "token": account_token, "last_sync": sync_time}
		if not PlayerState.has_checkpoint and int(PlayerState.cloud_snapshot()["revision"]) == 0:
			await _apply_account_restore()
			return
		_finish_operation("Akun cocok. Konfirmasi Restore untuk memakai progres akun ini.")
		restore_confirmation_needed.emit()
		return
	if not _store_account(chosen, _token, sync_time):
		_finish_operation("Akun terhubung. Identitas akun belum dapat disimpan di perangkat.")
		return
	_finish_operation("Akun terhubung.")
	sync_now()


func create_link_code() -> void:
	if username.is_empty() or operation_busy:
		return
	_start_operation("Menyiapkan kode tautan…")
	var response: Dictionary = await _json_request("/cloud/pairing", HTTPClient.METHOD_POST)
	var code: String = str(response["body"].get("code", ""))
	if response["code"] == 200 and code.length() == 48:
		_finish_operation("Kode tautan berlaku 10 menit dan dapat dipakai sekali.")
		link_code_ready.emit(code)
	else:
		_finish_operation("Kode tautan belum dapat dibuat.")


func backup_account() -> void:
	if username.is_empty() or operation_busy:
		return
	_start_operation("Mengunggah progres…")
	while _busy:
		await get_tree().process_frame
	WorldManager.save_checkpoint()
	if PlayerState.save_snapshot() != OK:
		_finish_operation("Save lokal belum dapat disiapkan.")
		return
	var snapshot: Dictionary = PlayerState.cloud_snapshot()
	var profile: Dictionary = await _json_request("/profile", HTTPClient.METHOD_PUT, snapshot)
	if profile["code"] != 200:
		_finish_operation("Profil lebih baru tersedia di Cloud atau koneksi terputus." if profile["code"] == 409 else "Backup profil gagal.")
		return
	_acknowledged_revision = maxi(_acknowledged_revision, int(snapshot["revision"]))
	if PlayerState.is_bartender_contract_signed:
		var saved: bool = await GameManager.save_progress()
		if not saved:
			_finish_operation("Backup kedai gagal. Periksa koneksi atau revisi progres di Cloud.")
			return
	var fields: Dictionary = snapshot["fields"]
	var response: Dictionary = await _json_request("/cloud/backup", HTTPClient.METHOD_PUT, {
		"revision": snapshot["revision"], "world_minute": fields["world_minute"],
		"equipment": fields["equipment"], "cafe_revision": GameManager.cloud_cafe_revision(),
	})
	if response["code"] != 200:
		_finish_operation("Backup belum tersimpan. Coba lagi setelah sinkronisasi.")
		return
	_store_account(username, _token, str(response["body"].get("last_sync", "")))
	_finish_operation("Backup tersimpan.")


func restore_account() -> void:
	if operation_busy or (username.is_empty() and _pending_account.is_empty()):
		return
	_start_operation("Mengunduh progres…")
	await _apply_account_restore()


func _apply_account_restore() -> void:
	_restoring_account = true
	while _busy or _cafe_requests > 0:
		await get_tree().process_frame
	var pending: Dictionary = _pending_account.duplicate()
	var token: String = str(pending.get("token", _token))
	var path: String = "/cloud/backup" if pending.is_empty() else "/cloud/backup?latest=1"
	var response: Dictionary = await _json_request(path, HTTPClient.METHOD_GET, {}, token)
	if response["code"] != 200:
		_finish_operation("Belum ada progres yang bisa dipulihkan." if response["code"] == 404 else "Restore gagal. Save lokal masih tersedia.")
		return
	var body: Dictionary = response["body"]
	var snapshot: Variant = body.get("profile")
	var cafe: Variant = body.get("coffee_shop")
	if not snapshot is Dictionary or not PlayerState.can_restore_cloud_snapshot(snapshot, true):
		_finish_operation("Snapshot tidak cocok dengan kontrak atau checkpoint lokal.")
		return
	if not (cafe == null or (cafe is Dictionary and GameManager.cloud_cafe_valid(cafe))):
		_finish_operation("Snapshot kedai tidak valid.")
		return
	var source_revision: int = int(snapshot["revision"])
	var server_revision: int = int(body.get("current_profile_revision", source_revision))
	if source_revision < server_revision and server_revision < 2147483646:
		snapshot["revision"] = server_revision + 1
	var cafe_previous: Dictionary = GameManager.cloud_cafe_snapshot()
	var publish_cafe_restore: bool = false
	if cafe is Dictionary:
		var cafe_revision: int = int(cafe["revision"])
		var remote_cafe_revision: int = int(body.get("current_cafe_revision", cafe_revision))
		publish_cafe_restore = pending.is_empty() and cafe_revision < remote_cafe_revision
		cafe["revision"] = maxi(cafe_revision, remote_cafe_revision)
	if cafe is Dictionary and not GameManager.apply_cloud_cafe(cafe, publish_cafe_restore):
		_finish_operation("Save kedai belum dapat dipulihkan.")
		return
	if PlayerState.restore_cloud_snapshot(snapshot, true) != OK:
		if cafe is Dictionary:
			GameManager.apply_cloud_cafe(cafe_previous)
		_finish_operation("Save Roleplay belum dapat dipulihkan.")
		return
	_acknowledged_revision = server_revision
	_restore_pending = false
	var active_user: String = str(pending.get("username", username))
	var stored: bool = _store_account(active_user, token, str(body.get("last_sync", _last_sync)))
	if not stored:
		_finish_operation("Progres pulih. Identitas akun belum tersimpan di perangkat.")
		return
	_pending_account = {}
	_finish_operation("Progres Cloud berhasil dipulihkan.")
	sync_now()
	if not WorldManager.active_zone.is_empty():
		WorldManager.resume()


func _store_account(account: String, token: String, synced_at: String) -> bool:
	var config := ConfigFile.new()
	config.set_value("profile", "token", token)
	config.set_value("profile", "username", account)
	config.set_value("profile", "last_sync", synced_at)
	if config.save(TOKEN_FILE) != OK:
		return false
	_token = token
	username = account
	_last_sync = synced_at
	return true


func _start_operation(message: String) -> void:
	operation_busy = true
	_report_account(message)


func _finish_operation(message: String) -> void:
	_restoring_account = false
	operation_busy = false
	_report_account(message)


func _report_account(message: String) -> void:
	account_message = message
	account_changed.emit()


func _json_request(path: String, method: int, payload: Dictionary = {}, token: String = "") -> Dictionary:
	var unavailable: Dictionary = {"code": 0, "body": {}}
	if _endpoint.is_empty() or _token.is_empty():
		return unavailable
	var base: String = _endpoint.trim_suffix("/").trim_suffix("/profile")
	var request := HTTPRequest.new()
	request.timeout = 12.0
	request.body_size_limit = 65536
	request.max_redirects = 0
	add_child(request)
	var headers := PackedStringArray([
		"Authorization: Bearer " + (_token if token.is_empty() else token),
		"Content-Type: application/json",
	])
	var body: String = "" if payload.is_empty() else JSON.stringify(payload)
	if request.request(base + path, headers, method, body) != OK:
		request.queue_free()
		return unavailable
	var result: Array = await request.request_completed
	request.queue_free()
	var decoded: Variant = _decode_json(result[3])
	return {"code": int(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else 0,
		"body": decoded if decoded is Dictionary else {}}


func _decode_json(bytes: PackedByteArray) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(bytes.get_string_from_utf8()) == OK else null
