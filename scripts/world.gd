extends Node3D
# Дорога, лес, деревни, АЗС и СТО. Мир подгружается кусками вокруг машины.

const MK = preload("res://scripts/meshkit.gd")
const CHUNK := 100.0
const AHEAD := 700.0
const BEHIND := 150.0

var route
var origin := Vector2.ZERO
var chunks := {}
var pois: Array = []
var ground: Node3D
var asphalt: StandardMaterial3D
var grass: StandardMaterial3D
var winter := false
var _tree_meshes := {}

func setup(p_route) -> void:
	route = p_route
	asphalt = _noise_material(Color(0.16, 0.16, 0.17), Color(0.24, 0.24, 0.25), 0.9, 0.35)
	grass = _noise_material(Color(0.16, 0.27, 0.09), Color(0.32, 0.42, 0.14), 0.02, 1.0)
	_build_ground()
	_plan_pois()

func set_winter(value: bool) -> void:
	winter = value
	var ramp: Gradient = (grass.albedo_texture as NoiseTexture2D).color_ramp
	if winter:
		ramp.set_color(0, Color(0.5, 0.55, 0.64))
		ramp.set_color(1, Color(0.74, 0.77, 0.83))
	else:
		ramp.set_color(0, Color(0.16, 0.27, 0.09))
		ramp.set_color(1, Color(0.32, 0.42, 0.14))

func set_wet(amount: float) -> void:
	asphalt.roughness = lerpf(0.9, 0.18, amount)
	asphalt.metallic = lerpf(0.0, 0.25, amount)

func _noise_material(a: Color, b: Color, freq: float, rough: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, a)
	ramp.set_color(1, b)
	tex.color_ramp = ramp
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.08, 0.08, 0.08)
	return m

func _build_ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)
	ground = Node3D.new()
	add_child(ground)
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	MK.inst(ground, plane, Vector3(0, -0.03, 0), grass)

func _plan_pois() -> void:
	var total: float = route.length
	var gas_names := ["Лукойл-стоп", "АЗС «Дальняя»", "Заправка «У Палыча»", "АЗС «Трасса М10»"]
	var d := 900.0
	var i := 0
	while d < total - 500.0:
		pois.append({"type": "gas", "d": d, "name": gas_names[i % gas_names.size()]})
		d += 9000.0
		i += 1
	d = 5000.0
	while d < total - 500.0:
		pois.append({"type": "service", "d": d, "name": "СТО 24 часа"})
		d += 14000.0

func nearest_poi(type: String, d: float, radius: float) -> Dictionary:
	for p in pois:
		if p["type"] == type and absf(p["d"] - d) < radius:
			return p
	return {}

func update_around(d: float, budget: int = 1) -> void:
	var first := int(floor(maxf(d - BEHIND, 0.0) / CHUNK))
	var last := int(floor(minf(d + AHEAD, route.length - 1.0) / CHUNK))
	for key in chunks.keys():
		if key < first or key > last:
			chunks[key].queue_free()
			chunks.erase(key)
	var here := int(d / CHUNK)
	var order: Array = range(first, last + 1)
	order.sort_custom(func(a, b): return absi(a - here) < absi(b - here))
	for k in order:
		if budget <= 0:
			break
		if not chunks.has(k):
			chunks[k] = _build_chunk(k)
			budget -= 1

func to_world(g: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(g.x - origin.x, y, g.y - origin.y)

# Сдвиг начала координат, чтобы физика не дрожала на больших расстояниях.
func shift(delta: Vector2) -> void:
	origin += delta
	for c in chunks.values():
		c.position -= Vector3(delta.x, 0, delta.y)

func follow(pos: Vector3) -> void:
	ground.position = Vector3(snappedf(pos.x, 50.0), 0, snappedf(pos.z, 50.0))

func _local(center: Vector2, d: float, side: float, y: float) -> Vector3:
	var g: Vector2 = route.point(d, side)
	return Vector3(g.x - center.x, y, g.y - center.y)

func _strip(st: SurfaceTool, center: Vector2, d0: float, d1: float, side_a: float, side_b: float, y: float) -> void:
	var a := _local(center, d0, side_a, y)
	var b := _local(center, d0, side_b, y)
	var c := _local(center, d1, side_a, y)
	var e := _local(center, d1, side_b, y)
	for v in [a, c, b, b, c, e]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)

