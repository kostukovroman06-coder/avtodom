extends RefCounted
# Трасса: географические точки -> плотная ломаная с шагом STEP метров игры.

const STEP := 5.0

var xs := PackedFloat64Array()
var zs := PackedFloat64Array()
var cities: Array = []
var length: float = 0.0
var scale_factor: float = 12.0
var _lat0: float = 0.0
var _lon0: float = 0.0

func load_file(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	scale_factor = float(data.get("scale", 12))
	var pts: Array = data["points"]
	_lat0 = float(pts[0][0])
	_lon0 = float(pts[0][1])
	var ctrl: Array = []
	for p in pts:
		ctrl.append(_project(float(p[0]), float(p[1])))
	_densify(ctrl)
	for c in data["cities"]:
		var p: Vector2 = _project(float(c["lat"]), float(c["lon"]))
		var i := _closest(p.x, p.y, 0, xs.size())
		cities.append({"name": str(c["name"]), "d": i * STEP})

# x растёт на запад, y (ось Z мира) на север: так повороты не зеркалятся.
func _project(lat: float, lon: float) -> Vector2:
	var east := (lon - _lon0) * cos(deg_to_rad(_lat0)) * 111320.0
	var north := (lat - _lat0) * 110540.0
	return Vector2(-east, north) / scale_factor

func _densify(ctrl: Array) -> void:
	var raw: Array = []
	for i in range(ctrl.size() - 1):
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var n := maxi(int(p1.distance_to(p2) / 2.0), 1)
		for j in range(n):
			raw.append(p1.cubic_interpolate(p2, p0, p3, float(j) / n))
	raw.append(ctrl[ctrl.size() - 1])
	# Равномерная передискретизация по длине дуги.
	var acc := 0.0
	var prev: Vector2 = raw[0]
	xs.append(prev.x)
	zs.append(prev.y)
	for k in range(1, raw.size()):
		var cur: Vector2 = raw[k]
		var seg := prev.distance_to(cur)
		while acc + seg >= STEP:
			var t := (STEP - acc) / seg
			prev = prev.lerp(cur, t)
			xs.append(prev.x)
			zs.append(prev.y)
			seg = prev.distance_to(cur)
			acc = 0.0
		acc += seg
		prev = cur
	length = (xs.size() - 1) * STEP

func _closest(x: float, z: float, from: int, to: int) -> int:
	var best := from
	var best_d := INF
	for i in range(maxi(from, 0), mini(to, xs.size())):
		var dx := xs[i] - x
		var dz := zs[i] - z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = i
	return best

# Расстояние вдоль трассы для точки, поиск около подсказки.
func project_distance(x: float, z: float, hint: float) -> float:
	var h := int(hint / STEP)
	var i := _closest(x, z, h - 60, h + 60)
	return i * STEP

# Глобальные координаты точки: distance вдоль трассы, side вправо от оси.
func point(d: float, side: float = 0.0) -> Vector2:
	var f := clampf(d / STEP, 0.0, xs.size() - 1.001)
	var i := int(f)
	var t := f - i
	var x := lerpf(xs[i], xs[i + 1], t)
	var z := lerpf(zs[i], zs[i + 1], t)
	var dir := direction(d)
	return Vector2(x - dir.y * side, z + dir.x * side)

# Направление движения (x, z).
func direction(d: float) -> Vector2:
	var i := clampi(int(d / STEP), 1, xs.size() - 3)
	return Vector2(xs[i + 2] - xs[i - 1], zs[i + 2] - zs[i - 1]).normalized()

func yaw(d: float) -> float:
	var dir := direction(d)
	return atan2(dir.x, dir.y)

func real_km(d: float) -> float:
	return d * scale_factor / 1000.0

func next_city(d: float) -> Dictionary:
	for c in cities:
		if c["d"] > d + 20.0:
			return c
	return cities[cities.size() - 1]
