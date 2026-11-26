extends Control

enum ScreenState { MAIN_MENU, STORYTELLER, WORLD_MAP, COLONY }
var state: ScreenState = ScreenState.MAIN_MENU

const WORLD_W = 42
const WORLD_H = 24
var world_tiles: Array = []

const MAP_W = 64
const MAP_H = 64
const TILE_SIZE = 64

var terrain_grid: Array = [] # 0=grass, 1=soil, 2=sand, 3=snow, 4=water
var object_grid: Array = []  # 0=empty, 1=rock, 2=steel_ore, 3=tree, 4=berry_bush, 5=wall_wood, 6=bed
var stockpile_grid: Array = []
var designation_grid: Array = [] # 0=none, 1=mine, 2=chop, 3=harvest, 4=build_wall, 5=build_bed
var claimed_grid: Array = [] # bool: prevents multiple pawns claiming same tile

var resources = {"wood": 180, "steel": 120, "food": 45, "medicine": 10}
var pawns: Array = []
var active_tool: String = "select"
var selected_pawn_idx: int = -1

# Storyteller
var randy_timer: float = 20.0
var randy_chaos_level: int = 42

# Camera & Touch
var cam_pos: Vector2 = Vector2(2048, 2048)
var cam_zoom: float = 1.0
var is_dragging: bool = false
var drag_moved: bool = false
var touch_start_pos: Vector2 = Vector2.ZERO
var last_drag_pos: Vector2 = Vector2.ZERO

# Time
var game_speed: float = 1.0
var game_hours: float = 8.0
var day_count: int = 1

var tex_map: Dictionary = {}

# UI References
var ui_root: Control
var world_canvas: Control
var colony_canvas: Control
var top_res_label: Label
var time_label: Label
var randy_label: Label
var inspector_label: Label
var pawn_card_panel: PanelContainer
var pawn_card_label: Label
var letter_box: VBoxContainer
var tool_buttons: Dictionary = {}

func _ready():
	_load_textures()
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ui_root)
	_switch_screen(ScreenState.MAIN_MENU)

func _load_textures():
	var names = ["grass", "soil", "sand", "snow", "water", "rock", "steel_ore", "wall_wood", "tree", "berry_bush", "bed", "pawn"]
	for n in names:
		tex_map[n] = load("res://assets/textures/" + n + ".png")

func _clear_ui():
	for child in ui_root.get_children():
		child.queue_free()
	tool_buttons.clear()

func _switch_screen(new_state: ScreenState):
	state = new_state
	_clear_ui()
	match state:
		ScreenState.MAIN_MENU:
			_build_main_menu()
		ScreenState.STORYTELLER:
			_build_storyteller_menu()
		ScreenState.WORLD_MAP:
			_generate_planet()
			_build_world_map_ui()
		ScreenState.COLONY:
			_generate_colony_map()
			_build_colony_ui()

# ==========================================
# 1. MAIN MENU
# ==========================================
func _build_main_menu():
	var bg = ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(bg)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(440, 340)
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var title = Label.new()
	title.text = "РІМВОРЛД"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	vbox.add_child(title)

	var sub = Label.new()
	sub.text = "СИМУЛЯТОР КОЛОНІЇ • ANDROID EDITION"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.65, 0.70, 0.75))
	vbox.add_child(sub)

	var btn_new = Button.new()
	btn_new.text = "НОВА КОЛОНІЯ"
	btn_new.custom_minimum_size = Vector2(0, 56)
	btn_new.pressed.connect(func(): _switch_screen(ScreenState.STORYTELLER))
	vbox.add_child(btn_new)

	var btn_quick = Button.new()
	btn_quick.text = "ШВИДКИЙ СТАРТ (РЕНДІ РАНДОМ)"
	btn_quick.custom_minimum_size = Vector2(0, 52)
	btn_quick.pressed.connect(func():
		GameState.planet_seed = randi() % 99999
		GameState.storyteller = "Ренді Рандом"
		GameState.selected_biome = "Помірний ліс"
		GameState.selected_temp = 19.5
		GameState.selected_hills = "Пагорби"
		_switch_screen(ScreenState.COLONY)
	)
	vbox.add_child(btn_quick)

	var btn_exit = Button.new()
	btn_exit.text = "ВИХІД"
	btn_exit.custom_minimum_size = Vector2(0, 48)
	btn_exit.pressed.connect(func(): get_tree().quit())
	vbox.add_child(btn_exit)

