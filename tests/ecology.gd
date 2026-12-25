extends SceneTree
const Model = preload("res://model.gd")

func _init() -> void:
	var w := Model.new(7501)
	w.cells.clear()
	w.food.clear()
	w.supply = 0
	w.current = 0
	w.mutation_rate = 0
	assert(w.heat(Model.SUN) > w.heat(Model.COLD))
	assert(w.light(Model.SUN) > w.light(Model.COLD))
	assert(w.flow(Vector2(15,35)) == Vector2.ZERO)
	var center := Vector2(235,225)
	assert(w.clear_point(center,15).distance_to(center) >= 62)
	var at := Vector2(150,90)
	var photo := w.spawn(Model.LIGHT,at)
	w.forage(photo)
	assert(photo.energy > 68)
	var plant := w.spawn(Model.GRAZER,at)
	var small := plant.extent()
	plant.energy = 100
	w.step()
	assert(w.births == 0)
	plant.age = Model.MATURITY
	plant.energy = 100
	w.step()
	var child := w.cells.back() as Model.Cell
	assert(w.births == 1 and child.family == plant.family and child.generation == 2)
	assert(child.kind == plant.kind and child.speed == plant.speed and child.tails == plant.tails)
	assert(plant.extent() > small and child.extent() < plant.extent())
	w.mutation_rate = 100
	for i in 120: w.divide(plant)
	assert(w.mutations == 120 and w.diet_changes > 0)
	w.cells.clear()
	var grazer := w.spawn(Model.GRAZER,at)
	w.food.append(at)
	w.forage(grazer)
	assert(w.food.is_empty() and grazer.energy > 68)
	var hunter := w.spawn(Model.HUNTER,at+Vector2(4,0))
	grazer.shell = true
	grazer.spikes = true
	w.forage(hunter)
	assert(grazer.energy == 65 and hunter.hit > 0 and hunter.cooldown > 0)
	w.forage(grazer)
	assert(grazer.action == "Бегство")
	grazer.energy = 10
	w.selected = grazer
	hunter.cooldown = 0
	w.forage(hunter)
	w.step()
	assert(w.selected == null and w.causes[Model.ATTACK] == 1 and w.remains.size() == 1)
	w.cells.clear()
	var cleaner := w.spawn(Model.CLEANER,at)
	w.remains[0].age = 1
	w.forage(cleaner)
	assert(cleaner.energy > 68 and w.remains[0].value == 0)
	cleaner.age = Model.LIFETIME
	w.step()
	assert(w.causes[Model.OLD_AGE] == 1)
	var omni := w.spawn(Model.OMNI,cleaner.pos)
	w.remains[0].age = 1
	w.forage(omni)
	assert(omni.energy > 68)
	w.food.append(omni.pos)
	w.forage(omni)
	assert(w.food.is_empty())
	omni.energy = 0
	w.step()
	assert(w.causes[Model.HUNGER] == 1)
	for i in 370: w.step()
	assert(w.remains.is_empty() and w.food.size() == 1)
	print("Ecology checks passed")
	quit()
