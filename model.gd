extends RefCounted

const SIZE := Vector2(1100, 710)
const STEP := 1.0 / 30.0
const LIMIT := 140
const FOOD_LIMIT := 280
const START_COUNT := 42
const MATURITY := 7.0
const LIFETIME := 88.0
enum { LIGHT, GRAZER, HUNTER, OMNI, CLEANER }
enum { HUNGER, OLD_AGE, ATTACK }
const NAMES := ["Фототроф", "Травоядное", "Хищник", "Всеядное", "Падальщик"]
const COLORS := [Color("81ed93"),Color("53cbff"),Color("ff6478"),Color("c893ff"),Color("ffb857")]
const CAUSES := ["Голод", "Старость", "Атака хищника"]
const ROCKS := [Vector3(235,225,47),Vector3(296,205,20),Vector3(713,470,52),Vector3(765,505,24),Vector3(534,125,28),Vector3(940,222,34),Vector3(345,555,30)]
const PATCHES := [Vector2(145,490),Vector2(410,290),Vector2(820,129),Vector2(951,546)]
const SUN := Vector2(205,105)
const COLD := Vector2(950,614)

class Cell:
	var id: int
	var family: int
	var generation := 1
	var kind: int
	var pos: Vector2
	var angle: float
	var energy: float
	var age := 0.0
	var speed: float
	var vision: float
	var radius: float
	var tails := 1
	var spikes := false
	var cilia := false
	var eye := false
	var shell := false
	var shape := 0
	var meal := 0.0
	var hit := 0.0
	var cooldown := 0.0
	var target := Vector2.INF
	var action := "Поиск"
	var killed := false

	func extent() -> float:
		return radius * lerpf(0.48,1.0,minf(1,age / MATURITY))

	func sight() -> float:
		return vision * (1.36 if eye else 1.0)

	func pace() -> float:
		return (speed + 6 * tails) * (0.82 if shell else 1.0) * (0.76 if age > 70 else 1.0)

	func cost() -> float:
		return 0.6 + speed * speed * 0.00055 + radius * 0.036 + vision * 0.003 + tails * 0.18 + int(shell) * 0.25 + int(spikes) * 0.19 + int(cilia) * 0.14 + int(eye) * 0.16 + shape * 0.045

	func stage() -> String:
		if age < MATURITY: return "Рост"
		if age > 70: return "Старение"
		return "Зрелость"

class Remains:
	var pos: Vector2
	var age := 0.0
	var radius: float
	var kind: int
	var value := 34.0

var cells: Array[Cell] = []
var food: Array[Vector2] = []
var remains: Array[Remains] = []
var rng := RandomNumberGenerator.new()
var ticks := 0
var births := 0
var deaths := 0
var introduced := 0
var mutations := 0
var diet_changes := 0
var max_generation := 1
var history: Array[int] = []
var causes := [0,0,0]
var selected: Cell
var last_loss := ""
var mutation_rate := 30.0
var supply := 100.0
var temperature := 22.0
var current := 100.0
var food_budget := 0.0
var serial := 0

func _init(world_seed: int) -> void:
	rng.seed = world_seed
	var groups := [LIGHT,GRAZER,OMNI,GRAZER,LIGHT,HUNTER,GRAZER,CLEANER,GRAZER,OMNI,GRAZER,LIGHT,HUNTER,CLEANER]
	for i in START_COUNT:
		var at := Vector2(76 + i % 7 * 158, 60 + floori(i / 7.0) * 116) + jitter(36)
		var c := spawn(groups[i % groups.size()],at)
		c.age = rng.randf_range(1,28)
		c.energy = rng.randf_range(45,85)
	introduced = 0
	selected = cells[17]
	for i in 117:
		add_food()
	history.append(cells.size())

func jitter(distance: float) -> Vector2:
	return Vector2(rng.randf_range(-distance,distance),rng.randf_range(-distance,distance))

func clear_point(at: Vector2, radius: float) -> Vector2:
	var edge := Vector2.ONE * radius
	at = at.clamp(edge,SIZE-edge)
	for rock in ROCKS:
		var center := Vector2(rock.x,rock.y)
		var d := at-center
		if d.length_squared() < (radius+rock.z)**2:
			at = center + (d.normalized() if d != Vector2.ZERO else Vector2.RIGHT) * (radius+rock.z+0.1)
	return at

