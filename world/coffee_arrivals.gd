extends Node3D

const CUSTOMER := preload("res://modules/coffee_shop/scenes/characters/customer.tscn")
const EXTERIOR := preload("res://modules/coffee_shop/scripts/exterior_complex.gd")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const ROADSIDE := preload("res://world/assets/coffee_roadside.glb")
const SCOOTER := preload("res://assets/vehicle/motorcycles/city_scooter/scooter.glb")
const RIDER := preload("res://assets/vehicle/motorcycles/city_scooter/rider.glb")
const APPROACHES: Array[Array] = [
	[Vector3(-16,.04,19.6), Vector3(-13.1,.04,16.8), Vector3(-13.1,.04,11.25), Vector3(-1.7,.04,11.25)],
	[Vector3(12.35,.04,25.0), Vector3(12.35,.04,12.65), Vector3(8.0,.04,12.65), Vector3(7.8,.04,6.1)],
	[Vector3(12.35,.04,-19.0), Vector3(12.35,.04,6.0), Vector3(7.8,.04,6.0)],
]
const APPROACH_SPEED := 2.1
const COLORS: Array[Color] = [Color("#77796c"), Color("#426071"), Color("#c2beb4"), Color("#6b3530"), Color("#353e46")]
const MOTOR_COLORS: Array[Color] = [Color("#b42e26"), Color("#b4bdb9"), Color("#203348"), Color("#2b3a34"), Color("#745573")]
const WALKWAYS: Array[Array] = [
	[Vector3(12.02,.05,-43.5), Vector3(12.01,.05,-3.8), Vector3(12.13,.05,13.6), Vector3(12.05,.05,25.5)],
	[Vector3(22.02,.05,-49.5), Vector3(22.06,.05,-4.00), Vector3(22.06,.05,14.9), Vector3(22.03,.05,26.1)],
	[Vector3(-24.6,.03,12.9), Vector3(-15.9,.03,11.9), Vector3(-2.1,.03,11.85), Vector3(8.23,.03,11.85), Vector3(12.61,.04,11.87)],
]

var cafe: Node3D
var accepting: bool = false
var _arriving: int = 0
var _rng := RandomNumberGenerator.new()
var _customer_timer: Timer
var _car_timer: Timer
var _motor_timer: Timer
var _pedestrian_timer: Timer
var _active_motorcycles: int = 0
var _pedestrians: int = 0
var _next_northbound: bool = false


func _ready() -> void:
	_rng.randomize()
	var roadside: Node3D = ROADSIDE.instantiate()
	roadside.name = "CoffeeRoadside"
	add_child(roadside)
	for body: StaticBody3D in roadside.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 4
		body.collision_mask = 0
	_customer_timer = _timer(_dispatch_customer)
	_car_timer = _timer(_dispatch_car)
	_motor_timer = _timer(_dispatch_motor)
	_pedestrian_timer = _timer(_dispatch_pedestrian)
	_car_timer.start(5.0)
	_dispatch_motor()
	_dispatch_pedestrian()


func set_accepting(value: bool) -> void:
	if accepting == value:
		return
	accepting = value
	if accepting:
		_customer_timer.start(0.9)
	else:
		_customer_timer.stop()


func _dispatch_customer() -> void:
	if not accepting:
		return
	var viral: bool = GameManager.reputation >= 90 and GameManager.cups_sold >= 12
	var inside: int = GameManager.queued_customers.size() + int(is_instance_valid(GameManager.active_customer))
	if inside + _arriving < (10 if viral else 6):
		_walk_in(_rng.randi_range(0, APPROACHES.size() - 1))
	_customer_timer.start(_rng.randf_range(3.1, 5.8) if viral else _rng.randf_range(8.5, 15.5))


