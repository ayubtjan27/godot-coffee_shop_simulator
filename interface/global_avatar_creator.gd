extends CanvasLayer
class_name GlobalAvatarCreator

signal character_saved(config: Dictionary)
signal closed

const NAV := preload("res://interface/gameplay_nav.gd")
const SPECIAL_LOADER := preload("res://avatar/special_avatar_loader.gd")

const BODY_PRESETS := [
	{"id": "male_modern", "label": "Pria Kasual"},
	{"id": "male_formal", "label": "Pria Formal"},
	{"id": "female_modern", "label": "Wanita Modern"},
	{"id": "female_elegant", "label": "Wanita Elegan"},
]

const SKIN_OPTIONS := [
	{"id": "kuning_langsat", "label": "Langsat"},
	{"id": "sawo_cerah", "label": "Sawo Cerah"},
	{"id": "sawo_matang", "label": "Sawo Matang"},
	{"id": "ambon_eksotis", "label": "Ambon-Indo"},
	{"id": "cokelat_hangat", "label": "Cokelat"},
]

const HAIR_COLORS := [
	{"hex": "#171412", "label": "Hitam"},
	{"hex": "#2e1d14", "label": "Espresso"},
	{"hex": "#4f2d1b", "label": "Kastanye"},
	{"hex": "#8c9196", "label": "Perak"},
	{"hex": "#8b6337", "label": "Keemasan"},
]

const TOP_COLORS := [
	{"hex": "#233c54", "label": "Biru Navy"},
	{"hex": "#ebe7de", "label": "Putih Rapi"},
	{"hex": "#1d4a37", "label": "Emerald"},
	{"hex": "#5e1c24", "label": "Marun"},
	{"hex": "#2e3236", "label": "Charcoal"},
	{"hex": "#5e5744", "label": "Olive"},
]

const BOTTOM_COLORS := [
	{"hex": "#181b20", "label": "Hitam"},
	{"hex": "#34383d", "label": "Abu Tua"},
	{"hex": "#6f5c43", "label": "Khaki"},
	{"hex": "#1b2738", "label": "Navy"},
]

const SHOE_COLORS := [
	{"hex": "#dfd9ce", "label": "Putih Krem"},
	{"hex": "#1a1a1c", "label": "Hitam Kulit"},
	{"hex": "#4a2a18", "label": "Cokelat Tua"},
]

var avatar_node: CharacterBody3D
var _overlay: ColorRect
var _title_label: Label
var _subtitle_label: Label
var _name_input: LineEdit
var _height_slider: HSlider
var _build_slider: HSlider
var _glasses_button: Button
var _close_button: Button
var _preview_pivot: Node3D
var _preview_yaw: float = 0.22
var _draft: Dictionary = {}
var _allow_cancel: bool = false


func _ready() -> void:
	layer = 18
	_draft = PlayerState.custom_avatar.duplicate(true)
	_build_ui()
	hide_creator()


func _process(delta: float) -> void:
	if is_open() and is_instance_valid(_preview_pivot):
		_preview_pivot.rotation.y = lerpf(_preview_pivot.rotation.y, _preview_yaw, 1.0 - exp(-8.0 * delta))


func is_open() -> bool:
	return is_instance_valid(_overlay) and _overlay.visible


func open_creator(allow_cancel: bool = true) -> void:
	_allow_cancel = allow_cancel
	_draft = PlayerState.custom_avatar.duplicate(true)
	if is_instance_valid(_name_input):
		_name_input.text = str(_draft.get("display_name", "Warga Baru"))
	if is_instance_valid(_height_slider):
		_height_slider.set_value_no_signal(float(_draft.get("height_scale", 1.0)))
	if is_instance_valid(_build_slider):
		_build_slider.set_value_no_signal(float(_draft.get("build_scale", 1.0)))
	_refresh_glasses_caption()
	if is_instance_valid(_title_label):
		if PlayerState.story_phase == PlayerState.PHASE_PROLOGUE:
			_title_label.text = "Prolog 1 Bulan Selesai  ·  Buat Karaktermu Sendiri"
			_subtitle_label.text = "Kisah pengantar 30 hari Ayub Tjan telah tuntas. Rancang penampilan karakter pribadimu untuk memulai perjalananmu di kota."
		else:
			_title_label.text = "Editor Karakter & Busana Pribadi"
			_subtitle_label.text = "Sesuaikan proporsi tubuh, wajah, rambut, dan pakaian pribadimu. Seragam kerja tetap otomatis dipakai saat bertugas."
	if is_instance_valid(_close_button):
		_close_button.visible = allow_cancel
	if is_instance_valid(avatar_node):
		avatar_node.set_controls_blocked(true)
	_overlay.show()
	_rebuild_preview()


