extends Control

const NAV := preload("res://interface/gameplay_nav.gd")
const PANEL_COLOR := NAV.PANEL
const PANEL_SOLID := NAV.SOLID
const PANEL_BORDER := NAV.BORDER
const EMERALD := NAV.EMERALD
const TEXT_PRIMARY := NAV.PAPER
const TEXT_MUTED := NAV.MUTED
const ACCENT := NAV.GOLD

signal feedback(message: String)

var avatar: CharacterBody3D
var cafe: bool = false
var _settings_frame: PanelContainer
var _settings_content: VBoxContainer
var _settings_active_page: String = ""
var _settings_nav_busy: bool = false
var _pending_camera_draft: Dictionary = {}


func _ready() -> void:
	name = "SettingsOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	var backdrop := ColorRect.new()
	backdrop.name = "SettingsBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.022, 0.018, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_dismiss_on_tap)
	add_child(backdrop)
	_settings_frame = _panel(self, 0.22, 0.06, 0.78, 0.94)
	_settings_frame.clip_contents = true
	_settings_frame.add_theme_stylebox_override("panel", NAV.style(PANEL_SOLID, ACCENT, 18, 2))
	var content_margin := _margin(_settings_frame, 20, 16, 20, 16)
	_settings_content = VBoxContainer.new()
	_settings_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_content.add_theme_constant_override("separation", 10)
	content_margin.add_child(_settings_content)