# ==========================================
# 2. STORYTELLER SELECTION
# ==========================================
func _build_storyteller_menu():
	var bg = ColorRect.new()
	bg.color = Color(0.09, 0.10, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(bg)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(center)

	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 440)
	center.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var header = Label.new()
	header.text = "ОБЕРІТЬ ОПОВІДАЧА ШІ"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 28)
	vbox.add_child(header)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(hbox)

	var storytellers = [
		{"name": "Кассандра Класик", "desc": "Поступове зростання напруги та чесний виклик."},
		{"name": "Фібі Тихоня", "desc": "Довгі періоди спокою для мирного будівництва."},
		{"name": "Ренді Рандом", "desc": "Чистий хаос! Може подарувати 42 дерев'яні ноги або подвійний рейд."}
	]

	var selected_lbl = Label.new()
	selected_lbl.text = "Обрано: " + GameState.storyteller
	selected_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selected_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.35))

	for st in storytellers:
		var card = Button.new()
		card.custom_minimum_size = Vector2(210, 190)
		card.text = st["name"] + "\n\n" + st["desc"]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD
		card.pressed.connect(func():
			GameState.storyteller = st["name"]
			selected_lbl.text = "Обрано: " + GameState.storyteller
		)
		hbox.add_child(card)

	vbox.add_child(selected_lbl)

	var nav = HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 24)
	vbox.add_child(nav)

	var back_btn = Button.new()
	back_btn.text = "← НАЗАД"
	back_btn.custom_minimum_size = Vector2(180, 52)
	back_btn.pressed.connect(func(): _switch_screen(ScreenState.MAIN_MENU))
	nav.add_child(back_btn)

	var next_btn = Button.new()
	next_btn.text = "ГЕНЕРАЦІЯ ПЛАНЕТИ →"
	next_btn.custom_minimum_size = Vector2(240, 52)
	next_btn.pressed.connect(func(): _switch_screen(ScreenState.WORLD_MAP))
	nav.add_child(next_btn)

# ==========================================
# 3. PROCEDURAL PLANET & TILE PICKER
# ==========================================
func _generate_planet():
	world_tiles.clear()
	for y in range(WORLD_H):
		var row = []
		for x in range(WORLD_W):
			row.append(GameState.get_biome_at(x, y, GameState.planet_seed))
		world_tiles.append(row)
	# Ensure initial selected tile is on land
	if world_tiles[GameState.selected_tile.y][GameState.selected_tile.x]["is_water"]:
		_pick_random_land_tile()

func _pick_random_land_tile():
	for attempt in range(100):
		var rx = randi() % WORLD_W
		var ry = randi() % WORLD_H
		if not world_tiles[ry][rx]["is_water"]:
			GameState.selected_tile = Vector2i(rx, ry)
			return

