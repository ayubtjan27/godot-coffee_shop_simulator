extends "res://modules/coffee_shop/scripts/barista.gd"

signal actions_changed
signal item_feedback(message: String)

const EQUIPMENT := preload("res://avatar/equipment_data.gd")
const SPECIAL_LOADER := preload("res://avatar/special_avatar_loader.gd")
const JUMP_CLIP := "HumanArmature|Man_Jump"
const CLIP_PREFIX := "HumanArmature|Man_Rpg"
const BACKPACK := "res://avatar/assets/backpack.glb"
const STANCE_HEIGHT := {"stand": 1.75, "crouch": 1.30, "prone": 1.60}
const STANCE_SPEED := {"stand": 1.0, "crouch": 0.54, "prone": 0.30}
const CAMERA_OFFSET := {"stand": 0.0, "crouch": -0.30, "prone": -1.10}
const RELEASE_TIME := {"Drop": 0.75, "Put": 0.62, "Throw": 0.57, "Use": 0.49}

var stance: String = "stand"
var _rpg_enabled: bool = false
var unified_district: bool = false
var _uniform_active: bool = false
var _motion: String = ""
var _motion_time: float = 0.0
var _motion_length: float = 0.0
var _motion_item: String = ""
var _motion_released: bool = false
var _leaping: bool = false
var _landing: float = 0.0
var _rig: Skeleton3D
var _right_hand: int = -1
var _middle_hand: int = -1
var _torso: int = -1
var _head: int = -1
var _rig_torso_rest: Transform3D
var _apron_rest: Transform3D
var _grip: Node3D
var _pack: Node3D
var _prop: Node3D
var _flashlight: SpotLight3D
var _light_on: bool = false
var _shown_item: String = ""
var _loose_items: Dictionary = {}
var _near_item: String = ""
var _visual_signature: String = ""


func _ready() -> void:
	super._ready()
	_collision_shape.shape = _collision_shape.shape.duplicate()
	_rpg_enabled = WorldManager.active_zone in [PlayerState.HUB_ZONE, PlayerState.CITY_ZONE, PlayerState.CAFE_ZONE]
	_visual_signature = _compute_visual_signature()
	if not _rpg_enabled:
		return
	_bind_equipment()
	PlayerState.changed.connect(_on_player_state_changed)
	call_deferred("_sync_ground")


func _compute_visual_signature() -> String:
	return "%s|%s|%s" % [str(_uniform_active), PlayerState.story_phase, JSON.stringify(PlayerState.custom_avatar)]


func _on_player_state_changed() -> void:
	_sync_ground()
	var next_sig: String = _compute_visual_signature()
	if next_sig != _visual_signature:
		_visual_signature = next_sig
		refresh_appearance()


func refresh_appearance() -> void:
	var clip: String = _animation_player.current_animation if is_instance_valid(_animation_player) else ""
	var phase: float = _animation_player.current_animation_position if not clip.is_empty() else 0.0
	for child: Node in _visual_root.get_children():
		if child == _held_cup:
			continue
		_visual_root.remove_child(child)
		child.queue_free()
	_grip = null
	_pack = null
	_animation_player = AVATAR_APPEARANCE.build(_visual_root, _uniform_active)
	if is_instance_valid(_animation_player) and not clip.is_empty() and _animation_player.has_animation(clip):
		_animation_player.play(clip)
		_animation_player.seek(phase, true)
	_cache_arm_bones()
	_sync_avatar_visibility_for_camera()
	if _rpg_enabled:
		_bind_equipment()


func set_work_uniform(uniform: bool) -> void:
	if _uniform_active == uniform and is_instance_valid(_animation_player):
		return
	_uniform_active = uniform
	if unified_district or city_mode or WorldManager.active_zone == PlayerState.CAFE_ZONE:
		_visual_signature = _compute_visual_signature()
		refresh_appearance()
		return
	else:
		super.set_work_uniform(uniform)
	if _rpg_enabled:
		_bind_equipment()


func set_controls_blocked(value: bool) -> void:
	_block_manual_movement = value
	if value:
		set_move_input(Vector2.ZERO)
		set_sprint_input(false)


