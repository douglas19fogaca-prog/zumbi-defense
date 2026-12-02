extends Node2D
## Protótipo de tower defense: apocalipse zumbi.
## O mapa é desenhado em código; zumbis e torres são nós filhos.

const ZombieScript := preload("res://scripts/zombie.gd")
const TowerScript := preload("res://scripts/tower.gd")
const DrawLayer := preload("res://scripts/draw_layer.gd")
const Art := preload("res://scripts/art.gd")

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
		"desc": "Dano alto, longe",
	},
	"metralhadora": {
		"name": "Metralhadora", "cost": 80, "range": 150.0, "damage": 7.0, "fire_rate": 7.0,
		"desc": "Tiro muito rápido",
	},
	"lanca_chamas": {
		"name": "Lança-chamas", "cost": 110, "range": 110.0, "damage": 9.0, "fire_rate": 5.0,
		"desc": "Queima em grupo", "flame": true,
	},
}

const ZOMBIES := {
	"comum": {"kind": "comum", "hp": 60.0, "speed": 45.0, "reward": 6, "damage": 1, "radius": 14.0,
		"color": Color(0.5, 0.63, 0.4), "shirt": Color(0.33, 0.4, 0.55)},
	"corredor": {"kind": "corredor", "hp": 35.0, "speed": 100.0, "reward": 7, "damage": 1, "radius": 11.0,
		"color": Color(0.66, 0.7, 0.42), "shirt": Color(0.7, 0.22, 0.18)},
	"tanque": {"kind": "tanque", "hp": 450.0, "speed": 26.0, "reward": 30, "damage": 4, "radius": 22.0,
		"color": Color(0.36, 0.48, 0.32), "shirt": Color(0.36, 0.3, 0.38)},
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
var _time := 0.0

# Cenário gerado uma vez (posições fixas pela semente).
var _buildings: Array[Rect2] = []
var _trees: Array[Vector3] = []
var _cars: Array = []
var _ground_blobs: Array = []
var _tufts: Array[Vector2] = []
var _cracks: Array = []
## Manchas de sangue dos zumbis mortos: [posição, raio, idade, semente].
var _splats: Array = []

var _zombie_layer: Node2D
var _tower_layer: Node2D
var _fx_layer: Node2D

# Interface.
var _money_label: Label
var _lives_label: Label
var _lives_chip: Control
var _wave_label: Label
var _speed_button: Button
var _speed_label: Label
var _next_button: Button
var _next_label: Label
var _next_icon: Control
var _popup: PanelContainer
var _hint: Control
var _banner: Label
var _banner_sub: Label
var _damage_flash: ColorRect
var _overlay: ColorRect
var _end_title: Label
var _end_text: Label


## Controle que desenha um dos ícones de Art (moeda, coração, torre...).
class IconRect extends Control:
	var kind := ""
	var color := Color.WHITE
	var tower_level := 1

	func _init(k: String, sz: float, c := Color.WHITE) -> void:
		kind = k
		color = c
		custom_minimum_size = Vector2(sz, sz)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		if kind.begins_with("tower:"):
			var s := minf(size.x, size.y) / 72.0
			Art.tower(self, kind.substr(6), tower_level, c - Vector2(0, 4) * s, -PI / 4.0, 0.0, s)
		else:
			Art.icon(self, kind, c, minf(size.x, size.y), color)


func _ready() -> void:
	Engine.time_scale = 1.0
	plot_towers.resize(PLOTS.size())
	_generate_scenery()
	var map := DrawLayer.new()
	map.draw_fn = _draw_map
	add_child(map)
	var splats := DrawLayer.new()
	splats.draw_fn = _draw_splats
	splats.animated = true
	add_child(splats)
	var plots := DrawLayer.new()
	plots.draw_fn = _draw_plots
	plots.animated = true
	add_child(plots)
	_zombie_layer = Node2D.new()
	add_child(_zombie_layer)
	_tower_layer = Node2D.new()
	add_child(_tower_layer)
	_fx_layer = Node2D.new()
	add_child(_fx_layer)
	var top := DrawLayer.new()
	top.draw_fn = _draw_overlay_scenery
	add_child(top)
	_build_ui()
	_update_hud()
	_show_actions()


# --- Ondas -------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for sp in _splats:
		sp[2] += delta
	while not _splats.is_empty() and _splats[0][2] > 14.0:
		_splats.pop_front()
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
	var kinds: Array[String] = []
	for group in WAVES[wave_index - 1]:
		for i in group[1]:
			_spawn_queue.append([group[0], group[2]])
		if not kinds.has(group[0]):
			kinds.append(group[0])
	_spawn_timer = 0.3
	wave_active = true
	var sub := "Última onda!" if wave_index == WAVES.size() else ""
	if kinds.has("tanque"):
		sub = (sub + "  " if sub else "") + "Cuidado: zumbis tanque!"
	elif kinds.has("corredor"):
		sub = (sub + "  " if sub else "") + "Corredores chegando!"
	_show_banner("ONDA %d" % wave_index, sub)
	_update_hud()


func _end_wave() -> void:
	wave_active = false
	var bonus := 10 + 3 * wave_index
	money += bonus
	if wave_index >= WAVES.size():
		_finish(true)
	else:
		_show_banner("ONDA CONCLUÍDA", "Bônus +$%d" % bonus, Art.GOOD)
	_update_hud()
	_show_actions()


func _spawn_zombie(kind: String) -> void:
	var z := ZombieScript.new()
	z.setup(ZOMBIES[kind], 1.0 + 0.25 * (wave_index - 1), _path)
	z.died.connect(_on_zombie_died)
	z.reached_end.connect(_on_zombie_reached_end)
	_zombie_layer.add_child(z)
	_update_hud()


func _alive_zombies() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z.dead:
			n += 1
	return n


func _on_zombie_died(zombie: Node2D, reward: int) -> void:
	money += reward
	_splats.append([zombie.position, zombie.radius, 0.0, randi()])
	_float_text(zombie.position, "+$%d" % reward, Art.GOLD)
	_update_hud()
	_refresh_popup_state()


func _on_zombie_reached_end(_zombie: Node2D, damage: int) -> void:
	if game_over:
		return
	lives = maxi(0, lives - damage)
	_update_hud()
	_damage_flash.color.a = 0.35
	create_tween().tween_property(_damage_flash, "color:a", 0.0, 0.5)
	var tw := create_tween()
	_lives_chip.pivot_offset = _lives_chip.size / 2.0
	tw.tween_property(_lives_chip, "scale", Vector2(1.25, 1.25), 0.08)
	tw.tween_property(_lives_chip, "scale", Vector2.ONE, 0.2)
	if lives == 0:
		_finish(false)


func _finish(won: bool) -> void:
	game_over = true
	Engine.time_scale = 1.0
	_select_plot(-1)
	_banner.visible = false
	_banner_sub.visible = false
	if won:
		_end_title.text = "VITÓRIA!"
		_end_title.add_theme_color_override("font_color", Art.GOLD)
		_end_text.text = "O abrigo resistiu às %d ondas\ne ainda sobraram %d vidas." % [WAVES.size(), lives]
	else:
		_end_title.text = "O ABRIGO CAIU"
		_end_title.add_theme_color_override("font_color", Art.DANGER)
		_end_text.text = "Você sobreviveu até a onda %d de %d." % [wave_index, WAVES.size()]
	_overlay.visible = true
	_overlay.modulate.a = 0.0
	create_tween().tween_property(_overlay, "modulate:a", 1.0, 0.4)


# --- Torres ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_tap(make_input_local(event).position)


func _on_tap(pos: Vector2) -> void:
	var hit := -1
	var best := PLOT_RADIUS + 22.0
	for i in PLOTS.size():
		var d: float = pos.distance_to(PLOTS[i])
		if d <= best:
			best = d
			hit = i
	_select_plot(-1 if hit == selected_plot else hit)


func _select_plot(i: int) -> void:
	if selected_plot >= 0 and plot_towers[selected_plot]:
		plot_towers[selected_plot].selected = false
	selected_plot = i
	if i >= 0 and plot_towers[i]:
		plot_towers[i].selected = true
	_show_actions()


func build_tower(kind: String) -> void:
	var data: Dictionary = TOWERS[kind]
	if selected_plot < 0 or plot_towers[selected_plot] or money < data.cost:
		return
	money -= data.cost
	var t := TowerScript.new()
	t.setup(kind, data)
	t.position = PLOTS[selected_plot]
	t._pop = 1.0
	_tower_layer.add_child(t)
	plot_towers[selected_plot] = t
	_float_text(t.position, "-$%d" % data.cost, Art.UI_TEXT)
	_select_plot(-1)
	_update_hud()


func _upgrade_tower() -> void:
	var t = plot_towers[selected_plot]
	if t == null or t.level >= t.MAX_LEVEL or money < t.upgrade_cost():
		return
	var cost: int = t.upgrade_cost()
	money -= cost
	t.upgrade()
	_float_text(t.position, "NÍVEL %d" % t.level, Art.GOLD)
	_update_hud()
	_show_actions()


func _sell_tower() -> void:
	var t = plot_towers[selected_plot]
	if t == null:
		return
	money += t.sell_value()
	_float_text(t.position, "+$%d" % t.sell_value(), Art.GOLD)
	t.queue_free()
	plot_towers[selected_plot] = null
	_select_plot(-1)
	_update_hud()


# --- Interface ---------------------------------------------------------------

func _style(bg: Color, radius := 14, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = Art.FONT
	th.default_font_size = 24
	th.set_color("font_color", "Label", Art.UI_TEXT)
	th.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	th.set_constant("outline_size", "Label", 4)
	th.set_stylebox("panel", "PanelContainer", _style(Art.UI_BG, 16, Art.UI_BORDER, 2))
	var base := Color(0.22, 0.23, 0.19)
	th.set_stylebox("normal", "Button", _style(base, 14, Color(0.4, 0.42, 0.33), 2))
	th.set_stylebox("hover", "Button", _style(base.lightened(0.08), 14, Color(0.5, 0.52, 0.4), 2))
	th.set_stylebox("pressed", "Button", _style(base.darkened(0.2), 14, Art.ACCENT, 3))
	th.set_stylebox("disabled", "Button", _style(Color(0.15, 0.15, 0.14, 0.9), 14, Color(0.25, 0.25, 0.22), 2))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", Art.UI_TEXT)
	th.set_color("font_disabled_color", "Button", Art.UI_MUTED)
	return th


## Botão colorido (fundo `color`) que recebe ícones e textos como filhos.
func _colored_button(parent: Control, color: Color, callback: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.add_theme_stylebox_override("normal", _style(color, 14, color.darkened(0.4), 3))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.1), 14, color.darkened(0.4), 3))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.2), 14, color.lightened(0.4), 3))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _content(b: Button, vertical := false, sep := 8) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", sep)
	b.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return box


