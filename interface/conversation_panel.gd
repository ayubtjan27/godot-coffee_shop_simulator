extends CanvasLayer

const NAV := preload("res://interface/gameplay_nav.gd")
const PORTRAITS := "res://avatar/assets/portraits/"
const PANEL := Color("#131f24f5")
const EDGE := Color("#7a9591")
const ACCENT := Color("#e7c78a")
const FORMS: Array[String] = ["AA", "EE", "OH", "UU", "FF"]
const PAGE_LENGTH := 165

var _root: Control
var _speech: PanelContainer
var _choice_card: PanelContainer
var _detail_card: PanelContainer
var _speaker: Label
var _dialogue: Label
var _page_count: Label
var _prompt: Label
var _error_label: Label
var _options_box: VBoxContainer
var _detail_title: Label
var _detail_body: Label
var _portrait: SubViewportContainer
var _portrait_world: SubViewport
var _performer: Node3D
var _portrait_name: String
var _faces: Array[MeshInstance3D] = []
var _page: int = 0
var _pages := PackedStringArray()
var _options: Array[Dictionary] = []
var _character: int = 0
var _next_letter: float = 0.0
var _motion_time: float = 0.0
var _form: String = ""
var _viseme_values: Dictionary = {}


func _ready() -> void:
	layer = 9
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_speech()
	_build_choices()
	_build_details()
	_build_portrait()
	close()


func present(speaker: String, body: String, prompt: String, answers: Array[Dictionary], portrait_name: String = "") -> void:
	_detail_card.hide()
	_pages = pages_for(body)
	_page = 0
	_options = answers.duplicate()
	_speaker.text = speaker
	_prompt.text = prompt
	_error_label.hide()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_speech.show()
	_choice_card.show()
	_show_portrait(portrait_name)
	_show_page()
	set_process(true)


func offer_details(heading: String, title: String, summary: String) -> void:
	close()
	_prompt.text = heading
	_choice_card.show()
	_set_options([
		{"text": "Detail", "action": _show_details.bind(title, summary), "primary": true},
		{"text": "Tutup", "action": close},
	])


func show_error(message: String) -> void:
	_error_label.text = message
	_error_label.show()


func is_conversation_open() -> bool:
	return _speech.visible


func close() -> void:
	_speech.hide()
	_choice_card.hide()
	_detail_card.hide()
	_portrait.hide()
	_error_label.hide()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


static func pages_for(body: String) -> PackedStringArray:
	var result := PackedStringArray()
	var pending: String = body.strip_edges()
	while pending.length() > PAGE_LENGTH:
		var split: int = -1
		for idx: int in range(PAGE_LENGTH - 1, 70, -1):
			if pending[idx] in [".", "?", "!"] and pending[idx + 1] == " ":
				split = idx + 1
				break
		if split < 0:
			split = pending.rfind(" ", PAGE_LENGTH)
		if split < 1:
			split = PAGE_LENGTH
		result.append(pending.substr(0, split).strip_edges())
		pending = pending.substr(split).strip_edges()
	result.append(pending)
	return result


func _show_page() -> void:
	_dialogue.text = _pages[_page]
	_dialogue.visible_characters = 0
	_character = 0
	_next_letter = .05
	_form = ""
	_page_count.text = "%d / %d" % [_page + 1, _pages.size()] if _pages.size() > 1 else ""
	if _page < _pages.size() - 1:
		_set_options([{"text": "Lanjut", "action": _advance, "primary": true}])
	else:
		_set_options(_options)


func _advance() -> void:
	_page += 1
	_show_page()


func _process(delta: float) -> void:
	_next_letter -= delta
	while _next_letter <= 0.0 and _character < _dialogue.text.length():
		var marker: String = _dialogue.text[_character].to_lower()
		_form = _phoneme(marker)
		_dialogue.visible_characters = _character + 1
		_character += 1
		_next_letter += .19 if marker in [".", "?", "!"] else (.087 if marker in [",", " "] else .050)
	if _character >= _dialogue.text.length() and _next_letter <= 0.0:
		_form = ""
	if _faces.is_empty():
		return
	_motion_time += delta
	_performer.rotation = Vector3(sin(_motion_time * 1.4) * .021, sin(_motion_time * 1.63) * .090, sin(_motion_time * .80) * .016)
	_performer.position.y = sin(_motion_time * 1.54) * .006
	for form: String in FORMS:
		var old: float = float(_viseme_values.get(form, 0.0))
		var value: float = lerpf(old, 1.0 if form == _form else 0.0, 1.0 - exp(-19.0 * delta))
		_viseme_values[form] = value
		for mesh: MeshInstance3D in _faces:
			var index: int = mesh.find_blend_shape_by_name(form)
			if index >= 0:
				mesh.set_blend_shape_value(index, value)


func _phoneme(letter: String) -> String:
	match letter:
		"a": return "AA"
		"i", "e", "y": return "EE"
		"o": return "OH"
		"u", "w": return "UU"
		"f", "v": return "FF"
	return ""