func _dismiss_on_tap(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_close_settings()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_close_settings()


func _toggle_settings() -> void:
	if visible:
		_close_settings()
	else:
		show()
		_show_settings_menu()


func _close_settings() -> void:
	hide()
	_settings_active_page = ""
	_settings_nav_busy = false


func _set_feedback(message: String) -> void:
	feedback.emit(message)


func _button(caption: String, callback: Callable, primary: bool) -> Button:
	return NAV.button(caption, callback, "", primary)


func _label(caption: String, font_size: int, color: Color) -> Label:
	return NAV.label(caption, maxi(16, roundi(font_size * 1.35)), color)


func _panel_style(color: Color, edge: Color, radius: int, width: int) -> StyleBoxFlat:
	return NAV.style(color, edge, radius, width)


func _panel(parent: Control, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = left
	panel.anchor_top = top
	panel.anchor_right = right
	panel.anchor_bottom = bottom
	panel.add_theme_stylebox_override("panel", _panel_style(PANEL_COLOR, PANEL_BORDER, 14, 1))
	parent.add_child(panel)
	return panel


func _margin(parent: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	parent.add_child(margin)
	return margin


func _add_separator(parent: Control, vertical: bool) -> void:
	var separator: Control = VSeparator.new() if vertical else HSeparator.new()
	separator.add_theme_color_override("separator", PANEL_BORDER)
	parent.add_child(separator)


func _navigate_settings_to(page_id: String) -> void:
	if _settings_nav_busy:
		return
	if _settings_active_page == page_id and _settings_content.get_child_count() > 0:
		return
	_settings_nav_busy = true
	call_deferred("_apply_settings_page_navigation", page_id)


func _apply_settings_page_navigation(page_id: String) -> void:
	_settings_nav_busy = false
	if not is_instance_valid(_settings_content):
		return
	match page_id:
		"menu":
			_show_settings_menu()
		"camera":
			_show_camera_settings()
		"controls":
			_show_control_settings()
		"help":
			_show_help_page()
		"support":
			_show_support_page()


func _show_settings_menu() -> void:
	_settings_active_page = "menu"
	_clear_settings_content()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var heading := _label("PENGATURAN", 16, ACCENT)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close_button := _button("✕ Close", _close_settings, false)
	close_button.name = "SettingsCloseButton"
	close_button.custom_minimum_size = Vector2(96, 38)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(close_button)
	_settings_content.add_child(header)
	_add_separator(_settings_content, false)

	var menu_scroll := ScrollContainer.new()
	menu_scroll.name = "SettingsMainScroll"
	menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_content.add_child(menu_scroll)

	var menu_list := VBoxContainer.new()
	menu_list.name = "SettingsMainList"
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_list.add_theme_constant_override("separation", 8)
	menu_scroll.add_child(menu_list)

	menu_list.add_child(_label("PILIH KATEGORI PENGATURAN", 10, TEXT_MUTED))
	menu_list.add_child(_button("Simpan", _save_game, false))
	menu_list.add_child(_button("Kamera & Sudut Pandang", func(): _navigate_settings_to("camera"), false))
	menu_list.add_child(_button("Pengaturan kontrol", func(): _navigate_settings_to("controls"), false))
	menu_list.add_child(NAV.button("Cloud", func() -> void: RoleplayCloud.open_panel(self), "cloud"))
	menu_list.add_child(_button("Bantuan", func(): _navigate_settings_to("help"), false))
	menu_list.add_child(_button("Dukung pengembangan", func(): _navigate_settings_to("support"), false))

	_add_separator(_settings_content, false)
	_settings_content.add_child(_button("Simpan & Keluar", _save_and_exit, true))


func _clear_settings_content() -> void:
	for child in _settings_content.get_children():
		_settings_content.remove_child(child)
		child.queue_free()


func _build_exclusive_settings_subpage(page_id: String, title: String, show_save_footer: bool, save_callback: Callable = Callable()) -> VBoxContainer:
	_settings_active_page = page_id
	_clear_settings_content()

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var back_button := _button("‹ Back", func(): _navigate_settings_to("menu"), false)
	back_button.name = "SettingsBackButton"
	back_button.custom_minimum_size = Vector2(98, 38)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	header.add_child(back_button)
	var title_lbl := _label(title, 15, ACCENT)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)
	_settings_content.add_child(header)
	_add_separator(_settings_content, false)

	var page_scroll := ScrollContainer.new()
	page_scroll.name = "SettingsSubpageScroll"
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_content.add_child(page_scroll)

	var page_body := VBoxContainer.new()
	page_body.name = "SettingsSubpageBody"
	page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_body.add_theme_constant_override("separation", 10)
	page_scroll.add_child(page_body)

	if show_save_footer:
		_add_separator(_settings_content, false)
		var save_row := HBoxContainer.new()
		var save_spacer := Control.new()
		save_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_row.add_child(save_spacer)
		var save_button := _button("Simpan Perubahan", save_callback, true)
		save_button.name = "SaveCameraChangesButton"
		save_button.custom_minimum_size = Vector2(204, 46)
		save_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		save_row.add_child(save_button)
		_settings_content.add_child(save_row)

	return page_body


func _show_settings_page(title: String, description: String) -> void:
	var body := _build_exclusive_settings_subpage(title.to_lower(), title, false)
	if not description.is_empty():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
		var cm := _margin(card, 14, 12, 14, 12)
		var explanation := _label(description, 12, TEXT_PRIMARY)
		explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cm.add_child(explanation)
		body.add_child(card)


func _show_help_page() -> void:
	var body := _build_exclusive_settings_subpage("help", "BANTUAN", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 12, 14, 12)
	if not cafe:
		_show_settings_page("BANTUAN", "Ikuti penunjuk arah di kota. Dekati warga atau barang yang bisa digunakan, lalu pilih Interaksi. Buka Smartphone untuk mengakses Cloud dan inventaris.")
		return
	var explanation := _label(
		"Urutan Meracik Kopi Standar Barista:\n1. Terima pesanan di Mesin Kasir POS 2026.\n2. Ambil Gelas di Rak Gelas tepat setelah kasir.\n3. Ekstraksi Biji Kopi & Shot Espresso di Mesin Kopi.\n4. Takar Gula / Sirup Pemanis.\n5. Steam Susu sesuai varian & suhu.\n6. Tambahkan Es Batu / Stasiun Gula Batu.\n7. Aduk & Proses Finishing.\n8. Pindah ke Meja Pick-Up untuk memilih Dine-in atau Takeaway, meletakkan kopi jadi, lalu memanggil nama pelanggan beserta jenis kopi yang dipesan.",
		12,
		TEXT_PRIMARY
	)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(explanation)
	body.add_child(card)


func _show_camera_settings() -> void:
	var cs: Dictionary = GameManager.camera_settings if GameManager.get("camera_settings") is Dictionary else {}
	var active_mode := "first_person_hands"
	if is_instance_valid(avatar) and avatar.has_method("get_camera_view_mode"):
		active_mode = str(avatar.call("get_camera_view_mode"))
	else:
		active_mode = str(cs.get("view_mode", active_mode))
	_pending_camera_draft = {
		"view_mode": active_mode,
		"zoom_distance": float(avatar.get("_camera_distance")) if is_instance_valid(avatar) else float(cs.get("zoom_distance", 1.75)),
		"look_sensitivity": float(cs.get("look_sensitivity", 0.008)),
	}
	var controls := _build_exclusive_settings_subpage("camera", "KAMERA & SUDUT PANDANG", true, _save_camera_settings)
	_append_camera_mode_controls(controls)


func _append_camera_mode_controls(container: VBoxContainer) -> void:
	for existing in container.get_children():
		container.remove_child(existing)
		existing.queue_free()

	var active_mode := str(_pending_camera_draft.get("view_mode", "first_person_hands"))
	var modes := [
		["first_person_hands", "First Person Perspective (FPP)"],
		["second_person_back", "Second Person Perspective (SPP)"],
		["third_person_follow", "Third Person Perspective (TPP)"],
	]
	var mode_descriptions := {
		"first_person_hands": "Kedua tangan terlihat di depan kamera. Tangan kanan memegang gelas, dan pintu dibuka dengan tangan yang bebas.",
		"second_person_back": "Kamera sejajar di belakang punggung menghadap ke depan, menampilkan karakter dari pinggang ke atas.",
		"third_person_follow": "Kamera berada tetap di belakang punggung dengan tampilan karakter utuh hingga kaki dan gerakan vertikal bergaya tripod sejajar.",
	}

	var mode_card := PanelContainer.new()
	mode_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var mode_margin := _margin(mode_card, 14, 12, 14, 12)
	var mode_box := VBoxContainer.new()
	mode_box.add_theme_constant_override("separation", 6)
	mode_margin.add_child(mode_box)
	mode_box.add_child(_label("Sudut Pandang Kamera", 12, ACCENT))

	var mode_picker := OptionButton.new()
	mode_picker.name = "CameraModePicker"
	mode_picker.custom_minimum_size = Vector2(0, 46)
	mode_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_picker.add_theme_font_size_override("font_size", 13)
	for item in modes:
		mode_picker.add_item(str(item[1]))
		mode_picker.set_item_metadata(mode_picker.item_count - 1, str(item[0]))
		if str(item[0]) == active_mode:
			mode_picker.select(mode_picker.item_count - 1)
	var mode_desc_lbl := _label(str(mode_descriptions.get(active_mode, "")), 11, TEXT_MUTED)
	mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var slider_refs := {}
	mode_picker.item_selected.connect(
		func(index: int) -> void:
			var chosen_code := str(mode_picker.get_item_metadata(index))
			_pending_camera_draft["view_mode"] = chosen_code
			mode_desc_lbl.text = str(mode_descriptions.get(chosen_code, ""))
			_select_camera_view_mode(chosen_code, false)
			if is_instance_valid(avatar) and slider_refs.has("zoom_slider"):
				var new_z := float(avatar.get("_camera_distance"))
				_pending_camera_draft["zoom_distance"] = new_z
				(slider_refs["zoom_slider"] as HSlider).set_value_no_signal(new_z)
				(slider_refs["zoom_lbl"] as Label).text = "Jarak Zoom: %.2f m" % new_z
	)
	mode_picker.add_theme_stylebox_override("normal", _panel_style(PANEL_COLOR, PANEL_BORDER, 10, 1))
	mode_picker.add_theme_stylebox_override("hover", _panel_style(PANEL_COLOR.lightened(0.08), ACCENT, 10, 1))
	mode_picker.add_theme_stylebox_override("pressed", _panel_style(EMERALD, ACCENT, 10, 2))
	mode_box.add_child(mode_picker)
	mode_box.add_child(mode_desc_lbl)
	container.add_child(mode_card)

	var cs: Dictionary = GameManager.camera_settings if GameManager.get("camera_settings") is Dictionary else {}
	var min_z := float(cs.get("min_zoom", 0.60))
	var max_z := float(cs.get("max_zoom", 8.50))
	var cur_z := float(_pending_camera_draft.get("zoom_distance", 1.75))

	var slider_card := PanelContainer.new()
	slider_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var slider_margin := _margin(slider_card, 14, 12, 14, 12)
	var slider_box := VBoxContainer.new()
	slider_box.add_theme_constant_override("separation", 8)
	slider_margin.add_child(slider_box)

	var zoom_lbl := _label("Jarak Zoom: %.2f m" % cur_z, 12, TEXT_PRIMARY)
	slider_box.add_child(zoom_lbl)
	var zoom_slider := HSlider.new()
	zoom_slider.name = "CameraZoomSlider"
	zoom_slider.min_value = min_z
	zoom_slider.max_value = max_z
	zoom_slider.step = 0.05
	zoom_slider.value = clampf(cur_z, min_z, max_z)
	slider_refs["zoom_slider"] = zoom_slider
	slider_refs["zoom_lbl"] = zoom_lbl
	zoom_slider.value_changed.connect(
		func(val: float) -> void:
			_pending_camera_draft["zoom_distance"] = val
			zoom_lbl.text = "Jarak Zoom: %.2f m" % val
			if GameManager.has_method("update_camera_zoom_settings"):
				GameManager.call("update_camera_zoom_settings", {"zoom_distance": val})
			if is_instance_valid(avatar) and avatar.has_method("apply_camera_settings"):
				avatar.call("apply_camera_settings", GameManager.camera_settings)
	)
	slider_box.add_child(zoom_slider)

	var look_sensitivity := float(_pending_camera_draft.get("look_sensitivity", 0.008))
	var look_lbl := _label("Sensitivitas Kamera: %.3f" % look_sensitivity, 12, TEXT_PRIMARY)
	slider_box.add_child(look_lbl)
	var look_slider := HSlider.new()
	look_slider.name = "CameraSensitivitySlider"
	look_slider.min_value = 0.003
	look_slider.max_value = 0.02
	look_slider.step = 0.001
	look_slider.value = look_sensitivity
	look_slider.value_changed.connect(
		func(value: float) -> void:
			_pending_camera_draft["look_sensitivity"] = value
			look_lbl.text = "Sensitivitas Kamera: %.3f" % value
			if GameManager.has_method("update_camera_zoom_settings"):
				GameManager.call("update_camera_zoom_settings", {"look_sensitivity": value})
			if is_instance_valid(avatar):
				avatar.set("look_sensitivity", value)
	)
	slider_box.add_child(look_slider)
	container.add_child(slider_card)


func _select_camera_view_mode(mode_code: String, refresh_page: bool = false) -> void:
	if not WorldManager.active_zone.is_empty():
		WorldManager.set_camera_mode(mode_code)
	elif GameManager.has_method("set_camera_view_mode"):
		GameManager.call("set_camera_view_mode", mode_code)
	if is_instance_valid(avatar) and avatar.has_method("set_camera_view_mode"):
		avatar.call("set_camera_view_mode", mode_code)
	var labels := {
		"first_person_hands": "First Person Perspective (FPP)",
		"second_person_back": "Second Person Perspective (SPP)",
		"third_person_follow": "Third Person Perspective (TPP)",
		"third_person_back": "Second Person Perspective (SPP)",
		"five_person_wide": "Third Person Perspective (TPP)",
	}
	_set_feedback("Mode kamera diubah ke %s." % labels.get(mode_code, mode_code))
	if refresh_page and visible and _settings_active_page == "camera":
		_navigate_settings_to("camera")


func _show_control_settings() -> void:
	var body := _build_exclusive_settings_subpage("controls", "PENGATURAN KONTROL", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 14, 14, 14)
	var lbl := _label("Joystick atau WASD untuk bergerak. Seret sisi kanan layar untuk melihat sekitar. Spasi untuk lompat, Ctrl untuk nunduk, Z untuk tiarap, E untuk interaksi, dan I untuk inventaris.", 13, TEXT_PRIMARY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(lbl)
	body.add_child(card)


func _show_support_page() -> void:
	var body := _build_exclusive_settings_subpage("support", "DUKUNG PENGEMBANGAN", false)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.12, 0.095, 0.94), PANEL_BORDER, 12, 1))
	var cm := _margin(card, 14, 14, 14, 14)
	var lbl := _label("Terima kasih sudah memainkan Roleplay Warga Indo karya Ayub Tjan.", 12, TEXT_PRIMARY)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cm.add_child(lbl)
	body.add_child(card)


