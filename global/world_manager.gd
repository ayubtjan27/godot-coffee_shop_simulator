extends CanvasLayer

const MENU_SCENE := "res://interface/main_menu.tscn"
const CITY_SCENE := "res://world/city.tscn"
const CAFE_SCENE := "res://modules/coffee_shop/scenes/main_cafe.tscn"
const CAFE_LEGACY_MENU := "res://modules/coffee_shop/ui/start_screen.tscn"
const CAFE_SITE := Vector3(28.0, 0.0, -28.5)
const CITY_ARRIVAL := Vector3(28, 0.18, -16.85)
const CAFE_ARRIVAL := Vector3(0, 0.12, 4.72)
const HUB_ARRIVAL := Vector3(0, 0.15, 0)
const CAMERA_ZOOM := [1.2, 1.75, 3.4]
const SAVE_INTERVAL := 8.0

var active_zone: String = ""
var arrival_position: Vector3 = HUB_ARRIVAL
var arrival_yaw: float = 0.0
var changing_zone: bool = false
var _avatar: CharacterBody3D
var district: Node3D
var _curtain: ColorRect
var _save_timer: Timer


func _ready() -> void:
	layer = 100
	_curtain = ColorRect.new()
	_curtain.name = "SceneTransition"
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color("#090e13")
	_curtain.modulate.a = 0.0
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.hide()
	add_child(_curtain)
	_save_timer = Timer.new()
	_save_timer.wait_time = SAVE_INTERVAL
	_save_timer.timeout.connect(save_checkpoint)
	add_child(_save_timer)


func resume() -> void:
	if changing_zone:
		return
	var use_prologue_dorm: bool = not PlayerState.has_checkpoint and not PlayerState.is_legacy_verification_mode() and PlayerState.story_phase == PlayerState.PHASE_PROLOGUE
	var zone: String = PlayerState.last_zone_id if PlayerState.has_checkpoint else (PlayerState.CITY_ZONE if use_prologue_dorm else PlayerState.HUB_ZONE)
	var position: Vector3 = PlayerState.last_position if PlayerState.has_checkpoint else (PlayerState.DORMITORY_ROOM_SPAWN if use_prologue_dorm else HUB_ARRIVAL)
	var yaw: float = PlayerState.last_rotation if PlayerState.has_checkpoint else (PlayerState.DORMITORY_ROOM_YAW if use_prologue_dorm else PI)
	_change(CITY_SCENE, zone, position, yaw)


func attach_avatar(avatar: CharacterBody3D) -> void:
	_avatar = avatar
	_avatar.call("restore_heading", arrival_yaw)
	_apply_camera_mode()
	_save_timer.start()


func enter_cafe() -> void:
	if changing_zone or not PlayerState.bartender_employed:
		return
	var result: Error = PlayerState.checkpoint(PlayerState.CAFE_ZONE, CAFE_ARRIVAL, PI)
	if result == OK:
		_change(CITY_SCENE, PlayerState.CAFE_ZONE, CAFE_ARRIVAL, PI)
	else:
		_show_save_error()


func exit_cafe() -> void:
	if is_instance_valid(district):
		district.walk_out_of_cafe()
		return
	if changing_zone:
		return
	var result: Error = PlayerState.checkpoint(PlayerState.CITY_ZONE, CITY_ARRIVAL, 0.0)
	if result == OK:
		_change(CITY_SCENE, PlayerState.CITY_ZONE, CITY_ARRIVAL, 0.0)
	else:
		_show_save_error()


func open_cafe_menu() -> void:
	if not changing_zone and PlayerState.is_bartender_contract_signed:
		_change(CAFE_LEGACY_MENU, "")


func return_to_menu() -> void:
	if changing_zone:
		return
	save_checkpoint()
	_change(MENU_SCENE, "")


func respawn() -> void:
	resume()


func save_checkpoint() -> void:
	if not is_instance_valid(_avatar) or changing_zone or _avatar.position.y < -0.5:
		return
	var zone: String = active_zone
	# The city checkpoint already supports the floors above the original café height.
	if zone != PlayerState.CAFE_ZONE or _avatar.global_position.y >= 9.0:
		zone = PlayerState.HUB_ZONE if absf(_avatar.position.x) < 6.0 and absf(_avatar.position.z) < 5.0 else PlayerState.CITY_ZONE
	if is_instance_valid(district):
		if district.escort_in_progress():
			return
		var saved_position: Vector3 = _avatar.global_position if zone == PlayerState.CAFE_ZONE else _avatar.position
		PlayerState.checkpoint(zone, saved_position, _avatar.rotation.y)
	else:
		PlayerState.checkpoint(zone, _avatar.position, _avatar.rotation.y)


func cycle_camera() -> void:
	var current: int = PlayerState.CAMERA_MODES.find(PlayerState.camera_mode)
	var next: String = PlayerState.CAMERA_MODES[(current + 1) % PlayerState.CAMERA_MODES.size()]
	set_camera_mode(next)


func set_camera_mode(next: String) -> void:
	if next not in PlayerState.CAMERA_MODES:
		return
	if active_zone == PlayerState.CAFE_ZONE:
		GameManager.set_camera_view_mode(next)
	else:
		PlayerState.set_camera_mode(next)
		GameManager.update_camera_zoom_settings({"view_mode": next, "zoom_distance": CAMERA_ZOOM[PlayerState.CAMERA_MODES.find(next)]})
	_apply_camera_mode()


func _apply_camera_mode() -> void:
	if not is_instance_valid(_avatar):
		return
	var mode: String = PlayerState.camera_mode
	var index: int = PlayerState.CAMERA_MODES.find(mode)
	var settings: Dictionary = GameManager.camera_settings.duplicate()
	if str(settings.get("view_mode")) != mode:
		settings["zoom_distance"] = CAMERA_ZOOM[index]
	settings["view_mode"] = mode
	_avatar.call("apply_camera_settings", settings)


func _change(scene_path: String, zone: String, position: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> void:
	changing_zone = true
	_save_timer.stop()
	_curtain.show()
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade: Tween = create_tween()
	fade.tween_property(_curtain, "modulate:a", 1.0, 0.22)
	await fade.finished
	if zone == PlayerState.CAFE_ZONE:
		await GameManager.sync_roleplay_cafe()
	var previous_zone: String = active_zone
	active_zone = zone
	arrival_position = position
	arrival_yaw = yaw
	var result: Error = get_tree().change_scene_to_file(scene_path)
	if result == OK:
		_avatar = null
		await get_tree().scene_changed
	else:
		active_zone = previous_zone
		_show_save_error()
	var reveal: Tween = create_tween()
	reveal.tween_property(_curtain, "modulate:a", 0.0, 0.3)
	await reveal.finished
	_curtain.hide()
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	changing_zone = false


func _show_save_error() -> void:
	var alert := AcceptDialog.new()
	alert.title = "Roleplay"
	alert.dialog_text = "Lokasi belum tersimpan. Periksa penyimpanan perangkat lalu coba lagi."
	alert.confirmed.connect(alert.queue_free)
	alert.canceled.connect(alert.queue_free)
	add_child(alert)
	alert.popup_centered()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		save_checkpoint()

