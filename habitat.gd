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
var placing := -1
var highlight := -1
var lineage := -1
var following := false
var overlay := false
var message := ""
var message_time := 0.0
signal inspected

func notify(s: String) -> void:
	message = s
	message_time = 2.2

func follow(on: bool) -> void:
	following = on and world.selected != null
	if following:
		zoom = maxf(1.9,zoom)
	else:
		zoom = 1
		offset = Vector2.ZERO

func reset_view() -> void:
	placing = -1
	highlight = -1
	lineage = -1
	pulse = 0
	message_time = 0
	dragging = false
	follow(false)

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
			if event.pressed:
				following = false
				placing = -1
		if not event.pressed:
			return
		var point: Vector2 = (event.position - offset) / zoom
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit := world.nearest(point)
			if placing >= 0:
				hit = world.spawn(placing,point)
				placing = -1
				if not hit:
					notify("Достигнут предел популяции")
					return
			if hit:
				world.selected = hit
				if lineage != -1: lineage = hit.family
				if event.double_click: follow(true)
				inspected.emit()
			else:
				if world.food.size() >= Model.FOOD_LIMIT: notify("Пища уже в избытке")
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
	message_time -= delta
	if not world.selected: following = false
	if following:
		offset = (size/2-world.selected.pos*zoom).clamp(size*(1.0-zoom),Vector2.ZERO)
	mouse_default_cursor_shape = Control.CURSOR_CROSS if placing >= 0 else Control.CURSOR_ARROW
	pulse = maxf(0, pulse - 2 * delta)
	queue_redraw()