func _build_world_map_ui():
	var bg = ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(bg)

	var hbox = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(hbox)

	world_canvas = Control.new()
	world_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_canvas.draw.connect(_draw_planet_map)
	world_canvas.gui_input.connect(_on_planet_input)
	hbox.add_child(world_canvas)

	var side = PanelContainer.new()
	side.custom_minimum_size = Vector2(360, 0)
	hbox.add_child(side)

	var svbox = VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 12)
	side.add_child(svbox)

	var title = Label.new()
	title.text = "КАРТА ПЛАНЕТИ"
	title.add_theme_font_size_override("font_size", 24)
	svbox.add_child(title)

	var seed_btn = Button.new()
	seed_btn.text = "🎲 Новий сід (" + str(GameState.planet_seed) + ")"
	seed_btn.custom_minimum_size = Vector2(0, 48)
	seed_btn.pressed.connect(func():
		GameState.planet_seed = randi() % 99999
		seed_btn.text = "🎲 Новий сід (" + str(GameState.planet_seed) + ")"
		_generate_planet()
		_update_planet_inspector()
		world_canvas.queue_redraw()
	)
	svbox.add_child(seed_btn)

	inspector_label = Label.new()
	inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inspector_label.add_theme_font_size_override("font_size", 16)
	svbox.add_child(inspector_label)

	var rand_site_btn = Button.new()
	rand_site_btn.text = "Випадкове місце висадки"
	rand_site_btn.custom_minimum_size = Vector2(0, 48)
	rand_site_btn.pressed.connect(func():
		_pick_random_land_tile()
		_update_planet_inspector()
		world_canvas.queue_redraw()
	)
	svbox.add_child(rand_site_btn)

	var land_btn = Button.new()
	land_btn.text = "🚀 ВИСАДИТИ КОЛОНІЮ ТУТ"
	land_btn.custom_minimum_size = Vector2(0, 58)
	land_btn.pressed.connect(func():
		var t = world_tiles[GameState.selected_tile.y][GameState.selected_tile.x]
		if not t["is_water"]:
			GameState.selected_biome = t["biome"]
			GameState.selected_temp = t["temp"]
			GameState.selected_hills = t["hills"]
			_switch_screen(ScreenState.COLONY)
	)
	svbox.add_child(land_btn)

	_update_planet_inspector()

func _update_planet_inspector():
	if inspector_label == null:
		return
	var t = world_tiles[GameState.selected_tile.y][GameState.selected_tile.x]
	var status = "Непридатне (Океан)" if t["is_water"] else "Придатне для колонії"
	inspector_label.text = (
		"Координати: %d°N, %d°E\n" % [GameState.selected_tile.y, GameState.selected_tile.x] +
		"Біом: %s\n" % t["biome"] +
		"Рельєф: %s\n" % t["hills"] +
		"Середня темп.: %.1f °C\n" % t["temp"] +
		"Опади: %d мм/рік\n" % int(t["rain"]) +
		"Статус: %s" % status
	)

func _draw_planet_map():
	var cell_w = world_canvas.size.x / float(WORLD_W)
	var cell_h = world_canvas.size.y / float(WORLD_H)
	for y in range(WORLD_H):
		for x in range(WORLD_W):
			var t = world_tiles[y][x]
			var rect = Rect2(x * cell_w, y * cell_h, cell_w - 1, cell_h - 1)
			world_canvas.draw_rect(rect, t["color"])
			if Vector2i(x, y) == GameState.selected_tile:
				world_canvas.draw_rect(rect, Color(1.0, 0.25, 0.2), false, 3.0)

func _on_planet_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell_w = world_canvas.size.x / float(WORLD_W)
		var cell_h = world_canvas.size.y / float(WORLD_H)
		var gx = clampi(int(event.position.x / cell_w), 0, WORLD_W - 1)
		var gy = clampi(int(event.position.y / cell_h), 0, WORLD_H - 1)
		GameState.selected_tile = Vector2i(gx, gy)
		_update_planet_inspector()
		world_canvas.queue_redraw()

