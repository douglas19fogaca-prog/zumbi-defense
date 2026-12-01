extends Node2D
## Protótipo de tower defense: apocalipse zumbi.
## O mapa é desenhado em código; zumbis e torres são nós filhos.

const ZombieScript := preload("res://scripts/zombie.gd")
const TowerScript := preload("res://scripts/tower.gd")

const START_MONEY := 150
const START_LIVES := 20
const ROAD_WIDTH := 64.0
const PLOT_RADIUS := 28.0

const PATH_POINTS := [
	Vector2(-40, 160), Vector2(300, 160), Vector2(300, 520), Vector2(640, 520),
	Vector2(640, 240), Vector2(980, 240), Vector2(980, 560), Vector2(1230, 560),
]
const SHELTER_RECT := Rect2(1180, 480, 100, 160)

## Terrenos onde dá para construir torres.
const PLOTS := [
	Vector2(160, 90), Vector2(380, 240), Vector2(220, 420), Vector2(470, 440),
	Vector2(470, 595), Vector2(560, 330), Vector2(720, 380), Vector2(810, 160),
	Vector2(900, 420), Vector2(1060, 400), Vector2(1080, 650), Vector2(1060, 160),
]

const TOWERS := {
	"atirador": {
		"name": "Atirador", "cost": 60, "range": 230.0, "damage": 40.0, "fire_rate": 0.9,
		"color": Color(0.35, 0.5, 0.75), "barrel": 30.0, "barrel_width": 4.0,
	},
	"metralhadora": {
		"name": "Metralhadora", "cost": 80, "range": 150.0, "damage": 7.0, "fire_rate": 7.0,
		"color": Color(0.7, 0.65, 0.3), "barrel": 24.0, "barrel_width": 7.0,
	},
	"lanca_chamas": {
		"name": "Lança-chamas", "cost": 110, "range": 110.0, "damage": 9.0, "fire_rate": 5.0,
		"color": Color(0.85, 0.35, 0.15), "barrel": 20.0, "barrel_width": 9.0, "flame": true,
	},
}

const ZOMBIES := {
	"comum": {"hp": 60.0, "speed": 45.0, "reward": 6, "damage": 1, "radius": 14.0,
		"color": Color(0.42, 0.56, 0.32)},
	"corredor": {"hp": 35.0, "speed": 100.0, "reward": 7, "damage": 1, "radius": 11.0,
		"color": Color(0.62, 0.66, 0.3)},
	"tanque": {"hp": 450.0, "speed": 26.0, "reward": 30, "damage": 4, "radius": 22.0,
		"color": Color(0.3, 0.4, 0.28)},
}

## Cada onda é uma lista de grupos: [tipo, quantidade, intervalo entre zumbis].
const WAVES := [
	[["comum", 8, 1.2]],
	[["comum", 12, 1.0]],
	[["comum", 8, 1.0], ["corredor", 6, 0.7]],
	[["corredor", 14, 0.55]],
	[["comum", 10, 0.9], ["tanque", 1, 2.0]],
	[["comum", 12, 0.8], ["corredor", 10, 0.5]],
	[["tanque", 3, 3.0], ["corredor", 12, 0.45]],
	[["comum", 20, 0.55], ["tanque", 2, 2.5]],
	[["corredor", 22, 0.35], ["tanque", 4, 2.5]],
	[["comum", 20, 0.5], ["corredor", 20, 0.35], ["tanque", 6, 2.0]],
]

var money := START_MONEY
var lives := START_LIVES
var wave_index := 0
var wave_active := false
var game_over := false
var selected_plot := -1
var plot_towers: Array = []

var _path := PackedVector2Array(PATH_POINTS)
var _spawn_queue: Array = []
var _spawn_timer := 0.0
var _buildings: Array[Rect2] = []
var _rubble: Array[Vector3] = []

var _zombie_layer: Node2D
var _tower_layer: Node2D
var _money_label: Label
var _lives_label: Label
var _wave_label: Label
var _speed_button: Button
var _next_button: Button
var _action_panel: PanelContainer
var _action_box: HBoxContainer
var _overlay: ColorRect
var _message_label: Label


func _ready() -> void:
	Engine.time_scale = 1.0
	plot_towers.resize(PLOTS.size())
	_generate_scenery()
	_zombie_layer = Node2D.new()
	add_child(_zombie_layer)
	_tower_layer = Node2D.new()
	add_child(_tower_layer)
	_build_ui()
	_update_hud()
	_show_actions()


# --- Ondas -------------------------------------------------------------------

func _process(delta: float) -> void:
	if game_over or not wave_active:
		return
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var entry: Array = _spawn_queue.pop_front()
			_spawn_zombie(entry[0])
			_spawn_timer = entry[1]
	elif _alive_zombies() == 0:
		_end_wave()


func start_next_wave() -> void:
	if wave_active or game_over or wave_index >= WAVES.size():
		return
	wave_index += 1
	_spawn_queue.clear()
	for group in WAVES[wave_index - 1]:
		for i in group[1]:
			_spawn_queue.append([group[0], group[2]])
	_spawn_timer = 0.3
	wave_active = true
	_update_hud()


