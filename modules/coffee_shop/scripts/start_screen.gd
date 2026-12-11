extends Control

const GAME_SCENE_PATH := "res://modules/coffee_shop/scenes/main_cafe.tscn"
const LOGO_PATH := "res://modules/coffee_shop/assets/branding/ayub_tjan_corporation_transparent.png"
const BACKGROUND := Color(0.045, 0.082, 0.065)
const PANEL := Color(0.082, 0.149, 0.118, 0.94)
const PANEL_ALT := Color(0.062, 0.115, 0.090, 0.96)
const EMERALD := Color(0.157, 0.447, 0.310, 1.0)
const ACCENT := Color(0.831, 0.686, 0.216)
const TEXT_PRIMARY := Color(0.961, 0.961, 0.941)
const TEXT_MUTED := Color(0.76, 0.82, 0.77)

signal _game_scene_ready

var _game_scene: PackedScene
var _game_load_complete := false
var _game_load_error := ""
var _main_menu: Control
var _intro_overlay: Control
var _intro_logo: TextureRect
var _loading_overlay: Control
var _loading_bar: ProgressBar
var _loading_label: Label
var _profile_label: Label
var _cloud_overlay: Control
var _cloud_status: Label
var _cloud_list: VBoxContainer
var _cloud_profiles_scroll: ScrollContainer
var _cloud_form_scroll: ScrollContainer
var _cloud_form_fields: Dictionary = {}
var _cloud_form_visible := false
var _shop_overlay: Control
var _shop_status: Label
var _shop_stock_label: Label


func _ready() -> void:
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	_build_ui()
	GameManager.profile_changed.connect(_refresh_profile)
	GameManager.state_changed.connect(_refresh_shop)
	_refresh_profile()
	_request_game_scene()
	call_deferred("_play_intro")


func _request_game_scene() -> void:
	var error := ResourceLoader.load_threaded_request(GAME_SCENE_PATH, "PackedScene")
	if error != OK:
		_game_load_error = "Tidak bisa memulai pemuatan kedai: %s" % error_string(error)
		_game_load_complete = true
		return
	call_deferred("_poll_game_scene")


func _poll_game_scene() -> void:
	while not _game_load_complete:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(GAME_SCENE_PATH, progress)
		if not progress.is_empty():
			_loading_bar.value = float(progress[0]) * 100.0
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource := ResourceLoader.load_threaded_get(GAME_SCENE_PATH)
			if resource is PackedScene:
				_game_scene = resource
				_loading_bar.value = 100.0
			else:
				_game_load_error = "Scene kedai berhasil dibaca, tetapi bukan PackedScene."
			_game_load_complete = true
			_game_scene_ready.emit()
			return
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_game_load_error = "Gagal memuat scene kedai (%s)." % status
			_game_load_complete = true
			_game_scene_ready.emit()
			return
		await get_tree().process_frame


