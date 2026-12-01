extends Node2D
## Zumbi que anda pela estrada até o abrigo.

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
	var bob := Vector2(0, sin(_wobble) * 2.0)
	var side := _dir.orthogonal()
	# Braços esticados para frente, como todo zumbi que se preze.
	var arm_color := color.darkened(0.3)
	draw_line(bob + side * r * 0.6, bob + side * r * 0.5 + _dir * r * 1.5, arm_color, 4.0)
	draw_line(bob - side * r * 0.6, bob - side * r * 0.5 + _dir * r * 1.5, arm_color, 4.0)
	var body := Color.WHITE if _hit_flash > 0.0 else color
	draw_circle(bob, r, body)
	draw_arc(bob, r, 0.0, TAU, 24, color.darkened(0.5), 2.0)
	# Olhos vermelhos.
	var eye_base := bob + _dir * r * 0.45
	draw_circle(eye_base + side * r * 0.3, r * 0.16, Color(1, 0.15, 0.1))
	draw_circle(eye_base - side * r * 0.3, r * 0.16, Color(1, 0.15, 0.1))
	# Barra de vida.
	if hp < max_hp:
		var w := r * 2.0
		var top := Vector2(-r, -r - 12)
		draw_rect(Rect2(top, Vector2(w, 5)), Color(0.25, 0.05, 0.05))
		draw_rect(Rect2(top, Vector2(w * hp / max_hp, 5)), Color(0.4, 0.9, 0.3))
