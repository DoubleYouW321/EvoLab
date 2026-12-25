extends SceneTree

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var lab = load("res://lab.tscn").instantiate()
	root.add_child(lab)
	lab.buttons[0].pressed.emit()
	assert(lab.paused)
	var tick: int = lab.world.ticks
	lab._process(0.1)
	assert(lab.world.ticks == tick)
	lab.buttons[3].pressed.emit()
	lab._process(0.1)
	assert(lab.world.ticks == tick + 24 and lab.speed == 8)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = lab.world.cells[0].pos
	lab.field._gui_input(event)
	assert(lab.world.selected == lab.world.cells[0])
	var count: int = lab.world.food.size()
	event.position = Vector2(1,1)
	lab.field._gui_input(event)
	assert(lab.world.food.size() == count + 12)
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	lab.field._gui_input(event)
	assert(lab.field.zoom > 1)
	lab.switch_tab(1)
	assert(lab.sliders[0].visible)
	lab.sliders[0].value = 37
	lab.sliders[1].value = 0
	lab.sliders[2].value = 100
	lab.sliders[3].value = 150
	assert(lab.world.temperature == 37 and lab.world.supply == 0)
	assert(lab.world.mutation_rate == 100 and lab.world.current == 150)
	lab.buttons[12].pressed.emit()
	assert(lab.field.overlay)
	for kind in 5:
		lab.buttons[14+kind].pressed.emit()
		assert(lab.field.placing == kind)
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(315+kind*55,410)
		lab.field._gui_input(event)
		assert(lab.field.placing == -1 and lab.world.selected.kind == kind)
		assert(lab.tab == 0 and not lab.sliders[0].visible)
	assert(lab.world.introduced == 5)
	lab.buttons[9].pressed.emit()
	lab.field._process(0.1)
	assert(lab.field.following and lab.field.zoom > 1)
	lab.buttons[10].pressed.emit()
	assert(lab.field.highlight == 4)
	lab.buttons[11].pressed.emit()
	assert(lab.field.lineage == lab.world.selected.family and lab.field.highlight == -1)
	lab.buttons[4].pressed.emit()
	assert(lab.run_id == 1)
	lab.buttons[4].pressed.emit()
	assert(lab.run_id == 2 and lab.world.ticks == 0 and lab.field.zoom == 1)
	assert(lab.world.temperature == 22 and lab.world.mutation_rate == 30)
	assert(not lab.field.overlay and not lab.field.following and lab.field.lineage == -1)
	print("Control checks passed")
	quit()
