extends Node3D
class_name SpecialNpcDirector

const CUSTOMER_SCENE := preload("res://modules/coffee_shop/scenes/characters/customer.tscn")
const SPECIAL_LOADER := preload("res://avatar/special_avatar_loader.gd")
const STYLE := preload("res://interface/roleplay_theme.gd")

# Taman Melati bench (city-local: Bench seat slat at x=28.05, z=22.95)
const PARK_SARA_CITY_POS := Vector3(28.05, 0.06, 22.82)
const PARK_SARA_YAW := PI
const PARK_BALTO_CITY_POS := Vector3(29.18, 0.06, 22.62)
const PARK_BALTO_YAW := PI - 0.36

# Neighborhood home / kosan promenade positions for Dr. Rio & Mom Illa when not buying coffee
const COMPLEX_RIO_CITY_POS := Vector3(-94.2, 0.06, -158.6)
const COMPLEX_ILLA_CITY_POS := Vector3(-97.8, 0.06, -158.6)

# Cafe outdoor approach waypoints in Cafe global coordinates (cafe is at global origin 0,0,0)
const CAFE_APPROACH_GLOBAL: Array[Vector3] = [
	Vector3(12.82, 0.05, 23.0),
	Vector3(12.82, 0.05, 18.0),
	Vector3(4.5, 0.05, 18.0),
	Vector3(0.0, 0.05, 12.85),
	Vector3(0.0, 0.05, 6.10),
	Vector3(0.0, 0.04, 5.45),
]

var cafe: Node3D
var park_sara_node: Node3D
var park_balto_node: Node3D
var complex_rio_node: Node3D
var complex_illa_node: Node3D
var active_cafe_visitors: Dictionary = {}
var active_balto_companion: Node3D
var daily_coffee_schedule: Dictionary = {}

var _park_sara_anim: AnimationPlayer
var _park_balto_anim: AnimationPlayer
var _companion_balto_anim: AnimationPlayer
var _scheduled_day: int = -1
var _dispatched_today: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "SpecialNpcDirector"
	_rng.randomize()
	_spawn_park_sara_and_balto()
	_spawn_complex_parents()
	_roll_daily_coffee_schedule(PlayerState.world_day)
	PlayerState.minute_advanced.connect(_on_minute_advanced)
	_refresh_presence()


func _process(delta: float) -> void:
	_update_balto_coffee_companion(delta)


func is_park_morning_or_afternoon(minute_of_day: int = -1) -> bool:
	var m: int = PlayerState.world_minute if minute_of_day < 0 else (minute_of_day % 1440)
	# Pagi: 05:30 (330) - 10:59 (659) | Sore: 15:30 (930) - 18:29 (1109)
	# Siang (11:00 - 15:29) & Malam (18:30 - 05:29) -> TIDAK spawn di taman!
	var is_morning: bool = m >= 330 and m < 660
	var is_afternoon: bool = m >= 930 and m < 1110
	return is_morning or is_afternoon


func refresh_for_current_time() -> void:
	if PlayerState.world_day != _scheduled_day:
		_roll_daily_coffee_schedule(PlayerState.world_day)
	_refresh_presence()