func _label(parent: Control, text := "", size := 24, color := Art.UI_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _chip(parent: Control, icon_kind: String, icon_color := Color.WHITE) -> Label:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _style(Art.UI_BG, 28, Art.UI_BORDER, 2))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	chip.add_child(hb)
	hb.add_child(IconRect.new(icon_kind, 34, icon_color))
	var l := _label(hb, "", 26)
	l.custom_minimum_size.x = 54
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.theme = _make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_damage_flash = ColorRect.new()
	_damage_flash.color = Color(0.8, 0.05, 0.02, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_damage_flash)
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Placar no canto de cima à esquerda.
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	stats.position = Vector2(12, 10)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats)
	_money_label = _chip(stats, "coin")
	_money_label.add_theme_color_override("font_color", Art.GOLD)
	_lives_label = _chip(stats, "heart", Art.DANGER)
	_lives_chip = _lives_label.get_parent().get_parent()
	_wave_label = _chip(stats, "skull", Color(0.88, 0.86, 0.78))
	_wave_label.custom_minimum_size.x = 78

	# Botões de velocidade e de onda no canto de cima à direita.
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_top = 10
	right.offset_right = -12
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_speed_button = Button.new()
	_speed_button.custom_minimum_size = Vector2(96, 64)
	_speed_button.pressed.connect(_toggle_speed)
	right.add_child(_speed_button)
	var sb := _content(_speed_button, false, 2)
	sb.add_child(IconRect.new("fast", 30))
	_speed_label = _label(sb, "1x", 24)
	_next_button = _colored_button(right, Art.ACCENT.darkened(0.1), start_next_wave, Vector2(250, 64))
	var nb := _content(_next_button, false, 10)
	_next_icon = IconRect.new("play", 30, Color(0.15, 0.1, 0.05))
	nb.add_child(_next_icon)
	_next_label = _label(nb, "", 24, Color(0.15, 0.1, 0.05))
	_next_label.add_theme_constant_override("outline_size", 0)

	# Dica no rodapé.
	var hint := PanelContainer.new()
	hint.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.55), 22))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_bottom = -12
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label(hint, "Toque num ponto  +  perto da estrada para construir uma torre", 20)
	_hint = hint

	# Menu flutuante de construir / melhorar.
	_popup = PanelContainer.new()
	_popup.add_theme_stylebox_override("panel", _style(Art.UI_BG, 18, Art.ACCENT.darkened(0.3), 3))
	_popup.visible = false
	root.add_child(_popup)

	# Faixa de aviso no meio da tela.
	_banner = _label(root, "", 64)
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.offset_top = -120
	_banner.offset_bottom = -40
	_banner.offset_left = -500
	_banner.offset_right = 500
	_banner.visible = false
	_banner_sub = _label(root, "", 26)
	_banner_sub.add_theme_constant_override("outline_size", 8)
	_banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner_sub.offset_top = -40
	_banner_sub.offset_bottom = 0
	_banner_sub.offset_left = -500
	_banner_sub.offset_right = 500
	_banner_sub.visible = false

	# Tela de fim de jogo.
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.7)
	_overlay.visible = false
	root.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	var card_style := _style(Art.UI_BG_LIGHT, 24, Art.UI_BORDER, 3)
	card_style.content_margin_left = 60
	card_style.content_margin_right = 60
	card_style.content_margin_top = 36
	card_style.content_margin_bottom = 36
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 22)
	card.add_child(vb)
	_end_title = _label(vb, "", 60)
	_end_title.add_theme_constant_override("outline_size", 10)
	_end_text = _label(vb, "", 26, Art.UI_TEXT)
	var restart := _colored_button(vb, Art.ACCENT.darkened(0.1), _restart, Vector2(320, 76))
	restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rb := _content(restart, false, 10)
	rb.add_child(IconRect.new("play", 30, Color(0.15, 0.1, 0.05)))
	var rl := _label(rb, "JOGAR DE NOVO", 26, Color(0.15, 0.1, 0.05))
	rl.add_theme_constant_override("outline_size", 0)