func hide_creator() -> void:
	if is_instance_valid(_overlay):
		_overlay.hide()
	if is_instance_valid(avatar_node):
		avatar_node.set_controls_blocked(false)


func _build_ui() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "AvatarCreatorOverlay"
	_overlay.color = Color(0.04, 0.07, 0.08, 0.94)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 34)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	_overlay.add_child(margin)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	margin.add_child(shell)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	shell.add_child(top_bar)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(titles)
	_title_label = NAV.label("Buat Karakter Pemain Sendiri", 26, NAV.GOLD)
	titles.add_child(_title_label)
	_subtitle_label = NAV.label("", 15, NAV.MUTED)
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_subtitle_label)

	_close_button = NAV.button("Tutup", _on_cancel)
	top_bar.add_child(_close_button)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	shell.add_child(body)

	body.add_child(_build_preview_panel())
	body.add_child(_build_controls_panel())


func _build_preview_panel() -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override("panel", NAV.style(Color("#101a1e"), NAV.BORDER, 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(svc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)

	var stage := Node3D.new()
	vp.add_child(stage)

	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.05, 2.38), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	cam.fov = 40.0

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-24.0, 32.0, 0.0)
	key_light.light_color = Color("#fff1dc")
	key_light.light_energy = 1.35
	stage.add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-1.6, 1.9, -1.4)
	rim_light.light_color = Color("#9cc6e8")
	rim_light.light_energy = 1.15
	rim_light.omni_range = 5.0
	stage.add_child(rim_light)

	_preview_pivot = Node3D.new()
	_preview_pivot.name = "PreviewAvatarRoot"
	_preview_pivot.rotation.y = _preview_yaw
	stage.add_child(_preview_pivot)

	var turn_row := HBoxContainer.new()
	turn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_row.add_theme_constant_override("separation", 12)
	col.add_child(turn_row)
	turn_row.add_child(NAV.button("⟲  Putar Kiri", func() -> void: _preview_yaw -= 0.55))
	turn_row.add_child(NAV.button("Hadap Depan", func() -> void: _preview_yaw = 0.0))
	turn_row.add_child(NAV.button("Putar Kanan  ⟳", func() -> void: _preview_yaw += 0.55))
	return card