func _save_game() -> void:
	WorldManager.save_checkpoint()
	if cafe:
		await GameManager.save_progress()


func _save_camera_settings() -> void:
	if not _pending_camera_draft.is_empty() and GameManager.has_method("update_camera_zoom_settings"):
		GameManager.call("update_camera_zoom_settings", _pending_camera_draft)
		if is_instance_valid(avatar) and avatar.has_method("apply_camera_settings"):
			avatar.call("apply_camera_settings", GameManager.camera_settings)
	if visible:
		_show_settings_menu()
	WorldManager.save_checkpoint()
	var saved: bool = await GameManager.save_progress() if cafe else true
	if saved:
		_set_feedback("Perubahan kamera & sudut pandang berhasil disimpan.")
	else:
		_set_feedback("Perubahan kamera & sudut pandang diterapkan.")


func _save_and_exit() -> void:
	_close_settings()
	WorldManager.save_checkpoint()
	if cafe:
		await GameManager.save_progress()
	if not WorldManager.active_zone.is_empty():
		WorldManager.return_to_menu()
		return
	var error := get_tree().change_scene_to_file("res://modules/coffee_shop/ui/start_screen.tscn")
	if error != OK:
		push_error("Could not return to the main menu: %s" % error_string(error))
		_set_feedback("Menu utama gagal dibuka: %s" % error_string(error))