func trigger_coffee_visit(slug: String) -> Node3D:
	if slug not in ["dr_rio", "mom_illa", "sara_gabriella"]:
		return null
	if active_cafe_visitors.has(slug) and is_instance_valid(active_cafe_visitors[slug]):
		return active_cafe_visitors[slug]
	if not is_instance_valid(cafe):
		return null

	var display_names := {
		"dr_rio": "Dr. Rio",
		"mom_illa": "Mom Illa",
		"sara_gabriella": "Sara Gabriella",
	}
	var guest := CUSTOMER_SCENE.instantiate() as CharacterBody3D
	guest.name = "SpecialCustomer_" + slug
	guest.customer_name = str(display_names[slug])
	guest.position = CAFE_APPROACH_GLOBAL[0]
	guest.configure(GameManager.seat_position, GameManager.exit_position, GameManager.pickup_position, cafe.environment_builder)
	cafe.add_child(guest)

	# Replace generic customer visual with realistic MPFB2 + Rigify Special Avatar!
	var vis_root := guest.get_node_or_null("CharacterVisual") as Node3D
	if is_instance_valid(vis_root):
		for child: Node in list_removable_visuals(vis_root):
			vis_root.remove_child(child)
			child.queue_free()
		var new_anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(vis_root, slug)
		if is_instance_valid(new_anim):
			guest._animation_player = new_anim

	_attach_nameplate(guest, str(display_names[slug]), 1.92)
	active_cafe_visitors[slug] = guest
	guest.tree_exiting.connect(func() -> void:
		active_cafe_visitors.erase(slug)
		if slug == "sara_gabriella" and is_instance_valid(active_balto_companion):
			active_balto_companion.queue_free()
			active_balto_companion = null
		call_deferred("_refresh_presence")
	, CONNECT_ONE_SHOT)

	# Special rule: Balto ALWAYS accompanies Sara Gabriella when buying coffee!
	if slug == "sara_gabriella":
		_spawn_balto_coffee_companion(guest)

	_refresh_presence()
	_run_coffee_arrival(slug, guest)
	return guest


func nearest_interactable_special_npc(player_city_pos: Vector3) -> Dictionary:
	var best_dist: float = 2.55
	var found: Dictionary = {}

	var candidates: Array[Dictionary] = []
	if is_instance_valid(park_sara_node) and park_sara_node.visible:
		candidates.append({"slug": "sara_gabriella", "name": "Sara Gabriella", "pos": park_sara_node.position, "context": "park"})
	if is_instance_valid(park_balto_node) and park_balto_node.visible:
		candidates.append({"slug": "balto", "name": "Balto", "pos": park_balto_node.position, "context": "park"})
	if is_instance_valid(complex_rio_node) and complex_rio_node.visible:
		candidates.append({"slug": "dr_rio", "name": "Dr. Rio", "pos": complex_rio_node.position, "context": "complex"})
	if is_instance_valid(complex_illa_node) and complex_illa_node.visible:
		candidates.append({"slug": "mom_illa", "name": "Mom Illa", "pos": complex_illa_node.position, "context": "complex"})

	for slug: String in active_cafe_visitors:
		var visitor := active_cafe_visitors[slug] as Node3D
		if is_instance_valid(visitor):
			var city_p: Vector3 = visitor.global_position + WorldManager.CAFE_SITE
			var label_n: String = "Sara Gabriella" if slug == "sara_gabriella" else ("Dr. Rio" if slug == "dr_rio" else "Mom Illa")
			candidates.append({"slug": slug, "name": label_n, "pos": city_p, "context": "cafe"})
	if is_instance_valid(active_balto_companion):
		candidates.append({"slug": "balto", "name": "Balto", "pos": active_balto_companion.global_position + WorldManager.CAFE_SITE, "context": "cafe"})

	for item: Dictionary in candidates:
		var d: float = player_city_pos.distance_to(item["pos"])
		if d < best_dist:
			best_dist = d
			found = item
	return found


