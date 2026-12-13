extends Node3D

const STAGE := preload("res://world/district_stage.gd")
const AVATAR := preload("res://avatar/appearance.gd")
const AVATAR_CREATOR := preload("res://interface/global_avatar_creator.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")
const SCRIM := preload("res://interface/cinematic_scrim.gdshader")
const HERO_POSITION := Vector3(28.3, 0.025, -6.55)

var _camera: Camera3D
var _avatar: Node3D
var _pages: Control
var _district_page: VBoxContainer
var _careers_page: VBoxContainer
var _profile_label: Label
var _lead: Label
var _play: Button
var _career_status: Label
var _cafe_tools: Button
var _creator_btn: Button
var _avatar_creator: CanvasLayer
var _orbit_offset: float = 0.0
var _orbit: float = 0.0
var _elapsed: float = 0.0
var _target_shot: float = 0.0
var _shot: float = 0.0
var _touch_index: int = -1
var _mouse_drag: bool = false


func _ready() -> void:
	var stage: Node3D = STAGE.new()
	stage.menu_lighting = true
	add_child(stage)
	_avatar = Node3D.new()
	_avatar.name = "MenuAvatar"
	_avatar.position = HERO_POSITION
	_avatar.rotation.y = -0.46
	add_child(_avatar)
	AVATAR.build(_avatar, false)
	_camera = Camera3D.new()
	_camera.name = "CinematicCamera"
	_camera.far = 680.0
	_camera.current = true
	add_child(_camera)
	_build_interface()
	_avatar_creator = AVATAR_CREATOR.new()
	add_child(_avatar_creator)
	PlayerState.changed.connect(_refresh_profile)
	_refresh_profile()
	_process(0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	_shot = lerpf(_shot, _target_shot, 1.0 - exp(-3.8 * delta))
	_orbit = lerpf(_orbit, _orbit_offset, 1.0 - exp(-6.0 * delta))
	var angle: float = -0.66 + sin(_elapsed * 0.29) * 0.13 + _orbit + _shot * 0.19
	var radius: float = lerpf(5.25, 6.10, _shot) + sin(_elapsed * 0.17) * 0.15
	_camera.position = HERO_POSITION + Vector3(sin(angle) * radius, 1.62 + _shot * 0.43, cos(angle) * radius)
	_camera.fov = lerpf(47.0, 52.0, _shot)
	_camera.look_at(HERO_POSITION + Vector3(-1.56 - _shot * 0.22, 1.56, -0.48), Vector3.UP)


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var interface := Control.new()
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(interface)
	var gradient := ColorRect.new()
	gradient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SCRIM
	gradient.material = material
	interface.add_child(gradient)

	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		frame.add_theme_constant_override("margin_" + side, 70)
	for side: String in ["top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 46)
	interface.add_child(frame)
	var shell := VBoxContainer.new()
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_theme_constant_override("separation", 0)
	frame.add_child(shell)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 15)
	shell.add_child(header)
	var studio := STYLE.label("AYUB TJAN CORPORATION", 20, STYLE.PAPER, true)
	header.add_child(studio)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(space)
	var profile := PanelContainer.new()
	profile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	profile.add_theme_stylebox_override("panel", STYLE.panel(Color("10191cc9"), STYLE.EDGE, 4))
	_profile_label = STYLE.label("", 20, STYLE.PAPER, true)
	profile.add_child(_profile_label)
	header.add_child(profile)

	_pages = Control.new()
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(_pages)
	var content := CenterContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	content.grow_vertical = Control.GROW_DIRECTION_BOTH
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.add_child(content)

	_district_page = _column(content)
	var title := STYLE.label("Roleplay Warga Indo", 72, STYLE.PAPER, true)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color("13202392"))
	_district_page.add_child(title)
	_lead = STYLE.label("", 27, STYLE.MUTED)
	_district_page.add_child(_lead)
	_add_gap(_district_page, 20)
	_play = STYLE.button("", WorldManager.resume, true)
	_play.custom_minimum_size = Vector2(316, 72)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_district_page.add_child(_play)
	var cloud: Button = STYLE.button("Cloud", func() -> void: RoleplayCloud.open_panel(self))
	cloud.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cloud.custom_minimum_size.x = 174
	_district_page.add_child(cloud)
	_creator_btn = STYLE.button("Editor Karakter", func() -> void: _avatar_creator.call("open_creator", true))
	_creator_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_creator_btn.custom_minimum_size.x = 224
	_district_page.add_child(_creator_btn)

	_careers_page = _column(content)
	_careers_page.add_child(STYLE.label("KARIER", 88, STYLE.PAPER, true))
	_careers_page.add_child(STYLE.label("Coffee Shop Simulator", 32, STYLE.GOLD, true))
	_career_status = STYLE.label("", 24, STYLE.MUTED)
	_careers_page.add_child(_career_status)
	_add_gap(_careers_page, 17)
	var enter: Button = STYLE.button("MASUK KE KOTA   ›", WorldManager.resume, true)
	enter.custom_minimum_size = Vector2(316, 62)
	enter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_careers_page.add_child(enter)
	_cafe_tools = STYLE.button("SHOP & CLOUD", WorldManager.open_cafe_menu)
	_cafe_tools.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_careers_page.add_child(_cafe_tools)
	_careers_page.hide()

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 12)
	shell.add_child(footer)
	var city_tab: Button = STYLE.button("KOTA", _open_page.bind(false))
	city_tab.custom_minimum_size.x = 126
	footer.add_child(city_tab)
	var career_tab: Button = STYLE.button("KARIER", _open_page.bind(true))
	career_tab.custom_minimum_size.x = 138
	footer.add_child(career_tab)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var drag := STYLE.label("↔  Geser untuk melihat sekitar", 19, STYLE.PAPER)
	drag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(drag)


