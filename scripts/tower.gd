extends Node2D
## Torre defensiva. Atira no zumbi mais adiantado dentro do alcance.

const Art := preload("res://scripts/art.gd")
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
var _recoil := 0.0
var _pop := 0.0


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
	_pop = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_cooldown -= delta
	_shot_time = maxf(0.0, _shot_time - delta)
	_flame_time = maxf(0.0, _flame_time - delta)
	_recoil = maxf(0.0, _recoil - delta * 8.0)
	_pop = maxf(0.0, _pop - delta * 3.0)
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
		_recoil = 1.0
		target.take_damage(damage())


func _draw() -> void:
	if selected:
		var rr := range_px()
		draw_circle(Vector2.ZERO, rr, Color(1, 0.85, 0.4, 0.07))
		var segs := 48
		for i in segs:
			if i % 2 == 0:
				draw_arc(Vector2.ZERO, rr, TAU * i / segs, TAU * (i + 1) / segs, 4,
						Color(1, 0.85, 0.4, 0.7), 2.5)
	# Chamas: três camadas (vermelho, laranja, amarelo) com faíscas.
	if _flame_time > 0.0:
		var reach := range_px()
		var layers := [[1.0, Color(0.85, 0.2, 0.05, 0.45)], [0.8, Color(1.0, 0.5, 0.1, 0.6)],
				[0.5, Color(1.0, 0.9, 0.4, 0.75)]]
		for layer in layers:
			var pts := PackedVector2Array([_aim * 27.0])
			for i in 11:
				var a := -FLAME_HALF_ANGLE + FLAME_HALF_ANGLE * 2.0 * i / 10.0
				pts.append(_aim.rotated(a * layer[0]) * reach * layer[0] * (0.8 + randf() * 0.2))
			if not Geometry2D.triangulate_polygon(pts).is_empty():
				draw_colored_polygon(pts, layer[1])
		for i in 6:
			var a := randf_range(-FLAME_HALF_ANGLE, FLAME_HALF_ANGLE)
			draw_circle(_aim.rotated(a) * reach * randf_range(0.3, 1.0), randf_range(2, 4),
					Color(1, 0.95, 0.6, 0.8))
	var s := 1.0 + 0.25 * sin(_pop * PI)
	Art.tower(self, kind, level, Vector2.ZERO, _aim.angle(), _recoil, s)
	# Tiro: rastro e clarão na boca do cano.
	if _shot_time > 0.0:
		var muzzle: Vector2 = _aim * 35.0
		draw_line(muzzle, _shot_target, Color(1, 0.9, 0.5, 0.9), 2.0 if kind == "atirador" else 1.5)
		Art.star(self, muzzle, 9.0, Color(1, 0.8, 0.3), 6, 0.4)
		draw_circle(muzzle, 3.5, Color(1, 1, 0.85))
		draw_circle(_shot_target, 4.0, Color(0.6, 0.05, 0.05, 0.8))