func _update_hud() -> void:
	_money_label.text = str(money)
	_lives_label.text = str(lives)
	_wave_label.text = "%d/%d" % [wave_index, WAVES.size()]
	_hint.visible = selected_plot < 0 and not wave_active and _tower_count() == 0
	var dark := Color(0.15, 0.1, 0.05)
	if wave_active:
		var left := _spawn_queue.size() + _alive_zombies()
		_next_label.text = ("%d ZUMBI" if left == 1 else "%d ZUMBIS") % left
		_next_icon.kind = "skull"
		_next_icon.color = Art.UI_TEXT
		_next_label.add_theme_color_override("font_color", Art.UI_TEXT)
		_next_button.disabled = true
	elif wave_index >= WAVES.size():
		_next_label.text = "FIM"
		_next_button.disabled = true
	else:
		_next_label.text = "INICIAR ONDA %d" % (wave_index + 1)
		_next_icon.kind = "play"
		_next_icon.color = dark
		_next_label.add_theme_color_override("font_color", dark)
		_next_button.disabled = false
	_next_icon.queue_redraw()


func _tower_count() -> int:
	var n := 0
	for t in plot_towers:
		if t:
			n += 1
	return n


## Abre o menu ao lado do terreno escolhido: lojinha de torres ou opções da torre.
func _show_actions() -> void:
	for c in _popup.get_children():
		_popup.remove_child(c)
		c.queue_free()
	_update_hud()
	if selected_plot < 0 or game_over:
		_popup.visible = false
		return
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_popup.add_child(vb)
	var header := HBoxContainer.new()
	vb.add_child(header)
	var title := _label(header, "", 22, Art.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.custom_minimum_size = Vector2(48, 44)
	close.pressed.connect(_select_plot.bind(-1))
	header.add_child(close)
	_content(close).add_child(IconRect.new("close", 26, Art.UI_TEXT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var t = plot_towers[selected_plot]
	if t == null:
		title.text = "CONSTRUIR TORRE"
		for kind in TOWERS:
			var data: Dictionary = TOWERS[kind]
			var b := Button.new()
			b.custom_minimum_size = Vector2(150, 176)
			b.pressed.connect(build_tower.bind(kind))
			b.set_meta("cost", data.cost)
			row.add_child(b)
			var box := _content(b, true, 2)
			box.add_child(IconRect.new("tower:" + kind, 88))
			_label(box, data.name, 19)
			_label(box, data.desc, 14, Art.UI_MUTED)
			var price := HBoxContainer.new()
			price.alignment = BoxContainer.ALIGNMENT_CENTER
			price.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(price)
			price.add_child(IconRect.new("coin", 22))
			var pl := _label(price, str(data.cost), 22, Art.GOLD)
			b.set_meta("price_label", pl)
	else:
		var stars := ""
		for i in t.MAX_LEVEL:
			stars += "★" if i < t.level else "☆"
		title.text = "%s  NÍVEL %d" % [t.data.name.to_upper(), t.level]
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(150, 140)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(info)
		var ic := IconRect.new("tower:" + t.kind, 88)
		ic.tower_level = t.level
		info.add_child(ic)
		_label(info, "Dano %d" % roundi(t.damage()), 17, Art.UI_MUTED)
		_label(info, "Alcance %d" % roundi(t.range_px()), 17, Art.UI_MUTED)
		if t.level < t.MAX_LEVEL:
			var up := _colored_button(row, Color(0.27, 0.45, 0.2), _upgrade_tower, Vector2(150, 140))
			up.set_meta("cost", t.upgrade_cost())
			var ub := _content(up, true, 4)
			ub.add_child(IconRect.new("up", 40, Color(0.85, 1, 0.7)))
			_label(ub, "MELHORAR", 20)
			var price := HBoxContainer.new()
			price.alignment = BoxContainer.ALIGNMENT_CENTER
			price.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ub.add_child(price)
			price.add_child(IconRect.new("coin", 22))
			up.set_meta("price_label", _label(price, str(t.upgrade_cost()), 22, Art.GOLD))
		else:
			var mx := Button.new()
			mx.custom_minimum_size = Vector2(150, 140)
			mx.disabled = true
			row.add_child(mx)
			var mb := _content(mx, true, 4)
			mb.add_child(IconRect.new("up", 40, Art.GOLD))
			_label(mb, "NÍVEL\nMÁXIMO", 20, Art.GOLD)
		var sell := _colored_button(row, Color(0.5, 0.2, 0.16), _sell_tower, Vector2(150, 140))
		var sbx := _content(sell, true, 4)
		sbx.add_child(IconRect.new("sell", 40))
		_label(sbx, "VENDER", 20)
		_label(sbx, "+%d" % t.sell_value(), 22, Art.GOLD)
	_refresh_popup_state()
	_popup.visible = true
	_popup.reset_size()
	var sz := _popup.get_combined_minimum_size()
	var p: Vector2 = PLOTS[selected_plot]
	var pos := Vector2(p.x - sz.x / 2.0, 0)
	if p.y - 44 - sz.y >= 80:
		pos.y = p.y - 44 - sz.y
	else:
		pos.y = p.y + 44
	pos.x = clampf(pos.x, 8, 1280 - sz.x - 8)
	pos.y = clampf(pos.y, 80, 720 - sz.y - 8)
	_popup.position = pos
	_popup.pivot_offset = Vector2(p.x - pos.x, p.y - pos.y)
	_popup.scale = Vector2(0.85, 0.85)
	_popup.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_popup, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_popup, "modulate:a", 1.0, 0.1)


## Liga/desliga os botões de compra conforme o dinheiro muda.
func _refresh_popup_state() -> void:
	if not _popup.visible and _popup.get_child_count() == 0:
		return
	for b in _popup.find_children("*", "Button", true, false):
		if not b.has_meta("cost"):
			continue
		var ok: bool = money >= b.get_meta("cost")
		b.disabled = not ok
		b.modulate = Color.WHITE if ok else Color(0.75, 0.75, 0.75, 0.85)
		var pl: Label = b.get_meta("price_label")
		pl.add_theme_color_override("font_color", Art.GOLD if ok else Art.DANGER)


func _show_banner(text: String, sub := "", color := Art.UI_TEXT) -> void:
	for l in [_banner, _banner_sub]:
		l.visible = true
		l.modulate.a = 0.0
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_sub.text = sub
	_banner.pivot_offset = Vector2(500, 40)
	_banner.scale = Vector2(1.6, 1.6)
	var tw := create_tween().set_parallel()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for l in [_banner, _banner_sub]:
		tw.tween_property(l, "modulate:a", 1.0, 0.2)
		tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(1.6)


func _float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Art.FONT)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.position = pos + Vector2(-40, -40)
	l.size = Vector2(80, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fx_layer.add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 40, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _toggle_speed() -> void:
	Engine.time_scale = 2.0 if Engine.time_scale == 1.0 else 1.0
	_speed_label.text = "%dx" % int(Engine.time_scale)
	_speed_label.add_theme_color_override("font_color", Art.ACCENT if Engine.time_scale > 1.0 else Art.UI_TEXT)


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


## Verifica se um objeto de raio `r` em `center` não encosta na estrada, abrigo, terrenos ou prédios.
func _is_free(center: Vector2, r: float, margin := 8.0) -> bool:
	if _distance_to_path(center) < r + ROAD_WIDTH / 2.0 + margin:
		return false
	if SHELTER_RECT.grow(r + 30).has_point(center):
		return false
	for p in PLOTS:
		if center.distance_to(p) < r + PLOT_RADIUS + margin:
			return false
	for b in _buildings:
		if b.grow(r + margin).has_point(center):
			return false
	for t in _trees:
		if center.distance_to(Vector2(t.x, t.y)) < r + t.z:
			return false
	for c in _cars:
		if center.distance_to(c[0]) < r + 34:
			return false
	return true


func _generate_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for attempt in 400:
		var size := Vector2(rng.randf_range(50, 120), rng.randf_range(45, 100))
		var rect := Rect2(Vector2(rng.randf_range(0, 1280 - size.x), rng.randf_range(70, 720 - size.y)), size)
		var center := rect.get_center()
		if _is_free(center, size.length() / 2.0, 10.0):
			_buildings.append(rect)
	# Carros abandonados na beira da estrada.
	var car_colors := [Color(0.55, 0.18, 0.14), Color(0.25, 0.35, 0.5), Color(0.75, 0.72, 0.65),
			Color(0.35, 0.4, 0.3), Color(0.6, 0.5, 0.2)]
	var placed := 0
	for attempt in 300:
		if placed >= 7:
			break
		var p := Vector2(rng.randf_range(40, 1150), rng.randf_range(90, 700))
		var d := _distance_to_path(p)
		if d < ROAD_WIDTH / 2.0 + 26 or d > ROAD_WIDTH / 2.0 + 60 or not _is_free(p, 30, 2.0):
			continue
		# Alinha o carro com o trecho de estrada mais próximo, meio torto.
		var ang := 0.0
		var best := INF
		for i in _path.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, _path[i], _path[i + 1])
			if p.distance_to(q) < best:
				best = p.distance_to(q)
				ang = (_path[i + 1] - _path[i]).angle()
		_cars.append([p, ang + rng.randf_range(-0.5, 0.5), car_colors[placed % car_colors.size()]])
		placed += 1
	for attempt in 600:
		var r := rng.randf_range(16, 30)
		var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(70, 720))
		if _is_free(p, r, 2.0):
			_trees.append(Vector3(p.x, p.y, r))
	var ground := [Color(0.27, 0.31, 0.19), Color(0.2, 0.23, 0.15), Color(0.33, 0.3, 0.2),
			Color(0.24, 0.28, 0.17), Color(0.3, 0.27, 0.19)]
	for i in 220:
		_ground_blobs.append([Vector2(rng.randf_range(-40, 1320), rng.randf_range(-40, 760)),
				rng.randf_range(20, 80), ground[rng.randi() % ground.size()]])
	for i in 380:
		var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720))
		if _distance_to_path(p) > ROAD_WIDTH / 2.0 + 14:
			_tufts.append(p)
	# Rachaduras no asfalto.
	for i in 40:
		var seg := rng.randi() % (_path.size() - 1)
		var a := _path[seg]
		var b := _path[seg + 1]
		var p := a.lerp(b, rng.randf())
		var n := (b - a).normalized().orthogonal()
		p += n * rng.randf_range(-ROAD_WIDTH * 0.4, ROAD_WIDTH * 0.4)
		var pts := PackedVector2Array([p])
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for k in rng.randi_range(2, 4):
			dir = dir.rotated(rng.randf_range(-0.8, 0.8))
			p += dir * rng.randf_range(5, 12)
			if _distance_to_path(p) > ROAD_WIDTH / 2.0 - 3:
				break
			pts.append(p)
		if pts.size() > 1:
			_cracks.append(pts)


