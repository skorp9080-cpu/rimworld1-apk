extends Node

var planet_seed: int = 1337
var planet_name: String = "Нова Земля-4"
var selected_tile: Vector2i = Vector2i(20, 12)
var selected_biome: String = "Помірний ліс"
var selected_temp: float = 18.5
var selected_rainfall: float = 1100.0
var selected_hills: String = "Невеликі пагорби"
var storyteller: String = "Ренді Рандом"

var starting_colonists: Array = [
	{"name": "Олекса", "trait": "Оптиміст", "shooting": 8, "construction": 6, "mining": 5, "cooking": 4, "medical": 3, "color": Color(0.28, 0.52, 0.78)},
	{"name": "Соломія", "trait": "Трудоголік", "shooting": 4, "construction": 4, "mining": 3, "cooking": 8, "medical": 9, "color": Color(0.78, 0.35, 0.42)},
	{"name": "Богдан", "trait": "Залізна воля", "shooting": 6, "construction": 8, "mining": 9, "cooking": 2, "medical": 2, "color": Color(0.35, 0.68, 0.42)}
]

func _ready():
	randomize()
	planet_seed = randi() % 99999

func get_biome_at(x: int, y: int, seed_val: int) -> Dictionary:
	var n_temp = sin(float(y) * 0.14 + float(seed_val % 100) * 0.1) * 0.5 + 0.5
	var n_elev = sin(float(x) * 0.22 + float(y) * 0.18 + float(seed_val % 50)) * 0.5 + 0.5
	var n_rain = cos(float(x) * 0.15 - float(y) * 0.12 + float(seed_val % 77)) * 0.5 + 0.5
	
	var temp = lerpf(-22.0, 38.0, n_temp)
	var rain = lerpf(150.0, 2200.0, n_rain)
	var biome = "Помірний ліс"
	var color = Color(0.25, 0.55, 0.24)
	
	if n_elev < 0.26:
		biome = "Океан"
		color = Color(0.14, 0.34, 0.58)
	elif temp < -4.0:
		biome = "Тундра / Льодовик"
		color = Color(0.84, 0.90, 0.96)
	elif temp > 26.0 and rain < 800.0:
		biome = "Пустеля"
		color = Color(0.82, 0.72, 0.42)
	elif n_elev > 0.78:
		biome = "Гори"
		color = Color(0.46, 0.46, 0.50)
	else:
		biome = "Помірний ліс"
		color = Color(0.26, 0.58, 0.25)
		
	var hills = "Рівнина"
	if n_elev > 0.75: hills = "Гірський хребет"
	elif n_elev > 0.58: hills = "Пагорби"
	
	return {
		"biome": biome,
		"color": color,
		"temp": snappedf(temp, 0.1),
		"rain": snappedf(rain, 10.0),
		"hills": hills,
		"is_water": n_elev < 0.26
	}