func _set_options(items: Array[Dictionary]) -> void:
	for child: Node in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	for option: Dictionary in items:
		var caption: String = str(option["text"])
		var action: Callable = option["action"]
		var button: Button = NAV.button(caption, action, "", bool(option.get("primary", false)))
		button.custom_minimum_size.y = 42
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = caption
		_options_box.add_child(button)


func _show_details(heading: String, body: String) -> void:
	_detail_title.text = heading
	_detail_body.text = body
	_detail_card.show()


func _show_portrait(portrait_name: String) -> void:
	if portrait_name.is_empty() or not ResourceLoader.exists(PORTRAITS + portrait_name + ".glb"):
		_portrait.hide()
		_faces.clear()
		return
	if _portrait_name != portrait_name or _faces.is_empty():
		if is_instance_valid(_performer):
			_portrait_world.remove_child(_performer)
			_performer.queue_free()
		var scene: PackedScene = load(PORTRAITS + portrait_name + ".glb")
		_performer = scene.instantiate() as Node3D
		_portrait_world.add_child(_performer)
		_faces.clear()
		for mesh: MeshInstance3D in _performer.find_children("*", "MeshInstance3D", true, false):
			if mesh.get_blend_shape_count() > 0:
				_faces.append(mesh)
		_viseme_values.clear()
		_motion_time = 0.0
		_portrait_name = portrait_name
	_portrait.show()


func _panel() -> PanelContainer:
	var card := PanelContainer.new()
	var surface: StyleBoxFlat = NAV.style(PANEL, EDGE, 12)
	for side: int in [SIDE_LEFT, SIDE_RIGHT]:
		surface.set_content_margin(side, 17)
	for side: int in [SIDE_TOP, SIDE_BOTTOM]:
		surface.set_content_margin(side, 13)
	card.add_theme_stylebox_override("panel", surface)
	_root.add_child(card)
	return card


func _build_speech() -> void:
	_speech = _panel()
	_speech.name = "DialogueStrip"
	_speech.anchor_right = 1.0
	_speech.anchor_top = .783
	_speech.anchor_bottom = .982
	var safe: Vector4 = NAV.safe_insets(get_viewport())
	_speech.offset_left = 29 + safe.x
	_speech.offset_right = -29 - safe.z
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_speech.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	_speaker = NAV.label("", 20, ACCENT)
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_speaker)
	_page_count = NAV.label("", 17, NAV.MUTED)
	bar.add_child(_page_count)
	_dialogue = NAV.label("", 28)
	_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_dialogue)


func _build_choices() -> void:
	_choice_card = _panel()
	_choice_card.name = "DialogueChoices"
	var safe: Vector4 = NAV.safe_insets(get_viewport())
	_choice_card.anchor_left = 1.0
	_choice_card.anchor_right = 1.0
	_choice_card.anchor_top = .13
	_choice_card.anchor_bottom = .13
	_choice_card.offset_left = -399 - safe.z
	_choice_card.offset_right = -27 - safe.z
	_options_box = VBoxContainer.new()
	_options_box.add_theme_constant_override("separation", 6)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_choice_card.add_child(column)
	_prompt = NAV.label("", 22, ACCENT)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt)
	column.add_child(_options_box)
	_error_label = NAV.label("", 17, ACCENT)
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_error_label)


func _build_details() -> void:
	_detail_card = _panel()
	_detail_card.name = "DialogueDetails"
	_detail_card.anchor_top = .38
	_detail_card.anchor_bottom = .38
	var safe: Vector4 = NAV.safe_insets(get_viewport())
	_detail_card.offset_left = 29 + safe.x
	_detail_card.offset_right = _detail_card.offset_left + 380.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_detail_card.add_child(column)
	_detail_title = NAV.label("", 23, ACCENT)
	_detail_body = NAV.label("", 18)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_detail_title)
	column.add_child(_detail_body)
	column.add_child(NAV.button("Tutup detail", _detail_card.hide))


func _build_portrait() -> void:
	_portrait = SubViewportContainer.new()
	_portrait.name = "SpeakerPortrait"
	_portrait.anchor_top = .451
	_portrait.anchor_bottom = .783
	_portrait.offset_left = 37 + NAV.safe_insets(get_viewport()).x
	_portrait.offset_right = _portrait.offset_left + 302
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.stretch = true
	_root.add_child(_portrait)
	_portrait_world = SubViewport.new()
	_portrait_world.own_world_3d = true
	_portrait_world.transparent_bg = true
	_portrait_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_portrait.add_child(_portrait_world)
	var world_light := WorldEnvironment.new()
	world_light.environment = Environment.new()
	world_light.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_light.environment.ambient_light_color = Color("#e5d8cc")
	world_light.environment.ambient_light_energy = .65
	_portrait_world.add_child(world_light)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-23, 21, 0)
	key_light.light_energy = .83
	_portrait_world.add_child(key_light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .91
	camera.position = Vector3(.19, 1.35, 2.75)
	_portrait_world.add_child(camera)
	camera.look_at(Vector3(0, 1.33, 0), Vector3.UP)
	camera.current = true