func _walk_in(route_id: int) -> void:
	_arriving += 1
	var path := PackedVector3Array(APPROACHES[route_id])
	var guest: CharacterBody3D = CUSTOMER.instantiate() as CharacterBody3D
	guest.name = "DistrictArrival"
	guest.position = path[0]
	guest.configure(GameManager.seat_position, GameManager.exit_position, GameManager.pickup_position, cafe.environment_builder)
	cafe.add_child(guest)
	guest.set_weather_arrival_gear(cafe._weather_state)
	guest.set_physics_process(false)
	guest._set_walking(true)
	if route_id == 0:
		path.append(Vector3(-1.65,.04,6.0))
	path.append(Vector3(0,.04,6.0))
	path.append(Vector3(0,.04,5.45))
	await _walk_path(guest, path)
	_arriving -= 1
	if accepting and GameManager.shop_is_open:
		guest.name = "DistrictCustomer"
		guest.set_physics_process(true)
		GameManager.register_customer(guest)
	else:
		path.reverse()
		await _walk_path(guest, path)
		guest.queue_free()


func _walk_path(guest: CharacterBody3D, points: PackedVector3Array) -> void:
	for point: Vector3 in points:
		var direction: Vector3 = point - guest.global_position
		var duration: float = maxf(.05, direction.length() / APPROACH_SPEED)
		var movement: Tween = create_tween()
		movement.set_parallel(true)
		movement.tween_property(guest, "global_position", point, duration)
		movement.tween_property(guest, "rotation:y", guest.rotation.y + angle_difference(guest.rotation.y, atan2(direction.x, direction.z)), minf(.44, duration))
		await movement.finished


func _dispatch_car() -> void:
	var from_north: bool = _rng.randf() < .5
	var lane: float = 19.27 if from_north else 15.35
	var eastbound: bool = _rng.randf() < .5
	var toward_east: bool = eastbound == from_north
	var city_end := Vector3(54.0 if eastbound else -55.0, .034, 26.7 if toward_east else 30.5)
	var avenue_end := Vector3(lane, .034, -62.0)
	var corner := Vector3(lane, .025, city_end.z)
	var curve := Curve3D.new()
	var turn: float = 3.4 if eastbound else -3.4
	curve.add_point(avenue_end)
	curve.add_point(corner - Vector3(0, 0, 4.5), Vector3.ZERO, Vector3(0, 0, 2.5))
	curve.add_point(corner + Vector3(turn, 0, 0), Vector3(-turn * .68, 0, 0))
	curve.add_point(city_end)
	var route := Path3D.new()
	route.curve = curve
	add_child(route)
	var follower := PathFollow3D.new()
	follower.rotation_mode = PathFollow3D.ROTATION_Y
	follower.loop = false
	route.add_child(follower)
	var car: Node3D = EXTERIOR._build_low_poly_car("Mobil distrik", COLORS[_rng.randi_range(0, COLORS.size()-1)], _rng.randf() < .35)
	car.rotation.y = PI if from_north else 0.0
	follower.add_child(car)
	var length: float = curve.get_baked_length()
	follower.progress = 0.0 if from_north else length
	var speed: float = _rng.randf_range(5.8, 7.8)
	var drive: Tween = create_tween()
	drive.tween_property(follower, "progress", length if from_north else 0.0, length / speed)
	drive.tween_callback(route.queue_free)
	_car_timer.start(_rng.randf_range(12.5, 24.0))


