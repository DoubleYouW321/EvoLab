extends RefCounted

# Simulation time advances in fixed steps, independently of rendering.
const SIZE := Vector2(1100, 710)
const STEP := 1.0 / 30.0
const LIMIT := 140
const FOOD_LIMIT := 280
const START_COUNT := 32

class Cell:
	var id: int
	var family: int
	var generation := 1
	var pos: Vector2
	var angle: float
	var energy: float
	var age := 0.0
	var speed: float
	var vision: float
	var radius: float
	var hue: float
	var meal := 0.0
	var target := Vector2.INF

var cells: Array[Cell] = []
var food: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
var ticks := 0
var births := 0
var deaths := 0
var max_generation := 1
var history: Array[int] = []
var selected: Cell

func _init(world_seed: int) -> void:
	rng.seed = world_seed
	var hues := [0.46, 0.54, 0.74, 0.92, 0.09, 0.36]
	for i in START_COUNT:
		var c := Cell.new()
		c.id = i + 1
		c.family = c.id
		c.angle = rng.randf_range(-PI, PI)
		c.pos = Vector2(85 + i % 8 * 132, 90 + floori(i / 8.0) * 172) + jitter(48)
		c.energy = rng.randf_range(42, 84)
		c.speed = rng.randf_range(26, 57)
		c.vision = rng.randf_range(70, 145)
		c.radius = rng.randf_range(12, 23)
		c.hue = hues[i % hues.size()] + rng.randf_range(-0.02, 0.02)
		cells.append(c)
	selected = cells[12]
	selected.radius = 24
	selected.hue = 0.46
	for i in 145:
		food.append(random_point())
	history.append(cells.size())

func jitter(distance: float) -> Vector2:
	return Vector2(rng.randf_range(-distance, distance), rng.randf_range(-distance, distance))

func random_point() -> Vector2:
	return Vector2(rng.randf_range(26, SIZE.x - 26), rng.randf_range(26, SIZE.y - 26))

func feed(at: Vector2) -> void:
	for i in 12:
		if food.size() >= FOOD_LIMIT:
			break
		food.append((at + jitter(36)).clamp(Vector2.ONE * 22, SIZE - Vector2.ONE * 22))

func nearest(at: Vector2) -> Cell:
	var best: Cell
	var distance := INF
	for c in cells:
		var d := c.pos.distance_to(at)
		if d < c.radius + 10 and d < distance:
			distance = d
			best = c
	return best

func forage(c: Cell) -> void:
	var best := c.vision * c.vision
	c.target = Vector2.INF
	for i in food.size():
		var d := food[i].distance_squared_to(c.pos)
		if d < (c.radius + 3) ** 2:
			food.remove_at(i)
			c.energy += 21.0
			c.meal = 1.0
			c.target = Vector2.INF
			return
		if d < best:
			best = d
			c.target = food[i]

func divide(c: Cell) -> Cell:
	births += 1
	var child := Cell.new()
	child.id = START_COUNT + births
	child.family = c.family
	child.generation = c.generation + 1
	max_generation = maxi(max_generation, child.generation)
	child.angle = c.angle + PI
	child.pos = (c.pos + Vector2.from_angle(child.angle) * c.radius).clamp(Vector2.ONE * 26, SIZE - Vector2.ONE * 26)
	child.speed = clampf(c.speed * rng.randf_range(0.88, 1.12), 18, 88)
	child.vision = clampf(c.vision * rng.randf_range(0.88, 1.12), 45, 205)
	child.radius = clampf(c.radius * rng.randf_range(0.9, 1.1), 10, 25)
	child.hue = fposmod(c.hue + rng.randf_range(-0.024, 0.024), 1.0)
	c.energy *= 0.5
	child.energy = c.energy
	child.meal = 1.0
	return child

func step() -> void:
	ticks += 1
	if ticks % 4 == 0 and food.size() < FOOD_LIMIT:
		food.append(random_point())
	for i in range(cells.size() - 1, -1, -1):
		var c := cells[i]
		c.age += STEP
		c.meal = maxf(0, c.meal - STEP * 2.2)
		if (ticks + c.id) % 4 == 0:
			forage(c)
		if c.target != Vector2.INF:
			c.angle = rotate_toward(c.angle, (c.target - c.pos).angle(), STEP * 5)
		else:
			c.angle += rng.randf_range(-0.19, 0.19)
		c.pos += Vector2.from_angle(c.angle) * c.speed * STEP
		var edge := Vector2.ONE * c.radius
		var inside := c.pos.clamp(edge, SIZE - edge)
		if c.pos.x != inside.x:
			c.angle = PI - c.angle
		if c.pos.y != inside.y:
			c.angle = -c.angle
		c.pos = inside
		# Wider sight and faster movement carry an energy cost.
		c.energy -= STEP * (0.65 + c.speed ** 2 * 0.00072 + c.radius * 0.05 + c.vision * 0.006)
		if c.energy <= 0 or c.age > 85:
			deaths += 1
			cells.remove_at(i)
			if c == selected:
				selected = null
		elif c.energy >= 100:
			if cells.size() < LIMIT:
				cells.append(divide(c))
			else:
				c.energy = 100
	if ticks % 30 == 0:
		history.append(cells.size())
		if history.size() > 90:
			history.pop_front()