func halo(pos: Vector2, radius: float, color: Color) -> void:
	var half_size := Vector2.ONE * radius
	draw_texture_rect(glow_texture, Rect2(pos - half_size, 2 * half_size), false, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("06141e"))
	draw_set_transform(offset, 0, Vector2.ONE * zoom)
	var t := world.ticks * Model.STEP
	halo(Model.SUN,630,Color("37877685"))
	halo(Model.COLD,660,Color("23448a99"))
	halo(Vector2(505,588),400,Color("11434466"))
	for i in 9:
		var x := 80.0+i*108+sin(i*2.7+t*0.17)*20
		var w := 35.0+25*cos(i*2.6)
		var beam := PackedVector2Array([Vector2(x,0),Vector2(x+w,0),Vector2(x+w-195,465),Vector2(x-310,465)])
		var shine := Color(0.39,0.89,0.86,0.045)
		draw_polygon(beam,PackedColorArray([shine,shine,Color.TRANSPARENT,Color.TRANSPARENT]))
	for p in dust:
		var base := Vector2(p.x,p.y)
		var pos := base+world.flow(base)*fposmod(t*0.55+p.z*8,3.8)
		if p.z > 0.94:
			halo(pos, 18 + 30 * sin(p.x) ** 2, Color(0.27,0.67,0.82,0.07))
		else:
			draw_circle(pos, 0.4 + p.z, Color(0.58,0.86,0.91,0.22 * p.z))
	for x in range(30, 1100, 80):
		for y in range(30, 710, 80):
			var pos := Vector2(x, y)
			draw_line(pos - Vector2(3,0), pos + Vector2(3,0), Color("7ed9f21c"))
			draw_line(pos - Vector2(0,3), pos + Vector2(0,3), Color("7ed9f21c"))
	for rock in Model.ROCKS: stone(rock)
	if overlay:
		for i in 22:
			for j in 15:
				var pos := Vector2(i*50+25,j*50+25)
				var warmth := clampf((world.heat(pos)-9)/26,0,1)
				halo(pos,76,Color("478fff32").lerp(Color("ff903532"),warmth))
				if i%2 == 0 and j%2 == 0:
					var v := world.flow(pos)*1.6
					if v.length() > 2:
						draw_line(pos,pos+v,Color("acf5ff88"),1.4,true)
						for a in [-0.5,0.5]:
							draw_line(pos+v,pos+v-v.normalized().rotated(a)*6,Color("acf5ff88"),1.3,true)
	for item in world.remains: debris(item)
	for p in world.food:
		var r := 2.45 + sin(p.x + t * 1.8) * 0.55
		halo(p, r * 5.2, Color("a6f86355"))
		draw_circle(p, r, Color("cff88a"), true, -1, true)
		draw_circle(p + Vector2(-0.4,-0.6), r * 0.45, Color("f6ffd4"))
	if pulse > 0:
		draw_arc(feedback, 62 - 50 * pulse, 0, TAU, 60, Color(0.75,1,0.5,pulse), 1.5, true)
	for c in world.cells:
		var center := offset+c.pos*zoom
		if not Rect2(Vector2.ZERO,size).grow(90*zoom).has_point(center): continue
		draw_set_transform(center,c.angle,Vector2.ONE*zoom)
		var match_kind := highlight == -1 or highlight == c.kind
		var match_line := lineage == -1 or lineage == c.family
		if match_kind and match_line:
			specimen(c,t)
			if highlight >= 0 or lineage >= 0:
				draw_arc(Vector2.ZERO,c.extent()*1.5,0,TAU,40,Color(Model.COLORS[c.kind],0.65),1.2,true)
		else:
			draw_circle(Vector2.ZERO,c.extent(),Color(Model.COLORS[c.kind],0.22),true,-1,true)
	if world.selected:
		var c := world.selected
		draw_set_transform(offset + c.pos * zoom, 0, Vector2.ONE)
		var r := c.extent() * zoom * 1.2 + 11
		for i in 4:
			var a := PI * 0.5 * i + PI * 0.25
			draw_arc(Vector2.ZERO, r, a - 0.39, a + 0.39, 20, Color("ddfffb"), 2, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	draw_line(Vector2(28,671), Vector2(98,671), Color("abd1dc"), 2)
	for x in [28,98]:
		draw_line(Vector2(x,667), Vector2(x,675), Color("abd1dc"), 2)
	draw_string(font, Vector2(109,676), "%.1f×" % zoom, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("abd1dc"))

	if placing >= 0:
		var cursor := get_local_mouse_position()
		draw_circle(cursor,19,Color(Model.COLORS[placing],0.25))
		draw_arc(cursor,19,0,TAU,32,Model.COLORS[placing],2,true)
	var tip := ""
	if overlay:
		var pt := ((get_local_mouse_position()-offset)/zoom).clamp(Vector2.ZERO,size)
		tip = "Вода  %.1f °C     •     Свет  %d %%     •     Течение  %.1f" % [world.heat(pt),world.light(pt)*100,world.flow(pt).length()]
	if message_time > 0: tip = message
	if placing >= 0: tip = "%s   •   Укажи место в воде   /   Esc — отмена" % Model.NAMES[placing]
	if tip != "":
		var w := font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		draw_rect(Rect2((size.x-w)/2-18,18,w+36,42),Color("091827ec"))
		draw_string(font,Vector2((size.x-w)/2,46),tip,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)

func stone(rock: Vector3) -> void:
	var center := Vector2(rock.x,rock.y)
	var rim := PackedVector2Array()
	halo(center+Vector2(7,12),rock.z*1.7,Color("010914cc"))
	for i in 10:
		var a := i*TAU/10
		rim.append(center+Vector2.from_angle(a)*rock.z*(0.95+0.045*sin(i*8+rock.x)))
	var peak := center+Vector2(-0.15,-0.23)*rock.z
	for i in 10:
		var a := rim[i]
		var b := rim[(i+1)%10]
		var shade := 0.5-0.42*sin(i*TAU/10+0.9)
		draw_colored_polygon(PackedVector2Array([peak,a,b]),Color("081324").lerp(Color("295064"),shade))
		draw_line(a,b,Color("395866"),1.1,true)
		if i >= 5:
			draw_circle(a.lerp(b,0.55),rock.z*0.065,Color("468b87"),true,-1,true)

func debris(item: Model.Remains) -> void:
	var f := minf(1,item.age)
	var col: Color = Model.COLORS[item.kind]
	if f < 1:
		draw_arc(item.pos,item.radius*(1+1.6*f),0,TAU,46,Color(col,1-f),2.5,true)
	if item.value <= 0: return
	halo(item.pos,20,Color("f9a26032"))
	for j in 9:
		var angle := j*2.4+item.age*0.13
		var p := item.pos+Vector2.from_angle(angle)*(4+j*0.8+sin(f*PI)*item.radius)
		draw_circle(p,1.3+0.5*(j%3),col.lerp(Color("ffac60"),f*0.86),true,-1,true)

# All shapes are local to the cell, so zooming preserves the membrane detail.
func specimen(c: Model.Cell, t: float) -> void:
	var phase := c.id * 3.78 + t * 2.5
	var r := c.extent() * (1 + 0.035 * sin(phase) + 0.13 * c.meal)
	var col: Color = Model.COLORS[c.kind].lerp(Color("a2aab9"),clampf((c.age-70)/30,0,0.55))
	col = col.lerp(Color("fff3db"),c.hit)
	var pale := col.lerp(Color.WHITE, 0.44)
	halo(Vector2.ZERO, r * 2.45, Color(col, 0.19 + c.meal * 0.22))
	for tail in c.tails:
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
		var amp := 1 + sin((3+c.shape) * a + phase) * (0.04+0.038*c.shape) + cos(5 * a - phase * 0.65) * 0.041
		var p := Vector2(cos(a) * (1.0+0.12*c.shape), sin(a) * (1.0-0.13*c.shape)) * r * amp
		rim.append(p)
		if c.spikes and j%6 == 0:
			draw_colored_polygon(PackedVector2Array([p.rotated(-0.15)*0.87,p*1.44,p.rotated(0.15)*0.87]),pale)
		if c.cilia and j % 2 == 0:
			draw_line(p, p.rotated(sin(phase + a * 4) * 0.08) * 1.18, Color(pale,0.56), 0.85, true)
	draw_colored_polygon(rim, Color("0b202e").lerp(col, 0.24))
	halo(Vector2(0, r * 0.24), r * 1.2, Color(col, 0.54))
	rim.append(rim[0])
	draw_polyline(rim, Color(col, 0.48), r * 0.2, true)
	draw_polyline(rim,pale,2.4 if c.shell else 1.15,true)
	if c.eye:
		draw_circle(Vector2(0.71*r,0),0.16*r,Color("172334"),true,-1,true)
		draw_circle(Vector2(0.75*r,0),0.095*r,Color("fff7c0"),true,-1,true)
	var nucleus := Vector2(0.15, -0.1) * r
	draw_circle(nucleus, r * 0.42, Color(col, 0.79), true, -1, true)
	draw_circle(nucleus, r * 0.33, Color("0b192e").lerp(col, 0.23), true, -1, true)
	draw_circle(nucleus + Vector2(0.08,-0.05) * r, r * 0.14, pale, true, -1, true)
	for i in 8:
		var p := Vector2.from_angle(i * 2.4 + phase * 0.05) * (0.58 + 0.12 * sin(i * 5.0)) * r
		draw_circle(p, (0.045 + 0.024 * (i % 3)) * r, Color(pale,0.8), true, -1, true)