func _draw_map(ci: CanvasItem) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Chão: terra e mato misturados.
	ci.draw_rect(Rect2(0, 0, 1280, 720), Color(0.25, 0.28, 0.18))
	for g in _ground_blobs:
		var col: Color = g[2]
		col.a = 0.55
		ci.draw_circle(g[0], g[1], col)
	for t in _tufts:
		var c := Color(0.36, 0.42, 0.22, 0.8)
		ci.draw_line(t, t + Vector2(-3, -6), c, 1.5)
		ci.draw_line(t, t + Vector2(0, -8), c, 1.5)
		ci.draw_line(t, t + Vector2(3, -6), c, 1.5)
	# Estrada: acostamento de terra, meio-fio e asfalto.
	var edge := Color(0.36, 0.31, 0.22)
	_road_band(ci, ROAD_WIDTH + 26, edge)
	_road_band(ci, ROAD_WIDTH + 8, Color(0.5, 0.48, 0.43))
	_road_band(ci, ROAD_WIDTH, Color(0.22, 0.22, 0.23))
	for i in 60:
		var seg := rng.randi() % (_path.size() - 1)
		var p := _path[seg].lerp(_path[seg + 1], rng.randf())
		p += (_path[seg + 1] - _path[seg]).normalized().orthogonal() * rng.randf_range(-20, 20)
		ci.draw_circle(p, rng.randf_range(6, 16), Color(0.27, 0.27, 0.27, 0.5))
	for cr in _cracks:
		ci.draw_polyline(cr, Color(0.1, 0.1, 0.1, 0.8), 1.5)
	for i in _path.size() - 1:
		ci.draw_dashed_line(_path[i], _path[i + 1], Color(0.85, 0.75, 0.3, 0.55), 3.0, 16.0)
	# Manchas de sangue antigas no asfalto.
	for i in 10:
		var seg := rng.randi() % (_path.size() - 1)
		var p := _path[seg].lerp(_path[seg + 1], rng.randf())
		_blood(ci, p, rng.randf_range(8, 14), rng.randi(), 0.45)
	# Névoa de onde os zumbis vêm.
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(220, 0), Vector2(220, 720), Vector2(0, 720)]),
			PackedColorArray([Color(0.05, 0.08, 0.04, 0.75), Color(0.05, 0.08, 0.04, 0.0),
			Color(0.05, 0.08, 0.04, 0.0), Color(0.05, 0.08, 0.04, 0.75)]))
	# Carros abandonados.
	for car in _cars:
		_draw_car(ci, car[0], car[1], car[2])
	# Prédios em ruínas, com sombra e telhado.
	for b in _buildings:
		_draw_building(ci, b, rng)
	# Abrigo dos sobreviventes.
	_draw_shelter(ci)