func _surface(parent: Node3D, st: SurfaceTool, material: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	parent.add_child(mi)

func _build_chunk(k: int) -> Node3D:
	var d0 := k * CHUNK
	var center: Vector2 = route.point(d0 + CHUNK * 0.5)
	var node := Node3D.new()
	node.position = to_world(center)
	add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (k + 1)

	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirt := SurfaceTool.new()
	dirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := d0
	while d < d0 + CHUNK - 0.1:
		var e := d + 5.0
		_strip(road, center, d, e, -4.2, 4.2, 0.012)
		_strip(dirt, center, d, e, -5.8, -4.2, 0.006)
		_strip(dirt, center, d, e, 4.2, 5.8, 0.006)
		_strip(lines, center, d, e, -3.95, -3.8, 0.022)
		_strip(lines, center, d, e, 3.8, 3.95, 0.022)
		if int(d / 5.0) % 2 == 0:
			_strip(lines, center, d, e, -0.08, 0.08, 0.022)
		d = e
	_surface(node, road, asphalt)
	var line_mat := MK.mat(Color(0.86, 0.86, 0.82), 0.6)
	var dirt_mat := MK.mat(Color(0.36, 0.31, 0.24), 1.0)
	line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dirt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface(node, lines, line_mat)
	_surface(node, dirt, dirt_mat)

	var here_pois: Array = []
	for p in pois:
		if p["d"] >= d0 and p["d"] < d0 + CHUNK:
			here_pois.append(p)
	var near_poi := false
	for p in pois:
		if absf(p["d"] - (d0 + 50.0)) < 110.0:
			near_poi = true
	var village := false
	for c in route.cities:
		if absf(c["d"] - d0) < 300.0:
			village = true

	_scatter_trees(node, center, d0, rng, village, near_poi)
	if village and not near_poi:
		_build_village(node, center, d0, rng)
	_build_posts(node, center, d0)
	_build_signs(node, center, d0)
	for p in here_pois:
		if p["type"] == "gas":
			_build_gas(node, center, p)
		else:
			_build_service(node, center, p)
	return node

func _mesh_for(kind: String) -> Mesh:
	if _tree_meshes.has(kind):
		return _tree_meshes[kind]
	var mesh: Mesh
	if kind == "trunk":
		var c := CylinderMesh.new()
		c.top_radius = 0.1
		c.bottom_radius = 0.18
		c.height = 3.0
		c.radial_segments = 6
		c.rings = 1
		mesh = c
	elif kind == "pine":
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 1.8
		c.height = 5.5
		c.radial_segments = 8
		c.rings = 1
		mesh = c
	else:
		var s := SphereMesh.new()
		s.radius = 1.5
		s.height = 4.0
		s.radial_segments = 8
		s.rings = 5
		mesh = s
	_tree_meshes[kind] = mesh
	return mesh

func _multi(parent: Node3D, mesh: Mesh, transforms: Array, material: Material) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	parent.add_child(mmi)

func _scatter_trees(node: Node3D, center: Vector2, d0: float, rng: RandomNumberGenerator, village: bool, near_poi: bool) -> void:
	var trunks_dark: Array = []
	var trunks_white: Array = []
	var pines: Array = []
	var leaves: Array = []
	var body := StaticBody3D.new()
	node.add_child(body)
	var count := 30 if village else 130
	for i in range(count):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var off := rng.randf_range(9.0, 75.0)
		if near_poi and side > 0.0 and off < 45.0:
			continue
		if village and off < 40.0:
			continue
		var p := _local(center, d0 + rng.randf() * CHUNK, side * off, 0.0)
		var s := rng.randf_range(0.7, 1.45)
		var basis := Basis().scaled(Vector3(s, s, s))
		if rng.randf() < 0.55:
			trunks_dark.append(Transform3D(basis, p + Vector3(0, 1.5 * s, 0)))
			pines.append(Transform3D(basis, p + Vector3(0, 3.9 * s, 0)))
			pines.append(Transform3D(basis * Basis().scaled(Vector3(0.75, 0.75, 0.75)), p + Vector3(0, 5.7 * s, 0)))
			pines.append(Transform3D(basis * Basis().scaled(Vector3(0.5, 0.5, 0.5)), p + Vector3(0, 7.1 * s, 0)))
		else:
			trunks_white.append(Transform3D(basis, p + Vector3(0, 1.5 * s, 0)))
			leaves.append(Transform3D(basis, p + Vector3(0, 4.3 * s, 0)))
		if off < 16.0:
			MK.body_box(body, Vector3(0.4, 3.0, 0.4), p + Vector3(0, 1.5, 0))
	var pine_color := Color(0.2, 0.32, 0.3) if winter else Color(0.07, 0.2, 0.1)
	var leaf_color := Color(0.46, 0.45, 0.47) if winter else Color(0.27, 0.45, 0.13)
	_multi(node, _mesh_for("trunk"), trunks_dark, MK.mat(Color(0.25, 0.16, 0.1), 1.0))
	_multi(node, _mesh_for("trunk"), trunks_white, MK.mat(Color(0.86, 0.85, 0.8), 0.9))
	_multi(node, _mesh_for("pine"), pines, MK.mat(pine_color, 1.0))
	_multi(node, _mesh_for("leaf"), leaves, MK.mat(leaf_color, 1.0))

func _build_village(node: Node3D, center: Vector2, d0: float, rng: RandomNumberGenerator) -> void:
	var colors := [Color(0.5, 0.3, 0.18), Color(0.25, 0.42, 0.55), Color(0.3, 0.5, 0.3), Color(0.75, 0.66, 0.4)]
	for i in range(6):
		var side := 1.0 if i % 2 == 0 else -1.0
		var d := d0 + 8.0 + i * 15.0
		var house := MK.node(node, _local(center, d, side * rng.randf_range(15.0, 24.0), 0.0), Vector3(0, route.yaw(d), 0))
		var wall := MK.mat(colors[rng.randi() % colors.size()], 0.9)
		MK.box(house, Vector3(6, 3, 7), Vector3(0, 1.5, 0), wall)
		var prism := PrismMesh.new()
		prism.size = Vector3(6.8, 2.2, 7.6)
		MK.inst(house, prism, Vector3(0, 4.1, 0), MK.mat(Color(0.35, 0.12, 0.1), 0.8))
		MK.box(house, Vector3(0.5, 1.4, 0.5), Vector3(1.4, 4.8, 1.5), MK.mat(Color(0.4, 0.18, 0.14)))
		var lit := MK.mat(Color(1.0, 0.82, 0.45), 0.5, 0.0, 1.2)
		for z in [-2.0, 2.0]:
			MK.box(house, Vector3(0.1, 1.0, 1.0), Vector3(-side * 3.02, 1.7, z), lit)

func _build_posts(node: Node3D, center: Vector2, d0: float) -> void:
	var white := MK.mat(Color(0.9, 0.9, 0.9))
	var red := MK.mat(Color(0.9, 0.15, 0.1), 0.4, 0.0, 0.8)
	for i in range(4):
		for side in [-6.3, 6.3]:
			var p := _local(center, d0 + i * 25.0, side, 0.45)
			MK.box(node, Vector3(0.12, 0.9, 0.12), p, white)
			MK.box(node, Vector3(0.13, 0.14, 0.13), p + Vector3(0, 0.3, 0), red)
	if int(d0 / CHUNK) % 3 == 0:
		var pole := _local(center, d0 + 40.0, -12.0, 0.0)
		MK.cyl(node, 0.12, 9.0, pole + Vector3(0, 4.5, 0), MK.mat(Color(0.3, 0.22, 0.15)))
		MK.box(node, Vector3(1.6, 0.1, 0.1), pole + Vector3(0, 8.6, 0), MK.mat(Color(0.2, 0.2, 0.2)), Vector3(0, route.yaw(d0), 0))

# Знак лицом к водителю, едущему вперёд.
func _sign(node: Node3D, center: Vector2, d: float, text: String, bg: Color) -> void:
	var post := MK.node(node, _local(center, d, 7.6, 0.0), Vector3(0, route.yaw(d) + PI, 0))
	var width := maxf(2.2, text.length() * 0.27)
	MK.cyl(post, 0.07, 2.4, Vector3(0, 1.2, 0), MK.mat(Color(0.5, 0.5, 0.55), 0.4, 0.8))
	MK.box(post, Vector3(width, 0.9, 0.08), Vector3(0, 2.6, 0), MK.mat(bg, 0.5))
	MK.label(post, text, Vector3(0, 2.6, 0.06), 0.36)

func _build_signs(node: Node3D, center: Vector2, d0: float) -> void:
	for c in route.cities:
		if c["d"] >= d0 and c["d"] < d0 + CHUNK:
			_sign(node, center, c["d"], c["name"], Color(0.05, 0.25, 0.6))
	for p in pois:
		var before: float = p["d"] - 300.0
		if before >= d0 and before < d0 + CHUNK:
			var what := "АЗС" if p["type"] == "gas" else "СТО"
			_sign(node, center, before, "%s  300 м →" % what, Color(0.05, 0.4, 0.2))
	if int(d0 / CHUNK) % 10 == 5:
		var last: Dictionary = route.cities[route.cities.size() - 1]
		var km := int(route.real_km(maxf(last["d"] - d0, 0.0)))
		_sign(node, center, d0 + 20.0, "С.-Петербург  %d км" % km, Color(0.05, 0.25, 0.6))

# Площадка справа от дороги. Локальная +X смотрит на дорогу, +Z вперёд.
func _lot(node: Node3D, center: Vector2, d: float) -> Node3D:
	var lot := MK.node(node, _local(center, d, 14.0, 0.0), Vector3(0, route.yaw(d), 0))
	MK.box(lot, Vector3(16.4, 0.02, 34), Vector3(0, 0.001, 0), MK.mat(Color(0.3, 0.3, 0.31), 0.9))
	return lot

func _solid(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	MK.box(parent, size, pos, material)
	var body := StaticBody3D.new()
	parent.add_child(body)
	MK.body_box(body, size, pos)

func _build_gas(node: Node3D, center: Vector2, poi: Dictionary) -> void:
	var lot := _lot(node, center, poi["d"])
	var red := MK.mat(Color(0.75, 0.08, 0.08), 0.4)
	var white := MK.mat(Color(0.92, 0.92, 0.9), 0.5)
	for x in [-3.8, 3.8]:
		for z in [-3.0, 3.0]:
			_solid(lot, Vector3(0.25, 4.6, 0.25), Vector3(x, 2.3, z), white)
	MK.box(lot, Vector3(9, 0.6, 9), Vector3(0, 4.8, 0), red)
	MK.box(lot, Vector3(8.4, 0.05, 8.4), Vector3(0, 4.47, 0), MK.mat(Color(1, 0.96, 0.85), 0.5, 0.0, 1.5))
	for z in [-2.0, 2.0]:
		_solid(lot, Vector3(0.6, 1.6, 0.9), Vector3(-2.6, 0.8, z), red)
		MK.box(lot, Vector3(0.05, 0.3, 0.5), Vector3(-2.28, 1.3, z), MK.mat(Color(0.2, 0.9, 0.4), 0.3, 0.0, 1.0))
		MK.label(lot, "АИ-95\n62 ₽", Vector3(-2.27, 0.75, z), 0.16, Color.WHITE, Vector3(0, PI / 2, 0))
		MK.area(lot, "pump", "Заправочный пистолет (+10 л)", "out", Vector3(1.0, 1.8, 1.3), Vector3(-2.6, 0.9, z))
	_solid(lot, Vector3(4, 3.4, 10), Vector3(-6.2, 1.7, 9.0), white)
	MK.box(lot, Vector3(4.2, 0.5, 10.2), Vector3(-6.2, 3.5, 9.0), red)
	MK.box(lot, Vector3(0.1, 2.2, 1.4), Vector3(-4.16, 1.1, 8.0), MK.mat(Color(0.4, 0.7, 0.9, 0.5), 0.1))
	MK.label(lot, "МАГАЗИН", Vector3(-4.1, 2.7, 9.0), 0.6, Color(1, 0.85, 0.2), Vector3(0, PI / 2, 0))
	MK.area(lot, "shop", "Войти в магазин", "out", Vector3(0.6, 2.4, 2.0), Vector3(-4.0, 1.2, 8.0))
	_solid(lot, Vector3(0.3, 7, 2.6), Vector3(6.8, 3.5, -15.0), red)
	MK.label(lot, str(poi["name"]), Vector3(6.8, 7.6, -15.0), 0.9, Color.WHITE, Vector3(0, PI, 0))

func _build_service(node: Node3D, center: Vector2, poi: Dictionary) -> void:
	var lot := _lot(node, center, poi["d"])
	var blue := MK.mat(Color(0.12, 0.25, 0.45), 0.6, 0.2)
	_solid(lot, Vector3(0.4, 4.5, 12), Vector3(-7.8, 2.25, 0), blue)
	_solid(lot, Vector3(7, 4.5, 0.4), Vector3(-4.5, 2.25, 6.2), blue)
	_solid(lot, Vector3(7, 4.5, 0.4), Vector3(-4.5, 2.25, -6.2), blue)
	MK.box(lot, Vector3(7.4, 0.3, 13), Vector3(-4.4, 4.65, 0), blue)
	MK.label(lot, str(poi["name"]), Vector3(-0.9, 5.3, 0), 0.8, Color(1, 0.85, 0.2), Vector3(0, PI / 2, 0))
	for z in [-3.0, -2.2, -1.4]:
		MK.cyl(lot, 0.45, 0.3, Vector3(-6.8, 0.2, z), MK.mat(Color(0.05, 0.05, 0.05), 0.9))
	_solid(lot, Vector3(0.8, 1.0, 2.2), Vector3(-7.0, 0.5, 2.5), MK.mat(Color(0.6, 0.1, 0.1), 0.5, 0.3))
	MK.area(lot, "service", "Мастер СТО", "out", Vector3(1.2, 1.8, 2.4), Vector3(-7.0, 0.9, 2.5))
	MK.cyl(lot, 0.22, 1.1, Vector3(-6.0, 0.75, 2.5), MK.mat(Color(0.1, 0.3, 0.6), 0.9))
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	MK.inst(lot, head, Vector3(-6.0, 1.5, 2.5), MK.mat(Color(0.8, 0.6, 0.45)))