# ==========================================
# 4. COLONY GENERATION & SIMULATION
# ==========================================
func _generate_colony_map():
	terrain_grid.clear()
	object_grid.clear()
	stockpile_grid.clear()
	designation_grid.clear()
	claimed_grid.clear()
	pawns.clear()
	selected_pawn_idx = -1
	resources = {"wood": 180, "steel": 120, "food": 45, "medicine": 10}
	game_hours = 8.0
	day_count = 1

	var base_terrain = 0
	if "Пустеля" in GameState.selected_biome: base_terrain = 2
	elif "Тундра" in GameState.selected_biome: base_terrain = 3

	var rock_chance = 0.08
	if "Гори" in GameState.selected_biome or "Гірський" in GameState.selected_hills: rock_chance = 0.22
	elif "Пагорби" in GameState.selected_hills: rock_chance = 0.14

	for y in range(MAP_H):
		var t_row = []
		var o_row = []
		var s_row = []
		var d_row = []
		var c_row = []
		for x in range(MAP_W):
			var dist_center = Vector2(x, y).distance_to(Vector2(MAP_W / 2.0, MAP_H / 2.0))
			var ter = base_terrain
			var obj = 0
			
			if dist_center > 7.0:
				var r = randf()
				if r < 0.03:
					ter = 4
				elif r < 0.15 and base_terrain == 0:
					ter = 1
				
				if ter != 4:
					var ornd = randf()
					if ornd < rock_chance:
						obj = 2 if randf() < 0.25 else 1
					elif ornd < rock_chance + 0.10 and base_terrain != 2:
						obj = 3
					elif ornd < rock_chance + 0.13 and base_terrain != 2:
						obj = 4
			
			t_row.append(ter)
			o_row.append(obj)
			s_row.append(x >= 28 and x <= 34 and y >= 28 and y <= 34)
			d_row.append(0)
			c_row.append(false)
		terrain_grid.append(t_row)
		object_grid.append(o_row)
		stockpile_grid.append(s_row)
		designation_grid.append(d_row)
		claimed_grid.append(c_row)

	for i in range(GameState.starting_colonists.size()):
		var c = GameState.starting_colonists[i]
		pawns.append({
			"name": c["name"],
			"trait": c["trait"],
			"pos": Vector2((30 + i * 2) * TILE_SIZE + 32, 32 * TILE_SIZE + 32),
			"target_tile": Vector2i(-1, -1),
			"work_timer": 0.0,
			"mood": 78.0,
			"hunger": 85.0,
			"rest": 90.0,
			"hp": 100.0,
			"task_name": "Очікування",
			"color": c["color"]
		})

	cam_pos = Vector2(32 * TILE_SIZE, 32 * TILE_SIZE)

