extends Node3D
class_name StoreManagerNPC

const CHARACTER_VISUAL = preload("res://modules/coffee_shop/scripts/character_visual.gd")

var _visual_root: Node3D
var _animation_player: AnimationPlayer
var _badge_label: Label3D
var _target_barista: Node3D
var _pulse_clock := 0.0


func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "ManagerVisual"
	add_child(_visual_root)
	_animation_player = CHARACTER_VISUAL.build_manager(_visual_root)

	var body := StaticBody3D.new()
	body.name = "StoreManagerBody"
	body.collision_layer = 2
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0, 0.86, 0)
	body.add_child(col)
	add_child(body)

	_badge_label = Label3D.new()
	_badge_label.name = "ManagerOverheadBadge"
	_badge_label.position = Vector3(0.0, 2.18, 0.0)
	_badge_label.font_size = 28
	_badge_label.pixel_size = 0.0025
	_badge_label.outline_size = 8
	_badge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_badge_label)

	GameManager.missions_changed.connect(_refresh_badge)
	GameManager.state_changed.connect(_refresh_badge)
	_refresh_badge()


func set_barista_reference(barista: Node3D) -> void:
	_target_barista = barista


func _process(delta: float) -> void:
	_pulse_clock += delta * 3.2
	if is_instance_valid(_badge_label):
		_badge_label.position.y = 2.18 + sin(_pulse_clock) * 0.03
	if is_instance_valid(_target_barista):
		var diff := _target_barista.global_position - global_position
		diff.y = 0.0
		if diff.length() < 4.5 and diff.length_squared() > 0.01:
			var desired_yaw := atan2(diff.x, diff.z)
			rotation.y = lerp_angle(rotation.y, desired_yaw, 1.0 - exp(-5.0 * delta))


func _refresh_badge() -> void:
	if not is_instance_valid(_badge_label):
		return
	var mgr_name := str(GameManager.store_manager.get("manager_name", "Bu Ratna Wijaya"))
	var mgr_title := str(GameManager.store_manager.get("title", "Kepala Toko"))
	if GameManager.has_unclaimed_completed_mission():
		_badge_label.text = "★ %s (%s)\n! KLAIM HADIAH MISI HARIAN !" % [mgr_name, mgr_title]
		_badge_label.modulate = Color(1.0, 0.88, 0.36)
	else:
		_badge_label.text = "%s • %s\nMisi: %d/%d" % [
			mgr_name,
			mgr_title,
			GameManager.mission_progress,
			GameManager.mission_target,
		]
		_badge_label.modulate = Color(0.92, 0.96, 0.90)
