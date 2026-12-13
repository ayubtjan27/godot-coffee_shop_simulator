extends CanvasLayer

const NAV := preload("res://interface/gameplay_nav.gd")
const DATA_PATH := "res://world/geo/galaxy_roads.json"
const KALIMALANG_PATH := "res://world/geo/kalimalang_route.json"
const CAFE_POINT := Vector2(28, -28.5)
const PLACES := [
	{"name": "Coffee Shop", "point": CAFE_POINT, "color": Color("#f6ce6c")},
	{"name": "Central Hall", "point": Vector2.ZERO, "color": Color("#e5eef1")},
	{"name": "Taman Melati", "point": Vector2(31.6, 23.5), "color": Color("#93caac")},
	{"name": "Kosan & Komplek", "point": Vector2(-96.0, -198.0), "color": Color("#e8a87c")},
]

class MapPlot extends Control:
	signal point_selected(point: Vector2)
	const FONT_COLOR := Color("#e3eaeb")
	const ROAD_COLORS := {"bridge": Color("#adbdc9"), "arterial": Color("#81939d"),
		"avenue": Color("#dfe4df"), "collector": Color("#aebdbd"),
		"local": Color("#75878a"), "alley": Color("#626e72")}
	const ROAD_SCALES := {"bridge": 1.62, "arterial": 1.58, "avenue": 1.45,
		"collector": 1.16, "local": .76, "alley": .53}
	const ROAD_LABELS := ["Jalan Taman Galaksi Raya", "Jalan Jakasampurna", "Cikunir Raya",
		"Jalan Galaxie II", "Jalan Arjuna", "Jalan Sedap Malam", "Jalan Matahari Raya", "Jalan Kalimalang"]

	var roads: Array[Dictionary] = []
	var places: Array = []
	var bounds: Rect2
	var focus: Vector2
	var player: Vector2
	var heading: float
	var waypoint := Vector2.INF
	var guidance := PackedVector2Array()
	var wide: bool
	var zoom: float = 1.0
	var _press_position: Vector2
	var _dragging: bool
	var _down: bool
	var _touch_index: int = -1

	func _scale() -> float:
		if not wide:
			return maxf(.8, size.x / 121.0)
		return minf(size.x / (bounds.size.x + 32), size.y / (bounds.size.y + 32)) * zoom

	func project(point: Vector2) -> Vector2:
		return (point - focus) * _scale() + size * .5

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1b242a"))
		var scale_now: float = _scale()
		var visible_world := Rect2(focus - size / (2.0 * scale_now), size / scale_now)
		var grid: float = 100.0 if wide else 20.0
		var world_x: float = floorf(visible_world.position.x / grid) * grid
		var world_z: float = floorf(visible_world.position.y / grid) * grid
		for n: int in range(ceili(visible_world.size.x / grid) + 2):
			var at: float = project(Vector2(world_x + n * grid, 0)).x
			draw_line(Vector2(at, 0), Vector2(at, size.y), Color("#2b373d"))
		for n: int in range(ceili(visible_world.size.y / grid) + 2):
			var at: float = project(Vector2(0, world_z + n * grid)).y
			draw_line(Vector2(0, at), Vector2(size.x, at), Color("#2b373d"))
		var garden := Rect2(project(Vector2(24, 16)), Vector2(15.3, 17.2) * scale_now)
		draw_rect(garden, Color("#35524a"))
		var seen_labels: Dictionary = {}
		var names: Array[Dictionary] = []
		for road: Dictionary in roads:
			var box: Rect2 = road["bounds"]
			if not box.grow(.14).intersects(visible_world, true):
				continue
			var points := PackedVector2Array()
			for pt: Vector2 in road["points"]:
				points.append(project(pt))
			var kind: String = road["kind"]
			var width: float = float(ROAD_SCALES[kind]) * (2.25 if wide else 3.05)
			draw_polyline(points, Color("#20272c"), width + 1.4, true)
			draw_polyline(points, ROAD_COLORS[kind], width, true)
			var caption: String = road["name"]
			if wide and caption in ROAD_LABELS and not seen_labels.has(caption) and box.size.length() > 38.0:
				var mark: Vector2 = project(road["points"][road["points"].size() / 2])
				if Rect2(Vector2(18, 22), size - Vector2(135, 44)).has_point(mark):
					names.append({"point": mark, "caption": caption})
					seen_labels[caption] = true
		for footprint: Array in [
			[Rect2(-7,-31,14,36), Color("#49554f")], [Rect2(-24.4,-39.9,11.4,15.1), Color("#484744")],
			[Rect2(-7,-36.5,14,5.5), Color("#385c47")], [Rect2(-19,12.5,26,7), Color("#385c47")],
			[Rect2(-8.88,-48.7,21.01,12.18), Color("#3f4545")], [Rect2(7.02,-40.7,5.08,57.04), Color("#697179")],
			[Rect2(-12.53,-41.05,5.47,25.45), Color("#697179")], [Rect2(-13,-30.28,6.0,2.17), Color("#7f796c")],
		]:
			var site: Rect2 = footprint[0]
			var site_bounds := Rect2(site.position + CAFE_POINT, site.size)
			if site_bounds.intersects(visible_world):
				draw_rect(Rect2(project(site_bounds.position), site.size * scale_now), footprint[1])
		var font: Font = ThemeDB.fallback_font
		for caption: Dictionary in names:
			draw_string(font, caption["point"] + Vector2(4, -5), caption["caption"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#b8c5c9"))
		var limit := Rect2(Vector2(10, 12), size - Vector2(20, 24))
		for place: Dictionary in places:
			var point: Vector2 = project(place["point"])
			if not limit.has_point(point):
				continue
			var hue: Color = place["color"]
			draw_circle(point, 8.0 if wide else 6.2, Color("#303538"), true, -1, true)
			draw_circle(point, 5.1 if wide else 3.7, hue, true, -1, true)
			if wide:
				draw_string(font, point + Vector2(10, -4), place["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, hue)
		if waypoint.is_finite():
			var goal: Vector2 = project(waypoint)
			if guidance.is_empty():
				draw_dashed_line(project(player), goal, Color("#b5e2d5"), 1.75, 6.0, true, true)
			else:
				var line := PackedVector2Array()
				for pt: Vector2 in guidance:
					line.append(project(pt))
				draw_polyline(line, Color("#172d31"), 5.0, true)
				draw_polyline(line, Color("#79e3c2"), 2.6, true)
			draw_arc(goal, 7.0, 0.0, TAU, 28, Color("#a6ead6"), 2.0, true)
		var player_icon: Vector2 = project(player)
		var nose: Vector2 = Vector2(0, 1).rotated(-heading)
		var right: Vector2 = Vector2(-nose.y, nose.x)
		var triangle := PackedVector2Array([player_icon + nose * 10, player_icon - nose * 5 + right * 6,
			player_icon - nose * 2, player_icon - nose * 5 - right * 6])
		draw_colored_polygon(triangle, Color("#69dfc9"))
		draw_string(font, Vector2(14, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, FONT_COLOR)
		draw_line(Vector2(21, 26), Vector2(21, 30), FONT_COLOR, 1.0)
		var meters: int = 100 if wide and zoom < 1.8 else 25
		var bar: float = float(meters) * scale_now
		draw_line(Vector2(size.x - bar - 14, size.y - 12), size - Vector2(14, 12), FONT_COLOR, 1.4)
		draw_string(font, Vector2(size.x - bar - 14, size.y - 16), "%d m" % meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FONT_COLOR)
		if not wide:
			draw_string(font, Vector2(10, size.y - 13), "© OSM", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FONT_COLOR)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _touch_index < 0:
				_touch_index = event.index
				_begin_pointer(event.position)
			elif not event.pressed and event.index == _touch_index:
				_touch_index = -1
				_end_pointer(event.position, event.canceled)
			accept_event()
		elif event is InputEventScreenDrag and event.index == _touch_index:
			_pan(event.position, event.relative)
			accept_event()
		elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION and _touch_index < 0:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_begin_pointer(event.position)
				else:
					_end_pointer(event.position, false)
				accept_event()
			elif event is InputEventMouseMotion and _down:
				_pan(event.position, event.relative)
				accept_event()

	func _begin_pointer(point: Vector2) -> void:
		_press_position = point
		_down = true
		_dragging = false

	func _end_pointer(point: Vector2, canceled: bool) -> void:
		if _down and not _dragging and not canceled:
			_down = false
			point_selected.emit((point - size * .5) / _scale() + focus)
		_down = false

	func _pan(point: Vector2, relative: Vector2) -> void:
		if wide and (_dragging or point.distance_to(_press_position) > 7.0):
			_dragging = true
			focus = (focus - relative / _scale()).clamp(bounds.position, bounds.end)
			queue_redraw()


var avatar: CharacterBody3D
var can_open: Callable
var _mini: MapPlot
var _large: MapPlot
var _screen: Control
var _map_bounds := Rect2(-392, -430, 797, 819)
var _last_position := Vector2.INF
var _last_rotation: float = INF
var _redraw_timer: float = 0.0
var _places: Array = PLACES.duplicate()
var _kalimalang_route := PackedVector2Array()


func _ready() -> void:
	layer = 4
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var kalimalang: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KALIMALANG_PATH))
	for place: Dictionary in kalimalang.get("places", []):
		var point: Array = place["point"]
		_places.append({"name": place["name"], "point": Vector2(point[0], point[1]), "color": Color("#a8c8ca")})
	for point: Array in kalimalang.get("route", []):
		_kalimalang_route.append(Vector2(point[0], point[2]))
	var margin: Vector4 = NAV.safe_insets(get_viewport())
	var mini_panel := PanelContainer.new()
	mini_panel.name = "DistrictMinimap"
	mini_panel.anchor_top = .13
	mini_panel.anchor_bottom = .13
	mini_panel.offset_left = 27.0 + margin.x
	mini_panel.offset_right = mini_panel.offset_left + 267.0
	mini_panel.offset_bottom = 192.0
	mini_panel.add_theme_stylebox_override("panel", NAV.style(Color("#212c32"), Color("#6b7b7e"), 11))
	root.add_child(mini_panel)
	var column := VBoxContainer.new()
	mini_panel.add_child(column)
	var caption: Button = NAV.button("Peta Galaxy", _toggle)
	caption.custom_minimum_size.y = 32
	caption.tooltip_text = "Buka peta distrik"
	column.add_child(caption)

	var features: Array[Dictionary] = _read_roads(kalimalang)
	_mini = _plot(features, false)
	_mini.custom_minimum_size = Vector2(240, 150)
	_mini.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mini.point_selected.connect(func(_point: Vector2) -> void: _toggle())
	column.add_child(_mini)

	var overlay := ColorRect.new()
	overlay.color = Color("#11171ce6")
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	_screen = overlay
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 32)
	_screen.add_child(inset)
	var atlas := VBoxContainer.new()
	atlas.add_theme_constant_override("separation", 8)
	inset.add_child(atlas)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	atlas.add_child(toolbar)
	var heading_label: Label = NAV.label("Taman Galaxy  ·  Bekasi Selatan", 28)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(heading_label)
	toolbar.add_child(NAV.button("−", _zoom.bind(.80)))
	toolbar.add_child(NAV.button("+", _zoom.bind(1.25)))
	toolbar.add_child(NAV.button("Lokasi saya", _recenter))
	toolbar.add_child(NAV.button("Rute kosan", _show_kalimalang_route))
	toolbar.add_child(NAV.button("Hapus tanda", _clear_waypoint))
	toolbar.add_child(NAV.button("Tutup", _toggle, "", true))
	var maps := HBoxContainer.new()
	maps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	maps.add_theme_constant_override("separation", 12)
	atlas.add_child(maps)
	maps.add_child(_map_sidebar())
	_large = _plot(features, true)
	_large.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_large.focus = _map_bounds.get_center()
	_large.point_selected.connect(_set_waypoint)
	maps.add_child(_large)
	var credits := HBoxContainer.new()
	atlas.add_child(credits)
	var details: Label = NAV.label("Sentuh untuk menandai tujuan  ·  Geser untuk melihat area sekitar", 15, NAV.MUTED)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits.add_child(details)
	var osm: Button = NAV.button("© OpenStreetMap contributors", func() -> void: OS.shell_open("https://www.openstreetmap.org/copyright"))
	osm.custom_minimum_size.y = 30
	osm.add_theme_font_size_override("font_size", 14)
	credits.add_child(osm)
	_screen.hide()


func _map_sidebar() -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 215.0
	var background: StyleBoxFlat = NAV.style(Color("#202b31"), Color("#435157"), 10)
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		background.set_content_margin(side, 12)
	card.add_theme_stylebox_override("panel", background)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 8)
	card.add_child(contents)
	contents.add_child(NAV.label("Tujuan", 19))
	for place: Dictionary in _places:
		var button: Button = NAV.button(place["name"], _focus_place.bind(place["point"]))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color", place["color"])
		contents.add_child(button)
	var spare := Control.new()
	spare.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_child(spare)
	for kind: Array in [["Jalan raya", "avenue"], ["Jalan lokal", "local"], ["Jalan layang", "bridge"]]:
		var legend_row := HBoxContainer.new()
		legend_row.add_theme_constant_override("separation", 10)
		var line := ColorRect.new()
		line.custom_minimum_size = Vector2(24, 3)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.color = MapPlot.ROAD_COLORS[kind[1]]
		legend_row.add_child(line)
		legend_row.add_child(NAV.label(kind[0], 15, NAV.MUTED))
		contents.add_child(legend_row)
	return card


func _focus_place(point: Vector2) -> void:
	_large.focus = point
	_large.zoom = 1.9
	_set_waypoint(point)


func _process(delta: float) -> void:
	_redraw_timer += delta
	if _redraw_timer < .10 or not is_instance_valid(avatar):
		return
	_redraw_timer = 0.0
	var current := Vector2(avatar.position.x, avatar.position.z)
	if current.distance_to(_last_position) < .09 and absf(_last_rotation - avatar.rotation.y) < .035:
		return
	_last_position = current
	_last_rotation = avatar.rotation.y
	_mini.focus = current
	for plot: MapPlot in [_mini, _large]:
		plot.player = current
		plot.heading = _last_rotation
		plot.queue_redraw()


func is_open() -> bool:
	return _screen.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if event is InputEventKey and (event.physical_keycode == KEY_M or (is_open() and event.is_action_pressed("ui_cancel"))):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	if is_open():
		_screen.hide()
		layer = 4
		avatar.set_controls_blocked(false)
	elif not can_open.is_valid() or can_open.call():
		avatar.set_controls_blocked(true)
		layer = 11
		_screen.show()
		_large.queue_redraw()


func _plot(features: Array[Dictionary], expanded: bool) -> MapPlot:
	var plot := MapPlot.new()
	plot.clip_contents = true
	plot.roads = features
	plot.places = _places
	plot.bounds = _map_bounds
	plot.wide = expanded
	return plot


func _read_roads(kalimalang: Dictionary) -> Array[Dictionary]:
	var extract: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var result: Array[Dictionary] = []
	var features: Array = extract.get("roads", []) + kalimalang.get("roads", [])
	for item: Dictionary in features:
		var points := PackedVector2Array()
		for pair: Array in item["points"]:
			points.append(Vector2(pair[0], pair[1]))
		var bounds := Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			bounds = bounds.expand(point)
		result.append({"name": item["name"], "kind": item["kind"], "points": points, "bounds": bounds})
	return result


func _set_waypoint(point: Vector2) -> void:
	if not _map_bounds.has_point(point):
		return
	_mini.waypoint = point
	_large.waypoint = point
	_mini.guidance = PackedVector2Array()
	_large.guidance = PackedVector2Array()
	_mini.queue_redraw()
	_large.queue_redraw()


func _clear_waypoint() -> void:
	_mini.waypoint = Vector2.INF
	_large.waypoint = Vector2.INF
	_mini.guidance = PackedVector2Array()
	_large.guidance = PackedVector2Array()
	_mini.queue_redraw()
	_large.queue_redraw()


func _show_kalimalang_route() -> void:
	if _kalimalang_route.is_empty():
		return
	_set_waypoint(_kalimalang_route[-1])
	_mini.guidance = _kalimalang_route
	_large.guidance = _kalimalang_route
	_large.focus = Vector2(-14.0, -156.0)
	_large.zoom = 1.9


func _zoom(multiplier: float) -> void:
	_large.zoom = clampf(_large.zoom * multiplier, .74, 5.0)
	_large.queue_redraw()


func _recenter() -> void:
	_large.focus = _last_position.clamp(_map_bounds.position, _map_bounds.end)
	_large.queue_redraw()