func force_stand_for_escort() -> void:
	if is_sitting():
		stand_up()
	stance = "stand"
	var shape: CapsuleShape3D = _collision_shape.shape
	shape.height = 1.75
	_collision_shape.rotation.x = 0.0
	_collision_shape.position.y = 0.875
	_stance_camera_offset = 0.0
	velocity = Vector3.ZERO
	actions_changed.emit()


func cycle_stance(next: String) -> void:
	if not _can_perform() or next not in STANCE_HEIGHT:
		return
	var requested: String = "stand" if stance == next else next
	var shape: CapsuleShape3D = _collision_shape.shape
	var tilt: float = PI / 2.0 if requested == "prone" else 0.0
	var new_height: float = STANCE_HEIGHT[requested]
	if not _has_clearance(new_height, tilt, shape):
		item_feedback.emit("Ruang gerak terlalu sempit.")
		return
	stance = requested
	actions_changed.emit()


func jump() -> void:
	if not _can_perform() or stance != "stand" or not is_on_floor():
		return
	_pending_jump = true
	_leaping = true
	_landing = 0.0


func nearest_item_name() -> String:
	var item: Dictionary = PlayerState.equipment["drops"].get(_near_item, {})
	return str(EQUIPMENT.NAMES.get(item.get("type"), ""))


func pickup() -> void:
	if not _can_perform() or _near_item.is_empty():
		return
	var next: Dictionary = PlayerState.equipment.duplicate(true)
	var item: Dictionary = next["drops"].get(_near_item, {})
	if item.is_empty():
		return
	if not str(next["held"]).is_empty():
		_store_held(next)
	next["held"] = item["type"]
	next["drops"].erase(_near_item)
	_commit_equipment(next)


func store_held() -> void:
	if not _can_perform() or held_item().is_empty():
		return
	var next: Dictionary = PlayerState.equipment.duplicate(true)
	_store_held(next)
	_commit_equipment(next)


func held_item() -> String:
	return str(PlayerState.equipment["held"])


func use_from_inventory(kind: String) -> void:
	if not _can_perform() or stance != "stand" or not EQUIPMENT.can_use(kind):
		return
	var next: Dictionary = PlayerState.equipment.duplicate(true)
	if not _remove_inventory_item(next["inventory"], kind):
		return
	_store_held(next)
	next["held"] = kind
	if _commit_equipment(next):
		perform("Use")


func drop_from_inventory(kind: String) -> void:
	if not _can_perform() or stance != "stand" or not PlayerState.equipment["inventory"].has(kind):
		return
	if PlayerState.equipment["drops"].size() >= EQUIPMENT.MAX_DROPS:
		item_feedback.emit("Area penyimpanan barang jatuh penuh.")
		return
	if _ground_position().is_empty():
		item_feedback.emit("Butuh lantai kosong di depan.")
		return
	_begin_motion("Drop", kind)


func perform(action: String) -> void:
	var kind: String = held_item()
	if kind.is_empty() or not _can_perform() or stance != "stand":
		return
	if action == "Use":
		if kind == "flashlight":
			_light_on = not _light_on
			_sync_held()
			item_feedback.emit("Senter menyala." if _light_on else "Senter padam.")
		elif kind == "water_bottle":
			_begin_motion("Use", kind)
		return
	if action not in ["Put", "Throw"] or PlayerState.equipment["drops"].size() >= EQUIPMENT.MAX_DROPS:
		return
	if _ground_position().is_empty() and action == "Put":
		item_feedback.emit("Butuh lantai kosong di depan.")
		return
	_begin_motion(action, kind)


func _physics_process(delta: float) -> void:
	if not _rpg_enabled:
		super._physics_process(delta)
		return
	_update_stance(delta)
	_stance_speed = 0.0 if not _motion.is_empty() else STANCE_SPEED[stance]
	super._physics_process(delta)
	_update_motion(delta)
	_sync_held()
	_update_attachments()
	_select_nearby_item()


