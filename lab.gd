extends Node2D

const Model = preload("res://model.gd")
const Habitat = preload("res://habitat.gd")
const MINT := Color("58f3cd")
const TEXT := Color("e6f4fb")
const DIM := Color("94adbc")
const LINE := Color("233945")
const PANEL := Color("0d1c28")
const RATES := [1, 3, 8]

var world := Model.new(314)
var field := Habitat.new()
var normal := SystemFont.new()
var bold := SystemFont.new()
var paused := false
var speed := 1
var elapsed := 0.0
var buttons: Array[Button] = []
var confirm_reset := 0.0
var run_id := 1

func _ready() -> void:
	normal.font_names = PackedStringArray(["Segoe UI", "Arial"])
	bold.font_names = normal.font_names
	bold.font_weight = 700
	field.position = Vector2(0, 84)
	field.size = Model.SIZE
	field.world = world
	add_child(field)
	add_button(715, 20, 116, "Пауза", toggle_pause)
	for i in RATES.size():
		add_button(842 + i * 64, 20, 56, str(RATES[i]) + "×", set_rate.bind(RATES[i]))
	add_button(1248, 20, 164, "Новый мир", reset_world)
	style_buttons()

func box(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(10)
	return style

func add_button(x: int, y: int, w: int, caption: String, action: Callable) -> void:
	var b := Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,44)
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("pressed", box(Color("367365")))
	b.add_theme_stylebox_override("hover", box(Color("255663")))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.pressed.connect(action)
	add_child(b)
	buttons.append(b)

func style_buttons() -> void:
	buttons[0].text = "Запустить" if paused else "Пауза"
	buttons[4].text = "Сбросить мир?" if confirm_reset > 0 else "Новый мир"
	for i in buttons.size():
		var on: bool = (i == 0 and paused) or (i in [1,2,3] and speed == RATES[i-1] and not paused)
		buttons[i].add_theme_stylebox_override("normal", box(MINT if on else Color("19303e")))
		buttons[i].add_theme_color_override("font_color", PANEL if on else TEXT)

func toggle_pause() -> void:
	paused = not paused
	style_buttons()

func set_rate(rate: int) -> void:
	paused = false
	speed = rate
	style_buttons()

func reset_world() -> void:
	if confirm_reset <= 0:
		confirm_reset = 3
	else:
		run_id += 1
		world = Model.new(randi())
		field.world = world
		field.zoom = 1
		field.offset = Vector2.ZERO
		field.pulse = 0
		confirm_reset = 0
		elapsed = 0
		speed = 1
		paused = false
	style_buttons()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: toggle_pause()
			KEY_1: set_rate(1)
			KEY_2: set_rate(3)
			KEY_3: set_rate(8)
			KEY_F11:
				var win := get_window()
				win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _process(delta: float) -> void:
	if confirm_reset > 0:
		confirm_reset -= delta
		if confirm_reset <= 0:
			style_buttons()
	if not paused:
		elapsed += minf(delta, 0.15) * speed
		while elapsed >= Model.STEP:
			world.step()
			elapsed -= Model.STEP
	queue_redraw()