## Árvores ficam por cima dos zumbis (copas), então têm uma camada própria.
func _draw_overlay_scenery(ci: CanvasItem) -> void:
	for t in _trees:
		var p := Vector2(t.x, t.y)
		var r: float = t.z
		ci.draw_circle(p + Vector2(7, 9), r, Color(0, 0, 0, 0.3))
		ci.draw_circle(p, r, Color(0.16, 0.22, 0.12))
		ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.25), r * 0.7, Color(0.22, 0.3, 0.15))
		ci.draw_circle(p + Vector2(r * 0.35, -r * 0.1), r * 0.55, Color(0.2, 0.27, 0.14))
		ci.draw_circle(p + Vector2(-r * 0.35, -r * 0.4), r * 0.3, Color(0.3, 0.38, 0.2))
	# Moldura escura nas bordas.
	var dark := Color(0, 0, 0, 0.45)
	var clear := Color(0, 0, 0, 0)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 60), Vector2(0, 60)]),
			PackedColorArray([dark, dark, clear, clear]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, 680), Vector2(1280, 680), Vector2(1280, 720), Vector2(0, 720)]),
			PackedColorArray([clear, clear, dark, dark]))


func _draw_plots(ci: CanvasItem) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	for i in PLOTS.size():
		if plot_towers[i]:
			continue
		var p: Vector2 = PLOTS[i]
		var sel := i == selected_plot
		ci.draw_circle(p + Vector2(3, 4), PLOT_RADIUS, Color(0, 0, 0, 0.25))
		ci.draw_circle(p, PLOT_RADIUS, Color(0.38, 0.37, 0.34))
		ci.draw_circle(p, PLOT_RADIUS - 4, Color(0.46, 0.45, 0.41))
		var ring := Art.ACCENT if sel else Color(0.95, 0.85, 0.5, 0.35 + 0.4 * pulse)
		var segs := 16
		for k in segs:
			if k % 2 == 0:
				ci.draw_arc(p, PLOT_RADIUS + 2, TAU * k / segs + _time * 0.6, TAU * (k + 1) / segs + _time * 0.6,
						6, ring, 3.0 if sel else 2.5)
		if sel:
			ci.draw_circle(p, PLOT_RADIUS + 10, Color(1, 0.7, 0.2, 0.15))
		var plus := Color(1, 0.9, 0.6, 0.9) if sel else Color(0.95, 0.9, 0.75, 0.75)
		ci.draw_line(p - Vector2(9, 0), p + Vector2(9, 0), plus, 4.0)
		ci.draw_line(p - Vector2(0, 9), p + Vector2(0, 9), plus, 4.0)


