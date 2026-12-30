extends VehicleBody3D
# Автодом. Вперёд +Z, водитель слева (+X), дверь в салон справа (-X).

const MK = preload("res://scripts/meshkit.gd")

signal wants_view(view: String)

const EYE := Vector3(0.55, 1.55, 1.3)
const GEARS := ["P", "R", "N", "D"]

var engine_on := false
var lights := 0
var turn := 0            # -1 влево, 1 вправо
var hazard := false
var wipers := false
var heater := false
var radio := 0
var handbrake := true
var gear := 0
var interior_light := false
var fridge_open := false
var stove_on := false
var tap_on := false
var door_open := false
var hood_open := false
var fuel_open := false
var horn := false
var win_open := [false, false]

var speed_kmh := 0.0
var rpm := 0.0
var time := 0.0

var wheels: Array = []
var wheel_visuals: Array = []
var buttons := {}
var needles := {}
var lamps := {}
var head_lights: Array = []
var turn_lamps := {-1: [], 1: []}
var tail_mats: Array = []
var cabin_lamp: OmniLight3D
var dash_lamp: OmniLight3D
var door_node: Node3D
var hood_node: Node3D
var fuel_node: Node3D
var fridge_node: Node3D
var steering_node: Node3D
var gear_node: Node3D
var handbrake_node: Node3D
var wiper_nodes: Array = []
var glass_nodes: Array = []
var stove_flame: MeshInstance3D
var water_stream: MeshInstance3D
var jack_node: MeshInstance3D
var lcd: Label3D
var _lamp_mats := {}

func _ready() -> void:
	mass = 2800.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.15, 0.1)
	collision_layer = 1
	collision_mask = 1
	can_sleep = false
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	_build_collision()
	_build_shell()
	_build_cab()
	_build_dash()
	_build_living()
	_build_exterior()
	_build_wheels()
	refresh()

func _build_collision() -> void:
	MK.body_box(self, Vector3(2.3, 1.9, 5.4), Vector3(0, 1.25, -0.3))
	MK.body_box(self, Vector3(2.2, 0.7, 0.7), Vector3(0, 0.6, 2.7))

func _paint() -> StandardMaterial3D:
	return MK.mat(Color(0.93, 0.91, 0.86), 0.25, 0.15)

func _build_shell() -> void:
	var paint := _paint()
	var stripe := MK.mat(Color(0.85, 0.3, 0.12), 0.3, 0.2)
	var inner := MK.mat(Color(0.72, 0.62, 0.48), 0.8)
	var glass := MK.mat(Color(0.5, 0.75, 0.9, 0.18), 0.05, 0.3)
	# Пол и крыша.
	MK.box(self, Vector3(2.3, 0.12, 5.4), Vector3(0, 0.09, -0.3), MK.mat(Color(0.32, 0.22, 0.14), 0.85))
	MK.box(self, Vector3(2.34, 0.14, 5.4), Vector3(0, 2.27, -0.3), paint)
	MK.box(self, Vector3(2.2, 0.02, 5.2), Vector3(0, 2.19, -0.3), inner)
	# Спальная надстройка над кабиной и багажник.
	MK.box(self, Vector3(2.3, 0.35, 0.9), Vector3(0, 2.5, 1.95), paint)
	MK.box(self, Vector3(1.5, 0.08, 1.8), Vector3(0, 2.38, -1.2), MK.mat(Color(0.15, 0.17, 0.2), 0.4, 0.5))
	# Борта: низ, верх и стойки вокруг окон.
	for x in [-1.13, 1.13]:
		MK.box(self, Vector3(0.06, 0.95, 3.6), Vector3(x, 0.62, -1.2), paint)
		MK.box(self, Vector3(0.06, 0.55, 3.6), Vector3(x, 1.92, -1.2), paint)
		MK.box(self, Vector3(0.07, 0.12, 5.4), Vector3(x * 1.005, 0.78, -0.3), stripe)
		# Низ и верх дверей кабины.
		MK.box(self, Vector3(0.06, 0.95, 1.8), Vector3(x, 0.62, 1.5), paint)
		MK.box(self, Vector3(0.06, 0.3, 1.8), Vector3(x, 2.05, 1.5), paint)
		MK.box(self, Vector3(0.07, 0.8, 0.14), Vector3(x, 1.5, 0.67), paint)
		MK.box(self, Vector3(0.07, 0.9, 0.1), Vector3(x, 1.5, 2.36), paint)
	# Окна салона и стойки между ними.
	for x in [-1.13, 1.13]:
		for z in [-2.82, -1.75, -0.55, 0.42]:
			var w := 0.36 if z == -2.82 else (0.34 if z > 0.0 else 0.5)
			MK.box(self, Vector3(0.06, 0.55, w), Vector3(x, 1.37, z), paint)
		for z in [-2.35, -1.15, 0.0]:
			MK.box(self, Vector3(0.02, 0.55, 0.72), Vector3(x, 1.37, z), glass)
	# Задняя стенка.
	MK.box(self, Vector3(2.32, 2.2, 0.06), Vector3(0, 1.18, -2.98), paint)
	MK.box(self, Vector3(1.0, 0.45, 0.02), Vector3(0, 1.55, -3.02), MK.mat(Color(0.05, 0.08, 0.1), 0.05, 0.6))
	# Стёкла кабины (боковые опускаются).
	for i in range(2):
		var x := 1.12 if i == 0 else -1.12
		var pane := MK.box(self, Vector3(0.02, 0.8, 1.55), Vector3(x, 1.5, 1.52), glass)
		glass_nodes.append(pane)
	MK.box(self, Vector3(2.22, 0.95, 0.02), Vector3(0, 1.58, 2.4), MK.mat(Color(0.6, 0.8, 0.95, 0.07), 0.05, 0.2))
	MK.box(self, Vector3(2.3, 0.14, 0.12), Vector3(0, 2.12, 2.38), paint)
	MK.box(self, Vector3(2.3, 0.14, 0.12), Vector3(0, 1.04, 2.42), paint)

