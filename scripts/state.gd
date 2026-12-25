extends Node
# Состояние поездки и сохранение.

signal message(text: String)

const SAVE_PATH := "user://save.json"
const TANK := 70.0

var money: float = 15000.0
var fuel: float = 45.0
var coolant: float = 0.85
var oil: float = 0.8
var battery: float = 1.0
var fatigue: float = 0.0
var temp: float = 20.0
var distance: float = 30.0
var hour: float = 9.0
var fuse_ok: bool = true
var flat_wheel: int = -1
var repair_stage: int = 0
var finished: bool = false
var quality_high: bool = true
var inventory := {"spare": 1, "coolant": 1, "oil": 1, "fuse": 1, "booster": 0}

const KEYS := ["money", "fuel", "coolant", "oil", "battery", "fatigue", "temp", "distance",
	"hour", "fuse_ok", "flat_wheel", "repair_stage", "finished", "quality_high", "inventory"]

func _ready() -> void:
	load_game()

func say(text: String) -> void:
	message.emit(text)

func save_game() -> void:
	var data := {}
	for k in KEYS:
		data[k] = get(k)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in KEYS:
		if parsed.has(k):
			set(k, parsed[k])
	flat_wheel = int(flat_wheel)
	repair_stage = int(repair_stage)
	for item in inventory.keys():
		inventory[item] = int(inventory[item])

func new_game() -> void:
	money = 15000.0
	fuel = 45.0
	coolant = 0.85
	oil = 0.8
	battery = 1.0
	fatigue = 0.0
	temp = 20.0
	distance = 30.0
	hour = 9.0
	fuse_ok = true
	flat_wheel = -1
	repair_stage = 0
	finished = false
	inventory = {"spare": 1, "coolant": 1, "oil": 1, "fuse": 1, "booster": 0}
	save_game()

func pay(sum: float) -> bool:
	if money < sum:
		say("Не хватает денег: нужно %d ₽" % int(sum))
		return false
	money -= sum
	return true