func _dispatch_motor() -> void:
	var minute: int = PlayerState.world_minute
	var busy_road: bool = (minute >= 420 and minute < 555) or (minute >= 960 and minute < 1140)
	_motor_timer.start(_rng.randf_range(2.4, 4.6) if busy_road else _rng.randf_range(4.8, 8.2))
	if _active_motorcycles < 5:
		_next_northbound = not _next_northbound
		var to_negative: bool = _next_northbound
		var x: float = (14.15 if to_negative else 20.49) + _rng.randf_range(-.09, .09)
		var direction: Vector3 = Vector3(x, .04, -62.0)
		var north_curve: Array = [Vector3(-53,.043,26.05), Vector3(x-3.0,.043,26.05),
			Vector3(x,.043,23.1), direction]
		var south_curve: Array = [direction, Vector3(x,.043,24.18),
			Vector3(x+3.40,.043,27.65), Vector3(54,.043,27.65)]
		var route: PathFollow3D = _street_follower("StreetBike", north_curve if to_negative else south_curve, 2.0)
		var model: Node3D = SCOOTER.instantiate()
		var rider: Node3D = RIDER.instantiate()
		model.add_child(rider)
		model.rotation.y = PI
		route.add_child(model)
		_repaint_motor(model, MOTOR_COLORS[_rng.randi_range(0, MOTOR_COLORS.size() - 1)])
		var wheels: Array[Node3D] = []
		for wheel_name: String in ["WheelFront", "WheelRear"]:
			wheels.append(model.find_child(wheel_name, true, false) as Node3D)
		var length: float = (route.get_parent() as Path3D).curve.get_baked_length()
		var speed: float = _rng.randf_range(7.1, 10.0)
		_active_motorcycles += 1
		var ride := create_tween()
		ride.tween_method(func(distance: float) -> void:
			for wheel: Node3D in wheels:
				wheel.rotation.x = distance / .251
			route.progress = distance
		, 0.0, length, length / speed)
		await ride.finished
		route.get_parent().queue_free()
		_active_motorcycles -= 1


func _dispatch_pedestrian() -> void:
	_pedestrian_timer.start(_rng.randf_range(8.0, 14.0))
	if _pedestrians < 5:
		var points: Array = WALKWAYS[_rng.randi_range(0, WALKWAYS.size() - 1)].duplicate()
		if _rng.randf() < .5:
			points.reverse()
		var follower: PathFollow3D = _street_follower("SidewalkPedestrian", points)
		var visual := Node3D.new()
		visual.rotation.y = PI
		follower.add_child(visual)
		var animation: AnimationPlayer = CHARACTER.build(visual, false, _rng.randi())
		CHARACTER.set_walking(animation, true)
		var speed: float = _rng.randf_range(1.08, 1.48)
		if is_instance_valid(animation):
			animation.speed_scale = speed / 1.29
		var length: float = (follower.get_parent() as Path3D).curve.get_baked_length()
		_pedestrians += 1
		var walk := create_tween()
		walk.tween_property(follower, "progress", length, length / speed)
		await walk.finished
		follower.get_parent().queue_free()
		_pedestrians -= 1


func _street_follower(label: String, points: Array, corner_radius: float = .36) -> PathFollow3D:
	var route := Path3D.new()
	route.name = label
	var curve := Curve3D.new()
	curve.add_point(points.front())
	for index: int in range(1, points.size() - 1):
		var point: Vector3 = points[index]
		var before: Vector3 = (points[index - 1] as Vector3) - point
		var after: Vector3 = (points[index + 1] as Vector3) - point
		var radius: float = minf(corner_radius, minf(before.length(), after.length()) * .4)
		var entry: Vector3 = point + before.limit_length(radius)
		var exit: Vector3 = point + after.limit_length(radius)
		curve.add_point(entry, Vector3.ZERO, (point - entry) * .58)
		curve.add_point(exit, (point - exit) * .58, Vector3.ZERO)
	curve.add_point(points.back())
	route.curve = curve
	add_child(route)
	var follower := PathFollow3D.new()
	follower.rotation_mode = PathFollow3D.ROTATION_Y
	follower.loop = false
	route.add_child(follower)
	return follower


func _repaint_motor(model: Node3D, color: Color) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index: int in range(part.mesh.get_surface_count()):
			var source: StandardMaterial3D = part.mesh.surface_get_material(index) as StandardMaterial3D
			if is_instance_valid(source) and source.resource_name == "Scooter body paint":
				var paint: StandardMaterial3D = source.duplicate()
				paint.albedo_color = color
				part.set_surface_override_material(index, paint)


func _timer(action: Callable) -> Timer:
	var timer := Timer.new()
	timer.one_shot = true
	timer.timeout.connect(action)
	add_child(timer)
	return timer