func label_at(x: float, y: float, s: String, sz: int = 18, color: Color = TEXT, heavy := false, right := false) -> void:
	var font: Font = bold if heavy else normal
	if right:
		x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(font, Vector2(x,y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, color)

func rule(y: int) -> void:
	draw_line(Vector2(1128,y), Vector2(1412,y), LINE)

func meter(y: int, caption: String, value: String, ratio: float, color: Color) -> void:
	label_at(1128, y, caption, 17, DIM)
	label_at(1412, y, value, 17, TEXT, true, true)
	draw_rect(Rect2(1128, y + 12, 284, 5), LINE)
	draw_rect(Rect2(1128, y + 12, 284 * clampf(ratio,0,1), 5), color)

func _draw() -> void:
	draw_rect(Rect2(0,0,1440,880), Color("091722"))
	draw_rect(Rect2(1100,84,340,710), PANEL)
	draw_line(Vector2(0,83), Vector2(1440,83), LINE)
	draw_line(Vector2(0,794), Vector2(1440,794), LINE)
	draw_line(Vector2(1100,84), Vector2(1100,794), LINE)
	for p in [Vector2(42,34),Vector2(57,48),Vector2(35,53)]:
		draw_circle(p, 9.5, MINT, false, 2.5, true)
		draw_circle(p, 3.5, MINT, true, -1, true)
	label_at(83, 53, "EvoLab", 32, TEXT, true)
	draw_line(Vector2(218,26),Vector2(218,58),LINE,2)
	label_at(244, 39, "Микромир", 20, TEXT, true)
	label_at(245, 60, "ЭТАП  01    /    МИР  %02d" % run_id, 13, DIM, true)
	var secs := int(world.ticks * Model.STEP)
	draw_circle(Vector2(552,42), 5, Color("f7c871") if paused else MINT, true, -1, true)
	label_at(570,50,"%02d:%02d:%02d" % [floori(secs / 3600.0), floori(secs / 60.0) % 60, secs % 60],23,TEXT,true)
	label_at(1128,128,"ПОПУЛЯЦИЯ",15,MINT,true)
	label_at(1128,181,str(world.cells.size()),44,TEXT,true)
	label_at(1412,175,"клеток",18,DIM,false,true)
	for j in 3:
		draw_line(Vector2(1128,202 + j * 30), Vector2(1412,202 + j * 30), LINE)
	var points := PackedVector2Array()
	var peak := maxf(45, world.history.max() * 1.15)
	for i in world.history.size():
		points.append(Vector2(1128 + 284.0 * i / maxi(1, world.history.size()-1), 262 - 60.0 * world.history[i] / peak))
	if points.size() > 1:
		draw_polyline(points, MINT, 2.3, true)
	draw_circle(points[-1], 4, MINT, true, -1, true)
	label_at(1128,292,"Делений",17,DIM)
	label_at(1412,292,str(world.births),17,TEXT,true,true)
	label_at(1128,321,"Макс. поколение",17,DIM)
	label_at(1412,321,str(world.max_generation),17,TEXT,true,true)
	rule(346)
	label_at(1128,385,"НАБЛЮДЕНИЕ",15,MINT,true)
	var c := world.selected
	if c:
		var col := Color.from_hsv(c.hue,0.6,1)
		draw_circle(Vector2(1140,426), 11, col, false, 2.2, true)
		draw_circle(Vector2(1142,425), 5, col, true, -1, true)
		label_at(1165,434,"Клетка  #%03d" % c.id,25,TEXT,true)
		label_at(1128,468,"Линия %02d   /   Поколение %d" % [c.family,c.generation],17,DIM)
		meter(521,"Энергия","%d %%" % int(c.energy), c.energy / 100, MINT)
		meter(583,"Скорость","%.1f" % c.speed,c.speed / 88, Color("66baf9"))
		meter(645,"Радиус обзора","%.1f" % c.vision,c.vision / 205, Color("b497ff"))
		meter(707,"Размер","%.1f" % c.radius,c.radius / 25, col)
		label_at(1128,765,"Возраст",17,DIM)
		label_at(1412,765,"%.1f с" % c.age,17,TEXT,true,true)
	else:
		label_at(1128,435,"Клетка погибла",23,TEXT,true)
		label_at(1128,474,"Выбери другую клетку" if world.cells else "Создай новый мир",18,DIM)
	label_at(28,832,"ЛКМ",16,MINT,true)
	label_at(28,858,"Выбрать клетку",17,TEXT)
	label_at(245,832,"ЛКМ ПО ВОДЕ",16,MINT,true)
	label_at(245,858,"Добавить пищу",17,TEXT)
	label_at(489,832,"КОЛЕСО  /  ПКМ",16,MINT,true)
	label_at(489,858,"Масштаб и перемещение",17,TEXT)
	label_at(807,832,"ПРОБЕЛ  /  1  2  3",16,MINT,true)
	label_at(807,858,"Пауза и скорость",17,TEXT)
	label_at(1128,832,"F11",16,MINT,true)
	label_at(1128,858,"Полный экран",17,TEXT)
