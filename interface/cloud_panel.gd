extends ConfirmationDialog

const NAV := preload("res://interface/gameplay_nav.gd")

var _username: LineEdit
var _link_code: LineEdit
var _account: Label
var _status: Label
var _sync: Label
var _connect: Button
var _backup: Button
var _restore: Button
var _pair: Button
var _confirmation: ConfirmationDialog


func _ready() -> void:
	title = "Cloud Roleplay"
	ok_button_text = "Tutup"
	get_cancel_button().hide()
	var palette := Theme.new()
	palette.set_stylebox("panel", "AcceptDialog", NAV.style(NAV.SOLID, NAV.BORDER, 12))
	palette.set_stylebox("embedded_border", "Window", NAV.style(NAV.SOLID, NAV.BORDER, 12))
	palette.set_stylebox("embedded_unfocused_border", "Window", NAV.style(NAV.SOLID, NAV.BORDER, 12))
	theme = palette
	get_ok_button().custom_minimum_size = Vector2(110, 42)
	min_size = Vector2i(620, 390)
	var margin := MarginContainer.new()
	for side: String in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 9)
	margin.add_child(body)
	_account = NAV.label("", 24, NAV.GOLD)
	_sync = NAV.label("", 17, NAV.MUTED)
	body.add_child(_account)
	body.add_child(_sync)
	_username = LineEdit.new()
	_username.placeholder_text = "Username"
	_username.max_length = 24
	_username.custom_minimum_size.y = 44
	_username.add_theme_stylebox_override("normal", _field_style())
	body.add_child(_username)
	_link_code = LineEdit.new()
	_link_code.placeholder_text = "Kode tautan untuk pindah perangkat"
	_link_code.secret = true
	_link_code.max_length = 48
	_link_code.custom_minimum_size.y = 44
	_link_code.add_theme_stylebox_override("normal", _field_style())
	body.add_child(_link_code)
	_connect = NAV.button("Daftar / Masuk", _connect_account, "cloud", true)
	body.add_child(_connect)
	_username.text_submitted.connect(func(_text: String) -> void: _connect_account())
	_link_code.text_submitted.connect(func(_text: String) -> void: _connect_account())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	_backup = NAV.button("Backup", RoleplayCloud.backup_account, "cloud")
	_restore = NAV.button("Restore", _confirm_restore, "put")
	_pair = NAV.button("Kode tautan", RoleplayCloud.create_link_code)
	for action: Button in [_backup, _restore, _pair]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(action)
	_status = NAV.label("", 17, NAV.PAPER)
	_status.custom_minimum_size.y = 64
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_status)
	RoleplayCloud.account_changed.connect(_refresh)
	RoleplayCloud.restore_confirmation_needed.connect(_confirm_restore)
	RoleplayCloud.link_code_ready.connect(_show_code)
	close_requested.connect(queue_free)
	confirmed.connect(queue_free)
	_refresh()


func _field_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = NAV.style(NAV.PANEL, NAV.BORDER, 8)
	box.content_margin_left = 10
	box.content_margin_right = 10
	return box


func _refresh() -> void:
	var linked: bool = not RoleplayCloud.username.is_empty()
	var moving_account: bool = RoleplayCloud.has_pending_account()
	var busy: bool = RoleplayCloud.operation_busy
	_account.text = "Terhubung  •  @%s" % RoleplayCloud.username if linked else "Akun Roleplay"
	_sync.text = "Sinkron terakhir  •  %s" % RoleplayCloud.last_sync_display()
	_status.text = RoleplayCloud.account_message
	_username.visible = not linked
	if linked and _username.text != RoleplayCloud.username:
		_username.text = RoleplayCloud.username
	_link_code.visible = not linked
	_connect.visible = not linked
	_connect.disabled = busy
	_backup.disabled = not linked or busy
	_restore.disabled = not (linked or moving_account) or busy
	_pair.disabled = not linked or busy


func _connect_account() -> void:
	RoleplayCloud.link_account(_username.text, _link_code.text)


func _confirm_restore() -> void:
	if is_instance_valid(_confirmation):
		return
	_confirmation = ConfirmationDialog.new()
	_confirmation.title = "Pulihkan progres"
	_confirmation.dialog_text = "Restore akan menimpa progres lokal dengan salinan Cloud. Simpan progres lokal terlebih dahulu jika masih diperlukan."
	_confirmation.ok_button_text = "Pulihkan"
	_confirmation.get_cancel_button().text = "Batal"
	_confirmation.confirmed.connect(RoleplayCloud.restore_account)
	_confirmation.confirmed.connect(_confirmation.queue_free)
	_confirmation.canceled.connect(_confirmation.queue_free)
	add_child(_confirmation)
	_confirmation.popup_centered(Vector2i(520, 160))


func _show_code(code: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Kode tautan sekali pakai"
	dialog.dialog_text = "Masukkan kode ini di perangkat baru dalam 10 menit."
	var value := LineEdit.new()
	value.text = code
	value.editable = false
	dialog.add_child(value)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(510, 170))
	value.grab_focus()
	value.select_all()
