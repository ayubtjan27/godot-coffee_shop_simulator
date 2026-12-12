extends RefCounted

const PANEL := Color(0.048, 0.092, 0.072, 0.94)
const SOLID := Color(0.072, 0.132, 0.104, 0.98)
const BORDER := Color(0.831, 0.686, 0.216, 0.88)
const GOLD := Color(0.831, 0.686, 0.216)
const PAPER := Color(0.961, 0.961, 0.941)
const MUTED := Color(0.76, 0.83, 0.78)
const EMERALD := Color(0.157, 0.447, 0.310)

const ICONS := {
	"phone": "res://interface/icons/phone.svg",
	"settings": "res://interface/icons/settings.svg",
	"jump": "res://interface/icons/jump.svg",
	"crouch": "res://interface/icons/crouch.svg",
	"prone": "res://interface/icons/prone.svg",
	"action": "res://interface/icons/action.svg",
	"put": "res://interface/icons/put.svg",
	"throw": "res://interface/icons/throw.svg",
	"inventory": "res://interface/icons/inventory.svg",
	"camera": "res://interface/icons/camera.svg",
	"cloud": "res://interface/icons/cloud.svg",
}


static func style(color: Color, edge: Color = BORDER, radius: int = 12, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box


static func label(caption: String, font_size: int, color: Color = PAPER) -> Label:
	var title := Label.new()
	title.text = caption
	title.add_theme_font_size_override("font_size", font_size)
	title.add_theme_color_override("font_color", color)
	return title


static func button(caption: String, activate: Callable, icon: String = "", primary: bool = false) -> Button:
	var control := Button.new()
	var base: Color = EMERALD if primary else SOLID
	control.text = caption
	control.custom_minimum_size = Vector2(56, 48)
	control.add_theme_font_size_override("font_size", 17)
	control.add_theme_constant_override("h_separation", 8)
	control.add_theme_color_override("font_color", PAPER)
	control.add_theme_color_override("font_disabled_color", MUTED)
	control.add_theme_stylebox_override("normal", style(base))
	control.add_theme_stylebox_override("hover", style(base.lightened(0.10), GOLD, 12, 2))
	control.add_theme_stylebox_override("pressed", style(base.lightened(0.18), GOLD, 12, 2))
	control.add_theme_stylebox_override("disabled", style(base.darkened(0.25), Color(0.42, 0.45, 0.36, 0.55)))
	if not icon.is_empty():
		control.icon = load(ICONS[icon]) as Texture2D
		control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if caption.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		control.add_theme_constant_override("icon_max_width", 24)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var background: StyleBox = control.get_theme_stylebox(state)
		background.content_margin_left = 10
		background.content_margin_right = 10
	if activate.is_valid():
		control.pressed.connect(activate)
	return control


static func safe_insets(viewport: Viewport) -> Vector4:
	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	var logical_size: Vector2 = viewport.get_visible_rect().size
	if OS.get_name() != "Android" or window_size.x <= 0 or window_size.y <= 0:
		return Vector4.ZERO
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var scale: Vector2 = logical_size / window_size
	return Vector4(maxf(0.0, safe.position.x * scale.x), maxf(0.0, safe.position.y * scale.y),
		maxf(0.0, (window_size.x - safe.end.x) * scale.x), maxf(0.0, (window_size.y - safe.end.y) * scale.y))


static func top_row(parent: Control) -> HBoxContainer:
	var header := PanelContainer.new()
	header.name = "TopNavBar"
	header.anchor_left = 0.008
	header.anchor_top = 0.010
	header.anchor_right = 0.992
	header.anchor_bottom = 0.116
	header.add_theme_stylebox_override("panel", style(PANEL, BORDER, 16))
	parent.add_child(header)
	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 12)
	margins.add_theme_constant_override("margin_right", 12)
	margins.add_theme_constant_override("margin_top", 4)
	margins.add_theme_constant_override("margin_bottom", 4)
	header.add_child(margins)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margins.add_child(row)
	return row


static func bottom_dock(parent: Control) -> HBoxContainer:
	var dock := HBoxContainer.new()
	dock.name = "BottomRightMenuDock"
	dock.anchor_left = 0.575
	dock.anchor_top = 0.865
	dock.anchor_right = 0.990
	dock.anchor_bottom = 0.988
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.add_theme_constant_override("separation", 6)
	parent.add_child(dock)
	return dock


static func phone_button(activate: Callable) -> Button:
	var control: Button = button("", activate, "phone")
	control.name = "SamsungPhoneButton"
	control.tooltip_text = "Smartphone"
	control.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	control.add_theme_constant_override("icon_max_width", 43)
	control.custom_minimum_size = Vector2(56, 64)
	return control


static func position_phone(control: Button, joystick_left: float = 52.0, diameter: float = 204.0) -> void:
	var center: float = joystick_left + diameter * 0.42
	control.offset_left = roundf(center - 30.0)
	control.offset_right = control.offset_left + 60.0
	control.offset_top = -92
	control.offset_bottom = -24
