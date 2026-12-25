extends SceneTree

const Model = preload("res://model.gd")

func _init() -> void:
	for seed_value in [42, 314, 7501]:
		var world := Model.new(seed_value)
		var parent := world.selected
		parent.energy = 101
		world.step()
		var child := world.cells.back() as Model.Cell
		assert(child.family == parent.family and child.generation == 2)
		assert(child.speed != parent.speed)
		assert(world.nearest(parent.pos) == parent)
		world.feed(Vector2.ZERO)
		assert(world.food.size() > 145)
		for t in 9000:
			world.step()
			assert(world.cells.size() <= Model.LIMIT)
			assert(world.food.size() <= Model.FOOD_LIMIT)
			assert(world.cells.size() == Model.START_COUNT + world.births - world.deaths)
		print("seed ", seed_value, " living ", world.cells.size(), " divisions ", world.births, " deaths ", world.deaths, " generation ", world.max_generation)
		assert(world.deaths > 0 and world.max_generation > 3 and not world.cells.is_empty())
	print("Simulation checks passed")
	quit()
