extends Node2D
## Zumbi que anda pela estrada até o abrigo.

const Art := preload("res://scripts/art.gd")

signal died(zombie: Node2D, reward: int)
signal reached_end(zombie: Node2D, damage: int)

var path: PackedVector2Array
var segment := 0
## Distância já percorrida; as torres miram no zumbi mais adiantado.
var progress := 0.0
var max_hp := 60.0
var hp := 60.0
var speed := 45.0
var reward := 5
var damage := 1
var radius := 14.0
var color := Color(0.4, 0.55, 0.3)
var shirt := Color(0.3, 0.35, 0.5)
var kind := ""
var dead := false

var _dir := Vector2.RIGHT
var _wobble := 0.0
var _hit_flash := 0.0


func setup(data: Dictionary, hp_mult: float, p: PackedVector2Array) -> void:
	path = p
	max_hp = data.hp * hp_mult
	hp = max_hp
	speed = data.speed
	reward = data.reward
	damage = data.damage
	radius = data.radius
	color = data.color
	shirt = data.shirt
	kind = data.kind
	position = path[0]
	_wobble = randf() * TAU
	add_to_group("zombies")


func _process(delta: float) -> void:
	if dead:
		return
	var step := speed * delta
	while step > 0.0 and segment < path.size() - 1:
		var target := path[segment + 1]
		var dist := position.distance_to(target)
		if step >= dist:
			position = target
			segment += 1
			step -= dist
			progress += dist
		else:
			_dir = (target - position).normalized()
			position = position.move_toward(target, step)
			progress += step
			step = 0.0
	if segment >= path.size() - 1:
		dead = true
		reached_end.emit(self, damage)
		queue_free()
		return
	_wobble += delta * speed * 0.12
	_hit_flash = maxf(0.0, _hit_flash - delta)
	queue_redraw()


func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	_hit_flash = 0.07
	if hp <= 0.0:
		dead = true
		died.emit(self, reward)
		queue_free()


func _draw() -> void:
	var r := radius
	var ang := _dir.angle()
	var step := sin(_wobble)
	Art.shadow(self, Vector2.ZERO, r * 1.05, 0.3)
	draw_set_transform(Vector2.ZERO, ang + step * 0.08, Vector2.ONE)
	var flash := _hit_flash > 0.0
	var skin := Color(1, 1, 1) if flash else color
	var cloth := Color(1, 0.9, 0.9) if flash else shirt
	# Pernas: uma para frente, outra para trás.
	var leg := Color(0.2, 0.2, 0.25) if kind != "tanque" else Color(0.25, 0.2, 0.18)
	draw_circle(Vector2(step * r * 0.45, r * 0.45), r * 0.3, leg)
	draw_circle(Vector2(-step * r * 0.45, -r * 0.45), r * 0.3, leg)
	# Braços esticados para frente, como todo zumbi que se preze.
	for sgn in [-1.0, 1.0]:
		var sh := Vector2(r * 0.1, sgn * r * 0.75)
		var hand := Vector2(r * 1.45 + sgn * step * r * 0.2, sgn * r * 0.55)
		draw_line(sh, hand, cloth.darkened(0.15), r * 0.42)
		draw_circle(hand, r * 0.24, skin.darkened(0.1))
	# Tronco (camisa rasgada) e cabeça.
	Art.ellipse(self, Vector2.ZERO, r * 0.7, r * 1.0, cloth.darkened(0.35))
	Art.ellipse(self, Vector2.ZERO, r * 0.62, r * 0.92, cloth)
	draw_circle(Vector2(-r * 0.15, r * 0.35), r * 0.18, cloth.darkened(0.3))
	draw_circle(Vector2(r * 0.2, -r * 0.5), r * 0.12, Color(0.5, 0.08, 0.06))
	var head := Vector2(r * 0.25, 0)
	draw_circle(head, r * 0.5, skin.darkened(0.35))
	draw_circle(head, r * 0.45, skin)
	draw_circle(head + Vector2(-r * 0.15, -r * 0.1), r * 0.28, skin.darkened(0.25))
	if kind == "tanque":
		draw_arc(head, r * 0.47, PI * 0.6, PI * 1.4, 12, Color(0.15, 0.15, 0.15), r * 0.12)
	# Olhos vermelhos brilhando.
	for sgn in [-1.0, 1.0]:
		var e := head + Vector2(r * 0.28, sgn * r * 0.17)
		draw_circle(e, r * 0.15, Color(1, 0.2, 0.1, 0.35))
		draw_circle(e, r * 0.08, Color(1, 0.3, 0.15))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Barra de vida.
	if hp < max_hp:
		var w := maxf(28.0, r * 2.2)
		var top := Vector2(-w / 2.0, -r - 16)
		draw_rect(Rect2(top - Vector2(1, 1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.7))
		var f := clampf(hp / max_hp, 0.0, 1.0)
		var col := Art.GOOD if f > 0.5 else (Art.ACCENT if f > 0.25 else Art.DANGER)
		draw_rect(Rect2(top, Vector2(w * f, 5)), col)