func build_prologue_dialogue(slug: String, context: String) -> Dictionary:
	var protagonist: String = PlayerState.active_protagonist_name()
	var day_num: int = PlayerState.prologue_day_count
	match slug:
		"sara_gabriella":
			if context == "park":
				return {
					"speaker": "Sara Gabriella  ·  Kedutaan Brazil untuk ASEAN",
					"body": "Pagi/sore begini paling nyaman duduk di taman sambil minum kopi hangat ditemani Balto. Hai %s! Tidak terasa kamu sudah hari ke-%d tinggal di kosan Griya Galaxy ya. Bagaimana kabarmu hari ini?" % [protagonist, day_num],
					"prompt": "Berbincang dengan Sara?",
				}
			return {
				"speaker": "Sara Gabriella  ·  Pelanggan Coffee Shop",
				"body": "Aku dan Balto mampir sebentar beli kopi sebelum lanjut agenda Kedutaan Brazil untuk ASEAN. Aroma espresso di kedai ini selalu bikin semangat!",
				"prompt": "Sapa Sara & Balto?",
			}
		"balto":
			return {
				"speaker": "Balto  ·  Sahabat Setia",
				"body": "Guk! Guk! (Balto menggoyangkan ekornya dengan ceria sambil menatap %s, kalung kuningan bertuliskan BALTO berkilau hangat di lehernya.)" % protagonist,
				"prompt": "Elus kepala Balto?",
			}
		"dr_rio":
			return {
				"speaker": "Dr. Rio  ·  Dokter Senior (Ayah Sara)",
				"body": "Halo %s, senang bertemu lagi di hari ke-%d. Jaga pola tidur di kosan ya, jangan lupa istirahat yang cukup dan mampir ngopi sesekali supaya pikiran tetap segar." % [protagonist, day_num],
				"prompt": "Sapa Dr. Rio?",
			}
		"mom_illa":
			return {
				"speaker": "Mom Illa  ·  Pelayan Gereja & Ibu Rumah Tangga",
				"body": "Syalom, halo %s! Tadi Mom habis merapikan jadwal usher dan dekorasi bunga gereja. Betah-betah ya tinggal di komplek kita, anggap saja keluarga sendiri." % protagonist,
				"prompt": "Sapa Mom Illa?",
			}
	return {"speaker": "Warga", "body": "Halo!", "prompt": "Lanjut"}


static func list_removable_visuals(vis_root: Node3D) -> Array[Node]:
	var out: Array[Node] = []
	for child: Node in vis_root.get_children():
		if str(child.name) in ["CustomerHeldCup", "GreetingWaveArm"]:
			continue
		out.append(child)
	return out


func _spawn_park_sara_and_balto() -> void:
	# Sara Gabriella sitting on park bench holding a warm coffee cup!
	park_sara_node = Node3D.new()
	park_sara_node.name = "ParkSaraGabriella"
	park_sara_node.position = PARK_SARA_CITY_POS
	park_sara_node.rotation.y = PARK_SARA_YAW
	add_child(park_sara_node)
	_park_sara_anim = SPECIAL_LOADER.build_special_human(park_sara_node, "sara_gabriella")
	if is_instance_valid(_park_sara_anim):
		SPECIAL_LOADER.play_human_action(_park_sara_anim, "DrinkCoffee_Sit", true)
	_attach_park_coffee_cup(park_sara_node)
	_attach_nameplate(park_sara_node, "Sara Gabriella", 1.55)

	# Balto always beside Sara in the park (morning & afternoon only!)
	park_balto_node = Node3D.new()
	park_balto_node.name = "ParkBalto"
	park_balto_node.position = PARK_BALTO_CITY_POS
	park_balto_node.rotation.y = PARK_BALTO_YAW
	add_child(park_balto_node)
	_park_balto_anim = SPECIAL_LOADER.build_balto(park_balto_node)
	if is_instance_valid(_park_balto_anim):
		SPECIAL_LOADER.play_balto_action(_park_balto_anim, "Sit", true)
	_attach_nameplate(park_balto_node, "Balto", 0.72)


func _attach_park_coffee_cup(holder: Node3D) -> void:
	var cup := MeshInstance3D.new()
	cup.name = "SaraParkCoffeeCup"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.044
	cyl.bottom_radius = 0.034
	cyl.height = 0.115
	cup.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.92, 0.86)
	mat.roughness = 0.28
	cup.material_override = mat
	cup.position = Vector3(-0.18, 0.88, 0.34)
	holder.add_child(cup)


