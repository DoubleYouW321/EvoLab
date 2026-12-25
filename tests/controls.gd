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
	lab.buttons[4].pressed.emit()
	assert(lab.run_id == 1)
	lab.buttons[4].pressed.emit()
	assert(lab.run_id == 2 and lab.world.ticks == 0 and lab.field.zoom == 1)
	print("Control checks passed")
	quit()