func _build_colony_ui():
	colony_canvas = Control.new()
	colony_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	colony_canvas.draw.connect(_draw_colony)
	colony_canvas.gui_input.connect(_on_colony_input)
	ui_root.add_child(colony_canvas)

	# Top Bar
	var top_bar = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, 48)
	ui_root.add_child(top_bar)

	var thbox = HBoxContainer.new()
	thbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(thbox)

	top_res_label = Label.new()
	top_res_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thbox.add_child(top_res_label)

	randy_label = Label.new()
	randy_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.25))
	thbox.add_child(randy_label)

	var trigger_randy_btn = Button.new()
	trigger_randy_btn.text = "🎲 Хаос"
	trigger_randy_btn.custom_minimum_size = Vector2(90, 40)
	trigger_randy_btn.pressed.connect(_trigger_randy_event)
	thbox.add_child(trigger_randy_btn)

	time_label = Label.new()
	thbox.add_child(time_label)

	for spd in [["⏸", 0.0], ["1x", 1.0], ["2x", 2.0], ["3x", 3.0]]:
		var b = Button.new()
		b.text = spd[0]
		b.custom_minimum_size = Vector2(44, 40)
		b.pressed.connect(func(): game_speed = spd[1])
		thbox.add_child(b)

	# Touch Zoom Controls (Left Side for Android)
	var zoom_vbox = VBoxContainer.new()
	zoom_vbox.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	zoom_vbox.offset_left = 12
	zoom_vbox.offset_top = -55
	zoom_vbox.add_theme_constant_override("separation", 10)
	ui_root.add_child(zoom_vbox)

	var z_in = Button.new()
	z_in.text = "+"
	z_in.custom_minimum_size = Vector2(52, 52)
	z_in.pressed.connect(func(): cam_zoom = clampf(cam_zoom * 1.2, 0.45, 2.2))
	zoom_vbox.add_child(z_in)

	var z_out = Button.new()
	z_out.text = "−"
	z_out.custom_minimum_size = Vector2(52, 52)
	z_out.pressed.connect(func(): cam_zoom = clampf(cam_zoom * 0.82, 0.45, 2.2))
	zoom_vbox.add_child(z_out)

	# Letters Stack (Anchored properly to top-right)
	letter_box = VBoxContainer.new()
	letter_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	letter_box.offset_left = -270
	letter_box.offset_right = -10
	letter_box.offset_top = 58
	letter_box.offset_bottom = 360
	letter_box.add_theme_constant_override("separation", 8)
	ui_root.add_child(letter_box)

	# Pawn Inspector Card (Bottom Left, visible when pawn selected)
	pawn_card_panel = PanelContainer.new()
	pawn_card_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pawn_card_panel.offset_left = 12
	pawn_card_panel.offset_right = 270
	pawn_card_panel.offset_top = -195
	pawn_card_panel.offset_bottom = -72
	pawn_card_panel.visible = false
	ui_root.add_child(pawn_card_panel)

	pawn_card_label = Label.new()
	pawn_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	pawn_card_panel.add_child(pawn_card_label)

	# Bottom Toolbar (ScrollContainer for narrow phone screens)
	var bottom_bar = PanelContainer.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.custom_minimum_size = Vector2(0, 62)
	ui_root.add_child(bottom_bar)

	var scroll = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bottom_bar.add_child(scroll)

	var bhbox = HBoxContainer.new()
	bhbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bhbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhbox.add_theme_constant_override("separation", 8)
	scroll.add_child(bhbox)

	var tools = [
		["👆 Вибір", "select"],
		["⛏ Копати", "mine"],
		["🪓 Рубати", "chop"],
		["🍓 Зібрати", "harvest"],
		["🧱 Стіна (5)", "wall"],
		["🛏 Ліжко (15)", "bed"],
		["📦 Склад", "stockpile"],
		["❌ Скасувати", "cancel"],
		["🌍 Планета", "world"]
	]

	for t in tools:
		var tb = Button.new()
		tb.text = t[0]
		tb.custom_minimum_size = Vector2(122, 48)
		tb.pressed.connect(func():
			if t[1] == "world":
				_switch_screen(ScreenState.WORLD_MAP)
			else:
				_set_active_tool(t[1])
		)
		bhbox.add_child(tb)
		tool_buttons[t[1]] = tb

	_set_active_tool("select")
	_push_letter("Висадка капсул", "Колоністи приземлилися у біомі «%s». Затисніть і тягніть палець для руху камери." % GameState.selected_biome, Color(0.25, 0.55, 0.85))

func _set_active_tool(tool_id: String):
	active_tool = tool_id
	for k in tool_buttons.keys():
		tool_buttons[k].modulate = Color(0.5, 1.0, 0.6) if k == active_tool else Color.WHITE

func _push_letter(title: String, body: String, col: Color):
	if letter_box.get_child_count() >= 4:
		letter_box.get_child(0).queue_free()
	var btn = Button.new()
	btn.text = "✉ " + title + "\n" + body
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD
	btn.custom_minimum_size = Vector2(250, 74)
	btn.modulate = col.lerp(Color.WHITE, 0.55)
	btn.pressed.connect(func(): btn.queue_free())
	letter_box.add_child(btn)

