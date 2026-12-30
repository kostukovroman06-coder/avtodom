extends CanvasLayer
# Интерфейс: приборная строка, сенсорные кнопки, меню, магазин, капли на стекле.

signal command(name: String)

const DROPS := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform float wipe = 0.0;
uniform float dark = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 g = UV * vec2(34.0, 20.0);
	vec2 id = floor(g);
	float r = hash(id);
	vec2 c = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.6 + 0.2;
	float born = fract(TIME * (0.12 + r * 0.2) + r);
	float drop = smoothstep(0.22 * r + 0.06, 0.02, length(fract(g) - c));
	float life = smoothstep(0.0, 0.3, born);
	float a = drop * life * step(0.45, r) * amount * 0.55;
	if (wipe > 0.5 && UV.y < 0.72) { a *= fract(TIME * 0.8 - UV.x * 0.3); }
	vec3 col = mix(vec3(0.0), vec3(0.75, 0.85, 1.0), step(dark, a));
	COLOR = vec4(col, max(a, dark));
}
"""

var held := {}
var pads := {}
var drive_pad: Control
var walk_pad: Control
var info: Label
var toast: Label
var toast_left := 0.0
var panel: PanelContainer
var panel_box: VBoxContainer
var top_box: HBoxContainer
var context := {}
var drops: ShaderMaterial
var touch := false

func _ready() -> void:
	touch = DisplayServer.is_touchscreen_available()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = DROPS
	drops = ShaderMaterial.new()
	drops.shader = shader
	rect.material = drops
	add_child(rect)

	info = _label(22)
	info.position = Vector2(16, 10)
	add_child(info)
	toast = _label(28)
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 112
	toast.offset_bottom = 160
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(toast)

	top_box = HBoxContainer.new()
	top_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_box.offset_left = -12
	top_box.offset_right = -12
	top_box.offset_top = 10
	top_box.add_theme_constant_override("separation", 8)
	add_child(top_box)
	for item in [["cab", "За руль"], ["next", "Дальше по салону"], ["exit", "Выйти"], ["view", "Камера"], ["menu", "Меню"]]:
		context[item[0]] = _button(top_box, item[1], item[0])

	drive_pad = _layer()
	_pad(drive_pad, "left", "◄", Control.PRESET_BOTTOM_LEFT, Vector2(20, -150), Vector2(140, 130))
	_pad(drive_pad, "right", "►", Control.PRESET_BOTTOM_LEFT, Vector2(175, -150), Vector2(140, 130))
	_pad(drive_pad, "brake", "ТОРМОЗ", Control.PRESET_BOTTOM_RIGHT, Vector2(-315, -140), Vector2(140, 120))
	_pad(drive_pad, "gas", "ГАЗ", Control.PRESET_BOTTOM_RIGHT, Vector2(-160, -200), Vector2(140, 180))
	walk_pad = _layer()
	_pad(walk_pad, "fwd", "▲", Control.PRESET_BOTTOM_LEFT, Vector2(115, -230), Vector2(100, 100))
	_pad(walk_pad, "back", "▼", Control.PRESET_BOTTOM_LEFT, Vector2(115, -120), Vector2(100, 100))
	_pad(walk_pad, "sleft", "◄", Control.PRESET_BOTTOM_LEFT, Vector2(10, -120), Vector2(100, 100))
	_pad(walk_pad, "sright", "►", Control.PRESET_BOTTOM_LEFT, Vector2(220, -120), Vector2(100, 100))

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.95)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 6)
	panel.add_child(panel_box)
	panel.visible = false
	add_child(panel)
	State.message.connect(show_toast)

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _pad(parent: Control, id: String, text: String, preset: int, offset: Vector2, size: Vector2) -> void:
	var p := Panel.new()
	p.set_anchors_preset(preset)
	p.offset_left = offset.x
	p.offset_top = offset.y
	p.offset_right = offset.x + size.x
	p.offset_bottom = offset.y + size.y
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.14)
	style.set_corner_radius_all(20)
	p.add_theme_stylebox_override("panel", style)
	var l := _label(26)
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	parent.add_child(p)
	pads[id] = p

func _button(parent: Control, text: String, cmd: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(90, 56)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func(): command.emit(cmd))
	parent.add_child(b)
	return b

func open_panel(title: String, items: Array) -> void:
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	var head := _label(30)
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	panel_box.add_child(grid)
	for item in items:
		var b := _button(grid, item[1], item[0])
		b.custom_minimum_size = Vector2(380, 56)
	_button(panel_box, "Закрыть", "close")
	panel.visible = true

func close_panel() -> void:
	panel.visible = false

func is_over_ui(pos: Vector2) -> bool:
	if panel.visible:
		return true
	for b in top_box.get_children():
		if b.visible and b.get_global_rect().has_point(pos):
			return true
	return pad_at(pos) != ""

func pad_at(pos: Vector2) -> String:
	for id in pads:
		var p: Control = pads[id]
		if p.is_visible_in_tree() and p.get_global_rect().has_point(pos):
			return id
	return ""

func pressed(id: String) -> bool:
	return held.values().has(id)

func set_mode(mode: String) -> void:
	drive_pad.visible = touch and (mode == "driver" or mode == "chase")
	walk_pad.visible = touch and mode == "walk"
	context["cab"].visible = mode != "driver"
	context["next"].visible = mode == "salon"
	context["exit"].visible = mode == "driver" or mode == "salon"
	context["view"].visible = mode != "walk"
	held.clear()

func show_toast(text: String) -> void:
	toast.text = text
	toast_left = 3.5

func _process(delta: float) -> void:
	toast_left -= delta
	toast.modulate.a = clampf(toast_left, 0.0, 1.0)
	for id in pads:
		pads[id].modulate = Color(1.6, 1.6, 1.0) if pressed(id) else Color.WHITE
