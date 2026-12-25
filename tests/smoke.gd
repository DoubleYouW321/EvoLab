extends SceneTree
const Model = preload("res://model.gd")

func _init() -> void:
	for seed_value in [314,42,7501]:
		var world := Model.new(seed_value)
		for t in 9000:
			world.step()
			assert(world.cells.size() <= Model.LIMIT)
			assert(world.food.size() <= Model.FOOD_LIMIT)
			assert(world.cells.size() == Model.START_COUNT+world.introduced+world.births-world.deaths)
			if t % 1800 == 1799:
				var count := [0,0,0,0,0]
				for c in world.cells:
					count[c.kind] += 1
					assert(c.pos.is_finite() and c.energy > 0 and c.energy <= 100)
				print(seed_value," @ ",t+1," diets ",count," deaths ",world.causes," gen ",world.max_generation," mutations ",world.mutations," changed ",world.diet_changes)
		assert(world.deaths > 0 and world.max_generation > 3 and not world.cells.is_empty())
	print("Simulation checks passed")
	quit()