func _trigger_randy_event():
	var roll = randi() % 5
	randy_chaos_level = clampi(randy_chaos_level + randi_range(-10, 20), 10, 100)
	match roll:
		0:
			resources["steel"] += 65
			resources["medicine"] += 4
			_push_letter("Вантажні капсули!", "Ренді скинув 65 сталі та 4 медикаменти біля колонії.", Color(0.3, 0.8, 0.4))
		1:
			resources["wood"] += 84
			_push_letter("42 дерев'яні ноги", "З неба впали 42 дерев'яні ноги. Розібрано на +84 деревини.", Color(0.85, 0.65, 0.25))
		2:
			for p in pawns:
				p["mood"] = clampf(p["mood"] - 14.0, 0.0, 100.0)
			_push_letter("Їли без столу!", "Хтось поїв стоячи. Настрій колоністів впав на -14.", Color(0.85, 0.3, 0.3))
		3:
			resources["food"] += 30
			_push_letter("Манна небесна", "Упаковка сухпайків приземлилася на склад (+30 їжі).", Color(0.35, 0.75, 0.9))
		4:
			for p in pawns:
				p["mood"] = clampf(p["mood"] + 15.0, 0.0, 100.0)
			_push_letter("Стара гітара", "Вечірні пісні біля багаття підняли настрій (+15).", Color(0.4, 0.85, 0.55))

func _process(delta: float):
	if state != ScreenState.COLONY:
		return

	var move_dir = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move_dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move_dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move_dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move_dir.x += 1
	cam_pos += move_dir.normalized() * 520.0 * delta / cam_zoom
	cam_pos.x = clampf(cam_pos.x, 0.0, MAP_W * TILE_SIZE)
	cam_pos.y = clampf(cam_pos.y, 0.0, MAP_H * TILE_SIZE)

	var sim_dt = delta * game_speed
	if sim_dt > 0.0:
		game_hours += sim_dt * 0.45
		if game_hours >= 24.0:
			game_hours -= 24.0
			day_count += 1

		randy_timer -= sim_dt
		if randy_timer <= 0.0:
			randy_timer = randf_range(16.0, 40.0)
			_trigger_randy_event()

		_update_pawns(sim_dt)

	top_res_label.text = "🪵 %d  🔩 %d  🍲 %d  💊 %d | %s (%.1f°C)" % [
		resources["wood"], resources["steel"], resources["food"], resources["medicine"], GameState.selected_biome, GameState.selected_temp
	]
	randy_label.text = "🎲 %s (%d%%)" % [GameState.storyteller, randy_chaos_level]
	time_label.text = "День %d • %02d:00" % [day_count, int(game_hours)]

	if selected_pawn_idx >= 0 and selected_pawn_idx < pawns.size():
		var sp = pawns[selected_pawn_idx]
		pawn_card_panel.visible = true
		pawn_card_label.text = "%s (%s)\nДія: %s\nНастрій: %d%% | Ситість: %d%% | Сон: %d%%" % [
			sp["name"], sp["trait"], sp["task_name"], int(sp["mood"]), int(sp["hunger"]), int(sp["rest"])
		]
	else:
		pawn_card_panel.visible = false

	colony_canvas.queue_redraw()

func _update_pawns(dt: float):
	for p in pawns:
		p["hunger"] = maxf(0.0, p["hunger"] - dt * 0.6)
		p["rest"] = maxf(0.0, p["rest"] - dt * 0.45)

		if p["hunger"] < 30.0 and resources["food"] > 0:
			resources["food"] -= 1
			p["hunger"] = minf(100.0, p["hunger"] + 45.0)
			p["task_name"] = "Їсть"

		if p["target_tile"] == Vector2i(-1, -1):
			var next_job = _find_and_claim_designation(p["pos"])
			if next_job != Vector2i(-1, -1):
				p["target_tile"] = next_job
			else:
				p["task_name"] = "Відпочиває" if (game_hours >= 21.0 or game_hours < 5.0) else "Патрулює"
				if game_hours >= 21.0 or game_hours < 5.0:
					p["rest"] = minf(100.0, p["rest"] + dt * 3.5)

		if p["target_tile"] != Vector2i(-1, -1):
			var tx = p["target_tile"].x
			var ty = p["target_tile"].y
			var des = designation_grid[ty][tx]
			if des == 0:
				claimed_grid[ty][tx] = false
				p["target_tile"] = Vector2i(-1, -1)
				continue

			var target_world = Vector2(tx * TILE_SIZE + 32, ty * TILE_SIZE + 32)
			var dist = p["pos"].distance_to(target_world)
			if dist > 42.0:
				p["pos"] = p["pos"].move_toward(target_world, 140.0 * dt)
				p["task_name"] = "Йде до цілі"
			else:
				p["task_name"] = "Працює"
				p["work_timer"] += dt
				if p["work_timer"] >= 1.3:
					p["work_timer"] = 0.0
					_complete_job(tx, ty, des)
					claimed_grid[ty][tx] = false
					p["target_tile"] = Vector2i(-1, -1)

