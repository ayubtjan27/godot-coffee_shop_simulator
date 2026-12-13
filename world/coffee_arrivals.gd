extends Node3D

const CUSTOMER := preload("res://modules/coffee_shop/scenes/characters/customer.tscn")
const EXTERIOR := preload("res://modules/coffee_shop/scripts/exterior_complex.gd")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const ROADSIDE := preload("res://world/assets/coffee_roadside.glb")
const SCOOTER := preload("res://assets/vehicle/motorcycles/city_scooter/scooter.glb")
const RIDER := preload("res://assets/vehicle/motorcycles/city_scooter/rider.glb")
const APPROACHES: Array[Array] = [
	[Vector3(-16,.04,19.6), Vector3(-13.1,.04,16.8), Vector3(-13.1,.04,11.25), Vector3(-1.7,.04,11.25)],
	[Vector3(12.82,.07,25.0), Vector3(12.82,.07,18.0), Vector3(5.2,.07,18.0), Vector3(0,.07,18.0), Vector3(0,.07,12.88), Vector3(-1.7,.04,11.25)],
	[Vector3(12.85,.07,-19.0), Vector3(12.85,.07,17.75), Vector3(4.9,.07,17.75), Vector3(0,.07,17.75), Vector3(0,.07,12.88), Vector3(-1.7,.04,11.25)],
]
const CAMPUS_ENTRANCE: Array[Vector3] = [
	Vector3(15.29,.073,26.0), Vector3(15.29,.073,20.0), Vector3(13.70,.078,16.38),
	Vector3(10.70,.083,15.96), Vector3(8.77,.083,13.38), Vector3(8.66,.083,9.15),
]
const CAMPUS_EXIT: Array[Vector3] = [
	Vector3(10.52,.083,10.85), Vector3(10.52,.083,12.65), Vector3(11.65,.083,15.02),
	Vector3(14.55,.075,15.72), Vector3(17.31,.073,16.11), Vector3(19.27,.073,18.74),
	Vector3(19.27,.073,25.0), Vector3(19.27,.073,43.0),
]
const PARKING_TURN: Array[Vector3] = [
	Vector3(8.36,.083,-33.50), Vector3(7.54,.083,-36.52), Vector3(5.04,.083,-37.79),
	Vector3(1.65,.083,-37.79), Vector3(0,.083,-37.79), Vector3(-1.60,.083,-38.37),
	Vector3(-2.28,.083,-39.97), Vector3(-1.62,.083,-41.53), Vector3(0,.083,-42.17),
]
const DROPOFF_STOP := Vector3(6.46, .083, -11.50)
const BASEMENT_STOP := Vector3(-3.72, -3.15, -2.46)
const REAR_EXIT: Array[Vector3] = [
	Vector3(5.31,.083,-42.17), Vector3(7.81,.083,-42.02), Vector3(9.64,.083,-40.73),
	Vector3(10.49,.083,-38.38), Vector3(10.52,.083,-34.0),
]
const CAMPUS_TRIPS: Array[String] = ["parking", "basement", "dropoff", "parking", "basement", "dropoff"]
const CAMPUS_CROSSING := Rect2(11.2, 6.4, 12.2, 40.5)
const SCOOTER_WHEEL_RADIUS := .251
const SCOOTER_MAX_LEAN := deg_to_rad(22.0)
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
var _campus_timer: Timer
var _campus_vehicle: PathFollow3D
var _campus_trip: int = 0
var _gate_reserved: bool = false
var _street_traffic: Dictionary[PathFollow3D, Vector3] = {}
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
	_campus_timer = _timer(_dispatch_campus_traffic)
	_campus_timer.start(4.4)
	_populate_campus_parking()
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
	if _gate_reserved:
		_car_timer.start(.75)
		return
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
	var car: Node3D = EXTERIOR.build_car("Mobil distrik", COLORS[_rng.randi_range(0, COLORS.size()-1)], _rng.randf() < .35)
	car.rotation.y = PI if from_north else 0.0
	follower.add_child(car)
	var length: float = curve.get_baked_length()
	follower.progress = 0.0 if from_north else length
	var speed: float = _rng.randf_range(5.8, 7.8)
	_track_street_motion(follower, speed if from_north else -speed)
	var drive: Tween = create_tween()
	drive.tween_method(_vehicle_progress(follower, car), follower.progress, length if from_north else 0.0, length / speed)
	drive.tween_callback(route.queue_free)
	_car_timer.start(_rng.randf_range(12.5, 24.0))


