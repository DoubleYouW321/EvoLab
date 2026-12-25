extends Control

const Model = preload("res://model.gd")
var world: Model
var zoom := 1.0
var offset := Vector2.ZERO
var glow_texture: GradientTexture2D
var dust: Array[Vector3] = []
var dragging := false
var feedback := Vector2.ZERO
var pulse := 0.0

func _ready() -> void:
	clip_contents = true
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0, 0.24, 0.56, 1])
	grad.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.68), Color(1,1,1,0.19), Color.TRANSPARENT])
	glow_texture = GradientTexture2D.new()
	glow_texture.gradient = grad
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1, 0.5)
	glow_texture.width = 256
	glow_texture.height = 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 89
	for i in 550:
		dust.append(Vector3(rng.randf() * size.x, rng.randf() * size.y, rng.randf()))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		if not event.pressed:
			return
		var point: Vector2 = (event.position - offset) / zoom
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit := world.nearest(point)
			if hit:
				world.selected = hit
			else:
				world.feed(point)
				feedback = point
				pulse = 1
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.16 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16), 1, 4)
			offset = event.position - point * zoom
	elif event is InputEventMouseMotion and dragging:
		offset += event.relative
	offset = offset.clamp(size * (1.0 - zoom), Vector2.ZERO)

func _process(delta: float) -> void:
	pulse = maxf(0, pulse - 2 * delta)
	queue_redraw()

func halo(pos: Vector2, radius: float, color: Color) -> void:
	var half_size := Vector2.ONE * radius
	draw_texture_rect(glow_texture, Rect2(pos - half_size, 2 * half_size), false, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("06141e"))
	draw_set_transform(offset, 0, Vector2.ONE * zoom)
	var t := world.ticks * Model.STEP
	halo(Vector2(230, 160), 530, Color("0d494b99"))
	halo(Vector2(830, 460), 490, Color("1a365f99"))
	halo(Vector2(520, 670), 330, Color("10433d66"))
	for p in dust:
		var pos := Vector2(p.x + sin(p.y + t * 0.3) * 4, p.y + cos(p.x + t * 0.17) * 8)
		if p.z > 0.94:
			halo(pos, 18 + 30 * sin(p.x) ** 2, Color(0.27,0.67,0.82,0.07))
		else:
			draw_circle(pos, 0.4 + p.z, Color(0.58,0.86,0.91,0.22 * p.z))
	for x in range(30, 1100, 80):
		for y in range(30, 710, 80):
			var pos := Vector2(x, y)
			draw_line(pos - Vector2(3,0), pos + Vector2(3,0), Color("7ed9f21c"))
			draw_line(pos - Vector2(0,3), pos + Vector2(0,3), Color("7ed9f21c"))
	for p in world.food:
		var r := 2.45 + sin(p.x + t * 1.8) * 0.55
		halo(p, r * 5.2, Color("a6f86355"))
		draw_circle(p, r, Color("cff88a"), true, -1, true)
		draw_circle(p + Vector2(-0.4,-0.6), r * 0.45, Color("f6ffd4"))
	if pulse > 0:
		draw_arc(feedback, 62 - 50 * pulse, 0, TAU, 60, Color(0.75,1,0.5,pulse), 1.5, true)
	for c in world.cells:
		draw_set_transform(offset + c.pos * zoom, c.angle, Vector2.ONE * zoom)
		specimen(c, t)
	if world.selected:
		var c := world.selected
		draw_set_transform(offset + c.pos * zoom, 0, Vector2.ONE)
		var r := c.radius * zoom * 1.2 + 11
		for i in 4:
			var a := PI * 0.5 * i + PI * 0.25
			draw_arc(Vector2.ZERO, r, a - 0.39, a + 0.39, 20, Color("ddfffb"), 2, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	draw_line(Vector2(28,671), Vector2(98,671), Color("abd1dc"), 2)
	for x in [28,98]:
		draw_line(Vector2(x,667), Vector2(x,675), Color("abd1dc"), 2)
	draw_string(font, Vector2(109,676), "%.1f×" % zoom, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("abd1dc"))

# All shapes are local to the cell, so zooming preserves the membrane detail.
func specimen(c: Model.Cell, t: float) -> void:
	var phase := c.id * 3.78 + t * 2.5
	var r := c.radius * (1 + 0.035 * sin(phase) + 0.13 * c.meal)
	var col := Color.from_hsv(c.hue, 0.66, 1.0)
	var pale := col.lerp(Color.WHITE, 0.44)
	halo(Vector2.ZERO, r * 2.45, Color(col, 0.19 + c.meal * 0.22))
	for tail in (1 if c.family % 3 else 2):
		var prev := Vector2(-r * 0.72, 0)
		for j in range(1, 18):
			var f := j / 17.0
			var wave := sin(phase * 2.2 - f * 7 + tail * PI) * (0.09 + f * 0.3)
			var pos := r * Vector2(-0.72 - f * 2.25, wave + tail * 0.3)
			draw_line(prev, pos, Color(col, 0.8 - f * 0.63), maxf(0.55, r * 0.11 * (1.0 - f)), true)
			prev = pos
	var rim := PackedVector2Array()
	for j in 48:
		var a := TAU * j / 48
		var amp := 1 + sin(3 * a + phase) * 0.062 + cos(5 * a - phase * 0.65) * 0.041
		var p := Vector2(cos(a) * 1.1, sin(a) * (0.76 + 0.06 * (c.family % 4))) * r * amp
		rim.append(p)
		if c.family % 2 == 0 and j % 2 == 0:
			draw_line(p, p.rotated(sin(phase + a * 4) * 0.08) * 1.18, Color(pale,0.56), 0.85, true)
	draw_colored_polygon(rim, Color("0b202e").lerp(col, 0.24))
	halo(Vector2(0, r * 0.24), r * 1.2, Color(col, 0.54))
	rim.append(rim[0])
	draw_polyline(rim, Color(col, 0.48), r * 0.2, true)
	draw_polyline(rim, pale, 1.15, true)
	var nucleus := Vector2(0.15, -0.1) * r
	draw_circle(nucleus, r * 0.42, Color(col, 0.79), true, -1, true)
	draw_circle(nucleus, r * 0.33, Color("0b192e").lerp(col, 0.23), true, -1, true)
	draw_circle(nucleus + Vector2(0.08,-0.05) * r, r * 0.14, pale, true, -1, true)
	for i in 8:
		var p := Vector2.from_angle(i * 2.4 + phase * 0.05) * (0.58 + 0.12 * sin(i * 5.0)) * r
		draw_circle(p, (0.045 + 0.024 * (i % 3)) * r, Color(pale,0.8), true, -1, true)