func spawn(kind: int, at: Vector2) -> Cell:
	if cells.size() >= LIMIT: return null
	var c := Cell.new()
	serial += 1
	introduced += 1
	c.id = serial
	c.family = serial
	c.kind = kind
	c.angle = rng.randf_range(-PI,PI)
	c.energy = 68
	c.speed = rng.randf_range(27,44)
	if kind == LIGHT: c.speed *= 0.48
	if kind == HUNTER: c.speed += 22
	if kind == CLEANER: c.speed += 8
	c.vision = rng.randf_range(91,147) + (52 if kind in [CLEANER,HUNTER] else 0)
	c.radius = rng.randf_range(13,20) + (3 if kind == HUNTER else 0)
	c.tails = rng.randi_range(0,1) if kind == LIGHT else rng.randi_range(1,2)
	c.eye = kind in [LIGHT,HUNTER] or rng.randf() < 0.34
	c.cilia = rng.randf() < 0.48
	c.shell = rng.randf() < 0.26
	c.spikes = kind != HUNTER and rng.randf() < 0.3
	c.shape = rng.randi_range(0,2)
	c.pos = clear_point(at,c.radius)
	cells.append(c)
	return c

func add_food() -> void:
	if food.size() >= FOOD_LIMIT: return
	var at := Vector2(rng.randf()*SIZE.x,rng.randf()*SIZE.y)
	if rng.randf() < 0.55:
		at = PATCHES[rng.randi_range(0,3)] + jitter(94)
	food.append(clear_point(at,6))

func feed(at: Vector2) -> void:
	for i in 12:
		if food.size() >= FOOD_LIMIT: break
		food.append(clear_point(at+jitter(36),6))

func nearest(at: Vector2) -> Cell:
	var best: Cell
	var distance := INF
	for c in cells:
		var d := c.pos.distance_to(at)
		if d < c.extent()+7 and d < distance:
			distance = d
			best = c
	return best

func heat(p: Vector2) -> float:
	return temperature + 8.0 * maxf(0,1-p.distance_to(SUN)/500) - 9.0 * maxf(0,1-p.distance_to(COLD)/490)

func light(p: Vector2) -> float:
	return clampf(1.09 - p.y / 900 - p.x / 3330 + 0.16 * sin(p.x/100),0.08,1.0)

func flow(p: Vector2) -> Vector2:
	return Vector2(sin(p.y*0.012),cos(p.x*0.009)) * current * 0.105

func divide(c: Cell) -> Cell:
	births += 1
	serial += 1
	var child := Cell.new()
	child.id = serial
	child.family = c.family
	child.generation = c.generation + 1
	max_generation = maxi(max_generation,child.generation)
	child.angle = c.angle + PI
	child.kind = c.kind
	child.speed = c.speed
	child.vision = c.vision
	child.radius = c.radius
	child.eye = c.eye
	child.shell = c.shell
	child.cilia = c.cilia
	child.spikes = c.spikes
	child.tails = c.tails
	child.shape = c.shape
	if rng.randf()*100 < mutation_rate:
		mutations += 1
		child.speed = clampf(c.speed * rng.randf_range(0.86,1.14),12,72)
		child.vision = clampf(c.vision * rng.randf_range(0.88,1.12),50,222)
		child.radius = clampf(c.radius * rng.randf_range(0.89,1.11),10,25)
		match rng.randi_range(0,6):
			0: child.eye = not c.eye
			1: child.spikes = not c.spikes
			2: child.cilia = not c.cilia
			3: child.shell = not c.shell
			4: child.tails = (c.tails+rng.randi_range(1,2))%3
			5: child.shape = (c.shape+rng.randi_range(1,2))%3
			6:
				child.kind = (c.kind+rng.randi_range(1,4))%5
				diet_changes += 1
	child.pos = clear_point(c.pos + Vector2.from_angle(child.angle)*c.radius*1.6,child.radius)
	c.energy = 50
	child.energy = 50
	child.meal = 1.0
	return child

func eat(c: Cell, amount: float) -> void:
	c.energy = minf(100,c.energy+amount)
	c.meal = 1.0
	c.target = Vector2.INF
	c.action = "Питание"

