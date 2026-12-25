extends Node3D
# Попутные и встречные машины.

const MK = preload("res://scripts/meshkit.gd")
const COUNT := 8

var route
var world
var cars: Array = []
var rng := RandomNumberGenerator.new()

func setup(p_route, p_world, player_d: float) -> void:
	route = p_route
	world = p_world
	rng.randomize()
	var colors := [Color(0.7, 0.05, 0.05), Color(0.05, 0.2, 0.55), Color(0.1, 0.1, 0.11), Color(0.75, 0.76, 0.78), Color(0.85, 0.65, 0.05), Color(0.1, 0.4, 0.2)]
	for i in range(COUNT):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		add_child(body)
		_model(body, colors[i % colors.size()], i % 4 == 3)
		var car := {"body": body, "dir": 1 if i % 2 == 0 else -1, "d": 0.0, "speed": 20.0, "want": 20.0}
		cars.append(car)
		_respawn(car, player_d, true)

func _model(body: AnimatableBody3D, color: Color, truck: bool) -> void:
	var paint := MK.mat(color, 0.2, 0.5)
	var glass := MK.mat(Color(0.05, 0.08, 0.12), 0.05, 0.8)
	var black := MK.mat(Color(0.03, 0.03, 0.03), 0.9)
	var length := 7.0 if truck else 4.2
	if truck:
		MK.box(body, Vector3(2.3, 2.1, 5.0), Vector3(0, 1.9, -1.0), MK.mat(Color(0.8, 0.8, 0.78), 0.6))
		MK.box(body, Vector3(2.3, 2.0, 1.7), Vector3(0, 1.6, 2.5), paint)
		MK.box(body, Vector3(2.1, 0.7, 0.05), Vector3(0, 2.1, 3.37), glass)
	else:
		MK.box(body, Vector3(1.75, 0.6, length), Vector3(0, 0.65, 0), paint)
		MK.box(body, Vector3(1.6, 0.55, 2.1), Vector3(0, 1.22, -0.25), glass)
		MK.box(body, Vector3(1.62, 0.07, 1.7), Vector3(0, 1.52, -0.3), paint)
	for x in [-0.85, 0.85]:
		for z in [-length * 0.32, length * 0.32]:
			MK.cyl(body, 0.36, 0.25, Vector3(x, 0.36, z), black, Vector3(0, 0, PI / 2))
	var head := MK.mat(Color(1, 0.95, 0.8), 0.2, 0.0, 2.5)
	var tail := MK.mat(Color(1, 0.05, 0.02), 0.3, 0.0, 1.5)
	var front := 3.38 if truck else length * 0.5 + 0.01
	var rear := -3.52 if truck else -length * 0.5 - 0.01
	for x in [-0.6, 0.6]:
		MK.box(body, Vector3(0.28, 0.14, 0.02), Vector3(x, 0.72, front), head)
		MK.box(body, Vector3(0.28, 0.14, 0.02), Vector3(x, 0.72, rear), tail)
	MK.body_box(body, Vector3(2.0, 1.4, length), Vector3(0, 0.95, 0))

func _respawn(car: Dictionary, player_d: float, initial: bool) -> void:
	var ahead := rng.randf_range(80.0, 650.0) if initial else rng.randf_range(400.0, 650.0)
	car["d"] = player_d + ahead
	car["want"] = rng.randf_range(16.0, 23.0)
	car["speed"] = car["want"]

func step(delta: float, player_d: float, player_speed: float) -> void:
	for car in cars:
		var dir: int = car["dir"]
		var speed: float = car["want"]
		var gap: float = player_d - car["d"]
		# Не въезжать в автодом сзади.
		if dir == 1 and gap > 0.0 and gap < 18.0:
			speed = minf(speed, maxf(player_speed - 1.0, 0.0))
		car["speed"] = move_toward(car["speed"], speed, delta * 9.0)
		car["d"] += dir * car["speed"] * delta
		var rel: float = car["d"] - player_d
		if rel < -180.0 or rel > 700.0 or car["d"] < 2.0 or car["d"] > route.length - 2.0:
			_respawn(car, player_d, false)
		var d: float = clampf(car["d"], 0.0, route.length)
		var g: Vector2 = route.point(d, 1.9 * dir)
		var body: AnimatableBody3D = car["body"]
		body.position = world.to_world(g)
		body.rotation.y = route.yaw(d) + (0.0 if dir == 1 else PI)