func _button(parent: Node3D, key: String, action: String, title: String, pos: Vector3, color: Color, size: Vector3 = Vector3(0.075, 0.055, 0.03), zone: String = "in") -> Node3D:
	var holder := MK.node(parent, pos)
	var mesh := MK.box(holder, size, Vector3.ZERO, MK.mat(color, 0.4, 0.2))
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.1, 0.1, 0.1)
	lamp.emission_enabled = true
	lamp.emission = Color(0.2, 1.0, 0.4)
	lamp.emission_energy_multiplier = 0.0
	MK.box(holder, Vector3(size.x * 0.6, 0.008, 0.008), Vector3(0, -size.y * 0.5 - 0.008, -size.z * 0.5), lamp)
	MK.area(holder, action, title, zone, Vector3(size.x + 0.015, size.y + 0.03, size.z + 0.06), Vector3.ZERO)
	buttons[key] = mesh
	_lamp_mats[key] = lamp
	return holder

func _caption(parent: Node3D, text: String, pos: Vector3) -> void:
	MK.label(parent, text, pos - Vector3(0, 0, 0.022), 0.022, Color(0.9, 0.95, 1.0), Vector3(0, PI, 0))

func _build_cab() -> void:
	var seat := MK.mat(Color(0.14, 0.16, 0.22), 0.95)
	for x in [0.55, -0.55]:
		MK.box(self, Vector3(0.55, 0.14, 0.55), Vector3(x, 0.62, 1.3), seat)
		MK.box(self, Vector3(0.55, 0.75, 0.13), Vector3(x, 1.03, 0.98), seat, Vector3(-0.12, 0, 0))
		MK.box(self, Vector3(0.28, 0.2, 0.1), Vector3(x, 1.52, 0.91), seat)
		MK.box(self, Vector3(0.45, 0.4, 0.45), Vector3(x, 0.35, 1.3), MK.mat(Color(0.1, 0.1, 0.1)))
	MK.area(self, "sit", "Сесть за руль", "in", Vector3(0.55, 0.9, 0.5), Vector3(0.55, 0.9, 1.1))
	# Солнцезащитные козырьки, зеркало заднего вида и ёлочка.
	for x in [0.55, -0.55]:
		MK.box(self, Vector3(0.55, 0.03, 0.18), Vector3(x, 2.03, 2.27), MK.mat(Color(0.2, 0.2, 0.22)))
	MK.box(self, Vector3(0.34, 0.1, 0.03), Vector3(0, 1.9, 2.3), MK.mat(Color(0.3, 0.35, 0.4), 0.05, 0.9))
	var tree := PrismMesh.new()
	tree.size = Vector3(0.09, 0.13, 0.01)
	MK.inst(self, tree, Vector3(0, 1.72, 2.29), MK.mat(Color(0.1, 0.5, 0.2)))
	cabin_lamp = OmniLight3D.new()
	cabin_lamp.position = Vector3(0, 2.05, 0.2)
	cabin_lamp.omni_range = 4.0
	cabin_lamp.light_color = Color(1.0, 0.86, 0.65)
	add_child(cabin_lamp)
	dash_lamp = OmniLight3D.new()
	dash_lamp.position = Vector3(0.3, 1.35, 1.75)
	dash_lamp.omni_range = 1.1
	dash_lamp.light_color = Color(0.55, 0.85, 0.75)
	dash_lamp.light_energy = 0.5
	add_child(dash_lamp)
	_button(self, "dome", "dome", "Свет в салоне", Vector3(0, 2.1, 1.9), Color(0.85, 0.85, 0.8))

func _gauge(key: String, title: String, pos: Vector3, radius: float) -> void:
	var holder := MK.node(self, pos)
	MK.cyl(holder, radius, 0.02, Vector3(0, 0, 0.012), MK.mat(Color(0.02, 0.02, 0.03), 0.3), Vector3(PI / 2, 0, 0))
	var tick := MK.mat(Color(0.9, 0.9, 0.95), 0.5, 0.0, 0.6)
	for i in range(9):
		var a := lerpf(2.3, -2.3, i / 8.0)
		var dir := Vector3(sin(a), cos(a), 0)
		MK.box(holder, Vector3(0.005, 0.014, 0.003), dir * radius * 0.82, tick, Vector3(0, 0, -a))
	var pivot := MK.node(holder, Vector3(0, 0, -0.008))
	MK.box(pivot, Vector3(0.007, radius * 0.85, 0.004), Vector3(0, radius * 0.36, 0), MK.mat(Color(1.0, 0.3, 0.1), 0.5, 0.0, 1.5))
	_caption(holder, title, Vector3(0, -radius * 0.45, -0.006))
	needles[key] = pivot

func _lamp(key: String, text: String, pos: Vector3, color: Color) -> void:
	var l := MK.label(self, text, pos, 0.028, color, Vector3(0, PI, 0))
	l.set_meta("on_color", color)
	lamps[key] = l