func _set_walking(walking: bool) -> void:
	if not _rpg_enabled or _doing_cafe_gesture():
		super._set_walking(walking)
		return
	_is_walking = walking


func _unhandled_input(event: InputEvent) -> void:
	if _block_manual_movement:
		return
	super._unhandled_input(event)
	if not _rpg_enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_SPACE:
			jump()
		KEY_CTRL:
			cycle_stance("crouch")
		KEY_Z:
			cycle_stance("prone")
		KEY_G:
			perform("Put")
		KEY_T:
			perform("Throw")
		KEY_F:
			perform("Use")


func _can_perform() -> bool:
	if not _rpg_enabled or WorldManager.changing_zone or _block_manual_movement or not _motion.is_empty():
		return false
	return not _is_sitting and not _leaping and not _doing_cafe_gesture()


func _doing_cafe_gesture() -> bool:
	return not city_mode and (_action_anim_timer > 0.0 or is_holding_cup())


func _begin_motion(action: String, kind: String) -> void:
	var animation_name: String = CLIP_PREFIX + action
	if not _animation_player.has_animation(animation_name):
		return
	_motion = action
	_motion_time = 0.0
	_motion_length = _animation_player.get_animation(animation_name).length
	_motion_item = kind
	_motion_released = false
	_auto_move_active = false
	_animation_player.speed_scale = 1.0
	_animation_player.play(animation_name, 0.16)


func _update_motion(delta: float) -> void:
	if not _motion.is_empty():
		_motion_time += delta
		if not _motion_released and _motion_time >= _motion_length * float(RELEASE_TIME[_motion]):
			_motion_released = true
			if _motion == "Use":
				item_feedback.emit("Minum air.")
			else:
				_release_item()
		if _motion_time < _motion_length:
			return
		_motion = ""
		_motion_item = ""
	if _leaping:
		if not is_on_floor():
			_play_rpg(JUMP_CLIP, false, 0.10)
			_animation_player.speed_scale = 1.0
			return
		_leaping = false
		_landing = 0.18
	if _landing > 0.0:
		_landing -= delta
		return
	if _is_sitting or _doing_cafe_gesture():
		return
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var moving: bool = speed > 0.12
	var base: String = stance.capitalize() if stance != "stand" else "Hold"
	if stance != "stand" or not held_item().is_empty():
		var clip: String = CLIP_PREFIX + base + ("Walk" if moving else "Idle")
		_play_rpg(clip, true, 0.20)
	else:
		var action: String = "Idle"
		if moving:
			action = "Run" if speed > walk_speed + 0.55 and _animation_player.has_animation("HumanArmature|Man_Run") else "Walk"
		_active_tpp_pose = action
		_play_rpg("HumanArmature|Man_" + action, true, 0.18)
		if moving and city_mode and not _uniform_active:
			var stride_speed: float = run_speed if action == "Run" else walk_speed / 1.12
			_animation_player.speed_scale = clampf(speed / stride_speed, .20, 1.3)


func _play_rpg(clip: String, looped: bool, blend: float) -> void:
	if not _animation_player.has_animation(clip):
		return
	if _animation_player.assigned_animation != clip:
		var animation: Animation = _animation_player.get_animation(clip)
		animation.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
		_animation_player.play(clip, blend)


func _update_stance(delta: float) -> void:
	var shape: CapsuleShape3D = _collision_shape.shape
	var target_height: float = STANCE_HEIGHT[stance]
	var target_tilt: float = PI / 2.0 if stance == "prone" else 0.0
	var height: float = move_toward(shape.height, target_height, delta * 4.0)
	var tilt: float = move_toward(_collision_shape.rotation.x, target_tilt, delta * 4.8)
	if is_equal_approx(tilt, _collision_shape.rotation.x) and is_equal_approx(height, shape.height):
		pass
	elif _has_clearance(height, tilt, shape):
		shape.height = height
		_collision_shape.rotation.x = tilt
		_collision_shape.position.y = _capsule_midpoint(height, tilt, shape.radius)
	var offset: float = CAMERA_OFFSET[stance]
	_stance_camera_offset = lerpf(_stance_camera_offset, offset, 1.0 - exp(-12.0 * delta))