func _end_wave() -> void:
	wave_active = false
	money += 10 + 3 * wave_index
	if wave_index >= WAVES.size():
		_finish("Vitória!\nO abrigo resistiu às %d ondas." % WAVES.size())
	_update_hud()
	_show_actions()


func _spawn_zombie(kind: String) -> void:
	var z := ZombieScript.new()
	z.setup(ZOMBIES[kind], 1.0 + 0.25 * (wave_index - 1), _path)
	z.died.connect(_on_zombie_died)
	z.reached_end.connect(_on_zombie_reached_end)
	_zombie_layer.add_child(z)


func _alive_zombies() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead:
			n += 1
	return n


func _on_zombie_died(_zombie: Node2D, reward: int) -> void:
	money += reward
	_update_hud()
	_show_actions()


func _on_zombie_reached_end(_zombie: Node2D, damage: int) -> void:
	if game_over:
		return
	lives = maxi(0, lives - damage)
	_update_hud()
	if lives == 0:
		_finish("O abrigo caiu!\nVocê sobreviveu até a onda %d." % wave_index)


func _finish(text: String) -> void:
	game_over = true
	Engine.time_scale = 1.0
	_message_label.text = text
	_overlay.visible = true


# --- Torres ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_tap(make_input_local(event).position)


func _on_tap(pos: Vector2) -> void:
	var hit := -1
	for i in PLOTS.size():
		if pos.distance_to(PLOTS[i]) <= PLOT_RADIUS + 12.0:
			hit = i
			break
	_select_plot(hit)


func _select_plot(i: int) -> void:
	if selected_plot >= 0 and plot_towers[selected_plot]:
		plot_towers[selected_plot].selected = false
	selected_plot = i
	if i >= 0 and plot_towers[i]:
		plot_towers[i].selected = true
	queue_redraw()
	_show_actions()


func build_tower(kind: String) -> void:
	var data: Dictionary = TOWERS[kind]
	if selected_plot < 0 or plot_towers[selected_plot] or money < data.cost:
		return
	money -= data.cost
	var t := TowerScript.new()
	t.setup(kind, data)
	t.position = PLOTS[selected_plot]
	_tower_layer.add_child(t)
	plot_towers[selected_plot] = t
	_select_plot(selected_plot)
	_update_hud()


func _upgrade_tower() -> void:
	var t = plot_towers[selected_plot]
	if t == null or t.level >= t.MAX_LEVEL or money < t.upgrade_cost():
		return
	money -= t.upgrade_cost()
	t.upgrade()
	_update_hud()
	_show_actions()


func _sell_tower() -> void:
	var t = plot_towers[selected_plot]
	if t == null:
		return
	money += t.sell_value()
	t.queue_free()
	plot_towers[selected_plot] = null
	_select_plot(selected_plot)
	_update_hud()


# --- Interface ---------------------------------------------------------------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var theme := Theme.new()
	theme.default_font_size = 24
	var root := Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top := PanelContainer.new()
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 28)
	top.add_child(hb)
	_money_label = _label(hb)
	_lives_label = _label(hb)
	_wave_label = _label(hb)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(spacer)
	_speed_button = _button(hb, "Vel. 1x", _toggle_speed)
	_next_button = _button(hb, "", start_next_wave)

	_action_panel = PanelContainer.new()
	root.add_child(_action_panel)
	_action_panel.anchor_left = 0.5
	_action_panel.anchor_right = 0.5
	_action_panel.anchor_top = 1.0
	_action_panel.anchor_bottom = 1.0
	_action_panel.offset_bottom = -10
	_action_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_action_box = HBoxContainer.new()
	_action_box.add_theme_constant_override("separation", 12)
	_action_panel.add_child(_action_box)

	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.75)
	_overlay.visible = false
	root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 30)
	_overlay.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message_label = Label.new()
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", 52)
	vb.add_child(_message_label)
	var restart := _button(vb, "Jogar de novo", _restart)
	restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _label(parent: Control, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 60)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _update_hud() -> void:
	_money_label.text = "  $ %d" % money
	_lives_label.text = "♥ %d" % lives
	_wave_label.text = "Onda %d/%d" % [wave_index, WAVES.size()]
	if wave_active:
		_next_button.text = "Onda em andamento"
		_next_button.disabled = true
	elif wave_index >= WAVES.size():
		_next_button.text = "Fim"
		_next_button.disabled = true
	else:
		_next_button.text = "Iniciar onda %d" % (wave_index + 1)
		_next_button.disabled = false