func _build_dash() -> void:
	var plastic := MK.mat(Color(0.09, 0.09, 0.1), 0.7)
	var trim := MK.mat(Color(0.35, 0.24, 0.14), 0.35, 0.1)
	MK.box(self, Vector3(2.2, 0.35, 0.3), Vector3(0, 0.86, 2.24), plastic)
	MK.box(self, Vector3(2.2, 0.03, 0.02), Vector3(0, 0.99, 2.085), trim)
	MK.box(self, Vector3(0.66, 0.2, 0.05), Vector3(0.55, 1.11, 2.17), plastic)
	# Приборы за рулём. x больше = левее.
	_gauge("rpm", "об/мин", Vector3(0.74, 1.11, 2.135), 0.075)
	_gauge("speed", "км/ч", Vector3(0.55, 1.12, 2.135), 0.09)
	_gauge("fuel", "топливо", Vector3(0.37, 1.135, 2.135), 0.052)
	_gauge("temp", "°C", Vector3(0.26, 1.135, 2.135), 0.047)
	_lamp("left", "◄", Vector3(0.66, 1.23, 2.13), Color(0.2, 1.0, 0.3))
	_lamp("right", "►", Vector3(0.44, 1.23, 2.13), Color(0.2, 1.0, 0.3))
	_lamp("check", "CHECK", Vector3(0.74, 1.015, 2.06), Color(1.0, 0.65, 0.1))
	_lamp("oil", "МАСЛО", Vector3(0.62, 1.015, 2.06), Color(1.0, 0.2, 0.1))
	_lamp("batt", "АКБ", Vector3(0.51, 1.015, 2.06), Color(1.0, 0.2, 0.1))
	_lamp("fuel", "БЕНЗ", Vector3(0.41, 1.015, 2.06), Color(1.0, 0.65, 0.1))
	_lamp("brake", "(P)", Vector3(0.31, 1.015, 2.06), Color(1.0, 0.2, 0.1))
	_lamp("beam", "ДАЛЬНИЙ", Vector3(0.86, 1.015, 2.06), Color(0.3, 0.6, 1.0))
	lcd = MK.label(self, "", Vector3(0.55, 1.065, 2.125), 0.022, Color(0.5, 0.9, 1.0), Vector3(0, PI, 0))

	# Левая панель: свет и стёкла.
	var row_y := 0.9
	var z := 2.07
	_button(self, "lights", "lights", "Фары: выкл / ближний / дальний", Vector3(0.98, row_y, z), Color(0.2, 0.22, 0.26))
	_caption(self, "ФАРЫ", Vector3(0.98, 0.945, 2.07))
	_button(self, "fuse", "fuse", "Блок предохранителей", Vector3(0.98, 0.78, z), Color(0.25, 0.2, 0.1))
	_caption(self, "ПРЕДОХР.", Vector3(0.98, 0.825, 2.07))
	_button(self, "turnl", "turn_left", "Левый поворотник", Vector3(0.86, row_y, z), Color(0.2, 0.22, 0.26))
	_caption(self, "◄", Vector3(0.86, 0.945, 2.07))
	_button(self, "turnr", "turn_right", "Правый поворотник", Vector3(0.24, row_y, z), Color(0.2, 0.22, 0.26))
	_caption(self, "►", Vector3(0.24, 0.945, 2.07))
	# Центральная консоль.
	MK.box(self, Vector3(0.52, 0.42, 0.08), Vector3(-0.1, 0.91, 2.11), trim)
	_button(self, "ignition", "ignition", "Зажигание", Vector3(0.1, 1.06, 2.06), Color(0.7, 0.1, 0.08), Vector3(0.065, 0.065, 0.03))
	_caption(self, "СТАРТ", Vector3(0.1, 1.11, 2.06))
	_button(self, "hazard", "hazard", "Аварийная сигнализация", Vector3(0.0, 1.06, 2.06), Color(0.85, 0.2, 0.1))
	_caption(self, "▲", Vector3(0.0, 1.11, 2.06))
	_button(self, "wipers", "wipers", "Дворники", Vector3(-0.1, 1.06, 2.06), Color(0.2, 0.22, 0.26))
	_caption(self, "ДВОРНИКИ", Vector3(-0.1, 1.11, 2.06))
	_button(self, "heater", "heater", "Печка", Vector3(-0.21, 1.06, 2.06), Color(0.2, 0.22, 0.26))
	_caption(self, "ПЕЧКА", Vector3(-0.21, 1.11, 2.06))
	_button(self, "radio", "radio", "Радио: следующая станция", Vector3(0.04, 0.95, 2.06), Color(0.15, 0.3, 0.45), Vector3(0.13, 0.055, 0.03))
	_caption(self, "РАДИО", Vector3(0.04, 0.99, 2.06))
	_button(self, "winl", "window_left", "Окно водителя", Vector3(-0.1, 0.95, 2.06), Color(0.2, 0.22, 0.26))
	_caption(self, "ОКНО Л", Vector3(-0.1, 0.99, 2.06))
	_button(self, "winr", "window_right", "Окно пассажира", Vector3(-0.21, 0.95, 2.06), Color(0.2, 0.22, 0.26))
	_caption(self, "ОКНО П", Vector3(-0.21, 0.99, 2.06))
	_button(self, "hoodrel", "hood", "Открыть капот", Vector3(0.82, 0.76, z), Color(0.35, 0.3, 0.2))
	_caption(self, "КАПОТ", Vector3(0.82, 0.805, 2.07))

	# Селектор передач.
	for i in range(4):
		var key := "gear%d" % i
		_button(self, key, "gear:%d" % i, "Передача " + GEARS[i], Vector3(0.11 - i * 0.075, 0.82, 2.06), Color(0.2, 0.22, 0.26), Vector3(0.055, 0.055, 0.03))
		_caption(self, GEARS[i], Vector3(0.11 - i * 0.075, 0.865, 2.06))
	_button(self, "hbrake", "handbrake", "Ручной тормоз", Vector3(0.24, 0.81, 2.06), Color(0.6, 0.12, 0.1))
	_caption(self, "РУЧНИК", Vector3(0.24, 0.855, 2.06))
	gear_node = MK.node(self, Vector3(0.1, 0.55, 1.8))
	MK.cyl(gear_node, 0.018, 0.3, Vector3(0, 0.15, 0), MK.mat(Color(0.6, 0.6, 0.65), 0.2, 0.9))
	MK.cyl(gear_node, 0.04, 0.08, Vector3(0, 0.32, 0), MK.mat(Color(0.06, 0.06, 0.06), 0.4))
	handbrake_node = MK.node(self, Vector3(0.2, 0.55, 1.45))
	MK.box(handbrake_node, Vector3(0.05, 0.05, 0.38), Vector3(0, 0, 0.18), MK.mat(Color(0.12, 0.12, 0.13), 0.5))
	MK.box(handbrake_node, Vector3(0.065, 0.065, 0.1), Vector3(0, 0, 0.38), MK.mat(Color(0.8, 0.1, 0.08), 0.4))
	MK.area(handbrake_node, "handbrake", "Ручной тормоз", "in", Vector3(0.12, 0.14, 0.45), Vector3(0, 0, 0.22))

	# Руль с клаксоном.
	var column := MK.node(self, Vector3(0.55, 0.87, 1.99), Vector3(-0.42, 0, 0))
	steering_node = MK.node(column, Vector3.ZERO)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.2
	MK.inst(steering_node, ring, Vector3.ZERO, MK.mat(Color(0.05, 0.04, 0.04), 0.45), Vector3(PI / 2, 0, 0))
	MK.box(steering_node, Vector3(0.36, 0.03, 0.02), Vector3.ZERO, plastic)
	MK.box(steering_node, Vector3(0.03, 0.18, 0.02), Vector3(0, -0.09, 0), plastic)
	MK.cyl(steering_node, 0.055, 0.035, Vector3(0, 0, -0.01), trim, Vector3(PI / 2, 0, 0))
	MK.area(steering_node, "horn", "Клаксон", "in", Vector3(0.11, 0.11, 0.07), Vector3(0, 0, -0.02))

	# Дворники.
	for x in [0.75, -0.15]:
		var pivot := MK.node(self, Vector3(x, 1.12, 2.45))
		MK.box(pivot, Vector3(0.6, 0.018, 0.012), Vector3(-0.3, 0, 0), MK.mat(Color(0.03, 0.03, 0.03), 0.5))
		wiper_nodes.append(pivot)

