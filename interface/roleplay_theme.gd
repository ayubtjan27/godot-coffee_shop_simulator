extends RefCounted

const INK := Color("#101719")
const PANEL := Color("121c20ee")
const EDGE := Color("b9b7a954")
const PAPER := Color("#f1ead8")
const MUTED := Color("#c2c9c4")
const GOLD := Color("#dbbb85")
const MINT := Color("#b9d0c6")


static func panel(fill: Color = PANEL, edge: Color = EDGE, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


static func display_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Roboto Condensed", "DejaVu Sans"])
	font.font_weight = 700
	return font


static func label(text: String, size: int, color: Color = PAPER, display: bool = false) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	if display:
		item.add_theme_font_override("font", display_font())
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


static func button(title: String, action: Callable, primary: bool = false) -> Button:
	var item := Button.new()
	item.text = title
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.custom_minimum_size = Vector2(0, 58)
	item.add_theme_font_size_override("font_size", 23)
	item.add_theme_font_override("font", display_font())
	item.add_theme_stylebox_override("normal", panel(GOLD, GOLD, 5) if primary else panel(Color("19262bdf"), EDGE, 5))
	item.add_theme_stylebox_override("hover", panel(Color("#f2d6a7"), Color("#f2d6a7"), 5) if primary else panel(Color("#2d3c41"), MINT, 5))
	item.add_theme_stylebox_override("pressed", panel(Color("#a78757"), GOLD, 5) if primary else panel(Color("#3c4c50"), MINT, 5))
	var focus: StyleBoxFlat = panel(Color.TRANSPARENT, PAPER, 5)
	focus.set_border_width_all(2)
	item.add_theme_stylebox_override("focus", focus)
	item.add_theme_color_override("font_color", INK if primary else PAPER)
	item.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	item.add_theme_color_override("font_pressed_color", INK if primary else PAPER)
	item.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	item.pressed.connect(action)
	return item


static func readout() -> String:
	var line: String = "Pemain Lv. %d" % PlayerState.player_level
	if not PlayerState.is_legacy_verification_mode():
		if PlayerState.story_phase == PlayerState.PHASE_PROLOGUE:
			line = "Ayub Tjan (Prolog H-%d/%d)   ·   Lv. %d" % [PlayerState.prologue_day_count, PlayerState.PROLOGUE_TOTAL_DAYS, PlayerState.player_level]
		else:
			line = "%s   ·   Lv. %d" % [PlayerState.active_protagonist_name(), PlayerState.player_level]
	if PlayerState.is_bartender_contract_signed:
		line += "   /   Bartender Lv. %d" % PlayerState.bartender_level
	return line

