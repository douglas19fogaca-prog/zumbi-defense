extends RefCounted
## Funções de desenho compartilhadas (torres, ícones da interface, sombras).
## Tudo é desenhado em código, sem imagens, para o APK continuar leve.

const FONT := preload("res://fonts/RussoOne-Regular.ttf")

# Imagens geradas para o jogo (pasta assets/).
const TOWER_TEX := {
	"atirador": preload("res://assets/atirador.png"),
	"metralhadora": preload("res://assets/metralhadora.png"),
	"lanca_chamas": preload("res://assets/lanca_chamas.png"),
}
const ZOMBIE_TEX := {
	"comum": preload("res://assets/comum.png"),
	"corredor": preload("res://assets/corredor.png"),
	"tanque": preload("res://assets/tanque.png"),
}
const GROUND_TEX := preload("res://assets/chao.png")
const ASPHALT_TEX := preload("res://assets/asfalto.png")
const ROOF_TEX := [preload("res://assets/telhado_a.png"), preload("res://assets/telhado_b.png")]
const CAR_TEX := preload("res://assets/carro.png")
const TREE_TEX := preload("res://assets/arvore.png")
const SHELTER_TEX := preload("res://assets/abrigo.png")

# Paleta da interface.
const UI_BG := Color(0.09, 0.1, 0.08, 0.88)
const UI_BG_LIGHT := Color(0.17, 0.18, 0.15, 0.95)
const UI_BORDER := Color(0.36, 0.38, 0.3)
const UI_TEXT := Color(0.95, 0.92, 0.82)
const UI_MUTED := Color(0.62, 0.62, 0.55)
const ACCENT := Color(0.96, 0.63, 0.18)
const DANGER := Color(0.84, 0.25, 0.2)
const GOOD := Color(0.42, 0.72, 0.3)
const GOLD := Color(1.0, 0.82, 0.25)


static func ellipse(ci: CanvasItem, pos: Vector2, rx: float, ry: float, color: Color) -> void:
	# Polígono em vez de draw_set_transform, para não desfazer a transformação de quem chama.
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func shadow(ci: CanvasItem, pos: Vector2, rx: float, alpha := 0.35) -> void:
	ellipse(ci, pos + Vector2(4, 6), rx, rx * 0.7, Color(0, 0, 0, alpha))


static func star(ci: CanvasItem, c: Vector2, r: float, color: Color, points := 5, inner := 0.45) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := -PI / 2.0 + PI * i / points
		pts.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * inner))
	ci.draw_colored_polygon(pts, color)


static func rounded_rect(ci: CanvasItem, rect: Rect2, radius: float, color: Color) -> void:
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	ci.draw_rect(rect.grow_individual(-r, 0, -r, 0), color)
	ci.draw_rect(rect.grow_individual(0, -r, 0, -r), color)
	for p in [rect.position + Vector2(r, r), rect.position + Vector2(rect.size.x - r, r),
			rect.position + Vector2(r, rect.size.y - r), rect.end - Vector2(r, r)]:
		ci.draw_circle(p, r, color)


# --- Ícones da interface -------------------------------------------------------