func _find_and_claim_designation(from_pos: Vector2) -> Vector2i:
	var best = Vector2i(-1, -1)
	var best_d = 9999999.0
	for y in range(MAP_H):
		for x in range(MAP_W):
			var des = designation_grid[y][x]
			if des != 0 and not claimed_grid[y][x]:
				# Skip build jobs if not enough wood
				if des == 4 and resources["wood"] < 5: continue
				if des == 5 and resources["wood"] < 15: continue
				var d = from_pos.distance_squared_to(Vector2(x * TILE_SIZE + 32, y * TILE_SIZE + 32))
				if d < best_d:
					best_d = d
					best = Vector2i(x, y)
	if best != Vector2i(-1, -1):
		claimed_grid[best.y][best.x] = true
	return best

func _complete_job(x: int, y: int, des: int):
	designation_grid[y][x] = 0
	match des:
		1:
			if object_grid[y][x] == 2: resources["steel"] += 25
			object_grid[y][x] = 0
		2:
			if object_grid[y][x] == 3: resources["wood"] += 20
			object_grid[y][x] = 0
		3:
			if object_grid[y][x] == 4: resources["food"] += 12
			object_grid[y][x] = 0
		4:
			if resources["wood"] >= 5 and object_grid[y][x] == 0:
				resources["wood"] -= 5
				object_grid[y][x] = 5
		5:
			if resources["wood"] >= 15 and object_grid[y][x] == 0:
				resources["wood"] -= 15
				object_grid[y][x] = 6

func _draw_colony():
	var view_size = colony_canvas.size
	var offset = view_size * 0.5 - cam_pos * cam_zoom
	var scaled_tile = TILE_SIZE * cam_zoom

	var min_x = clampi(int(-offset.x / scaled_tile) - 1, 0, MAP_W - 1)
	var max_x = clampi(int((view_size.x - offset.x) / scaled_tile) + 1, 0, MAP_W - 1)
	var min_y = clampi(int(-offset.y / scaled_tile) - 1, 0, MAP_H - 1)
	var max_y = clampi(int((view_size.y - offset.y) / scaled_tile) + 1, 0, MAP_H - 1)

	var ter_keys = ["grass", "soil", "sand", "snow", "water"]

	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var rect = Rect2(offset.x + x * scaled_tile, offset.y + y * scaled_tile, scaled_tile + 0.5, scaled_tile + 0.5)
			colony_canvas.draw_texture_rect(tex_map[ter_keys[terrain_grid[y][x]]], rect, false)

			if stockpile_grid[y][x]:
				colony_canvas.draw_rect(rect, Color(0.25, 0.65, 0.95, 0.22))
				colony_canvas.draw_rect(rect, Color(0.35, 0.75, 1.0, 0.5), false, 1.5)

			var obj = object_grid[y][x]
			if obj == 1: colony_canvas.draw_texture_rect(tex_map["rock"], rect, false)
			elif obj == 2: colony_canvas.draw_texture_rect(tex_map["steel_ore"], rect, false)
			elif obj == 3: colony_canvas.draw_texture_rect(tex_map["tree"], rect, false)
			elif obj == 4: colony_canvas.draw_texture_rect(tex_map["berry_bush"], rect, false)
			elif obj == 5: colony_canvas.draw_texture_rect(tex_map["wall_wood"], rect, false)
			elif obj == 6: colony_canvas.draw_texture_rect(tex_map["bed"], rect, false)

			var des = designation_grid[y][x]
			if des != 0:
				var dcol = Color(1.0, 0.85, 0.2, 0.75) if des <= 3 else Color(0.3, 0.9, 1.0, 0.75)
				colony_canvas.draw_rect(rect, dcol, false, 3.0)

	for i in range(pawns.size()):
		var p = pawns[i]
		var p_screen = offset + p["pos"] * cam_zoom
		var prect = Rect2(p_screen - Vector2(scaled_tile * 0.5, scaled_tile * 0.5), Vector2(scaled_tile, scaled_tile))
		colony_canvas.draw_texture_rect(tex_map["pawn"], prect, false, p["color"].lerp(Color.WHITE, 0.45))
		if i == selected_pawn_idx:
			colony_canvas.draw_arc(p_screen, scaled_tile * 0.48, 0, TAU, 24, Color(0.3, 1.0, 0.4), 2.5)
		colony_canvas.draw_string(ThemeDB.fallback_font, p_screen + Vector2(-24, scaled_tile * 0.55), p["name"], HORIZONTAL_ALIGNMENT_CENTER, -1, maxi(10, int(13 * cam_zoom)), Color.WHITE)

	if game_hours >= 20.0 or game_hours < 5.0:
		colony_canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.05, 0.08, 0.22, 0.35))