func _build_controls_panel() -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", NAV.style(Color("#121e22"), Color("#4b5f63"), 14))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	card.add_child(outer)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 12)
	scroll.add_child(form)

	# 1. Name
	form.add_child(NAV.label("Nama Karakter", 18, NAV.GOLD))
	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Masukkan nama karaktermu..."
	_name_input.max_length = 28
	_name_input.custom_minimum_size.y = 44
	_name_input.text = str(_draft.get("display_name", "Warga Baru"))
	_name_input.text_changed.connect(func(txt: String) -> void: _draft["display_name"] = txt)
	form.add_child(_name_input)

	# 2. Body / Face Preset
	form.add_child(NAV.label("Model Tubuh & Wajah (MPFB2 Realistis)", 18, NAV.GOLD))
	var body_row := HFlowContainer.new()
	body_row.add_theme_constant_override("h_separation", 8)
	body_row.add_theme_constant_override("v_separation", 8)
	for item: Dictionary in BODY_PRESETS:
		var preset_id: String = item["id"]
		body_row.add_child(NAV.button(item["label"], func() -> void:
			_draft["body_preset"] = preset_id
			_rebuild_preview()
		))
	form.add_child(body_row)

	# 3. Proportions
	form.add_child(NAV.label("Tinggi & Postur Tubuh", 18, NAV.GOLD))
	var sliders := HBoxContainer.new()
	sliders.add_theme_constant_override("separation", 18)
	form.add_child(sliders)

	var h_box := VBoxContainer.new()
	h_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_box.add_child(NAV.label("Tinggi Badan", 15, NAV.MUTED))
	_height_slider = HSlider.new()
	_height_slider.min_value = 0.92
	_height_slider.max_value = 1.08
	_height_slider.step = 0.01
	_height_slider.value = float(_draft.get("height_scale", 1.0))
	_height_slider.value_changed.connect(func(v: float) -> void:
		_draft["height_scale"] = v
		_rebuild_preview()
	)
	h_box.add_child(_height_slider)
	sliders.add_child(h_box)

	var b_box := VBoxContainer.new()
	b_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_box.add_child(NAV.label("Postur Bahu & Tubuh", 15, NAV.MUTED))
	_build_slider = HSlider.new()
	_build_slider.min_value = 0.92
	_build_slider.max_value = 1.10
	_build_slider.step = 0.01
	_build_slider.value = float(_draft.get("build_scale", 1.0))
	_build_slider.value_changed.connect(func(v: float) -> void:
		_draft["build_scale"] = v
		_rebuild_preview()
	)
	b_box.add_child(_build_slider)
	sliders.add_child(b_box)

	# 4. Skin tone
	form.add_child(NAV.label("Warna Kulit", 18, NAV.GOLD))
	var skin_row := HFlowContainer.new()
	skin_row.add_theme_constant_override("h_separation", 8)
	for item: Dictionary in SKIN_OPTIONS:
		var sid: String = item["id"]
		skin_row.add_child(NAV.button(item["label"], func() -> void:
			_draft["skin_tone"] = sid
			_rebuild_preview()
		))
	form.add_child(skin_row)

	# 5. Hair Color
	form.add_child(NAV.label("Warna Rambut", 18, NAV.GOLD))
	form.add_child(_color_choice_row(HAIR_COLORS, "hair_color"))

	# 6. Top Clothing
	form.add_child(NAV.label("Pakaian Atasan Pribadi", 18, NAV.GOLD))
	form.add_child(_color_choice_row(TOP_COLORS, "top_color"))

	# 7. Bottom Clothing
	form.add_child(NAV.label("Celana / Bawahan Pribadi", 18, NAV.GOLD))
	form.add_child(_color_choice_row(BOTTOM_COLORS, "bottom_color"))

	# 8. Shoes & Eyewear
	form.add_child(NAV.label("Sepatu & Aksesori", 18, NAV.GOLD))
	var acc_row: HFlowContainer = _color_choice_row(SHOE_COLORS, "shoe_color")
	_glasses_button = NAV.button("", func() -> void:
		_draft["glasses"] = not bool(_draft.get("glasses", false))
		_refresh_glasses_caption()
		_rebuild_preview()
	)
	_refresh_glasses_caption()
	acc_row.add_child(_glasses_button)
	form.add_child(acc_row)

	# Footer Confirm Button
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	outer.add_child(footer)
	var save_btn: Button = NAV.button("SIMPAN & GUNAKAN KARAKTER PRIBADI", _on_save_pressed, "", true)
	save_btn.name = "SaveCustomAvatarButton"
	save_btn.custom_minimum_size = Vector2(360, 54)
	footer.add_child(save_btn)

	return card


func _color_choice_row(choices: Array, field_key: String) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for item: Dictionary in choices:
		var hex_val: String = item["hex"]
		var btn: Button = NAV.button(item["label"], func() -> void:
			_draft[field_key] = hex_val
			_rebuild_preview()
		)
		row.add_child(btn)
	return row


func _refresh_glasses_caption() -> void:
	if is_instance_valid(_glasses_button):
		_glasses_button.text = "Kacamata: Pakai" if bool(_draft.get("glasses", false)) else "Kacamata: Lepas"


func _rebuild_preview() -> void:
	if not is_instance_valid(_preview_pivot):
		return
	for child: Node in _preview_pivot.get_children():
		_preview_pivot.remove_child(child)
		child.queue_free()
	SPECIAL_LOADER.build_special_human(_preview_pivot, "ayub_tjan", _draft)


func _on_save_pressed() -> void:
	if is_instance_valid(_name_input):
		_draft["display_name"] = _name_input.text
	if PlayerState.apply_custom_avatar(_draft) == OK:
		hide_creator()
		character_saved.emit(PlayerState.custom_avatar.duplicate(true))


func _on_cancel() -> void:
	if not _allow_cancel:
		return
	hide_creator()
	closed.emit()
