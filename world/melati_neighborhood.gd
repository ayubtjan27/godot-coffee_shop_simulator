extends Node3D

const BLOCK := preload("res://world/assets/melati_neighborhood.glb")
const SCOOTER := preload("res://assets/vehicle/motorcycles/city_scooter/scooter.glb")
const RIDER := preload("res://assets/vehicle/motorcycles/city_scooter/rider.glb")
const CHARACTER := preload("res://modules/coffee_shop/scripts/character_visual.gd")
const TIRE_RADIUS := 0.251

class MovingActor:
	var follower: PathFollow3D
	var speed: float
	var wheels: Array[Node3D] = []

var _moving_actors: Array[MovingActor] = []


func _ready() -> void:
	var block: Node3D = BLOCK.instantiate()
	block.name = "MelatiArchitecture"
	add_child(block)
	for body: StaticBody3D in block.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 4
		body.collision_mask = 0

	var park: Path3D = _make_route("ParkPromenade", PackedVector3Array([
		Vector3(24.7, .082, 19.9), Vector3(31.6, .082, 19.9),
		Vector3(31.6, .082, 30.0), Vector3(25.2, .082, 30.0),
		Vector3(25.2, .082, 20.9),
	]), .36)
	for index: int in range(3):
		var pedestrian := Node3D.new()
		pedestrian.name = "Pedestrian"
		var actor: MovingActor = _mount(park, pedestrian, index * .34, 1.19 + index * .10)
		var animation: AnimationPlayer = CHARACTER.build(pedestrian, false, 142 + index)
		CHARACTER.set_walking(animation, true)
		if is_instance_valid(animation):
			animation.speed_scale = actor.speed / 1.31

	var inward: Path3D = _make_route("InnerTrafficLane", PackedVector3Array([
		Vector3(21.24, .054, 12.92), Vector3(21.24, .054, 36.25),
		Vector3(42.27, .054, 36.25), Vector3(42.27, .054, 12.92),
	]), 3.1)
	var outward: Path3D = _make_route("OuterTrafficLane", PackedVector3Array([
		Vector3(18.18, .054, 9.49), Vector3(45.75, .054, 9.49),
		Vector3(45.75, .054, 39.72), Vector3(18.18, .054, 39.72),
	]), 4.4)
	_add_scooter(inward, .09, 7.2)
	_add_scooter(outward, .54, 8.0)


func _process(delta: float) -> void:
	for actor: MovingActor in _moving_actors:
		var distance: float = actor.speed * delta
		actor.follower.progress += distance
		for wheel: Node3D in actor.wheels:
			wheel.rotate_x(distance / TIRE_RADIUS)


func _add_scooter(lane: Path3D, phase: float, speed: float) -> void:
	var scooter: Node3D = SCOOTER.instantiate()
	scooter.name = "CityScooter"
	var rider: Node3D = RIDER.instantiate()
	rider.name = "Rider"
	scooter.add_child(rider)
	var actor: MovingActor = _mount(lane, scooter, phase, speed)
	for wheel_name: String in ["WheelFront", "WheelRear"]:
		var wheel: Node3D = scooter.find_child(wheel_name, true, false) as Node3D
		if is_instance_valid(wheel):
			actor.wheels.append(wheel)


func _mount(route: Path3D, visual: Node3D, phase: float, speed: float) -> MovingActor:
	var follower := PathFollow3D.new()
	follower.rotation_mode = PathFollow3D.ROTATION_Y
	route.add_child(follower)
	follower.progress_ratio = phase
	visual.rotation.y = PI
	follower.add_child(visual)
	var actor := MovingActor.new()
	actor.follower = follower
	actor.speed = speed
	_moving_actors.append(actor)
	return actor


func _make_route(route_name: String, corners: PackedVector3Array, radius: float) -> Path3D:
	var curve := Curve3D.new()
	for index: int in range(corners.size()):
		var point: Vector3 = corners[index]
		var before: Vector3 = corners[posmod(index - 1, corners.size())] - point
		var after: Vector3 = corners[(index + 1) % corners.size()] - point
		var start: Vector3 = point + before.limit_length(radius)
		var end: Vector3 = point + after.limit_length(radius)
		curve.add_point(start, Vector3.ZERO, (point - start) * .56)
		curve.add_point(end, (point - end) * .56)
	curve.add_point(curve.get_point_position(0))
	var route := Path3D.new()
	route.name = route_name
	route.curve = curve
	add_child(route)
	return route