func _on_colony_input(event: InputEvent):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_zoom = clampf(cam_zoom * 1.12, 0.45, 2.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_zoom = clampf(cam_zoom * 0.88, 0.45, 2.2)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging = true
				drag_moved = false
				touch_start_pos = event.position
				last_drag_pos = event.position
			else:
				is_dragging = false
				if not drag_moved:
					_handle_tap(event.position)
	elif event is InputEventMouseMotion and is_dragging:
		if event.position.distance_to(touch_start_pos) > 12.0:
			drag_moved = true
		if drag_moved:
			var delta_move = event.position - last_drag_pos
			cam_pos -= delta_move / cam_zoom
		last_drag_pos = event.position

func _handle_tap(screen_pos: Vector2):
	var view_size = colony_canvas.size
	var offset = view_size * 0.5 - cam_pos * cam_zoom
	var world_p = (screen_pos - offset) / cam_zoom
	var gx = clampi(int(world_p.x / TILE_SIZE), 0, MAP_W - 1)
	var gy = clampi(int(world_p.y / TILE_SIZE), 0, MAP_H - 1)
	_apply_tool_at(gx, gy, world_p)

func _apply_tool_at(gx: int, gy: int, world_p: Vector2):
	match active_tool:
		"select":
			selected_pawn_idx = -1
			for i in range(pawns.size()):
				if pawns[i]["pos"].distance_to(world_p) < 48.0:
					selected_pawn_idx = i
					break
		"mine":
			if object_grid[gy][gx] in [1, 2]: designation_grid[gy][gx] = 1
		"chop":
			if object_grid[gy][gx] == 3: designation_grid[gy][gx] = 2
		"harvest":
			if object_grid[gy][gx] == 4: designation_grid[gy][gx] = 3
		"wall":
			if object_grid[gy][gx] == 0 and terrain_grid[gy][gx] != 4: designation_grid[gy][gx] = 4
		"bed":
			if object_grid[gy][gx] == 0 and terrain_grid[gy][gx] != 4: designation_grid[gy][gx] = 5
		"stockpile":
			if terrain_grid[gy][gx] != 4: stockpile_grid[gy][gx] = not stockpile_grid[gy][gx]
		"cancel":
			designation_grid[gy][gx] = 0
			claimed_grid[gy][gx] = false
