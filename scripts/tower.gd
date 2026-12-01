extends Node2D
## Torre defensiva. Atira no zumbi mais adiantado dentro do alcance.

const MAX_LEVEL := 3
## Meio ângulo do cone do lança-chamas, em radianos.
const FLAME_HALF_ANGLE := deg_to_rad(35.0)

var kind := ""
var data: Dictionary
var level := 1
## Total gasto nesta torre (compra + melhorias), base do valor de venda.
var spent := 0
var selected := false

var _cooldown := 0.0
var _aim := Vector2.RIGHT
var _shot_target := Vector2.ZERO
var _shot_time := 0.0
var _flame_time := 0.0


func setup(k: String, d: Dictionary) -> void:
	kind = k
	data = d
	spent = d.cost


func damage() -> float:
	return data.damage * (1.0 + 0.6 * (level - 1))


func range_px() -> float:
	return data.range * (1.0 + 0.12 * (level - 1))


func upgrade_cost() -> int:
	return int(data.cost * 0.75 * level)


func sell_value() -> int:
	return int(spent * 0.6)


func upgrade() -> void:
	spent += upgrade_cost()
	level += 1
	queue_redraw()


func _process(delta: float) -> void:
	_cooldown -= delta
	_shot_time = maxf(0.0, _shot_time - delta)
	_flame_time = maxf(0.0, _flame_time - delta)
	var target := _find_target()
	if target:
		_aim = (target.global_position - global_position).normalized()
		if _cooldown <= 0.0:
			_cooldown = 1.0 / data.fire_rate
			_fire(target)
	queue_redraw()


func _in_range(z: Node2D) -> bool:
	return not z.dead and z.global_position.distance_to(global_position) <= range_px() + z.radius


func _find_target() -> Node2D:
	var best: Node2D = null
	for z in get_tree().get_nodes_in_group("zombies"):
		if _in_range(z) and (best == null or z.progress > best.progress):
			best = z
	return best


func _fire(target: Node2D) -> void:
	if data.get("flame", false):
		# Lança-chamas: queima todos os zumbis dentro do cone.
		for z in get_tree().get_nodes_in_group("zombies"):
			if _in_range(z):
				var to_z: Vector2 = z.global_position - global_position
				if to_z.length() < 1.0 or absf(_aim.angle_to(to_z)) <= FLAME_HALF_ANGLE:
					z.take_damage(damage())
		_flame_time = 0.2
	else:
		_shot_target = target.global_position - global_position
		_shot_time = 0.06
		target.take_damage(damage())


func _draw() -> void:
	var c: Color = data.color
	if selected:
		draw_circle(Vector2.ZERO, range_px(), Color(1, 1, 1, 0.08))
		draw_arc(Vector2.ZERO, range_px(), 0.0, TAU, 64, Color(1, 1, 1, 0.5), 2.0)
	# Chamas.
	if _flame_time > 0.0:
		var pts := PackedVector2Array([Vector2.ZERO])
		var reach := range_px() * (0.8 + randf() * 0.2)
		for i in 9:
			var a := -FLAME_HALF_ANGLE + FLAME_HALF_ANGLE * 2.0 * i / 8.0
			pts.append(_aim.rotated(a) * reach * (0.85 + randf() * 0.15))
		draw_colored_polygon(pts, Color(1.0, 0.45, 0.1, 0.55))
	# Base de sacos de areia.
	draw_circle(Vector2.ZERO, 24, Color(0.55, 0.48, 0.33))
	draw_arc(Vector2.ZERO, 24, 0.0, TAU, 32, Color(0.3, 0.25, 0.15), 3.0)
	draw_circle(Vector2.ZERO, 15, c.darkened(0.2))
	# Cano apontando para o alvo.
	var barrel_len: float = data.barrel
	draw_line(Vector2.ZERO, _aim * barrel_len, Color(0.15, 0.15, 0.15), data.barrel_width)
	draw_circle(Vector2.ZERO, 9, c)
	# Rastro do tiro.
	if _shot_time > 0.0:
		draw_line(_aim * barrel_len, _shot_target, Color(1, 0.95, 0.5), 2.0)
		draw_circle(_aim * barrel_len, 5, Color(1, 0.85, 0.3))
	# Nível: pontinhos amarelos.
	for i in level:
		draw_circle(Vector2(-10 + i * 10, 30), 3.5, Color(1, 0.85, 0.2))
