extends Node
# Весь звук синтезируется в коде: мотор, дорога, дождь, радио, клаксон.

const RATE := 22050.0
const SONGS := [
	[],
	[220.0, 277.2, 329.6, 277.2, 246.9, 311.1, 370.0, 311.1],
	[196.0, 233.1, 293.7, 349.2, 293.7, 233.1, 174.6, 220.0],
	[329.6, 392.0, 440.0, 493.9, 440.0, 392.0, 293.7, 329.6],
]

var _playback: AudioStreamGeneratorPlayback
var _one: AudioStreamPlayer
var _engine_on := false
var _rpm := 0.0
var _speed := 0.0
var _radio := 0
var rain := 0.0
var _phase := 0.0
var _radio_phase := 0.0
var _radio_time := 0.0
var _low := 0.0
var _rng := RandomNumberGenerator.new()
var _click: AudioStreamWAV
var _horn: AudioStreamWAV
var _starter: AudioStreamWAV

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.12
	var player := AudioStreamPlayer.new()
	player.stream = gen
	add_child(player)
	player.play()
	_playback = player.get_stream_playback()
	_one = AudioStreamPlayer.new()
	_one.max_polyphony = 4
	add_child(_one)
	_click = _wav(0.04, func(t): return sin(t * TAU * 900.0) * exp(-t * 120.0))
	_horn = _wav(0.5, func(t): return (signf(sin(t * TAU * 350.0)) + signf(sin(t * TAU * 440.0))) * 0.2)
	_starter = _wav(0.8, func(t): return sin(t * TAU * 70.0) * (0.6 + 0.4 * signf(sin(t * TAU * 11.0))) * 0.5)

func _wav(seconds: float, f: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var v: float = f.call(i / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 20000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.data = data
	return w

func _play(s: AudioStream) -> void:
	_one.stream = s
	_one.play()

func click() -> void:
	_play(_click)

func horn() -> void:
	_play(_horn)

func starter() -> void:
	_play(_starter)

func set_engine(on: bool, rpm: float, speed: float) -> void:
	_engine_on = on
	_rpm = rpm
	_speed = speed

func set_radio(station: int) -> void:
	_radio = station
	_radio_time = 0.0

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	var freq := maxf(_rpm, 400.0) / 30.0
	var song: Array = SONGS[_radio]
	for i in range(frames):
		var noise := _rng.randf() * 2.0 - 1.0
		_low = _low * 0.92 + noise * 0.08
		var v := _low * clampf(_speed / 100.0, 0.0, 1.0) * 0.5 + noise * rain * 0.05
		if _engine_on:
			_phase = fmod(_phase + freq / RATE, 1.0)
			v += (sin(_phase * TAU) + 0.5 * sin(_phase * TAU * 2.0) + 0.3 * (_phase - 0.5)) * 0.12
		if not song.is_empty():
			_radio_time += 1.0 / RATE
			var note: float = song[int(_radio_time * 3.0) % song.size()]
			_radio_phase = fmod(_radio_phase + note / RATE, 1.0)
			var env := 1.0 - fmod(_radio_time * 3.0, 1.0)
			v += (sin(_radio_phase * TAU) + 0.25 * sin(_radio_phase * TAU * 3.0)) * env * 0.09
		_playback.push_frame(Vector2(v, v))