func _show_actions() -> void:
	for c in _action_box.get_children():
		c.queue_free()
	if selected_plot < 0:
		_label(_action_box, "  Toque num círculo vazio para construir uma torre.  ")
		return
	var t = plot_towers[selected_plot]
	if t == null:
		for kind in TOWERS:
			var data: Dictionary = TOWERS[kind]
			var b := _button(_action_box, "%s\n$%d" % [data.name, data.cost], build_tower.bind(kind))
			b.custom_minimum_size = Vector2(170, 80)
			b.disabled = money < data.cost
	else:
		_label(_action_box, "  %s  nv %d  " % [t.data.name, t.level])
		if t.level < t.MAX_LEVEL:
			var up := _button(_action_box, "Melhorar\n$%d" % t.upgrade_cost(), _upgrade_tower)
			up.custom_minimum_size = Vector2(150, 80)
			up.disabled = money < t.upgrade_cost()
		var sell := _button(_action_box, "Vender\n+$%d" % t.sell_value(), _sell_tower)
		sell.custom_minimum_size = Vector2(150, 80)
	var close := _button(_action_box, "X", _select_plot.bind(-1))
	close.custom_minimum_size = Vector2(70, 80)


func _toggle_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale == 1.0 else 1.0
	_speed_button.text = "Vel. %dx" % int(Engine.time_scale)


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


# --- Cenário -----------------------------------------------------------------

func _distance_to_path(p: Vector2) -> float:
	var best := INF
	for i in _path.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, _path[i], _path[i + 1])
		best = minf(best, p.distance_to(q))
	return best


func _generate_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for attempt in 400:
		var size := Vector2(rng.randf_range(40, 110), rng.randf_range(40, 100))
		var rect := Rect2(Vector2(rng.randf_range(0, 1280 - size.x), rng.randf_range(60, 720 - size.y)), size)
		var center := rect.get_center()
		var half_diag := size.length() / 2.0
		if _distance_to_path(center) < half_diag + ROAD_WIDTH / 2.0 + 6.0:
			continue
		if rect.grow(10).intersects(SHELTER_RECT):
			continue
		var ok := true
		for p in PLOTS:
			if center.distance_to(p) < half_diag + PLOT_RADIUS + 8.0:
				ok = false
				break
		for b in _buildings:
			if rect.grow(14).intersects(b):
				ok = false
				break
		if ok:
			_buildings.append(rect)
	for i in 70:
		var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(60, 720))
		_rubble.append(Vector3(p.x, p.y, rng.randf_range(2, 6)))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.2, 0.22, 0.17))
	for r in _rubble:
		draw_circle(Vector2(r.x, r.y), r.z, Color(0.15, 0.16, 0.13))
	# Prédios em ruínas.
	for b in _buildings:
		draw_rect(b, Color(0.32, 0.31, 0.3))
		draw_rect(b.grow(-6), Color(0.26, 0.25, 0.25))
		var corner := b.position + b.size
		draw_colored_polygon(PackedVector2Array([
			corner, corner - Vector2(b.size.x * 0.45, 0), corner - Vector2(0, b.size.y * 0.5),
		]), Color(0.2, 0.22, 0.17))
		draw_rect(b, Color(0.12, 0.12, 0.12), false, 2.0)
	# Estrada.
	var road := Color(0.33, 0.31, 0.28)
	draw_polyline(_path, road.darkened(0.3), ROAD_WIDTH + 8.0)
	for p in _path:
		draw_circle(p, ROAD_WIDTH / 2.0 + 4.0, road.darkened(0.3))
	draw_polyline(_path, road, ROAD_WIDTH)
	for p in _path:
		draw_circle(p, ROAD_WIDTH / 2.0, road)
	for i in _path.size() - 1:
		draw_dashed_line(_path[i], _path[i + 1], Color(0.75, 0.68, 0.35, 0.6), 3.0, 14.0)
	# Abrigo dos sobreviventes.
	draw_rect(SHELTER_RECT, Color(0.35, 0.27, 0.18))
	draw_rect(SHELTER_RECT.grow(-8), Color(0.45, 0.36, 0.24))
	draw_rect(SHELTER_RECT, Color(0.1, 0.08, 0.05), false, 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, SHELTER_RECT.position + Vector2(0, 40), "ABRIGO",
			HORIZONTAL_ALIGNMENT_CENTER, SHELTER_RECT.size.x, 20, Color(0.95, 0.9, 0.75))
	# Terrenos livres.
	for i in PLOTS.size():
		if plot_towers[i]:
			continue
		var sel := i == selected_plot
		draw_circle(PLOTS[i], PLOT_RADIUS, Color(1, 1, 0.6, 0.18) if sel else Color(0, 0, 0, 0.2))
		draw_arc(PLOTS[i], PLOT_RADIUS, 0.0, TAU, 32,
				Color(1, 0.9, 0.3) if sel else Color(0.8, 0.8, 0.7, 0.6), 3.0 if sel else 2.0)
		draw_line(PLOTS[i] - Vector2(8, 0), PLOTS[i] + Vector2(8, 0), Color(0.8, 0.8, 0.7, 0.6), 2.0)
		draw_line(PLOTS[i] - Vector2(0, 8), PLOTS[i] + Vector2(0, 8), Color(0.8, 0.8, 0.7, 0.6), 2.0)
