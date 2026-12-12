extends Node3D

const CUSTOMER := preload("res://modules/coffee_shop/scenes/characters/customer.tscn")
const EXTERIOR := preload("res://modules/coffee_shop/scripts/exterior_complex.gd")
const APPROACHES: Array[Array] = [
	[Vector3(-16,.04,19.6), Vector3(-13.1,.04,16.8), Vector3(-13.1,.04,11.25), Vector3(-1.7,.04,11.25)],
	[Vector3(12.35,.04,25.0), Vector3(12.35,.04,12.65), Vector3(8.0,.04,12.65), Vector3(7.8,.04,6.1)],
	[Vector3(12.35,.04,-19.0), Vector3(12.35,.04,6.0), Vector3(7.8,.04,6.0)],
]
const APPROACH_SPEED := 2.1
const COLORS: Array[Color] = [Color("#77796c"), Color("#426071"), Color("#c2beb4"), Color("#6b3530"), Color("#353e46")]

var cafe: Node3D
var accepting: bool = false
var _arriving: int = 0
var _rng := RandomNumberGenerator.new()
var _customer_timer: Timer
var _car_timer: Timer


func _ready() -> void:
	_rng.randomize()
	_customer_timer = _timer(_dispatch_customer)
	_car_timer = _timer(_dispatch_car)
	_car_timer.start(5.0)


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
	var lane: float = 15.35 if from_north else 19.27
	var eastbound: bool = _rng.randf() < .5
	var city_end := Vector3(48.0 if eastbound else -49.0, .025, 26.7 if eastbound else 30.5)
	var avenue_end := Vector3(lane, -.019, -24.0)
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


func _timer(action: Callable) -> Timer:
	var timer := Timer.new()
	timer.one_shot = true
	timer.timeout.connect(action)
	add_child(timer)
	return timer