func _has_clearance(height: float, tilt: float, original: CapsuleShape3D) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = maxf(0.01, original.radius - 0.035)
	shape.height = maxf(2.0 * shape.radius, height - 0.065)
	var volume := PhysicsShapeQueryParameters3D.new()
	volume.shape = shape
	volume.transform = global_transform * Transform3D(Basis(Vector3.RIGHT, tilt),
		Vector3(0, _capsule_midpoint(height, tilt, original.radius) + 0.025, 0))
	volume.collision_mask = collision_mask
	volume.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(volume, 1).is_empty()


func _capsule_midpoint(height: float, tilt: float, radius: float) -> float:
	return radius + maxf(0.0, height * 0.5 - radius) * cos(tilt)


func _sync_avatar_visibility_for_camera() -> void:
	super._sync_avatar_visibility_for_camera()
	if not _rpg_enabled or _camera_view_mode != "first_person_hands":
		return
	var body: Node3D = _visual_root.get_node_or_null("HumanModel") as Node3D
	if not is_instance_valid(body):
		return
	var show_work_hands: bool = not city_mode and stance == "stand" and _motion.is_empty() and held_item().is_empty() and not _leaping
	body.visible = not show_work_hands
	if is_instance_valid(_fpp_hands_root):
		_fpp_hands_root.visible = show_work_hands


func _update_camera() -> void:
	super._update_camera()
	if not _rpg_enabled or _camera_view_mode != "first_person_hands" or not is_instance_valid(_rig):
		return
	if not city_mode and is_instance_valid(_fpp_hands_root) and _fpp_hands_root.visible:
		return
	# Keep the camera just ahead of the face and retain the shared orbit/pitch.
	var head_position: Vector3 = (_rig.global_transform * _rig.get_bone_global_pose(_head)).origin
	var forward: Vector3 = Vector3(0, 0, 1).rotated(Vector3.UP, _camera_yaw)
	var target: Vector3 = head_position + forward * 0.14 + Vector3.UP * (0.06 if stance == "prone" else 0.10)
	_camera.global_position = _camera.global_position.lerp(target, 0.73)
	_camera.global_position += forward * 0.04


func _bind_equipment() -> void:
	if is_instance_valid(_grip):
		_grip.queue_free()
	if is_instance_valid(_pack):
		_pack.queue_free()
	_rig = _visual_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if not is_instance_valid(_rig):
		return
	_right_hand = SPECIAL_LOADER.find_standard_bone(_rig, "right_hand")
	_middle_hand = SPECIAL_LOADER.find_standard_bone(_rig, "middle_hand_r")
	_torso = SPECIAL_LOADER.find_standard_bone(_rig, "torso")
	_head = SPECIAL_LOADER.find_standard_bone(_rig, "head")
	if mini(mini(_right_hand, _middle_hand), mini(_torso, _head)) < 0:
		_rig = null
		return
	var pack_scene: PackedScene = load(BACKPACK) as PackedScene
	_pack = pack_scene.instantiate()
	_visual_root.add_child(_pack)
	_grip = Node3D.new()
	_grip.name = "RightHandGrip"
	_visual_root.add_child(_grip)
	_rig_torso_rest = _rig.get_bone_global_rest(_torso)
	var apron: Node3D = _visual_root.get_node_or_null("GreenApron") as Node3D
	if is_instance_valid(apron):
		_apron_rest = apron.transform
	_prop = null
	_shown_item = ""


