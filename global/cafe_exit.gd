extends CanvasLayer

const STYLE := preload("res://interface/roleplay_theme.gd")
const EXIT_POSITION := Vector3(0, 0.1, 5.78)

var avatar: CharacterBody3D
var _exit_button: Button


func _ready() -> void:
	layer = 2
	_exit_button = STYLE.button("KEMBALI KE KOTA", _leave, true)
	_exit_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_exit_button.offset_left = -130
	_exit_button.offset_right = 130
	_exit_button.offset_top = -212
	_exit_button.offset_bottom = -148
	_exit_button.hide()
	add_child(_exit_button)


func _physics_process(_delta: float) -> void:
	_exit_button.visible = avatar.position.distance_to(EXIT_POSITION) < 1.7
	if avatar.position.y < -5:
		WorldManager.respawn()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.is_echo() and event.pressed and event.physical_keycode == KEY_E:
		if _exit_button.visible:
			_leave()


func _leave() -> void:
	if WorldManager.changing_zone:
		return
	GameManager._save_local_progress()
	WorldManager.exit_cafe()
