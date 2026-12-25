extends Node2D

const Model = preload("res://model.gd")
const Habitat = preload("res://habitat.gd")
const MINT := Color("58f3cd")
const TEXT := Color("e6f4fb")
const DIM := Color("94adbc")
const LINE := Color("233945")
const PANEL := Color("0d1c28")
const RATES := [1, 3, 8]

var world := Model.new(7501)
var field := Habitat.new()
var normal := SystemFont.new()
var bold := SystemFont.new()
var paused := false
var speed := 1
var elapsed := 0.0
var buttons: Array[Button] = []
var confirm_reset := 0.0
var run_id := 1
var tab := 0
var sliders: Array[HSlider] = []
var last_state := []
const FOOD_HINTS := [
	"Получает энергию от света. В тесноте света меньше.",
	"Питается зелёными частицами.",
	"Охотится на другие клетки. Шипы добычи наносят ответный урон.",
	"Ест зелёные частицы и останки.",
	"Находит оранжевые останки на большом расстоянии."
]
const PARAMS := ["Температура воды","Появление пищи","Шанс мутации","Сила течения"]
const ACTIONS := ["Клетка","Среда","Сводка"]
const SHAPES := ["круг","овал","веретено"]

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
	add_button(1068,20,161,"Управление",switch_tab.bind(3))
	for i in 3:
		add_button(1118+104*i,100,98,ACTIONS[i],switch_tab.bind(i))
	add_button(1123,672,294,"Следить за клеткой",toggle_follow)
	add_button(1123,726,141,"Тип",filter_kind)
	add_button(1276,726,141,"Линия",filter_line)
	add_button(1123,670,294,"Карта среды",toggle_map)
	add_button(1123,724,294,"Стандартные условия",defaults)
	for i in 5:
		add_button(179+i*249,813,235,"",place.bind(i))
		var b := buttons.back() as Button
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = FOOD_HINTS[i]+"\nНажми здесь, затем щёлкни по воде."
	var limits := [42,300,100,200]
	for i in 4:
		var slider := HSlider.new()
		slider.position = Vector2(1124,387+i*78)
		slider.size = Vector2(292,28)
		slider.min_value = 4 if i == 0 else 0
		slider.max_value = limits[i]
		slider.step = 1
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(adjust.bind(i))
		slider.add_theme_stylebox_override("slider",box(Color("28404f")))
		slider.get_theme_stylebox("slider").content_margin_top = 3
		slider.get_theme_stylebox("slider").content_margin_bottom = 3
		add_child(slider)
		sliders.append(slider)
	defaults()
	buttons[9].tooltip_text = "Двойной щелчок по клетке или F"
	buttons[10].tooltip_text = "Подсветить всех с таким же типом питания"
	buttons[11].tooltip_text = "Подсветить потомков общего предка, даже если изменилось питание"
	buttons[12].tooltip_text = "Цвет показывает температуру, стрелки — течение. Наведи курсор на воду."
	field.inspected.connect(inspect)
	style_buttons()

func adjust(value: float,i: int) -> void:
	match i:
		0: world.temperature = value
		1: world.supply = value
		2: world.mutation_rate = value
		3: world.current = value

func defaults() -> void:
	for i in 4:
		sliders[i].value = [22,100,30,100][i]

func switch_tab(i: int) -> void:
	tab = 0 if i == 3 and tab == 3 else i
	style_buttons()

func inspect() -> void:
	if field.highlight >= 0: field.highlight = world.selected.kind
	switch_tab(0)

func place(kind: int) -> void:
	field.placing = -1 if field.placing == kind else kind
	field.highlight = -1
	field.lineage = -1
	field.following = false
	style_buttons()

func toggle_follow() -> void:
	if world.selected: field.follow(not field.following)

func filter_kind() -> void:
	field.lineage = -1
	field.highlight = world.selected.kind if field.highlight < 0 and world.selected else -1

func filter_line() -> void:
	field.highlight = -1
	field.lineage = world.selected.family if field.lineage < 0 and world.selected else -1