func _update_attachments() -> void:
	if not is_instance_valid(_rig):
		return
	var torso: Transform3D = _rig.get_bone_global_pose(_torso)
	var torso_delta: Transform3D = torso * _rig_torso_rest.affine_inverse()
	var legacy_scale: bool = _rig_torso_rest.origin.y > 2.2
	var pack_mount := Transform3D(Basis.IDENTITY, Vector3(0, 3.35, -0.24) if legacy_scale else (_rig_torso_rest.origin + Vector3(0.0, 0.05, -0.17)))
	var world_pack: Transform3D = _rig.global_transform * torso_delta * pack_mount
	_pack.global_transform = Transform3D(world_pack.basis.orthonormalized(), world_pack.origin)
	_pack.visible = _camera_view_mode != "first_person_hands"
	var apron: Node3D = _visual_root.get_node_or_null("GreenApron") as Node3D
	if is_instance_valid(apron):
		var relative: Transform3D = _visual_root.global_transform.affine_inverse() * _rig.global_transform
		apron.transform = relative * torso_delta * relative.affine_inverse() * _apron_rest
	var wrist: Vector3 = (_rig.global_transform * _rig.get_bone_global_pose(_right_hand)).origin
	var palm: Vector3 = (_rig.global_transform * _rig.get_bone_global_pose(_middle_hand)).origin
	var hand_direction: Vector3 = (palm - wrist).normalized()
	var side: Vector3 = global_basis.x
	var forward: Vector3 = side.cross(hand_direction).normalized()
	var upright: Vector3 = forward.cross(side).normalized()
	_grip.global_transform = Transform3D(Basis(side, upright, forward).orthonormalized(),
		wrist.lerp(palm, 0.96) - side * 0.021 + forward * 0.034)


func _sync_held() -> void:
	if not is_instance_valid(_grip):
		return
	var model: String = held_item()
	if _motion == "Drop" and _motion_time >= _motion_length * 0.40:
		model = "" if _motion_released else _motion_item
	if _doing_cafe_gesture():
		model = ""
	if _shown_item != model:
		if is_instance_valid(_prop):
			_prop.queue_free()
		_prop = null
		_flashlight = null
		_shown_item = model
		if not model.is_empty():
			_prop = EQUIPMENT.instantiate_item(model)
			_grip.add_child(_prop)
			if model == "flashlight":
				_prop.rotation.x = PI / 2.0
				_flashlight = SpotLight3D.new()
				_flashlight.light_color = Color("#e5efcb")
				_flashlight.light_energy = 1.7
				_flashlight.spot_range = 8.0
				_flashlight.spot_angle = 22.0
				_flashlight.position.y = 0.09
				_flashlight.rotation.x = PI / 2.0
				_prop.add_child(_flashlight)
	if is_instance_valid(_flashlight):
		_flashlight.visible = _light_on


func _store_held(next: Dictionary) -> void:
	var kind: String = str(next["held"])
	if not kind.is_empty():
		next["inventory"][kind] = int(next["inventory"].get(kind, 0)) + 1
		next["held"] = ""


func _remove_inventory_item(items: Dictionary, kind: String) -> bool:
	if not items.has(kind):
		return false
	var remaining: int = int(items[kind]) - 1
	if remaining > 0:
		items[kind] = remaining
	else:
		items.erase(kind)
	return true


func _commit_equipment(next: Dictionary) -> bool:
	if PlayerState.set_equipment(next) == OK:
		actions_changed.emit()
		return true
	item_feedback.emit("Inventaris penuh atau penyimpanan belum tersedia.")
	return false


func _drop_zone() -> String:
	if unified_district and WorldManager.active_zone == PlayerState.CAFE_ZONE:
		return PlayerState.CAFE_ZONE
	if city_mode or unified_district:
		return PlayerState.HUB_ZONE if absf(position.x) < 6.0 and absf(position.z) < 5.0 else PlayerState.CITY_ZONE
	return PlayerState.CAFE_ZONE


func _sync_ground() -> void:
	var drops: Dictionary = PlayerState.equipment["drops"]
	for key: Variant in _loose_items.keys():
		if not drops.has(key):
			(_loose_items[key] as RigidBody3D).queue_free()
			_loose_items.erase(key)
	for key: String in drops:
		var item: Dictionary = drops[key]
		var nearby_zone: bool = item["zone"] == PlayerState.CAFE_ZONE if not city_mode else item["zone"] != PlayerState.CAFE_ZONE
		if (nearby_zone or unified_district) and not _loose_items.has(key):
			_spawn_ground(key, item)