func _spawn_complex_parents() -> void:
	complex_rio_node = Node3D.new()
	complex_rio_node.name = "ComplexDrRio"
	complex_rio_node.position = COMPLEX_RIO_CITY_POS
	complex_rio_node.rotation.y = 0.25
	add_child(complex_rio_node)
	var rio_anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(complex_rio_node, "dr_rio")
	if is_instance_valid(rio_anim):
		SPECIAL_LOADER.play_human_action(rio_anim, "Idle", true)
	_attach_nameplate(complex_rio_node, "Dr. Rio", 1.94)

	complex_illa_node = Node3D.new()
	complex_illa_node.name = "ComplexMomIlla"
	complex_illa_node.position = COMPLEX_ILLA_CITY_POS
	complex_illa_node.rotation.y = -0.25
	add_child(complex_illa_node)
	var illa_anim: AnimationPlayer = SPECIAL_LOADER.build_special_human(complex_illa_node, "mom_illa")
	if is_instance_valid(illa_anim):
		SPECIAL_LOADER.play_human_action(illa_anim, "Idle", true)
	_attach_nameplate(complex_illa_node, "Mom Illa", 1.82)


func _spawn_balto_coffee_companion(sara_guest: CharacterBody3D) -> void:
	if is_instance_valid(active_balto_companion):
		active_balto_companion.queue_free()
	active_balto_companion = Node3D.new()
	active_balto_companion.name = "CafeCompanionBalto"
	cafe.add_child(active_balto_companion)
	active_balto_companion.global_position = sara_guest.global_position + Vector3(0.72, 0.0, -0.45)
	_companion_balto_anim = SPECIAL_LOADER.build_balto(active_balto_companion)
	_attach_nameplate(active_balto_companion, "Balto", 0.72)


func _update_balto_coffee_companion(delta: float) -> void:
	if not is_instance_valid(active_balto_companion):
		return
	var sara := active_cafe_visitors.get("sara_gabriella") as Node3D
	if not is_instance_valid(sara):
		active_balto_companion.queue_free()
		active_balto_companion = null
		return
	var right_dir: Vector3 = sara.global_basis.x.normalized()
	var back_dir: Vector3 = -sara.global_basis.z.normalized()
	var target_pos: Vector3 = sara.global_position + right_dir * 0.66 + back_dir * 0.42
	target_pos.y = sara.global_position.y
	var dist: float = active_balto_companion.global_position.distance_to(target_pos)
	if dist > 0.08:
		var move_dir: Vector3 = (target_pos - active_balto_companion.global_position)
		active_balto_companion.global_position = active_balto_companion.global_position.move_toward(target_pos, delta * (3.6 if dist > 1.8 else 2.25))
		if Vector2(move_dir.x, move_dir.z).length() > 0.02:
			var desired_yaw: float = atan2(move_dir.x, move_dir.z)
			active_balto_companion.rotation.y = lerp_angle(active_balto_companion.rotation.y, desired_yaw, 1.0 - exp(-10.0 * delta))
		SPECIAL_LOADER.play_balto_action(_companion_balto_anim, "Follow", true)
	else:
		active_balto_companion.rotation.y = lerp_angle(active_balto_companion.rotation.y, sara.rotation.y, 1.0 - exp(-6.0 * delta))
		SPECIAL_LOADER.play_balto_action(_companion_balto_anim, "Sit", true)


func _run_coffee_arrival(slug: String, guest: CharacterBody3D) -> void:
	guest.set_physics_process(false)
	guest._set_walking(true)
	for pt: Vector3 in CAFE_APPROACH_GLOBAL:
		if not is_instance_valid(guest):
			return
		var delta_vec: Vector3 = pt - guest.global_position
		var dur: float = maxf(0.06, delta_vec.length() / 2.15)
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(guest, "global_position", pt, dur)
		tw.tween_property(guest, "rotation:y", guest.rotation.y + angle_difference(guest.rotation.y, atan2(delta_vec.x, delta_vec.z)), minf(0.4, dur))
		await tw.finished
	if not is_instance_valid(guest):
		return
	if GameManager.shop_is_open:
		guest.set_physics_process(true)
		GameManager.register_customer(guest)
	else:
		# Shop closed: linger briefly outside cafe entrance enjoying takeaway / greeting, then depart cleanly
		guest._set_walking(false)
		await get_tree().create_timer(12.0, false).timeout
		if not is_instance_valid(guest):
			return
		guest._set_walking(true)
		var exit_pts: Array[Vector3] = CAFE_APPROACH_GLOBAL.duplicate()
		exit_pts.reverse()
		for pt: Vector3 in exit_pts:
			if not is_instance_valid(guest):
				return
			var delta_vec: Vector3 = pt - guest.global_position
			var dur: float = maxf(0.06, delta_vec.length() / 2.15)
			var tw2: Tween = create_tween()
			tw2.set_parallel(true)
			tw2.tween_property(guest, "global_position", pt, dur)
			tw2.tween_property(guest, "rotation:y", guest.rotation.y + angle_difference(guest.rotation.y, atan2(delta_vec.x, delta_vec.z)), minf(0.4, dur))
			await tw2.finished
		if is_instance_valid(guest):
			guest.queue_free()


