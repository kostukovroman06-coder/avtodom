extends Node
# Проверка на сервере сборки: прогоняет основные действия и делает снимки.
# Запуск: godot -- --autotest

var game
var dir := ""
var failures := 0

func _ready() -> void:
	dir = OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("SHOT ", name)

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

# Нажатие на зону через настоящий луч из камеры.
func _tap(area_action: String) -> bool:
	for a in game.find_children("*", "Area3D", true, false):
		if a.get_meta("action", "") == area_action:
			var p: Vector3 = a.global_position
			if game.camera.is_position_behind(p):
				return false
			game._interact(game.camera.unproject_position(p))
			return true
	return false

func _run() -> void:
	var camper = game.camper
	State.new_game()
	game.weather.set_kind(0)
	await _wait(3.0)
	await _shot("1_cab")
	var y: float = camper.global_position.y
	_check(y > 0.3 and y < 1.2, "автодом стоит на колёсах, y=%.2f" % y)

	_tap("ignition")
	await _wait(0.3)
	_check(camper.engine_on, "зажигание нажимается в кабине")
	_tap("gear:3")
	_tap("handbrake")
	await _wait(0.3)
	_check(camper.gear == 3, "передача D нажимается, gear=%d" % camper.gear)
	_check(not camper.handbrake, "ручник снимается нажатием")
	camper.gear = 3
	camper.handbrake = false
	camper.engine_on = true
	var start: float = State.distance
	game.bot = {"throttle": 1.0}
	await _wait(6.0)
	print("скорость %.1f км/ч, пройдено %.1f м, высота %.2f" % [camper.speed_kmh, State.distance - start, camper.global_position.y])
	_check(State.distance - start > 15.0, "машина едет вперёд")
	await _shot("2_driving")
	game._on_command("view")
	await _wait(1.0)
	await _shot("3_chase")
	game.bot = {"brake": 1.0}
	await _wait(6.0)
	_check(camper.speed_kmh < 3.0, "машина тормозит, %.1f км/ч" % camper.speed_kmh)
	game.bot = {}
	camper.handbrake = true

	game._set_mode("salon")
	await _wait(1.0)
	await _shot("4_salon")
	game._exit_vehicle()
	await _wait(1.0)
	camper.act("hood")
	State.flat_wheel = 0
	await _wait(1.5)
	await _shot("5_outside")

	for p in game.world.pois:
		if p["type"] == "gas":
			game._place_camper(p["d"], 12.5)
			break
	game._set_mode("chase")
	await _wait(2.0)
	await _shot("6_gas")

	State.hour = 23.0
	camper.lights = 2
	game.weather.set_kind(2)
	game._set_mode("driver")
	await _wait(4.0)
	await _shot("7_night")
	print("FPS ", Engine.get_frames_per_second())
	print("AUTOTEST DONE, failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)