func _refresh_profile() -> void:
	var signed: bool = PlayerState.is_bartender_contract_signed
	_profile_label.text = STYLE.readout()
	_lead.text = "Mulai prolog 1 bulan Ayub Tjan dari Kamar Kosan Griya Galaxy." if PlayerState.story_phase == PlayerState.PHASE_PROLOGUE else "Lanjutkan perjalananmu di kota."
	if PlayerState.has_checkpoint:
		_lead.text = "Kembali ke Coffee Shop." if PlayerState.last_zone_id == PlayerState.CAFE_ZONE else "Kembali ke kota."
	_play.text = "LANJUTKAN   ›" if PlayerState.has_checkpoint else "MULAI BERMAIN   ›"
	_career_status.text = "Kontrak aktif   /   Bartender Lv. %d" % PlayerState.bartender_level if PlayerState.bartender_employed else "Temui Kepala Toko untuk menandatangani kontrak."
	_cafe_tools.visible = signed
	if is_instance_valid(_creator_btn):
		_creator_btn.visible = PlayerState.avatar_creator_unlocked
	if is_instance_valid(_avatar):
		for child: Node in _avatar.get_children():
			_avatar.remove_child(child)
			child.queue_free()
		AVATAR.build(_avatar, false)


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	parent.add_child(column)
	return column


func _add_gap(parent: Control, height: float) -> void:
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = height
	parent.add_child(gap)


func _open_page(careers: bool) -> void:
	_district_page.visible = not careers
	_careers_page.visible = careers
	_target_shot = 1.0 if careers else 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed and event.index == _touch_index:
		_touch_index = -1
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_mouse_drag = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and _touch_index < 0:
		_touch_index = event.index
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_orbit_offset = clampf(_orbit_offset - event.relative.x * 0.0028, -0.48, 0.55)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_mouse_drag = true
	elif event is InputEventMouseMotion and _mouse_drag:
		_orbit_offset = clampf(_orbit_offset - event.relative.x * 0.0028, -0.48, 0.55)