func toggle_map() -> void:
	field.overlay = not field.overlay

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
	buttons[0].text = "Продолжить" if paused else "Пауза"
	buttons[4].text = "Сбросить мир?" if confirm_reset > 0 else "Новый мир"
	buttons[5].text = "Закрыть" if tab == 3 else "Управление"
	buttons[9].text = "Остановить слежение" if field.following else "Следить за клеткой"
	buttons[10].text = "Выделить тип" if field.highlight < 0 else "Тип выбран"
	buttons[11].text = "Вся линия" if field.lineage < 0 else "Линия №%d" % field.lineage
	buttons[12].text = "Скрыть карту" if field.overlay else "Показать карту среды"
	for slider in sliders: slider.visible = tab == 1
	for i in buttons.size():
		var b := buttons[i]
		if i in [9,10,11]: b.visible = tab == 0 and world.selected != null
		if i in [12,13]: b.visible = tab == 1
		var on: bool = (i == 0 and paused) or (i in [1,2,3] and speed == RATES[i-1] and not paused)
		if i in [6,7,8]: on = tab == i-6
		if i == 9: on = field.following
		if i == 10: on = field.highlight >= 0
		if i == 11: on = field.lineage >= 0
		if i == 12: on = field.overlay
		var accent := MINT
		var ink := TEXT
		if i >= 14:
			on = field.placing == i-14
			accent = Model.COLORS[i-14]
			ink = accent
		b.add_theme_stylebox_override("normal",box(accent if on else Color("19303e")))
		b.add_theme_color_override("font_color",PANEL if on else ink)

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
		field.reset_view()
		field.overlay = false
		tab = 0
		defaults()
		confirm_reset = 0
		elapsed = 0
		speed = 1
		paused = false
	style_buttons()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode in [KEY_F,KEY_M] else event.keycode
		match key:
			KEY_SPACE: toggle_pause()
			KEY_ESCAPE:
				field.reset_view()
				switch_tab(0)
			KEY_F: toggle_follow()
			KEY_M: toggle_map()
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
	if not world.selected:
		field.highlight = -1
		field.lineage = -1
	var state := [world.selected != null,field.following,field.placing,field.highlight,field.lineage,field.overlay]
	if state != last_state:
		last_state = state
		style_buttons()
	var counts := [0,0,0,0,0]
	for c in world.cells: counts[c.kind] += 1
	for i in 5:
		buttons[14+i].text = "+  %s   ·   %d" % [Model.NAMES[i],counts[i]]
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
	label_at(245, 60, "V0.2    /    МИР  %02d" % run_id, 13, DIM, true)
	var secs := int(world.ticks * Model.STEP)
	draw_circle(Vector2(552,42), 5, Color("f7c871") if paused else MINT, true, -1, true)
	label_at(570,50,"%02d:%02d:%02d" % [floori(secs / 3600.0), floori(secs / 60.0) % 60, secs % 60],23,TEXT,true)
	label_at(1125,184,"ПОПУЛЯЦИЯ",15,DIM,true)
	label_at(1415,189,str(world.cells.size()),32,TEXT,true,true)
	var points := PackedVector2Array()
	var peak := maxf(45, world.history.max()*1.14)
	for i in world.history.size():
		points.append(Vector2(1126+288.0*i/maxi(1,world.history.size()-1),252-53.0*world.history[i]/peak))
	for y in [204,228,252]: rule(y)
	if points.size() > 1: draw_polyline(points,MINT,2.4,true)
	draw_circle(points[-1],4,MINT,true,-1,true)
	label_at(1125,285,"Рождений  %d" % world.births,17,MINT,true)
	label_at(1415,285,"Смертей  %d" % world.deaths,17,Color("ff8996"),true,true)
	rule(307)
	match tab:
		0: draw_inspector()
		1: draw_settings()
		2: draw_stats()
		3: draw_help()
	label_at(26,830,"ДОБАВИТЬ",15,MINT,true)
	label_at(26,855,"Щелчок по воде",16,DIM)

func row(y: int,caption: String,value: String,col := TEXT) -> void:
	label_at(1125,y,caption,17,DIM)
	label_at(1415,y,value,17,col,true,true)

func draw_inspector() -> void:
	var c := world.selected
	if not c:
		label_at(1125,358,"Клетка погибла",23,TEXT,true)
		label_at(1125,393,world.last_loss,17,Color("ff9f96"))
		label_at(1125,444,"Выбери другую клетку",18,DIM)
		label_at(1125,472,"или добавь новую внизу.",18,DIM)
		return
	var col: Color = Model.COLORS[c.kind]
	draw_circle(Vector2(1137,343),10,col,false,2,true)
	draw_circle(Vector2(1139,342),4,col,true,-1,true)
	label_at(1161,351,Model.NAMES[c.kind],23,col,true)
	label_at(1415,350,"#%03d"%c.id,18,TEXT,true,true)
	label_at(1125,382,"Линия %d   /   Поколение %d" % [c.family,c.generation],17,DIM)
	meter(422,"Энергия","%d %%" % roundi(c.energy),c.energy/100,MINT)
	row(472,c.stage()+"   /   %d с" % c.age,c.action,col)
	row(504,"Скорость  /  обзор","%.0f  /  %.0f"%[c.pace(),c.sight()])
	row(536,"Размер  /  форма","%.1f  /  %s"%[c.extent(),SHAPES[c.shape]])
	row(568,"Вода  /  свет","%.1f °C  /  %d %%"%[world.heat(c.pos),world.light(c.pos)*100])
	rule(584)
	label_at(1125,614,"Жгутики ×%d    %s    %s" % [c.tails,"Реснички" if c.cilia else "","Шипы" if c.spikes else ""],17,TEXT)
	label_at(1125,644,("Оболочка    " if c.shell else "")+("Глазок" if c.eye else ""),17,TEXT)

func draw_settings() -> void:
	label_at(1125,343,"УСЛОВИЯ МИРА",15,MINT,true)
	for i in 4:
		row(379+i*78,PARAMS[i],str(int(sliders[i].value))+(" °C" if i==0 else " %"))

func draw_stats() -> void:
	label_at(1125,344,"ПРИЧИНЫ ГИБЕЛИ",15,MINT,true)
	for i in 3:
		meter(383+i*59,Model.CAUSES[i],str(world.causes[i]),float(world.causes[i])/maxi(1,world.deaths),Model.COLORS[i])
	rule(550)
	row(586,"Макс. поколение",str(world.max_generation))
	row(621,"Мутаций",str(world.mutations))
	row(656,"Смен типа питания",str(world.diet_changes))
	row(691,"Добавлено вручную",str(world.introduced))
	row(726,"Частиц пищи",str(world.food.size()))
	row(761,"Останков",str(world.remains.size()))

func draw_help() -> void:
	label_at(1125,344,"УПРАВЛЕНИЕ",15,MINT,true)
	var tips := [["Клетка","Выбрать"],["Вода","Добавить пищу"],["Двойной щелчок","Следить"],["Колесо","Масштаб"],["Правая кнопка","Двигать мир"],["Пробел","Пауза"],["1  /  2  /  3","Скорость"],["M","Карта среды"],["F","Слежение"],["Esc","Сброс вида"],["F11","Полный экран"]]
	for i in tips.size(): row(380+i*32,tips[i][0],tips[i][1])
	label_at(1125,741,"Кнопки внизу добавляют клетку.",16,DIM)
	label_at(1125,765,"Цифры показывают численность.",16,DIM)