func _dispatch_campus_traffic() -> void:
	_campus_timer.start(_rng.randf_range(11.0, 19.0))
	if is_instance_valid(_campus_vehicle):
		return
	var trip: String = CAMPUS_TRIPS[_campus_trip]
	var bike: bool = _campus_trip % 2 == 1
	_campus_trip = (_campus_trip + 1) % CAMPUS_TRIPS.size()
	var stop: Vector3 = PARKING_TURN[4] if bike else PARKING_TURN[3]
	if trip == "dropoff":
		stop = DROPOFF_STOP
	elif trip == "basement":
		stop = BASEMENT_STOP
	_campus_vehicle = _campus_follower("CampusMotorcycle" if bike else "CampusCar", _campus_points(trip))
	_campus_vehicle.set_meta("destination", trip)
	if trip == "basement":
		_campus_vehicle.rotation_mode = PathFollow3D.ROTATION_XYZ
	var vehicle: Node3D
	if bike:
		vehicle = SCOOTER.instantiate()
		vehicle.add_child(RIDER.instantiate())
		_repaint_motor(vehicle, MOTOR_COLORS[_rng.randi_range(0, MOTOR_COLORS.size()-1)])
	else:
		vehicle = EXTERIOR.build_car("Mobil Tamu", COLORS[_rng.randi_range(0, COLORS.size()-1)], trip == "basement")
	vehicle.rotation.y = PI
	_campus_vehicle.add_child(vehicle)
	var road: Path3D = _campus_vehicle.get_parent() as Path3D
	var distance: float = road.curve.get_baked_length()
	var stop_progress: float = road.curve.get_closest_offset(stop)
	var inside: float = road.curve.get_closest_offset(CAMPUS_ENTRANCE.back())
	var exit_gate: float = road.curve.get_closest_offset(CAMPUS_EXIT.front())
	var advance: Callable = _campus_motor_progress(_campus_vehicle, vehicle) if bike else _vehicle_progress(_campus_vehicle, vehicle, true)
	vehicle.hide()
	await _wait_for_gate(inside / 3.7)
	vehicle.show()
	await _drive_campus(advance, 0.0, inside, 3.7)
	_gate_reserved = false
	await _drive_campus(advance, inside, stop_progress, 3.7)
	if bike:
		vehicle.create_tween().set_trans(Tween.TRANS_SINE).tween_property(vehicle, "rotation:z", 0.0, .28)
	await get_tree().create_timer(5.4 if trip == "dropoff" else 7.8, false).timeout
	await _drive_campus(advance, stop_progress, exit_gate, 3.7)
	await _wait_for_gate((distance - exit_gate) / 4.5)
	await _drive_campus(advance, exit_gate, distance, 4.5)
	_gate_reserved = false
	_campus_vehicle = null
	road.queue_free()