func _build_living() -> void:
	var wood := MK.mat(Color(0.55, 0.36, 0.2), 0.6)
	var cloth := MK.mat(Color(0.55, 0.14, 0.14), 0.95)
	var steel := MK.mat(Color(0.75, 0.77, 0.8), 0.2, 0.9)
	# Кровать сзади.
	MK.box(self, Vector3(2.1, 0.4, 0.95), Vector3(0, 0.36, -2.47), wood)
	MK.box(self, Vector3(2.05, 0.14, 0.9), Vector3(0, 0.63, -2.47), cloth)
	MK.box(self, Vector3(0.45, 0.12, 0.6), Vector3(0.75, 0.75, -2.47), MK.mat(Color(0.95, 0.95, 0.92), 0.95))
	MK.area(self, "sleep", "Кровать: поспать", "in", Vector3(2.0, 0.4, 0.9), Vector3(0, 0.75, -2.47))
	# Стол и диванчик слева.
	MK.box(self, Vector3(0.6, 0.05, 0.8), Vector3(0.75, 0.85, -1.15), wood)
	MK.cyl(self, 0.04, 0.7, Vector3(0.75, 0.5, -1.15), steel)
	MK.box(self, Vector3(0.6, 0.3, 0.4), Vector3(0.8, 0.3, -1.75), cloth)
	MK.cyl(self, 0.045, 0.1, Vector3(0.7, 0.93, -0.95), MK.mat(Color(0.2, 0.4, 0.7), 0.3))
	MK.area(self, "tea", "Выпить чаю", "in", Vector3(0.18, 0.2, 0.18), Vector3(0.7, 0.95, -0.95))
	# Кухня слева.
	MK.box(self, Vector3(0.55, 0.75, 1.3), Vector3(0.82, 0.52, 0.0), wood)
	MK.box(self, Vector3(0.57, 0.04, 1.32), Vector3(0.81, 0.92, 0.0), MK.mat(Color(0.2, 0.2, 0.22), 0.25, 0.3))
	# Плита.
	MK.cyl(self, 0.12, 0.02, Vector3(0.8, 0.95, 0.35), MK.mat(Color(0.05, 0.05, 0.05), 0.4, 0.5))
	stove_flame = MK.cyl(self, 0.08, 0.04, Vector3(0.8, 0.98, 0.35), MK.mat(Color(0.2, 0.5, 1.0, 0.7), 0.3, 0.0, 3.0), Vector3.ZERO, 0.02)
	_button(self, "stove", "stove", "Плита", Vector3(0.52, 0.82, 0.35), Color(0.7, 0.7, 0.72))
	# Раковина и кран.
	MK.box(self, Vector3(0.3, 0.03, 0.35), Vector3(0.8, 0.945, -0.25), steel)
	MK.cyl(self, 0.015, 0.22, Vector3(0.98, 1.05, -0.25), steel)
	MK.box(self, Vector3(0.16, 0.025, 0.025), Vector3(0.91, 1.16, -0.25), steel)
	water_stream = MK.cyl(self, 0.007, 0.2, Vector3(0.84, 1.05, -0.25), MK.mat(Color(0.5, 0.75, 1.0, 0.6), 0.05))
	_button(self, "tap", "tap", "Кран", Vector3(0.52, 0.82, -0.25), Color(0.7, 0.7, 0.72))
	# Холодильник справа.
	MK.box(self, Vector3(0.5, 1.2, 0.55), Vector3(-0.85, 0.75, -1.45), MK.mat(Color(0.35, 0.37, 0.4), 0.5, 0.3))
	for y in [0.6, 1.0]:
		for i in range(3):
			MK.cyl(self, 0.045, 0.2, Vector3(-0.68, y, -1.58 + i * 0.13), MK.mat(Color(0.2 + i * 0.3, 0.6, 0.3), 0.3))
	fridge_node = MK.node(self, Vector3(-0.58, 0.75, -1.72))
	MK.box(fridge_node, Vector3(0.05, 1.18, 0.53), Vector3(0, 0, 0.27), steel)
	MK.box(fridge_node, Vector3(0.04, 0.3, 0.03), Vector3(0.04, 0.1, 0.46), MK.mat(Color(0.1, 0.1, 0.1)))
	MK.area(fridge_node, "fridge", "Холодильник", "in", Vector3(0.12, 1.1, 0.5), Vector3(0, 0, 0.27))
	# Шкафчики.
	for x in [-0.9, 0.9]:
		MK.box(self, Vector3(0.4, 0.35, 1.6), Vector3(x, 1.95, -0.5), wood)