func _spawn_ground(key: String, item: Dictionary) -> void:
	var body := RigidBody3D.new()
	body.name = "WorldEquipment"
	body.collision_layer = 0
	body.collision_mask = 28
	body.mass = 0.25
	body.freeze = true
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.09, 0.17, 0.09)
	hitbox.shape = shape
	body.add_child(hitbox)
	body.add_child(EQUIPMENT.instantiate_item(item["type"]))
	get_parent().add_child(body)
	var coords: Array = item["position"]
	body.global_position = Vector3(coords[0], coords[1], coords[2])
	if unified_district and item["zone"] != PlayerState.CAFE_ZONE:
		body.global_position -= WorldManager.CAFE_SITE
	_loose_items[key] = body


func _select_nearby_item() -> void:
	var chosen: String = ""
	var best: float = 1.5
	for key: String in _loose_items:
		var body: RigidBody3D = _loose_items[key]
		var distance: float = global_position.distance_to(body.global_position)
		if distance < best and (body.global_position - global_position).dot(global_basis.z) > -0.24:
			var from: Vector3 = global_position + Vector3.UP * 0.8
			var to: Vector3 = body.global_position
			if get_world_3d().direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(from, to, 28, [get_rid()])).is_empty():
				chosen = key
				best = distance
	if chosen != _near_item:
		_near_item = chosen
		actions_changed.emit()


func _ground_position() -> Dictionary:
	var forward: Vector3 = global_basis.z.normalized()
	var from: Vector3 = global_position + Vector3.UP * 0.8
	var ahead: Vector3 = from + forward * 0.95
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ahead, 28, [get_rid()])).is_empty():
		return {}
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, ahead - Vector3.UP * 1.45, 28, [get_rid()]))


func _release_item() -> void:
	var ground: Dictionary = _ground_position()
	if ground.is_empty() and _motion != "Throw":
		item_feedback.emit("Butuh lantai kosong di depan.")
		return
	var next: Dictionary = PlayerState.equipment.duplicate(true)
	if _motion == "Drop":
		if not _remove_inventory_item(next["inventory"], _motion_item):
			return
	else:
		next["held"] = ""
	var at: Vector3 = Vector3(ground.get("position", global_position)) + Vector3.UP * 0.12
	var key: String = Crypto.new().generate_random_bytes(12).hex_encode()
	var zone: String = _drop_zone()
	var saved_at: Vector3 = at + WorldManager.CAFE_SITE if unified_district and zone != PlayerState.CAFE_ZONE else at
	next["drops"][key] = {"type": _motion_item, "zone": zone, "position": [saved_at.x, saved_at.y, saved_at.z]}
	if not _commit_equipment(next) or _motion == "Put":
		return
	var body: RigidBody3D = _loose_items[key]
	var forward: Vector3 = global_basis.z.normalized()
	var hand_position: Vector3 = _grip.global_position
	var front_clearance: float = maxf(0.0, 0.32 - (hand_position - global_position).dot(forward))
	body.global_position = hand_position + forward * front_clearance
	body.freeze = false
	var strength: float = 5.0 if _motion == "Throw" else 0.82
	body.linear_velocity = forward * strength + Vector3.UP * (1.75 if _motion == "Throw" else 0.05)
	body.angular_velocity = global_basis.x * (5.0 if _motion == "Throw" else 1.5)
	body.sleeping_state_changed.connect(_settle_drop.bind(key, body))


func _settle_drop(key: String, body: RigidBody3D) -> void:
	if not body.sleeping or not is_instance_valid(body) or not PlayerState.equipment["drops"].has(key):
		return
	if body.global_position.y < -0.40:
		return
	var at: Vector3 = body.global_position
	var next: Dictionary = PlayerState.equipment.duplicate(true)
	if unified_district and next["drops"][key]["zone"] != PlayerState.CAFE_ZONE:
		at += WorldManager.CAFE_SITE
	next["drops"][key]["position"] = [at.x, at.y, at.z]
	var error: Error = PlayerState.set_equipment(next)
	if error != OK:
		item_feedback.emit("Posisi jatuh belum tersimpan.")