func _campus_points(trip: String) -> Array[Vector3]:
	var points: Array[Vector3] = CAMPUS_ENTRANCE.duplicate()
	if trip == "dropoff":
		points.append_array([Vector3(8.36,.083,-6.54), Vector3(7.80,.083,-8.87), DROPOFF_STOP,
			Vector3(7.83,.083,-14.03), Vector3(8.48,.083,-16.36), Vector3(8.36,.083,-21.14)])
		points.append_array(PARKING_TURN)
	elif trip == "basement":
		points.append_array([Vector3(8.36,.083,-36.05), Vector3(7.62,.083,-39.20),
			Vector3(5.20,.083,-41.67), Vector3(2.42,.083,-42.24), Vector3(-7.74,.083,-42.24),
			Vector3(-9.51,.083,-41.82), _ramp_position(-10.51,-40.59), _ramp_position(-10.75,-38.00),
			_ramp_position(-10.75,-16.04), Vector3(-10.75,-3.15,-5.34),
			Vector3(-9.88,-3.15,-3.40), Vector3(-8.02,-3.15,-2.46), BASEMENT_STOP,
			Vector3(1.52,-3.15,-2.46), Vector3(3.18,-3.15,-1.83), Vector3(3.88,-3.15,-.21),
			Vector3(3.04,-3.15,1.49), Vector3(1.38,-3.15,1.94), Vector3(-6.00,-3.15,1.94),
			Vector3(-7.77,-3.15,1.12), Vector3(-8.73,-3.15,-.98), Vector3(-8.82,-3.15,-4.10),
			_ramp_position(-8.83,-16.04), _ramp_position(-8.97,-37.55),
			_ramp_position(-9.10,-39.46), _ramp_position(-9.01,-40.95),
			Vector3(-8.49,.083,-41.86), Vector3(-7.23,.083,-42.26), Vector3(-4.83,.083,-42.17)])
	else:
		points.append_array(PARKING_TURN)
	points.append_array(REAR_EXIT)
	points.append_array(CAMPUS_EXIT)
	return points


func _drive_campus(advance: Callable, start: float, finish: float, speed: float) -> void:
	var motion: Tween = _campus_vehicle.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(advance, start, finish, (finish - start) / speed)
	await motion.finished


func _wait_for_gate(seconds: float) -> void:
	_gate_reserved = true
	while _street_conflicts(seconds + .65):
		await get_tree().create_timer(.18, false).timeout


func _street_conflicts(seconds: float) -> bool:
	for follower: PathFollow3D in _street_traffic:
		var window: Vector3 = _street_traffic[follower]
		var current: float = follower.progress
		var upcoming: float = current + window.z * seconds
		if maxf(current, upcoming) >= window.x and minf(current, upcoming) <= window.y:
			return true
	return false


func _track_street_motion(follower: PathFollow3D, speed: float) -> void:
	var road: Path3D = follower.get_parent() as Path3D
	var points: PackedVector3Array = road.curve.get_baked_points()
	var first := INF
	var last := -INF
	var distance := 0.0
	for index: int in range(1, points.size()):
		var step: float = points[index].distance_to(points[index - 1])
		if CAMPUS_CROSSING.has_point(Vector2(points[index].x, points[index].z)):
			first = minf(first, distance)
			last = distance + step
		distance += step
	if first <= last:
		_street_traffic[follower] = Vector3(first, last, speed)
		follower.tree_exiting.connect(func() -> void: _street_traffic.erase(follower), CONNECT_ONE_SHOT)


func _vehicle_progress(follower: PathFollow3D, vehicle: Node3D, steer: bool = false) -> Callable:
	var wheels: Array[Node3D] = []
	for wheel_name: String in ["WheelFrontLeft", "WheelFrontRight", "WheelRearLeft", "WheelRearRight"]:
		var wheel: Node3D = vehicle.find_child(wheel_name, true, false) as Node3D
		if wheel != null:
			wheels.append(wheel)
	var origin: float = follower.progress
	var radius: float = 1.0 if wheels.is_empty() else wheels[0].position.y
	var road: Path3D = follower.get_parent() as Path3D
	return func(progress: float) -> void:
		follower.progress = progress
		var steering := _wheel_steering(road.curve, progress) if steer else 0.0
		var roll := fposmod(absf(progress - origin) / radius, TAU)
		for wheel: Node3D in wheels:
			var steer_angle: float = steering if String(wheel.name).begins_with("WheelFront") else 0.0
			wheel.rotation = Vector3(roll, steer_angle, 0.0)