func _build_exterior() -> void:
	var paint := _paint()
	var chrome := MK.mat(Color(0.8, 0.82, 0.85), 0.15, 1.0)
	var black := MK.mat(Color(0.04, 0.04, 0.04), 0.7)
	# Моторный отсек.
	MK.box(self, Vector3(2.24, 0.5, 0.62), Vector3(0, 0.42, 2.7), paint)
	MK.box(self, Vector3(1.5, 0.12, 0.45), Vector3(0, 0.68, 2.68), MK.mat(Color(0.18, 0.18, 0.2), 0.6, 0.6))
	MK.cyl(self, 0.1, 0.14, Vector3(0.35, 0.8, 2.68), black)
	MK.cyl(self, 0.06, 0.04, Vector3(0.35, 0.89, 2.68), MK.mat(Color(0.95, 0.75, 0.05), 0.4))
	MK.area(self, "oil", "Масло: долить", "out", Vector3(0.25, 0.3, 0.3), Vector3(0.35, 0.9, 2.7))
	MK.box(self, Vector3(0.2, 0.16, 0.2), Vector3(-0.15, 0.8, 2.68), MK.mat(Color(0.8, 0.85, 0.9, 0.6), 0.2))
	MK.cyl(self, 0.05, 0.04, Vector3(-0.15, 0.9, 2.68), MK.mat(Color(0.1, 0.3, 0.9), 0.4))
	MK.area(self, "coolant", "Антифриз: долить", "out", Vector3(0.25, 0.3, 0.3), Vector3(-0.15, 0.9, 2.7))
	MK.box(self, Vector3(0.3, 0.18, 0.22), Vector3(-0.65, 0.8, 2.68), black)
	MK.box(self, Vector3(0.04, 0.04, 0.04), Vector3(-0.74, 0.91, 2.68), MK.mat(Color(0.9, 0.1, 0.05)))
	MK.area(self, "battery", "Аккумулятор", "out", Vector3(0.35, 0.3, 0.3), Vector3(-0.65, 0.88, 2.7))
	hood_node = MK.node(self, Vector3(0, 0.98, 2.38))
	MK.box(hood_node, Vector3(2.26, 0.05, 0.66), Vector3(0, 0, 0.33), paint)
	MK.box(hood_node, Vector3(2.26, 0.31, 0.04), Vector3(0, -0.17, 0.65), paint)
	for x in [-1.11, 1.11]:
		MK.box(hood_node, Vector3(0.04, 0.31, 0.66), Vector3(x, -0.17, 0.33), paint)
	MK.area(self, "hood", "Капот", "out", Vector3(2.0, 0.22, 0.15), Vector3(0, 0.52, 3.08))
	# Бамперы, решётка, номера.
	for z in [3.05, -3.05]:
		MK.box(self, Vector3(2.3, 0.2, 0.12), Vector3(0, 0.2, z), black)
	for i in range(4):
		MK.box(self, Vector3(1.0, 0.035, 0.02), Vector3(0, 0.36 + i * 0.07, 3.02), chrome)
	for z in [3.12, -3.12]:
		MK.box(self, Vector3(0.55, 0.13, 0.01), Vector3(0, 0.2, z), MK.mat(Color(0.95, 0.95, 0.95)))
		MK.label(self, "А 777 ВТ 77", Vector3(0, 0.2, z * 1.003), 0.085, Color.BLACK, Vector3(0, 0.0 if z > 0 else PI, 0))
	# Фары, поворотники, стопы.
	for x in [0.82, -0.82]:
		var lens := MK.mat(Color(1.0, 0.97, 0.85), 0.1, 0.2)
		MK.cyl(self, 0.11, 0.04, Vector3(x, 0.52, 3.02), lens, Vector3(PI / 2, 0, 0))
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 0.55, 3.1)
		spot.rotation = Vector3(-0.08, PI, 0)
		spot.light_color = Color(1.0, 0.94, 0.8)
		spot.spot_angle = 32.0
		spot.spot_range = 45.0
		spot.spot_attenuation = 0.2
		add_child(spot)
		head_lights.append(spot)
		var tail := StandardMaterial3D.new()
		tail.albedo_color = Color(0.55, 0.03, 0.03)
		tail.emission_enabled = true
		tail.emission = Color(1, 0.05, 0.02)
		tail.emission_energy_multiplier = 0.0
		MK.box(self, Vector3(0.14, 0.24, 0.03), Vector3(x * 1.2, 0.6, -3.02), tail)
		tail_mats.append(tail)
	for side in [-1, 1]:
		var amber := StandardMaterial3D.new()
		amber.albedo_color = Color(0.6, 0.35, 0.02)
		amber.emission_enabled = true
		amber.emission = Color(1.0, 0.6, 0.0)
		amber.emission_energy_multiplier = 0.0
		var x: float = -side * 1.04
		MK.box(self, Vector3(0.12, 0.1, 0.05), Vector3(x, 0.52, 3.01), amber)
		MK.box(self, Vector3(0.12, 0.1, 0.05), Vector3(x, 0.88, -3.02), amber)
		turn_lamps[side].append(amber)
	# Зеркала.
	for x in [1.3, -1.3]:
		MK.box(self, Vector3(0.2, 0.04, 0.04), Vector3(x * 0.93, 1.25, 2.3), black)
		MK.box(self, Vector3(0.1, 0.34, 0.2), Vector3(x, 1.35, 2.3), black)
		MK.box(self, Vector3(0.08, 0.3, 0.01), Vector3(x, 1.35, 2.19), MK.mat(Color(0.6, 0.7, 0.8), 0.02, 1.0))
	# Дверь в салон справа.
	door_node = MK.node(self, Vector3(-1.17, 1.1, 0.62))
	MK.box(door_node, Vector3(0.05, 1.85, 0.7), Vector3(0, 0, -0.36), paint)
	MK.box(door_node, Vector3(0.06, 0.45, 0.45), Vector3(0, 0.3, -0.36), MK.mat(Color(0.05, 0.1, 0.15), 0.05, 0.6))
	MK.box(door_node, Vector3(0.09, 0.05, 0.14), Vector3(-0.02, -0.05, -0.62), chrome)
	MK.area(door_node, "door", "Дверь салона", "both", Vector3(0.16, 1.7, 0.65), Vector3(0, 0, -0.36))
	MK.area(self, "enter", "Войти в салон", "out", Vector3(0.2, 0.3, 0.6), Vector3(-1.3, 0.25, 0.26))
	MK.box(self, Vector3(0.25, 0.06, 0.6), Vector3(-1.25, -0.05, 0.26), black)
	# Дверь водителя.
	MK.box(self, Vector3(0.05, 0.05, 0.16), Vector3(1.18, 1.0, 0.85), chrome)
	MK.area(self, "cab", "Сесть в кабину", "out", Vector3(0.2, 1.4, 1.4), Vector3(1.18, 1.0, 1.5))
	# Лючок бака слева.
	MK.cyl(self, 0.07, 0.05, Vector3(1.15, 0.6, -0.55), black, Vector3(0, 0, PI / 2))
	MK.cyl(self, 0.045, 0.06, Vector3(1.16, 0.6, -0.55), MK.mat(Color(0.95, 0.75, 0.05), 0.4), Vector3(0, 0, PI / 2))
	fuel_node = MK.node(self, Vector3(1.19, 0.6, -0.43))
	MK.box(fuel_node, Vector3(0.02, 0.2, 0.22), Vector3(0, 0, -0.12), paint)
	MK.area(self, "fuelcap", "Лючок бензобака", "out", Vector3(0.2, 0.3, 0.3), Vector3(1.22, 0.6, -0.55))
	# Запаска и лестница сзади.
	MK.cyl(self, 0.38, 0.22, Vector3(-0.6, 1.05, -3.14), black, Vector3(PI / 2, 0, 0))
	MK.cyl(self, 0.2, 0.24, Vector3(-0.6, 1.05, -3.15), chrome, Vector3(PI / 2, 0, 0))
	for x in [0.65, 0.95]:
		MK.box(self, Vector3(0.035, 2.0, 0.035), Vector3(x, 1.4, -3.07), chrome)
	for i in range(6):
		MK.box(self, Vector3(0.3, 0.03, 0.03), Vector3(0.8, 0.6 + i * 0.32, -3.07), chrome)
	jack_node = MK.box(self, Vector3(0.2, 0.45, 0.2), Vector3.ZERO, MK.mat(Color(0.9, 0.6, 0.05), 0.4, 0.5))
	jack_node.visible = false