func _draw_splats(ci: CanvasItem) -> void:
	for sp in _splats:
		var a := clampf(1.0 - (sp[2] - 10.0) / 4.0, 0.0, 1.0)
		var grow := minf(1.0, sp[2] * 6.0)
		_blood(ci, sp[0], sp[1] * (0.6 + 0.6 * grow), sp[3], 0.8 * a)


func _blood(ci: CanvasItem, p: Vector2, r: float, seed_value: int, alpha: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var col := Color(0.42, 0.05, 0.04, alpha)
	ci.draw_circle(p, r, col)
	for i in 6:
		var d := Vector2.from_angle(rng.randf() * TAU)
		ci.draw_circle(p + d * r * rng.randf_range(0.7, 1.4), r * rng.randf_range(0.2, 0.45), col)
	ci.draw_circle(p, r * 0.55, Color(0.3, 0.03, 0.02, alpha))


func _road_band(ci: CanvasItem, width: float, color: Color) -> void:
	ci.draw_polyline(_path, color, width)
	for p in _path:
		ci.draw_circle(p, width / 2.0, color)


func _draw_car(ci: CanvasItem, pos: Vector2, ang: float, color: Color) -> void:
	ci.draw_set_transform(pos + Vector2(5, 7), ang, Vector2.ONE)
	Art.rounded_rect(ci, Rect2(-26, -13, 52, 26), 7, Color(0, 0, 0, 0.35))
	ci.draw_set_transform(pos, ang, Vector2.ONE)
	Art.rounded_rect(ci, Rect2(-26, -13, 52, 26), 7, color.darkened(0.45))
	Art.rounded_rect(ci, Rect2(-24, -11, 48, 22), 6, color)
	ci.draw_rect(Rect2(-6, -9, 18, 18), color.darkened(0.15))
	ci.draw_rect(Rect2(10, -9, 7, 18), Color(0.12, 0.16, 0.2))
	ci.draw_rect(Rect2(-12, -9, 5, 18), Color(0.12, 0.16, 0.2))
	# Ferrugem e capô amassado.
	ci.draw_circle(Vector2(-18, 5), 5, Color(0.45, 0.25, 0.1, 0.8))
	ci.draw_circle(Vector2(20, -6), 3, Color(0.45, 0.25, 0.1, 0.8))
	ci.draw_line(Vector2(14, 7), Vector2(22, 2), Color(0, 0, 0, 0.4), 1.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_building(ci: CanvasItem, b: Rect2, rng: RandomNumberGenerator) -> void:
	ci.draw_rect(Rect2(b.position + Vector2(9, 9), b.size), Color(0, 0, 0, 0.35))
	var tones := [Color(0.42, 0.38, 0.34), Color(0.36, 0.36, 0.38), Color(0.45, 0.33, 0.28),
			Color(0.38, 0.4, 0.35)]
	var wall: Color = tones[rng.randi() % tones.size()]
	ci.draw_rect(b, wall.darkened(0.4))
	var roof := b.grow(-4)
	ci.draw_rect(roof, wall)
	# Telhado com faixas e uma metade levemente mais escura (cumeeira).
	var horizontal := b.size.x >= b.size.y
	if horizontal:
		ci.draw_rect(Rect2(roof.position, Vector2(roof.size.x, roof.size.y / 2.0)), wall.lightened(0.06))
		var y := roof.position.y + 6
		while y < roof.end.y:
			ci.draw_line(Vector2(roof.position.x, y), Vector2(roof.end.x, y), Color(0, 0, 0, 0.12), 1.0)
			y += 7
	else:
		ci.draw_rect(Rect2(roof.position, Vector2(roof.size.x / 2.0, roof.size.y)), wall.lightened(0.06))
		var x := roof.position.x + 6
		while x < roof.end.x:
			ci.draw_line(Vector2(x, roof.position.y), Vector2(x, roof.end.y), Color(0, 0, 0, 0.12), 1.0)
			x += 7
	# Buraco no telhado e entulho.
	var hole := roof.position + Vector2(rng.randf_range(0.25, 0.75) * roof.size.x, rng.randf_range(0.25, 0.75) * roof.size.y)
	var hr := minf(roof.size.x, roof.size.y) * rng.randf_range(0.15, 0.25)
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(hole + Vector2.from_angle(TAU * i / 7.0) * hr * rng.randf_range(0.6, 1.2))
	ci.draw_colored_polygon(pts, Color(0.08, 0.08, 0.07))
	for i in 5:
		var d := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (b.size / 2.0 + Vector2(10, 10))
		ci.draw_circle(b.get_center() + d, rng.randf_range(2, 4), wall.darkened(0.25))
	if rng.randf() < 0.5:
		var ac := Rect2(roof.position + Vector2(6, 6), Vector2(12, 10))
		ci.draw_rect(ac, Color(0.6, 0.6, 0.6))
		ci.draw_rect(ac, Color(0.2, 0.2, 0.2), false, 1.5)
	ci.draw_rect(b, Color(0.08, 0.08, 0.08), false, 2.0)


func _draw_shelter(ci: CanvasItem) -> void:
	var r := SHELTER_RECT
	ci.draw_rect(Rect2(r.position + Vector2(10, 10), r.size), Color(0, 0, 0, 0.4))
	ci.draw_rect(r, Color(0.3, 0.3, 0.28))
	ci.draw_rect(r.grow(-6), Color(0.44, 0.44, 0.4))
	ci.draw_rect(r.grow(-18), Color(0.38, 0.38, 0.35))
	# Muro de sacos de areia na frente (lado da estrada).
	for i in 7:
		var y := r.position.y + 12 + i * 20
		if absf(y + 6 - 560) < 26:
			continue
		Art.ellipse(ci, Vector2(r.position.x - 4, y + 6), 8, 11, Color(0.4, 0.34, 0.22))
		Art.ellipse(ci, Vector2(r.position.x - 5, y + 5), 7, 10, Color(0.68, 0.59, 0.4))
	# Portão.
	ci.draw_rect(Rect2(r.position.x - 2, 540, 14, 40), Color(0.35, 0.22, 0.12))
	ci.draw_rect(Rect2(r.position.x - 2, 540, 14, 40), Color(0.15, 0.1, 0.05), false, 2.0)
	# Bandeira e placa.
	var pole := r.position + Vector2(r.size.x - 22, 22)
	ci.draw_circle(pole, 4, Color(0.2, 0.2, 0.2))
	ci.draw_colored_polygon(PackedVector2Array([pole, pole + Vector2(-30, -6), pole + Vector2(-26, 8)]),
			Color(0.3, 0.6, 0.25))
	var plate := Rect2(r.position.x + 10, r.position.y + 50, r.size.x - 20, 30)
	ci.draw_rect(plate, Color(0.55, 0.38, 0.2))
	ci.draw_rect(plate, Color(0.2, 0.12, 0.05), false, 2.0)
	ci.draw_string(Art.FONT, plate.position + Vector2(0, 22), "ABRIGO", HORIZONTAL_ALIGNMENT_CENTER,
			plate.size.x, 17, Color(0.98, 0.93, 0.8))
	ci.draw_circle(r.position + Vector2(30, 120), 8, Color(0.25, 0.25, 0.25))
	ci.draw_circle(r.position + Vector2(60, 130), 6, Color(0.5, 0.25, 0.15))