static func icon(ci: CanvasItem, kind: String, c: Vector2, s: float, color := Color.WHITE) -> void:
	match kind:
		"coin":
			ci.draw_circle(c + Vector2(0, s * 0.08), s * 0.48, Color(0.6, 0.42, 0.08))
			ci.draw_circle(c, s * 0.48, GOLD)
			ci.draw_circle(c, s * 0.34, Color(0.95, 0.7, 0.15))
			ci.draw_string(FONT, c + Vector2(-s * 0.5, s * 0.2), "$", HORIZONTAL_ALIGNMENT_CENTER,
					s, int(s * 0.55), Color(0.55, 0.35, 0.05))
		"heart":
			var r := s * 0.26
			ci.draw_circle(c + Vector2(-r * 0.95, -r * 0.4), r, color)
			ci.draw_circle(c + Vector2(r * 0.95, -r * 0.4), r, color)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.49, -r * 0.15), c + Vector2(s * 0.49, -r * 0.15), c + Vector2(0, s * 0.45),
			]), color)
			ci.draw_circle(c + Vector2(-r * 1.1, -r * 0.65), r * 0.3, Color(1, 1, 1, 0.45))
		"skull":
			ci.draw_circle(c + Vector2(0, -s * 0.08), s * 0.4, color)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.24, s * 0.12), Vector2(s * 0.48, s * 0.26)), color)
			var dark := Color(0.1, 0.1, 0.08)
			ci.draw_circle(c + Vector2(-s * 0.16, -s * 0.05), s * 0.11, dark)
			ci.draw_circle(c + Vector2(s * 0.16, -s * 0.05), s * 0.11, dark)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, s * 0.06), c + Vector2(-s * 0.06, s * 0.17), c + Vector2(s * 0.06, s * 0.17),
			]), dark)
			for i in 3:
				ci.draw_line(c + Vector2(-s * 0.12 + i * s * 0.12, s * 0.24),
						c + Vector2(-s * 0.12 + i * s * 0.12, s * 0.38), dark, maxf(1.0, s * 0.05))
		"play":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.3, -s * 0.38), c + Vector2(s * 0.4, 0), c + Vector2(-s * 0.3, s * 0.38),
			]), color)
		"fast":
			for dx in [-s * 0.22, s * 0.18]:
				ci.draw_colored_polygon(PackedVector2Array([
					c + Vector2(dx - s * 0.2, -s * 0.32), c + Vector2(dx + s * 0.22, 0),
					c + Vector2(dx - s * 0.2, s * 0.32),
				]), color)
		"close":
			var w := maxf(3.0, s * 0.14)
			ci.draw_line(c + Vector2(-s, -s) * 0.28, c + Vector2(s, s) * 0.28, color, w)
			ci.draw_line(c + Vector2(s, -s) * 0.28, c + Vector2(-s, s) * 0.28, color, w)
		"up":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s * 0.42), c + Vector2(s * 0.38, 0), c + Vector2(s * 0.14, 0),
				c + Vector2(s * 0.14, s * 0.4), c + Vector2(-s * 0.14, s * 0.4), c + Vector2(-s * 0.14, 0),
				c + Vector2(-s * 0.38, 0),
			]), color)
		"sell":
			icon(ci, "coin", c + Vector2(-s * 0.1, s * 0.08), s * 0.8)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.3, -s * 0.48), c + Vector2(s * 0.5, -s * 0.22), c + Vector2(s * 0.38, -s * 0.22),
				c + Vector2(s * 0.38, 0), c + Vector2(s * 0.22, 0), c + Vector2(s * 0.22, -s * 0.22),
				c + Vector2(s * 0.1, -s * 0.22),
			]), GOOD.lightened(0.2))


# --- Torres --------------------------------------------------------------------

## Desenha uma torre vista de cima, centrada em `c`. Usada no jogo e nos botões.
## `aim` é o ângulo do cano; `recoil` (0..1) recua a arma depois do tiro.
static func tower(ci: CanvasItem, kind: String, level: int, c: Vector2, aim: float,
		recoil := 0.0, s := 1.0) -> void:
	var r := 36.0 * s
	shadow(ci, c, r * 0.95, 0.45)
	# Anel de nível: prata no 2, dourado no 3.
	if level >= 2:
		var ring := Color(0.75, 0.8, 0.85) if level == 2 else GOLD
		ci.draw_circle(c, r + 3 * s, ring.darkened(0.3))
		ci.draw_arc(c, r + 3 * s, 0, TAU, 40, ring, 2.5 * s)
	var back := Vector2.from_angle(aim) * (-recoil * 3.0 * s)
	ci.draw_set_transform(c + back, aim, Vector2.ONE)
	ci.draw_texture_rect(TOWER_TEX[kind], Rect2(-r, -r, r * 2, r * 2), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Divisas de nível (até 3).
	for i in level:
		var y := r + 1.0 * s
		var x := (i - (level - 1) / 2.0) * 10.0 * s
		var pts := PackedVector2Array([
			c + Vector2(x - 5 * s, y - 2 * s), c + Vector2(x, y - 6.5 * s), c + Vector2(x + 5 * s, y - 2 * s),
			c + Vector2(x + 5 * s, y + 2 * s), c + Vector2(x, y - 2.5 * s), c + Vector2(x - 5 * s, y + 2 * s),
		])
		ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.7), 2.0 * s)
		ci.draw_colored_polygon(pts, GOLD)