func _play_intro() -> void:
	var intro_tween := create_tween().set_parallel(true)
	intro_tween.tween_property(_intro_logo, "modulate:a", 1.0, 0.9)
	intro_tween.tween_property(_intro_logo, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await intro_tween.finished
	var brand_tween := create_tween()
	brand_tween.tween_property(_intro_overlay.get_node("IntroCenter/IntroContent/BrandText"), "modulate:a", 1.0, 0.65)
	brand_tween.tween_property(_intro_overlay.get_node("IntroCenter/IntroContent/ThanksText"), "modulate:a", 1.0, 0.65)
	await brand_tween.finished
	await get_tree().create_timer(0.65).timeout
	var outro := create_tween()
	outro.tween_property(_intro_overlay, "modulate:a", 0.0, 0.45)
	await outro.finished
	_intro_overlay.visible = false
	_loading_overlay.visible = true
	_loading_label.text = "Menyiapkan kedai dan data lokal..."
	if not _game_load_complete:
		await _game_scene_ready
	if not _game_load_error.is_empty():
		_loading_label.text = _game_load_error
		return
	_loading_bar.value = 100.0
	await get_tree().create_timer(0.18).timeout
	_loading_overlay.visible = false
	_main_menu.visible = true


func _build_ui() -> void:
	var background := ColorRect.new()
	background.name = "Background"
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_add_background_accents()
	_build_main_menu()
	_build_intro_overlay()
	_build_loading_overlay()
	_build_cloud_overlay()
	_build_shop_overlay()


func _add_background_accents() -> void:
	var upper_glow := ColorRect.new()
	upper_glow.name = "WarmBackdrop"
	upper_glow.color = Color(0.25, 0.17, 0.08, 0.18)
	upper_glow.anchor_left = 0.55
	upper_glow.anchor_right = 1.0
	upper_glow.anchor_bottom = 1.0
	upper_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(upper_glow)


func _build_main_menu() -> void:
	_main_menu = Control.new()
	_main_menu.name = "MainMenu"
	_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu.visible = false
	add_child(_main_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu.add_child(center)
	var frame := PanelContainer.new()
	frame.name = "MenuFrame"
	frame.custom_minimum_size = Vector2(1100, 650)
	frame.add_theme_stylebox_override("panel", _panel_style(PANEL, ACCENT, 24, 2))
	center.add_child(frame)
	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 38)
	margins.add_theme_constant_override("margin_top", 32)
	margins.add_theme_constant_override("margin_right", 38)
	margins.add_theme_constant_override("margin_bottom", 32)
	frame.add_child(margins)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 38)
	margins.add_child(columns)

	var brand_column := VBoxContainer.new()
	brand_column.custom_minimum_size.x = 475
	brand_column.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_column.add_theme_constant_override("separation", 14)
	columns.add_child(brand_column)
	var logo := _logo_texture()
	logo.custom_minimum_size = Vector2(196, 196)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	brand_column.add_child(logo)
	brand_column.add_child(_label("COFFEE SHOP", 34, TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))
	brand_column.add_child(_label("SIMULATOR", 18, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	brand_column.add_child(_label("Game by Ayub Tjan", 14, TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var intro := _label(
		"Selamat datang di kedaimu.\nRacik kopi, layani pelanggan, dan bangun cerita baru.",
		15,
		TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brand_column.add_child(intro)
	brand_column.add_child(_label("Thanks for playing my game.", 12, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))

	var divider := ColorRect.new()
	divider.custom_minimum_size.x = 1
	divider.color = Color(0.54, 0.58, 0.45, 0.38)
	columns.add_child(divider)

	var action_column := VBoxContainer.new()
	action_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_column.alignment = BoxContainer.ALIGNMENT_CENTER
	action_column.add_theme_constant_override("separation", 13)
	columns.add_child(action_column)
	action_column.add_child(_label("MENU UTAMA", 13, ACCENT))
	_profile_label = _label("", 13, TEXT_MUTED)
	_profile_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_column.add_child(_profile_label)
	action_column.add_child(_make_menu_button("LANJUTKAN MAIN", _continue_game, true))
	action_column.add_child(_make_menu_button("SHOP", _open_shop, false))
	action_column.add_child(_make_menu_button("CLOUD", _open_cloud, false))
	action_column.add_child(_make_menu_button("KELUAR DARI GAME", _exit_game, false))


func _build_intro_overlay() -> void:
	_intro_overlay = Control.new()
	_intro_overlay.name = "BrandIntro"
	_intro_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intro_overlay)
	var veil := ColorRect.new()
	veil.color = BACKGROUND
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_overlay.add_child(veil)
	var center := CenterContainer.new()
	center.name = "IntroCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.add_child(center)
	var stack := VBoxContainer.new()
	stack.name = "IntroContent"
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 14)
	center.add_child(stack)
	_intro_logo = _logo_texture()
	_intro_logo.name = "Logo"
	_intro_logo.custom_minimum_size = Vector2(230, 230)
	_intro_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_intro_logo.modulate.a = 0.0
	_intro_logo.scale = Vector2(0.78, 0.78)
	stack.add_child(_intro_logo)
	var brand_text := _label("AYUB TJAN CORPORATION", 24, TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	brand_text.name = "BrandText"
	brand_text.modulate.a = 0.0
	stack.add_child(brand_text)
	var thanks_text := _label("A coffee story by Ayub Tjan\nThanks for playing my game.", 13, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	thanks_text.name = "ThanksText"
	thanks_text.modulate.a = 0.0
	stack.add_child(thanks_text)


func _build_loading_overlay() -> void:
	_loading_overlay = Control.new()
	_loading_overlay.name = "LoadingScreen"
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.visible = false
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loading_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(center)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size = Vector2(440, 0)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 16)
	center.add_child(stack)
	stack.add_child(_label("MEMBUKA KEDAI", 20, TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER))
	_loading_label = _label("Memuat aset...", 12, TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(_loading_label)
	_loading_bar = ProgressBar.new()
	_loading_bar.custom_minimum_size.y = 12
	_loading_bar.show_percentage = false
	_loading_bar.value = 0
	stack.add_child(_loading_bar)
	stack.add_child(_label("Dikembangkan oleh Ayub Tjan", 11, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))


func _build_cloud_overlay() -> void:
	_cloud_overlay = _make_modal("CloudProfiles")
	var content := _modal_content(_cloud_overlay, Vector2(850, 650))
	var header := HBoxContainer.new()
	header.add_child(_label("PROFIL CLOUD", 18, TEXT_PRIMARY))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(_make_small_button("KEMBALI", _close_cloud))
	content.add_child(header)
	content.add_child(_label("Pilih atau buat profil kedai pada backend.", 12, TEXT_MUTED))
	content.add_child(_label("Belum terhubung ke akun Google/email; profil cloud belum terikat identitas.", 11, ACCENT))
	_cloud_status = _label("", 11, TEXT_MUTED)
	_cloud_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_cloud_status)
	_cloud_profiles_scroll = ScrollContainer.new()
	_cloud_profiles_scroll.custom_minimum_size.y = 200
	_cloud_profiles_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_cloud_profiles_scroll)
	_cloud_list = VBoxContainer.new()
	_cloud_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cloud_list.add_theme_constant_override("separation", 8)
	_cloud_profiles_scroll.add_child(_cloud_list)
	var action_row := HBoxContainer.new()
	action_row.add_child(_make_menu_button("BUAT PROFIL BARU", _show_cloud_form, true))
	action_row.add_child(_make_small_button("MUAT ULANG", _open_cloud))
	content.add_child(action_row)
	_cloud_form_scroll = ScrollContainer.new()
	_cloud_form_scroll.custom_minimum_size.y = 300
	_cloud_form_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cloud_form_scroll.visible = false
	content.add_child(_cloud_form_scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 7)
	_cloud_form_scroll.add_child(form)
	form.add_child(_label("DATA BIODATA & COFFEE SHOP", 12, ACCENT))
	_add_profile_field(form, "display_name", "Nama barista", "Nama tampilan")
	_add_profile_field(form, "business_name", "Nama coffee shop", "Nama kedai")
	_add_profile_field(form, "bio", "Bio singkat", "Ceritakan tentang baristamu")
	_add_profile_field(form, "tagline", "Tagline", "Tagline kedai")
	_add_profile_field(form, "district_zone", "District zone", "taman_kota")
	_add_profile_field(form, "skin_tone", "Skin tone", "warm_tan")
	_add_profile_field(form, "custom_hair_color", "Warna rambut", "#2B1B17")
	_add_profile_field(form, "custom_shirt_color", "Warna baju", "#E67E22")
	_add_profile_field(form, "seating_capacity", "Kapasitas tempat duduk", "8")
	_add_profile_field(form, "initial_cash", "Modal awal (Rp)", "150000")
	var create_button := _make_menu_button("SIMPAN PROFIL CLOUD", _create_cloud_profile, true)
	form.add_child(create_button)
	form.add_child(_make_small_button("BATAL", _hide_cloud_form))


func _build_shop_overlay() -> void:
	_shop_overlay = _make_modal("Shop")
	var content := _modal_content(_shop_overlay, Vector2(560, 390))
	var header := HBoxContainer.new()
	header.add_child(_label("SHOP & PERSEDIAAN", 18, TEXT_PRIMARY))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(_make_small_button("KEMBALI", _close_shop))
	content.add_child(header)
	content.add_child(_label("Belanja persediaan untuk sesi kedai berikutnya.", 12, TEXT_MUTED))
	_shop_stock_label = _label("", 14, TEXT_PRIMARY)
	content.add_child(_shop_stock_label)
	content.add_child(_make_menu_button("RESTOCK BAHAN • Rp 8.000", _buy_supplies, true))
	_shop_status = _label("", 11, ACCENT)
	_shop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_shop_status)
	_refresh_shop()


func _make_modal(panel_name: String) -> Control:
	var overlay := Control.new()
	overlay.name = panel_name
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.01, 0.018, 0.014, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(backdrop)
	return overlay


func _modal_content(overlay: Control, minimum_size: Vector2) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = minimum_size
	frame.add_theme_stylebox_override("panel", _panel_style(PANEL, Color(0.45, 0.54, 0.39), 18))
	center.add_child(frame)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_%s" % side, 22)
	frame.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	return content


func _add_profile_field(parent: VBoxContainer, key: String, caption: String, placeholder: String) -> void:
	parent.add_child(_label(caption, 11, TEXT_MUTED))
	var input := LineEdit.new()
	input.name = "ProfileField_%s" % key
	input.placeholder_text = placeholder
	if key in ["district_zone", "skin_tone", "custom_hair_color", "custom_shirt_color", "seating_capacity", "initial_cash"]:
		input.text = placeholder
	input.clear_button_enabled = true
	input.custom_minimum_size.y = 40
	input.add_theme_color_override("font_color", TEXT_PRIMARY)
	input.add_theme_color_override("font_placeholder_color", TEXT_MUTED)
	input.add_theme_stylebox_override("normal", _panel_style(PANEL_ALT, Color(0.28, 0.38, 0.29), 7))
	input.add_theme_stylebox_override("focus", _panel_style(PANEL_ALT, ACCENT, 7))
	parent.add_child(input)
	_cloud_form_fields[key] = input


func _logo_texture() -> TextureRect:
	var texture := TextureRect.new()
	texture.texture = load(LOGO_PATH) as Texture2D
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return texture


func _label(text: String, size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_menu_button(text: String, callback: Callable, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 62 if primary else 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16 if primary else 15)
	button.add_theme_color_override("font_color", TEXT_PRIMARY)
	var normal_color := EMERALD if primary else PANEL_ALT
	var border_col := ACCENT if primary else Color(0.831, 0.686, 0.216, 0.62)
	button.add_theme_stylebox_override("normal", _panel_style(normal_color, border_col, 12, 2 if primary else 1))
	button.add_theme_stylebox_override("hover", _panel_style(normal_color.lightened(0.08), ACCENT, 12, 2))
	button.add_theme_stylebox_override("pressed", _panel_style(normal_color.darkened(0.12), ACCENT, 12, 2))
	button.pressed.connect(callback)
	return button


func _make_small_button(text: String, callback: Callable) -> Button:
	var button := _make_menu_button(text, callback, false)
	button.custom_minimum_size = Vector2(128, 44)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.add_theme_font_size_override("font_size", 12)
	return button


func _panel_style(fill: Color, border: Color, radius: int, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_top = 8
	style.content_margin_right = 14
	style.content_margin_bottom = 8
	return style


func _refresh_profile() -> void:
	if not is_instance_valid(_profile_label):
		return
	if GameManager.api_player_id > 0:
		_profile_label.text = "%s  •  %s\n%s  •  Lv. %d  •  Rp %s" % [
			GameManager.display_name,
			GameManager.business_name,
			GameManager.player_code if not GameManager.player_code.is_empty() else "Profil cloud",
			GameManager.player_level,
			_format_money(GameManager.cash),
		]
	else:
		_profile_label.text = "Profil lokal di perangkat ini\nRp %s  •  belum terhubung ke cloud" % _format_money(GameManager.cash)


func _refresh_shop() -> void:
	if not is_instance_valid(_shop_stock_label):
		return
	_shop_stock_label.text = "Saldo    Rp %s\nBiji kopi  %d\nSusu  %d    Sirup  %d\nGula  %d    Es  %d" % [
		_format_money(GameManager.cash),
		GameManager.coffee_stock,
		GameManager.milk_stock,
		GameManager.syrup_stock,
		GameManager.sugar_stock,
		GameManager.ice_stock,
	]


func _continue_game() -> void:
	if PlayerState.is_bartender_contract_signed:
		WorldManager.enter_cafe()
		return
	if _game_scene == null:
		_loading_overlay.visible = true
		_loading_label.text = _game_load_error if not _game_load_error.is_empty() else "Kedai masih dimuat..."
		return
	var error := get_tree().change_scene_to_packed(_game_scene)
	if error != OK:
		push_error("Could not open the cafe scene: %s" % error_string(error))


func _open_shop() -> void:
	_shop_overlay.visible = true
	_shop_status.text = ""
	_refresh_shop()


func _close_shop() -> void:
	_shop_overlay.visible = false


func _buy_supplies() -> void:
	var cash_before := GameManager.cash
	GameManager.buy_supplies()
	if GameManager.cash == cash_before:
		_shop_status.text = "Saldo tidak cukup untuk restock."
	else:
		_shop_status.text = "Persediaan berhasil ditambah."
	_refresh_shop()


func _open_cloud() -> void:
	_cloud_overlay.visible = true
	_cloud_form_scroll.visible = _cloud_form_visible
	_cloud_profiles_scroll.visible = not _cloud_form_visible
	_cloud_status.text = "Menghubungkan ke backend..."
	_clear_children(_cloud_list)
	var result: Dictionary = await GameManager.load_cloud_profiles()
	if not is_instance_valid(_cloud_overlay) or not _cloud_overlay.visible:
		return
	if not result.get("ok", false):
		_cloud_status.text = "Gagal memuat profil: %s" % result.get("error", "kesalahan jaringan")
		return
	var profiles: Array = result.get("profiles", [])
	_cloud_status.text = "Profil ditemukan: %d. Profil ini belum terikat ke akun Google/email." % profiles.size()
	if not str(result.get("business_error", "")).is_empty():
		_cloud_status.text += "\nData bisnis tidak termuat: %s" % result["business_error"]
	if profiles.is_empty():
		_cloud_list.add_child(_label("Belum ada profil Coffee Shop di cloud.", 12, TEXT_MUTED))
	for profile in profiles:
		if profile is Dictionary:
			_add_cloud_profile(profile)


func _add_cloud_profile(profile: Dictionary) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _panel_style(PANEL_ALT, Color(0.28, 0.39, 0.3), 9))
	_cloud_list.add_child(row)
	var row_content := HBoxContainer.new()
	row_content.add_theme_constant_override("separation", 12)
	row.add_child(row_content)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_content.add_child(details)
	details.add_child(_label(
		"%s  •  %s" % [profile.get("display_name", "Barista"), profile.get("business_name", "Coffee Shop")],
		13,
		TEXT_PRIMARY
	))
	details.add_child(_label(
		"%s  •  Level %s  •  %s" % [
			profile.get("player_code", "Cloud"),
			profile.get("level", 1),
			profile.get("district_zone", "taman_kota"),
		],
		10,
		TEXT_MUTED
	))
	var profile_id := int(profile.get("id", 0))
	row_content.add_child(_make_small_button("PILIH", _select_cloud_profile.bind(profile_id)))


func _select_cloud_profile(profile_id: int) -> void:
	_cloud_status.text = "Memuat profil..."
	var result: Dictionary = await GameManager.select_cloud_profile(profile_id)
	if result.get("ok", false):
		_cloud_overlay.visible = false
		_cloud_form_visible = false
		_refresh_profile()
	else:
		_cloud_status.text = "Gagal memilih profil: %s" % result.get("error", "kesalahan jaringan")


func _show_cloud_form() -> void:
	_cloud_form_visible = true
	_cloud_profiles_scroll.visible = false
	_cloud_form_scroll.visible = true
	_cloud_status.text = "Isi biodata dan data coffee shop untuk membuat profil cloud."


func _hide_cloud_form() -> void:
	_cloud_form_visible = false
	_cloud_form_scroll.visible = false
	_cloud_profiles_scroll.visible = true
	_cloud_status.text = ""


func _create_cloud_profile() -> void:
	var fields: Dictionary = {}
	for key in _cloud_form_fields:
		var input := _cloud_form_fields[key] as LineEdit
		fields[key] = input.text.strip_edges()
	fields["seating_capacity"] = int(str(fields["seating_capacity"]).to_int())
	fields["initial_cash"] = int(str(fields["initial_cash"]).to_int())
	_cloud_status.text = "Menyimpan biodata dan coffee shop..."
	var result: Dictionary = await GameManager.create_cloud_profile(fields)
	if result.get("ok", false):
		_cloud_status.text = "Profil cloud berhasil dibuat dan dipilih."
		_cloud_overlay.visible = false
		_cloud_form_visible = false
		_refresh_profile()
		return
	_cloud_status.text = str(result.get("error", "Profil cloud gagal dibuat."))
	if result.get("partial", false):
		_refresh_profile()


func _close_cloud() -> void:
	_cloud_overlay.visible = false
	_cloud_form_visible = false


func _exit_game() -> void:
	WorldManager.return_to_menu()


func _format_money(amount: int) -> String:
	var digits := str(amount)
	var formatted := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			formatted += "."
		formatted += digits[index]
	return formatted


func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		child.queue_free()
