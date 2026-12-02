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
	Art.shadow(self, Vector2.ZERO, r * 1.1, 0.35)
	var tex: Texture2D = Art.ZOMBIE_TEX[kind]
	# A imagem tem o zumbi olhando para a direita, com os braços à frente.
	var length := r * 5.0
	var sz := Vector2(length, length * tex.get_height() / tex.get_width())
	draw_set_transform(Vector2.ZERO, ang + step * 0.1, Vector2(1.0 + step * 0.04, 1.0))
	var mod := Color(2.2, 1.6, 1.6) if _hit_flash > 0.0 else Color.WHITE
	draw_texture_rect(tex, Rect2(Vector2(-length * 0.42, -sz.y / 2.0), sz), false, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Barra de vida.
	if hp < max_hp:
		var w := maxf(28.0, r * 2.2)
		var top := Vector2(-w / 2.0, -r - 18)
		draw_rect(Rect2(top - Vector2(1, 1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.7))
		var f := clampf(hp / max_hp, 0.0, 1.0)
		var col := Art.GOOD if f > 0.5 else (Art.ACCENT if f > 0.25 else Art.DANGER)
		draw_rect(Rect2(top, Vector2(w * f, 5)), col)
