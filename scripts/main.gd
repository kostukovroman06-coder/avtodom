extends Node3D
# Связывает мир, автодом, камеру, управление и события поездки.

const MK = preload("res://scripts/meshkit.gd")
const Route = preload("res://scripts/route.gd")
const World = preload("res://scripts/world.gd")
const Weather = preload("res://scripts/weather.gd")
const Camper = preload("res://scripts/camper.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Hud = preload("res://scripts/hud.gd")

const SALON_SPOTS := [
	[Vector3(-0.1, 1.75, 0.85), 0.0, -0.45],
	[Vector3(-0.25, 1.75, -0.75), -2.2, -0.55],
	[Vector3(0.1, 1.75, -1.3), 2.36, -0.45],
]

var route
var world
var weather
var camper
var traffic
var hud
var camera: Camera3D
var player: CharacterBody3D
var mode := "driver"
var outside_view := false
var yaw := 0.0
var pitch := 0.0
var salon_spot := 0
var chase_pos := Vector3.ZERO
var save_left := 15.0
var last_gpos := Vector2.ZERO
var next_flat := 0.0
var next_fuse := 0.0
var last_city := ""
var drag_start := {}
var mouse_down := Vector2.ZERO
var mouse_dragged := false
var bot := {}

func _ready() -> void:
	randomize()
	route = Route.new()
	route.load_file("res://data/route.json")
	world = World.new()
	add_child(world)
	world.setup(route)
	weather = Weather.new()
	add_child(weather)
	var month: int = Time.get_date_dict_from_system()["month"]
	_set_season(month == 12 or month <= 2)
	State.distance = clampf(State.distance, 20.0, route.length - 20.0)
	camper = Camper.new()
	add_child(camper)
	camper.wants_view.connect(_set_mode)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	player.add_child(shape)
	add_child(player)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hud = Hud.new()
	add_child(hud)
	hud.command.connect(_on_command)
	_place_camper(State.distance, 1.9)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(route, world, State.distance)
	weather.set_quality(State.quality_high)
	next_flat = State.distance + randf_range(5000.0, 11000.0)
	next_fuse = State.distance + randf_range(9000.0, 20000.0)
	last_city = str(route.next_city(State.distance)["name"])
	_set_mode("driver")
	State.say("Москва → Санкт-Петербург. Поставь D, сними ручник и поезжай")
	if OS.get_cmdline_user_args().has("--autotest"):
		var test = load("res://scripts/autotest.gd").new()
		test.game = self
		add_child(test)

func _set_season(winter: bool) -> void:
	weather.winter = winter
	world.set_winter(winter)

# Ставит автодом на трассу (side > 0 — правая полоса).
func _place_camper(d: float, side: float) -> void:
	var g: Vector2 = route.point(d, side)
	var delta: Vector2 = g - world.origin
	world.shift(delta)
	camper.freeze = false
	camper.global_transform = Transform3D(Basis(Vector3.UP, route.yaw(d)), Vector3(0, 0.75, 0))
	camper.linear_velocity = Vector3.ZERO
	camper.angular_velocity = Vector3.ZERO
	camper.handbrake = true
	State.distance = d
	last_gpos = g
	chase_pos = Vector3.ZERO
	world.update_around(d, 100)

func _set_mode(to: String) -> void:
	if to == "driver" and mode == "walk" and player.global_position.distance_to(camper.global_position) > 5.0:
		State.say("Подойди к машине")
		return
	mode = to
	yaw = 0.0
	pitch = 0.0
	if to == "driver":
		pitch = -0.36
	elif to == "salon":
		yaw = SALON_SPOTS[salon_spot][1] - PI
		pitch = SALON_SPOTS[salon_spot][2]
	player.process_mode = Node.PROCESS_MODE_INHERIT if to == "walk" else Node.PROCESS_MODE_DISABLED
	hud.set_mode(to)

func _exit_vehicle() -> void:
	if camper.speed_kmh > 2.0:
		State.say("Сначала остановись")
		return
	var from_salon := mode == "salon"
	if from_salon:
		camper.door_open = true
	var local := Vector3(-2.1, 0.0, 0.25) if from_salon else Vector3(2.1, 0.0, 1.5)
	var pos: Vector3 = camper.global_transform * local
	pos.y = 0.05
	player.global_position = pos
	player.velocity = Vector3.ZERO
	_set_mode("walk")
	var to_car: Vector3 = camper.global_position - pos
	yaw = atan2(-to_car.x, -to_car.z)
	pitch = -0.2
	State.say("Ты вышел из машины")

func _on_command(cmd: String) -> void:
	Sound.click()
	match cmd:
		"view":
			if mode == "chase":
				_set_mode("driver")
			else:
				_set_mode("chase")
		"cab": _set_mode("driver")
		"exit": _exit_vehicle()
		"next":
			salon_spot = (salon_spot + 1) % SALON_SPOTS.size()
			_set_mode("salon")
		"menu": _open_menu()
		"close": hud.close_panel()
		"quality":
			State.quality_high = not State.quality_high
			weather.set_quality(State.quality_high)
			_open_menu()
		"season":
			_set_season(not weather.winter)
			_refresh_chunks()
			_open_menu()
		"weather":
			weather.set_kind((weather.kind + 1) % 3)
		"review": Rustore.request_review()
		"tow": _tow()
		"unstick":
			mode = "driver"
			_place_camper(State.distance, 1.9)
			_set_mode("driver")
			hud.close_panel()
		"newgame":
			State.new_game()
			get_tree().reload_current_scene()
		"quit":
			State.save_game()
			get_tree().quit()
		_:
			if cmd.begins_with("buy:"):
				_buy(cmd.get_slice(":", 1))

func _refresh_chunks() -> void:
	for c in world.chunks.values():
		c.queue_free()
	world.chunks.clear()
	world.update_around(State.distance, 100)

func _open_menu() -> void:
	hud.open_panel("Автодом: Дорога", [
		["quality", "Графика: " + ("высокая" if State.quality_high else "быстрая")],
		["season", "Сезон: " + ("зима" if weather.winter else "лето")],
		["weather", "Сменить погоду"],
		["unstick", "Вернуть машину на дорогу"],
		["tow", "Эвакуатор до АЗС (5000 ₽)"],
		["review", "Оценить игру"],
		["newgame", "Начать заново"],
		["quit", "Сохранить и выйти"],
	])

func _tow() -> void:
	var target: Dictionary = {}
	for p in world.pois:
		if p["type"] == "gas" and p["d"] > State.distance:
			target = p
			break
	if target.is_empty():
		State.say("Впереди нет заправок")
		return
	State.money -= 5000.0
	State.battery = maxf(State.battery, 0.5)
	State.temp = 40.0
	_place_camper(target["d"], 12.5)
	mode = "driver"
	_set_mode("driver")
	hud.close_panel()
	State.say("Эвакуатор привёз к заправке")

func _buy(item: String) -> void:
	match item:
		"coolant":
			if State.pay(450.0): State.inventory["coolant"] += 1
		"oil":
			if State.pay(1900.0): State.inventory["oil"] += 1
		"fuse":
			if State.pay(150.0): State.inventory["fuse"] += 1
		"spare":
			if State.pay(6500.0): State.inventory["spare"] += 1
		"booster":
			if State.pay(3500.0): State.inventory["booster"] += 1
		"coffee":
			if State.pay(120.0): State.fatigue = maxf(State.fatigue - 0.3, 0.0)
		"meal":
			if State.pay(450.0): State.fatigue = maxf(State.fatigue - 0.5, 0.0)
		"repair":
			if State.pay(4000.0):
				State.oil = 1.0
				State.coolant = 1.0
				State.battery = 1.0
				State.fuse_ok = true
				State.flat_wheel = -1
				State.repair_stage = 0
				State.temp = 40.0
				State.say("Мастер всё починил")
	State.save_game()

func _interact(screen_pos: Vector2) -> void:
	if mode == "chase" or hud.panel.visible:
		return
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * (5.0 if mode == "walk" else 3.6)
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	for i in range(6):
		var query := PhysicsRayQueryParameters3D.create(from, to, 8, excluded)
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return
		var area: Area3D = hit["collider"]
		var zone: String = area.get_meta("zone")
		if zone == "both" or (zone == "out") == (mode == "walk"):
			_use(area)
			return
		excluded.append(hit["rid"])

func _use(area: Area3D) -> void:
	var action: String = area.get_meta("action")
	State.say(str(area.get_meta("title")))
	match action:
		"pump": _refuel()
		"shop":
			hud.open_panel("Магазин", [
				["buy:coolant", "Антифриз — 450 ₽"], ["buy:oil", "Масло — 1900 ₽"],
				["buy:fuse", "Предохранитель — 150 ₽"], ["buy:spare", "Запаска — 6500 ₽"],
				["buy:booster", "Пусковое устройство — 3500 ₽"], ["buy:coffee", "Кофе — 120 ₽"],
				["buy:meal", "Обед — 450 ₽"],
			])
		"service":
			if camper.global_position.distance_to(area.global_position) > 25.0:
				State.say("Сначала загони машину на площадку СТО")
			else:
				hud.open_panel("СТО", [["buy:repair", "Полное обслуживание — 4000 ₽"]])
		_: camper.act(action)

func _refuel() -> void:
	var nozzle: Vector3 = camper.global_position
	if nozzle.distance_to(player.global_position) > 14.0:
		State.say("Подгони машину ближе к колонке")
	elif camper.engine_on:
		State.say("Заглуши двигатель перед заправкой")
	elif not camper.fuel_open:
		State.say("Открой лючок бензобака (слева)")
	else:
		var litres := minf(10.0, State.TANK - State.fuel)
		if litres < 0.5:
			State.say("Бак полный")
		elif State.pay(litres * 62.0):
			State.fuel += litres
			Sound.click()
			State.say("Залито %d л. В баке %d л" % [int(round(litres)), int(State.fuel)])

# ---------- Ввод ----------

func _look(relative: Vector2) -> void:
	yaw -= relative.x * 0.005
	pitch = clampf(pitch - relative.y * 0.004, -1.3, 1.1)
	if mode == "driver":
		yaw = clampf(yaw, -2.4, 2.4)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var pad: String = hud.pad_at(event.position)
			if pad != "" and not hud.panel.visible:
				hud.held[event.index] = pad
			elif not hud.is_over_ui(event.position):
				drag_start[event.index] = [event.position, false]
		else:
			hud.held.erase(event.index)
			if drag_start.has(event.index):
				if not drag_start[event.index][1]:
					_interact(event.position)
				drag_start.erase(event.index)
	elif event is InputEventScreenDrag:
		if drag_start.has(event.index):
			if event.position.distance_to(drag_start[event.index][0]) > 18.0:
				drag_start[event.index][1] = true
			if drag_start[event.index][1]:
				_look(event.relative)

func _unhandled_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		if event.pressed:
			mouse_down = event.position
			mouse_dragged = false
		elif not mouse_dragged and event.button_index == MOUSE_BUTTON_LEFT:
			_interact(event.position)
	elif event is InputEventMouseMotion and event.button_mask != 0:
		if event.position.distance_to(mouse_down) > 6.0:
			mouse_dragged = true
		if mouse_dragged:
			_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: camper.act("ignition")
			KEY_L: camper.act("lights")
			KEY_Z: camper.act("turn_left")
			KEY_C: camper.act("turn_right")
			KEY_G: camper.act("hazard")
			KEY_H: camper.act("horn")
			KEY_X: camper.act("wipers")
			KEY_R: camper.act("radio")
			KEY_SPACE: camper.act("handbrake")
			KEY_1: camper.act("gear:0")
			KEY_2: camper.act("gear:1")
			KEY_3: camper.act("gear:2")
			KEY_4: camper.act("gear:3")
			KEY_V: _on_command("view")
			KEY_F:
				if mode == "walk":
					_set_mode("driver")
				else:
					_exit_vehicle()
			KEY_ESCAPE:
				if hud.panel.visible:
					hud.close_panel()
				else:
					_open_menu()

func _axis(key_a: int, key_b: int, pad: String) -> float:
	if Input.is_physical_key_pressed(key_a) or Input.is_physical_key_pressed(key_b) or hud.pressed(pad):
		return 1.0
	return 0.0

# ---------- Кадр ----------

func _physics_process(delta: float) -> void:
	var driving := mode == "driver" or mode == "chase"
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	if driving:
		throttle = _axis(KEY_W, KEY_UP, "gas")
		brake = _axis(KEY_S, KEY_DOWN, "brake")
		steer = _axis(KEY_A, KEY_LEFT, "left") - _axis(KEY_D, KEY_RIGHT, "right")
	if not bot.is_empty():
		throttle = bot.get("throttle", 0.0)
		brake = bot.get("brake", 0.0)
		steer = bot.get("steer", 0.0)
	camper.freeze = not driving and camper.linear_velocity.length() < 0.6
	camper.drive(throttle, brake, steer, delta)

	var g: Vector2 = world.origin + Vector2(camper.position.x, camper.position.z)
	var moved := g.distance_to(last_gpos)
	last_gpos = g
	camper.simulate(delta, moved, weather.outside_temp)
	State.distance = route.project_distance(g.x, g.y, State.distance)
	traffic.step(delta, State.distance, camper.linear_velocity.length())

	if Vector2(camper.position.x, camper.position.z).length() > 1200.0:
		var shift := Vector2(camper.position.x, camper.position.z)
		var v := Vector3(shift.x, 0, shift.y)
		world.shift(shift)
		camper.position -= v
		player.position -= v
		chase_pos -= v

	if mode == "walk":
		var input := Vector2(_axis(KEY_D, KEY_RIGHT, "sright") - _axis(KEY_A, KEY_LEFT, "sleft"),
			_axis(KEY_S, KEY_DOWN, "back") - _axis(KEY_W, KEY_UP, "fwd"))
		var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
		player.velocity.x = dir.x * 3.6
		player.velocity.z = dir.z * 3.6
		player.velocity.y -= 12.0 * delta
		player.move_and_slide()

func _process(delta: float) -> void:
	world.update_around(State.distance, 1)
	world.follow(camper.position)
	_update_camera(delta)
	weather.step(delta, camera.global_position)
	world.set_wet(weather.wetness)
	_events(delta)
	_update_hud()

func _update_camera(delta: float) -> void:
	var t: Transform3D = camper.global_transform
	if mode == "driver":
		var look := Basis(Vector3.UP, PI + yaw) * Basis(Vector3.RIGHT, pitch)
		camera.global_transform = Transform3D(t.basis * look, t * Camper.EYE)
	elif mode == "salon":
		var look := Basis(Vector3.UP, PI + yaw) * Basis(Vector3.RIGHT, pitch)
		var spot: Vector3 = SALON_SPOTS[salon_spot][0]
		camera.global_transform = Transform3D(t.basis * look, t * spot)
	elif mode == "walk":
		camera.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), player.global_position + Vector3(0, 1.65, 0))
	else:
		var forward: Vector3 = t.basis.z
		var heading := atan2(forward.x, forward.z) + yaw
		var want: Vector3 = t.origin + Vector3(-sin(heading) * 9.5, 3.8 - pitch * 5.0, -cos(heading) * 9.5)
		if chase_pos == Vector3.ZERO:
			chase_pos = want
		chase_pos = chase_pos.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
		camera.global_position = chase_pos
		camera.look_at(t.origin + Vector3(0, 1.6, 0))