func _build_wheels() -> void:
	var rubber := MK.mat(Color(0.03, 0.03, 0.035), 0.95)
	var rim := MK.mat(Color(0.75, 0.77, 0.8), 0.2, 0.95)
	# 0 переднее левое, 1 переднее правое, 2 заднее левое, 3 заднее правое.
	var places := [Vector3(1.05, 0.15, 2.15), Vector3(-1.05, 0.15, 2.15), Vector3(1.05, 0.15, -1.85), Vector3(-1.05, 0.15, -1.85)]
	for i in range(4):
		var w := VehicleWheel3D.new()
		w.position = places[i]
		w.wheel_radius = 0.42
		w.wheel_rest_length = 0.28
		w.suspension_travel = 0.2
		w.suspension_stiffness = 34.0
		w.suspension_max_force = 40000.0
		w.damping_compression = 2.2
		w.damping_relaxation = 3.2
		w.wheel_friction_slip = 2.6
		w.wheel_roll_influence = 0.15
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		add_child(w)
		wheels.append(w)
		var visual := MK.node(w, Vector3.ZERO)
		MK.cyl(visual, 0.42, 0.3, Vector3.ZERO, rubber, Vector3(0, 0, PI / 2))
		MK.cyl(visual, 0.24, 0.32, Vector3.ZERO, rim, Vector3(0, 0, PI / 2))
		MK.box(visual, Vector3(0.34, 0.4, 0.07), Vector3.ZERO, rim)
		MK.box(visual, Vector3(0.34, 0.07, 0.4), Vector3.ZERO, rim)
		wheel_visuals.append(visual)
		var out := 0.2 if places[i].x > 0.0 else -0.2
		MK.area(self, "wheel:%d" % i, "Колесо", "out", Vector3(0.4, 0.85, 0.85), places[i] + Vector3(out, -0.25, 0))

# ---------- Действия ----------

func act(action: String) -> void:
	Sound.click()
	if action.begins_with("gear:"):
		_shift(int(action.get_slice(":", 1)))
	elif action.begins_with("wheel:"):
		_repair_wheel(int(action.get_slice(":", 1)))
	else:
		match action:
			"ignition": _ignition()
			"lights": _toggle_lights()
			"turn_left": turn = 0 if turn == -1 else -1
			"turn_right": turn = 0 if turn == 1 else 1
			"hazard": hazard = not hazard
			"wipers": wipers = not wipers
			"heater":
				heater = not heater
				State.say("Печка греет" if heater else "Печка выключена")
			"radio":
				radio = (radio + 1) % 4
				Sound.set_radio(radio)
				State.say(["Радио выключено", "Волна «Дорожная»", "Волна «Ночной тракт»", "Волна «Бодрое утро»"][radio])
			"handbrake": handbrake = not handbrake
			"dome": interior_light = not interior_light
			"window_left": win_open[0] = not win_open[0]
			"window_right": win_open[1] = not win_open[1]
			"horn": _honk()
			"fridge": _fridge()
			"stove":
				stove_on = not stove_on
				State.say("Газ горит" if stove_on else "Плита выключена")
			"tap":
				tap_on = not tap_on
			"tea": _tea()
			"sleep": _sleep()
			"door": door_open = not door_open
			"enter":
				if door_open:
					wants_view.emit("salon")
				else:
					State.say("Сначала открой дверь")
			"cab", "sit": wants_view.emit("driver")
			"hood": _toggle_hood()
			"fuelcap":
				fuel_open = not fuel_open
				State.say("Лючок открыт" if fuel_open else "Лючок закрыт")
			"fuse": _fuse()
			"oil": _add_oil()
			"coolant": _add_coolant()
			"battery": _fix_battery()
	refresh()

func _shift(to: int) -> void:
	if to != 2 and gear != to and speed_kmh > 8.0 and (to == 0 or to == 1 or gear == 1):
		State.say("Сначала остановись")
		return
	gear = to

func _ignition() -> void:
	if engine_on:
		engine_on = false
		return
	if gear != 0 and gear != 2:
		State.say("Поставь P или N перед запуском")
		return
	if State.battery < 0.08:
		State.say("Стартер молчит: аккумулятор разряжен")
		return
	if State.fuel <= 0.0:
		State.say("Бак пуст. Нужна заправка или эвакуатор (меню)")
		return
	State.battery = maxf(State.battery - 0.02, 0.0)
	engine_on = true
	Sound.starter()

func _toggle_lights() -> void:
	lights = (lights + 1) % 3
	if not State.fuse_ok:
		State.say("Свет не горит: перегорел предохранитель")
	else:
		State.say(["Фары выключены", "Ближний свет", "Дальний свет"][lights])

func _honk() -> void:
	horn = true
	Sound.horn()
	await get_tree().create_timer(0.5).timeout
	horn = false