func _roll_daily_coffee_schedule(day_index: int) -> void:
	_scheduled_day = day_index
	_dispatched_today.clear()
	var seeded := RandomNumberGenerator.new()
	seeded.seed = int(day_index * 7919 + 202612)
	# Random coffee purchase times across daytime/evening hours for each special character
	daily_coffee_schedule = {
		"dr_rio": seeded.randi_range(465, 840),         # ~07:45 - 14:00
		"mom_illa": seeded.randi_range(540, 990),       # ~09:00 - 16:30
		"sara_gabriella": seeded.randi_range(675, 915), # ~11:15 - 15:15 (midday coffee break, plus random afternoon visits!)
	}


func _on_minute_advanced(minute_now: int) -> void:
	if PlayerState.world_day != _scheduled_day:
		_roll_daily_coffee_schedule(PlayerState.world_day)
	for slug: String in daily_coffee_schedule:
		var target_min: int = int(daily_coffee_schedule[slug])
		if not bool(_dispatched_today.get(slug, false)) and minute_now >= target_min and minute_now <= target_min + 25:
			if GameManager.shop_is_open or minute_now == target_min:
				_dispatched_today[slug] = true
				trigger_coffee_visit(slug)
	_refresh_presence()


func _refresh_presence() -> void:
	var park_window: bool = is_park_morning_or_afternoon()
	var sara_buying_coffee: bool = active_cafe_visitors.has("sara_gabriella") and is_instance_valid(active_cafe_visitors["sara_gabriella"])
	var show_in_park: bool = park_window and not sara_buying_coffee

	if is_instance_valid(park_sara_node):
		park_sara_node.visible = show_in_park
		if show_in_park and is_instance_valid(_park_sara_anim):
			SPECIAL_LOADER.play_human_action(_park_sara_anim, "DrinkCoffee_Sit", true)
	if is_instance_valid(park_balto_node):
		park_balto_node.visible = show_in_park
		if show_in_park and is_instance_valid(_park_balto_anim):
			SPECIAL_LOADER.play_balto_action(_park_balto_anim, "Sit", true)

	var rio_at_cafe: bool = active_cafe_visitors.has("dr_rio") and is_instance_valid(active_cafe_visitors["dr_rio"])
	var illa_at_cafe: bool = active_cafe_visitors.has("mom_illa") and is_instance_valid(active_cafe_visitors["mom_illa"])
	var daytime_complex: bool = PlayerState.world_minute >= 360 and PlayerState.world_minute < 1230
	if is_instance_valid(complex_rio_node):
		complex_rio_node.visible = daytime_complex and not rio_at_cafe
	if is_instance_valid(complex_illa_node):
		complex_illa_node.visible = daytime_complex and not illa_at_cafe


func _attach_nameplate(target: Node3D, title: String, height_y: float) -> void:
	var tag := Label3D.new()
	tag.name = "SpecialNameplate"
	tag.text = title
	tag.position = Vector3(0.0, height_y, 0.0)
	tag.font = STYLE.display_font()
	tag.font_size = 24
	tag.outline_size = 6
	tag.pixel_size = 0.0042
	tag.modulate = STYLE.GOLD
	tag.outline_modulate = Color("#10181a")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end = 22.0
	target.add_child(tag)