func _events(delta: float) -> void:
	if camper.speed_kmh > 20.0:
		State.fatigue = minf(State.fatigue + delta / 1500.0, 1.0)
		if State.distance > next_flat and State.flat_wheel < 0:
			State.flat_wheel = randi() % 4
			State.repair_stage = 0
			next_flat = State.distance + randf_range(8000.0, 16000.0)
			State.say("Бабах! Пробито колесо. Остановись и включи аварийку")
		if State.distance > next_fuse and camper.lights > 0 and State.fuse_ok:
			State.fuse_ok = false
			next_fuse = State.distance + randf_range(12000.0, 24000.0)
			State.say("Свет погас: перегорел предохранитель")
	var city: Dictionary = route.next_city(State.distance)
	if str(city["name"]) != last_city:
		State.money += 2000.0
		State.say("Проехали: %s. Доставил посылку: +2000 ₽" % last_city)
		last_city = str(city["name"])
	if not State.finished and State.distance > route.length - 150.0:
		State.finished = true
		State.money += 20000.0
		State.say("Санкт-Петербург! Поездка пройдена, +20000 ₽")
		State.save_game()
		Rustore.request_review()
	save_left -= delta
	if save_left <= 0.0:
		save_left = 15.0
		State.save_game()

func _update_hud() -> void:
	var city: Dictionary = route.next_city(State.distance)
	var h := int(State.hour)
	var m := int((State.hour - h) * 60.0)
	hud.info.text = "%d км/ч   %s   %d ₽   %02d:%02d\nТопливо %d л   Масло %d%%   Антифриз %d%%   АКБ %d%%\nДо: %s %d км   Бодрость %d%%" % [
		int(camper.speed_kmh), Camper.GEARS[camper.gear], int(State.money), h, m,
		int(State.fuel), int(State.oil * 100), int(State.coolant * 100), int(State.battery * 100),
		city["name"], int(route.real_km(maxf(city["d"] - State.distance, 0.0))), int((1.0 - State.fatigue) * 100)]
	var glass: float = weather.precipitation if mode == "driver" else 0.0
	hud.drops.set_shader_parameter("amount", glass)
	hud.drops.set_shader_parameter("wipe", 1.0 if camper.wipers else 0.0)
	var sleepy := maxf(State.fatigue - 0.75, 0.0) * 3.0 * maxf(sin(Time.get_ticks_msec() / 900.0), 0.0)
	hud.drops.set_shader_parameter("dark", clampf(sleepy, 0.0, 0.9))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		State.save_game()