func _fridge() -> void:
	fridge_open = not fridge_open
	if fridge_open and State.fatigue > 0.15:
		State.fatigue = maxf(State.fatigue - 0.08, 0.0)
		State.say("Перекусил: бодрости прибавилось")

func _tea() -> void:
	if not stove_on:
		State.say("Сначала вскипяти воду: включи плиту")
		return
	State.fatigue = maxf(State.fatigue - 0.25, 0.0)
	State.say("Горячий чай. Усталость меньше")

func _sleep() -> void:
	if speed_kmh > 1.0 or engine_on:
		State.say("Останови машину и заглуши двигатель")
		return
	State.fatigue = 0.0
	State.hour = fmod(State.hour + 8.0, 24.0)
	State.battery = maxf(State.battery - (0.3 if interior_light or heater else 0.0), 0.0)
	State.say("Ты поспал 8 часов")
	State.save_game()

func _toggle_hood() -> void:
	if speed_kmh > 3.0:
		State.say("На ходу капот не открыть")
		return
	hood_open = not hood_open
	State.say("Капот открыт" if hood_open else "Капот закрыт")

func _fuse() -> void:
	if State.fuse_ok:
		State.say("Все предохранители целые. Запасных: %d" % State.inventory["fuse"])
	elif State.inventory["fuse"] > 0:
		State.inventory["fuse"] -= 1
		State.fuse_ok = true
		State.say("Предохранитель заменён")
	else:
		State.say("Нет запасного предохранителя: купи в магазине")

func _need_hood() -> bool:
	if not hood_open:
		State.say("Сначала открой капот")
		return true
	return false

func _add_oil() -> void:
	if _need_hood():
		return
	if State.inventory["oil"] <= 0:
		State.say("Нет канистры масла. Уровень: %d%%" % int(State.oil * 100))
		return
	if State.oil > 0.9:
		State.say("Масла достаточно")
		return
	State.inventory["oil"] -= 1
	State.oil = 1.0
	State.say("Масло долито")

func _add_coolant() -> void:
	if _need_hood():
		return
	if State.temp > 90.0:
		State.say("Горячо! Подожди, пока мотор остынет (%d °C)" % int(State.temp))
		return
	if State.inventory["coolant"] <= 0:
		State.say("Нет антифриза. Уровень: %d%%" % int(State.coolant * 100))
		return
	if State.coolant > 0.9:
		State.say("Антифриза достаточно")
		return
	State.inventory["coolant"] -= 1
	State.coolant = 1.0
	State.say("Антифриз долит")

func _fix_battery() -> void:
	if _need_hood():
		return
	if State.battery > 0.5:
		State.say("Заряд аккумулятора: %d%%" % int(State.battery * 100))
	elif State.inventory["booster"] > 0:
		State.inventory["booster"] -= 1
		State.battery = 0.7
		State.say("Подключил пусковое устройство: можно заводить")
	elif State.pay(1200.0):
		State.battery = 0.5
		State.say("Прохожий дал прикурить за 1200 ₽")

func _repair_wheel(i: int) -> void:
	if State.flat_wheel != i:
		State.say("Колесо в порядке")
		return
	if speed_kmh > 1.0 or not handbrake:
		State.say("Останови машину и поставь на ручник")
		return
	if State.inventory["spare"] <= 0 and State.repair_stage < 3:
		State.say("Нет запаски. Купи на заправке или вызови эвакуатор")
		return
	State.repair_stage += 1
	var steps := ["Домкрат поставлен", "Гайки откручены", "Пробитое колесо снято", "Запаска на месте", "Гайки затянуты", "Домкрат убран. Можно ехать!"]
	State.say("%d/6 %s" % [State.repair_stage, steps[State.repair_stage - 1]])
	if State.repair_stage == 4:
		State.inventory["spare"] -= 1
	if State.repair_stage >= 6:
		State.repair_stage = 0
		State.flat_wheel = -1
		State.save_game()

# ---------- Вид и физика ----------

func refresh() -> void:
	var states := {
		"ignition": engine_on, "lights": lights > 0, "turnl": turn == -1, "turnr": turn == 1,
		"hazard": hazard, "wipers": wipers, "heater": heater, "radio": radio > 0, "dome": interior_light,
		"winl": win_open[0], "winr": win_open[1], "stove": stove_on, "tap": tap_on,
		"hbrake": handbrake, "hoodrel": hood_open, "fuse": not State.fuse_ok,
	}
	for i in range(4):
		states["gear%d" % i] = gear == i
	for key in states:
		if _lamp_mats.has(key):
			_lamp_mats[key].emission_energy_multiplier = 2.5 if states[key] else 0.0

# throttle и brake 0..1, steer: +1 влево.
func drive(throttle: float, brake_in: float, steer: float, delta: float) -> void:
	var forward_speed := linear_velocity.dot(global_transform.basis.z)
	speed_kmh = linear_velocity.length() * 3.6
	var limit := lerpf(0.55, 0.1, clampf(speed_kmh / 110.0, 0.0, 1.0))
	steering = move_toward(steering, steer * limit, delta * 0.9)
	var power := 0.0
	if engine_on and State.fuel > 0.0:
		var health := 1.0
		if State.temp > 115.0 or State.oil < 0.15:
			health = 0.35
		if gear == 3 and speed_kmh < 120.0:
			power = throttle * 5200.0 * health
		elif gear == 1 and speed_kmh < 20.0:
			power = -throttle * 3200.0 * health
	engine_force = power * 0.75
	var braking := brake_in * 60.0
	if handbrake:
		braking = 80.0
	if gear == 0 and absf(forward_speed) < 2.0:
		braking = 80.0
	if power == 0.0 and braking < 0.5:
		braking = 1.2
	brake = braking
	var wanted_rpm := 0.0
	if engine_on:
		var ratio := fmod(speed_kmh, 30.0) / 30.0 if gear == 3 else 0.0
		wanted_rpm = 800.0 + throttle * 1500.0 + ratio * 2200.0
	rpm = lerpf(rpm, wanted_rpm, clampf(delta * 5.0, 0.0, 1.0))
	for m in tail_mats:
		m.emission_energy_multiplier = 2.5 if brake_in > 0.1 else (0.5 if lights > 0 else 0.0)