func _campus_motor_progress(follower: PathFollow3D, motor: Node3D) -> Callable:
	var front: Node3D = motor.find_child("WheelFront", true, false) as Node3D
	var rear: Node3D = motor.find_child("WheelRear", true, false) as Node3D
	var path: Path3D = follower.get_parent() as Path3D
	var previous_progress: Array[float] = [0.0]
	return func(progress: float) -> void:
		follower.progress = progress
		var roll := fposmod(progress / SCOOTER_WHEEL_RADIUS, TAU)
		front.rotation.x = roll
		rear.rotation.x = roll
		var delta := maxf(get_process_delta_time(), .001)
		var speed := (progress - previous_progress[0]) / delta
		var curvature := _path_curvature(path.curve, progress)
		var lean := clampf(-atan(speed * speed * curvature / 9.81), -SCOOTER_MAX_LEAN, SCOOTER_MAX_LEAN)
		# The rider is attached to the scooter, so hands and feet keep their grip through the lean.
		motor.rotation.z = lerpf(motor.rotation.z, lean, 1.0 - exp(-11.0 * delta))
		previous_progress[0] = progress


func _wheel_steering(curve: Curve3D, progress: float) -> float:
	return clampf(atan(2.50 * _path_curvature(curve, progress)), deg_to_rad(-34.0), deg_to_rad(34.0))


func _path_curvature(curve: Curve3D, progress: float) -> float:
	var start: float = maxf(0, progress - .72)
	var finish: float = minf(curve.get_baked_length(), progress + .72)
	var from: Vector3 = curve.sample_baked_with_rotation(start).basis.z
	var to: Vector3 = curve.sample_baked_with_rotation(finish).basis.z
	from.y = 0
	to.y = 0
	var turn: float = from.signed_angle_to(to, Vector3.UP)
	return turn / (finish - start)


func _ramp_position(x: float, z: float) -> Vector3:
	return Vector3(x, lerpf(.083, -3.15, inverse_lerp(-41.05, -16.04, z)), z)


func _campus_follower(label: String, points: Array[Vector3]) -> PathFollow3D:
	var curve := Curve3D.new()
	curve.bake_interval = .12
	for index: int in range(points.size()):
		var point: Vector3 = points[index]
		var before: Vector3 = point - points[maxi(0, index - 1)]
		var after: Vector3 = points[mini(points.size() - 1, index + 1)] - point
		var tangent: Vector3 = (before.normalized() + after.normalized()).normalized()
		curve.add_point(point, -tangent * minf(2.4, before.length() / 3.0),
			tangent * minf(2.4, after.length() / 3.0))
	var route := Path3D.new()
	route.name = label
	route.curve = curve
	add_child(route)
	var follower := PathFollow3D.new()
	follower.rotation_mode = PathFollow3D.ROTATION_Y
	follower.loop = false
	route.add_child(follower)
	return follower


func _populate_campus_parking() -> void:
	for index: int in range(3):
		var is_suv: bool = index == 1
		var parked: Node3D = EXTERIOR.build_car("Mobil parkir", COLORS[index], is_suv)
		parked.position = Vector3([-6.24, -3.38, 2.38][index], .068, -45.73)
		parked.rotation.y = PI
		add_child(parked)
		_parking_collider(parked, Vector3(1.84, 1.55 if is_suv else 1.45, 4.12))
	for x: float in [-6.68, -4.76]:
		var motor: Node3D = SCOOTER.instantiate()
		motor.position = Vector3(x, .068, -38.05)
		motor.rotation.y = PI
		add_child(motor)
		_parking_collider(motor, Vector3(.68,.85,1.73))


func _parking_collider(vehicle: Node3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	vehicle.add_child(body)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position.y = size.y * .5
	body.add_child(collider)


func _dispatch_motor() -> void:
	if _gate_reserved:
		_motor_timer.start(.75)
		return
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
		_track_street_motion(route, speed)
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
