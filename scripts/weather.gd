extends Node3D
# Небо, солнце, смена дня и ночи, дождь и снег.

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var rain_fx: CPUParticles3D
var snow_fx: CPUParticles3D
var kind := 0          # 0 ясно, 1 пасмурно, 2 осадки
var winter := false
var wetness := 0.0
var precipitation := 0.0
var outside_temp := 18.0
var _left := 120.0

func _ready() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	rain_fx = _particles(900, 0.9, 16.0, Vector3(0.012, 0.45, 0.012), Color(0.7, 0.8, 0.95, 0.5))
	snow_fx = _particles(700, 4.0, 2.2, Vector3(0.045, 0.045, 0.045), Color(1, 1, 1, 0.9))
	snow_fx.spread = 25.0

func _particles(amount: int, life: float, speed: float, size: Vector3, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 28.0
	p.emission_ring_inner_radius = 4.5
	p.emission_ring_height = 2.0
	p.direction = Vector3.DOWN
	p.spread = 3.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = m
	p.mesh = mesh
	p.emitting = false
	add_child(p)
	return p

func set_quality(high: bool) -> void:
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_enabled = high and forward
	env.ssr_enabled = high and forward
	env.volumetric_fog_enabled = false
	env.glow_enabled = high
	sun.shadow_enabled = high
	get_viewport().scaling_3d_scale = 1.0 if high else 0.75

func set_kind(value: int) -> void:
	kind = value
	_left = 200.0

func step(delta: float, camera_pos: Vector3) -> void:
	State.hour = fmod(State.hour + delta / 75.0, 24.0)
	_left -= delta
	if _left <= 0.0:
		_left = randf_range(100.0, 260.0)
		kind = randi() % 3
		State.say(["Распогодилось", "Набежали тучи", "Пошёл снег" if winter else "Начался дождь"][kind])
	precipitation = move_toward(precipitation, 1.0 if kind == 2 else 0.0, delta * 0.25)
	wetness = move_toward(wetness, 1.0 if (kind == 2 and not winter) else 0.0, delta * 0.08)
	rain_fx.emitting = kind == 2 and not winter
	snow_fx.emitting = kind == 2 and winter
	rain_fx.position = camera_pos + Vector3(0, 8, 0)
	snow_fx.position = camera_pos + Vector3(0, 6, 0)

	var angle := (State.hour - 6.0) / 12.0 * PI
	var height := sin(angle)
	var day := clampf(height * 2.5 + 0.25, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(height) * 3.0, 0.0, 1.0)
	var cloud := 0.0 if kind == 0 else 1.0
	sun.rotation = Vector3(-maxf(asin(clampf(height, -1.0, 1.0)) * 0.8, 0.12), angle * 0.6 - 0.9, 0)
	sun.light_energy = maxf(day * (1.3 - cloud * 0.8) * (0.6 if winter else 1.0), 0.06)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.55, 0.3), dusk) if day > 0.05 else Color(0.5, 0.6, 1.0)
	var top := Color(0.2, 0.42, 0.75).lerp(Color(0.45, 0.48, 0.53), cloud)
	var horizon := Color(0.66, 0.76, 0.88).lerp(Color(0.62, 0.64, 0.67), cloud).lerp(Color(0.95, 0.5, 0.3), dusk * (1.0 - cloud))
	var night := Color(0.012, 0.018, 0.045)
	sky_mat.sky_top_color = night.lerp(top, day)
	sky_mat.sky_horizon_color = night.lerp(horizon, day)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = sky_mat.sky_horizon_color.darkened(0.6)
	env.fog_light_color = sky_mat.sky_horizon_color
	env.fog_density = 0.0025 + precipitation * 0.006
	env.ambient_light_color = Color(0.16, 0.2, 0.34).lerp(Color(0.62, 0.67, 0.76), day)
	env.ambient_light_energy = 0.7 if winter else 1.0
	outside_temp = (-12.0 if winter else 14.0) + day * 8.0 - cloud * 3.0
	Sound.rain = precipitation if not winter else 0.0