# Расход, нагрев, износ. moved: пройдено метров игры.
func simulate(delta: float, moved: float, outside_temp: float) -> void:
	if engine_on:
		# 1 м игры = 12 м дороги, расход 14 л на 100 км.
		State.fuel = maxf(State.fuel - delta * 0.004 - moved * 12.0 * 0.00014, 0.0)
		State.battery = minf(State.battery + delta * 0.004, 1.0)
		State.oil = maxf(State.oil - moved * 0.000006, 0.0)
		State.coolant = maxf(State.coolant - moved * 0.000009, 0.0)
		var target := 88.0 + engine_force / 1000.0 + maxf(0.45 - State.coolant, 0.0) * 120.0
		State.temp = move_toward(State.temp, target, delta * 1.6)
		if State.fuel <= 0.0:
			engine_on = false
			State.say("Кончился бензин!")
		if State.temp > 122.0:
			engine_on = false
			State.say("Мотор перегрелся! Открой капот и жди")
	else:
		var cooling := 2.4 if hood_open else 0.9
		State.temp = move_toward(State.temp, outside_temp, delta * cooling)
	var drain := 0.0
	if not engine_on:
		if lights > 0:
			drain += 0.004
		if interior_light:
			drain += 0.001
		if radio > 0:
			drain += 0.001
		if hazard:
			drain += 0.001
	State.battery = maxf(State.battery - drain * delta, 0.0)

func _process(delta: float) -> void:
	time += delta
	var k := clampf(delta * 8.0, 0.0, 1.0)
	var blink := fmod(time, 0.8) < 0.4
	for side in [-1, 1]:
		var on: bool = blink and (hazard or turn == side)
		for m in turn_lamps[side]:
			m.emission_energy_multiplier = 3.0 if on else 0.0
		var lamp: Label3D = lamps["left" if side == -1 else "right"]
		lamp.modulate = lamp.get_meta("on_color") if on else Color(0.15, 0.15, 0.15)
	_set_lamp("check", engine_on and (State.temp > 110.0 or State.flat_wheel >= 0))
	_set_lamp("oil", State.oil < 0.25)
	_set_lamp("batt", State.battery < 0.25)
	_set_lamp("fuel", State.fuel < 10.0)
	_set_lamp("brake", handbrake)
	_set_lamp("beam", lights == 2 and State.fuse_ok)

	for spot in head_lights:
		spot.visible = lights > 0 and State.fuse_ok and State.battery > 0.01
		spot.light_energy = 16.0 if lights == 2 else 9.0
		spot.spot_range = 90.0 if lights == 2 else 50.0
		spot.rotation.x = -0.03 if lights == 2 else -0.1
	cabin_lamp.visible = interior_light and State.battery > 0.01
	dash_lamp.visible = (engine_on or lights > 0) and State.battery > 0.01

	needles["speed"].rotation.z = -lerpf(2.3, -2.3, clampf(speed_kmh / 160.0, 0.0, 1.0))
	needles["rpm"].rotation.z = -lerpf(2.3, -2.3, clampf(rpm / 6000.0, 0.0, 1.0))
	needles["fuel"].rotation.z = -lerpf(2.3, -2.3, clampf(State.fuel / State.TANK, 0.0, 1.0))
	needles["temp"].rotation.z = -lerpf(2.3, -2.3, clampf((State.temp - 20.0) / 120.0, 0.0, 1.0))
	lcd.text = "%d км/ч  [%s]  %d °C" % [int(speed_kmh), GEARS[gear], int(State.temp)]

	steering_node.rotation.z = lerpf(steering_node.rotation.z, -steering * 5.0, k)
	gear_node.rotation.x = lerpf(gear_node.rotation.x, 0.3 - gear * 0.2, k)
	handbrake_node.rotation.x = lerpf(handbrake_node.rotation.x, -0.55 if handbrake else -0.05, k)
	door_node.rotation.y = lerpf(door_node.rotation.y, 1.9 if door_open else 0.0, k * 0.7)
	hood_node.rotation.x = lerpf(hood_node.rotation.x, -1.15 if hood_open else 0.0, k * 0.7)
	fuel_node.rotation.y = lerpf(fuel_node.rotation.y, -2.0 if fuel_open else 0.0, k)
	fridge_node.rotation.y = lerpf(fridge_node.rotation.y, 1.7 if fridge_open else 0.0, k * 0.7)
	for i in range(2):
		var pane: Node3D = glass_nodes[i]
		pane.position.y = lerpf(pane.position.y, 0.72 if win_open[i] else 1.5, k * 0.5)
		pane.scale.y = lerpf(pane.scale.y, 0.15 if win_open[i] else 1.0, k * 0.5)
	var sweep := -(0.5 - 0.5 * cos(time * 5.0)) * 1.9 if wipers else 0.0
	for w in wiper_nodes:
		w.rotation.z = lerpf(w.rotation.z, sweep, k)
	stove_flame.visible = stove_on
	stove_flame.scale = Vector3.ONE * (1.0 + sin(time * 23.0) * 0.08)
	water_stream.visible = tap_on
	_update_wheels()
	Sound.set_engine(engine_on, rpm, speed_kmh)

func _set_lamp(key: String, on: bool) -> void:
	var lamp: Label3D = lamps[key]
	lamp.modulate = lamp.get_meta("on_color") if on else Color(0.14, 0.14, 0.14)

func _update_wheels() -> void:
	var flat: int = State.flat_wheel
	var stage: int = State.repair_stage
	for i in range(4):
		var w: VehicleWheel3D = wheels[i]
		var bad := i == flat and stage < 4
		w.wheel_friction_slip = 1.1 if bad else 2.6
		w.wheel_radius = 0.37 if bad else 0.42
		var visual: Node3D = wheel_visuals[i]
		visual.visible = not (i == flat and stage == 3)
		visual.scale = Vector3(1.0, 0.82 if bad else 1.0, 1.0)
	jack_node.visible = flat >= 0 and stage >= 1 and stage < 6
	if flat >= 0:
		var w: Node3D = wheels[flat]
		var inward := -0.3 if w.position.x > 0.0 else 0.3
		jack_node.position = Vector3(w.position.x + inward, -0.15, w.position.z - 0.55)