func forage(c: Cell) -> void:
	var best := c.sight() ** 2
	if c.kind == CLEANER: best *= 3.2
	var reach := c.extent()
	c.target = Vector2.INF
	c.action = "Поиск"
	if c.kind == HUNTER:
		c.action = "Охота"
		for prey in cells:
			if prey.kind == HUNTER or prey.energy <= 0: continue
			var d := prey.pos.distance_squared_to(c.pos)
			if prey.kind == CLEANER and d > 45**2: continue
			if prey.kind == LIGHT and d > 84**2: continue
			if d < best:
				best = d
				c.target = prey.pos
				if d < (reach+prey.extent()+3)**2 and c.cooldown <= 0:
					var bite := minf(prey.energy,21.0 if prey.shell else 40.0)
					prey.energy -= bite
					prey.killed = prey.energy <= 0
					prey.hit = 1
					eat(c,bite*0.74)
					if prey.spikes:
						c.energy -= 10
						c.hit = 1
						c.killed = c.energy <= 0
					c.cooldown = 1.6
					return
		return
	var danger := minf(best,95*95)
	var crowd := 0
	for other in cells:
		var d := other.pos.distance_squared_to(c.pos)
		if other.kind == LIGHT and d < 95*95: crowd += 1
		if other.kind == HUNTER and d < danger and other.energy > 0:
			danger = d
			c.target = c.pos + (c.pos-other.pos)
			c.action = "Бегство"
	if c.target != Vector2.INF: return
	if c.kind == LIGHT:
		c.action = "Фотосинтез"
		var sun := light(c.pos)
		c.energy += 6.6 * sun / (1 + 0.38 * maxf(0,crowd-1)) * (5*STEP)
		if sun < 0.44 and c.eye:
			c.target = c.pos + Vector2(0,-50)
		return
	if c.kind in [CLEANER,OMNI]:
		for item in remains:
			if item.value <= 0 or item.age < 0.4: continue
			var d := item.pos.distance_squared_to(c.pos)
			if d < (reach+10)**2:
				eat(c,item.value * (1.75 if c.kind == CLEANER else 0.64))
				item.value = 0
				return
			if d < best:
				best = d
				c.target = item.pos
	if c.kind in [GRAZER,OMNI]:
		for i in food.size():
			var d := food[i].distance_squared_to(c.pos)
			if d < (reach+4)**2:
				food.remove_at(i)
				eat(c,18 if c.kind == GRAZER else 13)
				return
			if d < best:
				best = d
				c.target = food[i]

func die(c: Cell, reason: int) -> void:
	deaths += 1
	causes[reason] += 1
	var item := Remains.new()
	item.pos = c.pos
	item.radius = c.extent()
	item.kind = c.kind
	item.value = 21 if reason == ATTACK else 34
	remains.append(item)
	if c == selected:
		last_loss = "#%03d   /   %s   /   %.1f с" % [c.id,CAUSES[reason],c.age]
		selected = null

func decay() -> void:
	for i in range(remains.size()-1,-1,-1):
		var item := remains[i]
		item.age += STEP
		if item.age > 12 and item.value > 0:
			if food.size() < FOOD_LIMIT: food.append(clear_point(item.pos,6))
			item.value = 0
		if item.value <= 0 and item.age > 1:
			remains.remove_at(i)

func move_cell(c: Cell) -> void:
	if c.target != Vector2.INF:
		c.angle = rotate_toward(c.angle,(c.target-c.pos).angle(),STEP * (7.5 if c.cilia else 4.0))
	else:
		c.angle += rng.randf_range(-0.2,0.2)
	var local_heat := heat(c.pos)
	var vitality := clampf(1-absf(local_heat-23)*0.024,0.38,1.0)
	var pace := c.pace()*vitality*(1.17 if c.action == "Бегство" else 1.0)
	var next := c.pos + (Vector2.from_angle(c.angle)*pace + flow(c.pos))*STEP
	var inside := clear_point(next,c.extent())
	if inside != next:
		var normal := (inside-next).normalized()
		c.angle = Vector2.from_angle(c.angle).bounce(normal).angle()
		c.target = Vector2.INF
	c.pos = inside
	c.energy -= STEP * c.cost() * (2-vitality) * (0.72 if c.kind == CLEANER else 1.0)

func step() -> void:
	ticks += 1
	food_budget += 5.6*STEP*supply/100.0
	while food_budget >= 1:
		food_budget -= 1
		add_food()
	decay()
	# Resolve attacks before removing cells so iteration order cannot skip a death.
	for c in cells:
		if c.energy <= 0: continue
		c.age += STEP
		c.meal = maxf(0,c.meal-STEP*2.2)
		c.hit = maxf(0,c.hit-STEP*2.8)
		c.cooldown -= STEP
		if (ticks+c.id)%5 == 0: forage(c)
		move_cell(c)
	for i in range(cells.size()-1,-1,-1):
		var c := cells[i]
		if c.energy <= 0 or c.age >= LIFETIME:
			die(c,ATTACK if c.killed else (OLD_AGE if c.age >= LIFETIME else HUNGER))
			cells.remove_at(i)
		elif c.energy >= 99.5 and c.age >= MATURITY and cells.size() < LIMIT:
			cells.append(divide(c))
		else:
			c.energy = minf(c.energy,100)
	if ticks%30 == 0:
		history.append(cells.size())
		if history.size() > 90: history.pop_front()
