extends RefCounted
## Funções de desenho compartilhadas (torres, ícones da interface, sombras).
## Tudo é desenhado em código, sem imagens, para o APK continuar leve.

const FONT := preload("res://fonts/RussoOne-Regular.ttf")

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
	# Base: plataforma de concreto com sacos de areia em volta.
	shadow(ci, c, 27 * s, 0.4)
	var pad := Color(0.42, 0.42, 0.4)
	if level == 2:
		pad = Color(0.45, 0.5, 0.56)
	elif level >= 3:
		pad = Color(0.56, 0.5, 0.36)
	ci.draw_circle(c, 26 * s, pad.darkened(0.45))
	ci.draw_circle(c, 24 * s, pad)
	var bags := 10
	for i in bags:
		var a := TAU * i / bags + 0.15
		var p := c + Vector2.from_angle(a) * 21.0 * s
		ci.draw_set_transform(p, a + PI / 2.0, Vector2(1.0, 0.62))
		ci.draw_circle(Vector2.ZERO, 7.2 * s, Color(0.38, 0.32, 0.2))
		ci.draw_circle(Vector2(0, -1.2) * s, 6.2 * s, Color(0.66, 0.57, 0.38))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(c, 15 * s, pad.darkened(0.15))
	# Divisas de nível (até 3).
	for i in level:
		var y := 30.0 * s
		var x := (i - (level - 1) / 2.0) * 9.0 * s
		ci.draw_colored_polygon(PackedVector2Array([
			c + Vector2(x - 4.5 * s, y - 2 * s), c + Vector2(x, y - 6 * s), c + Vector2(x + 4.5 * s, y - 2 * s),
			c + Vector2(x + 4.5 * s, y + 1.5 * s), c + Vector2(x, y - 2.5 * s), c + Vector2(x - 4.5 * s, y + 1.5 * s),
		]), GOLD)

	var back := -recoil * 4.0
	ci.draw_set_transform(c, aim, Vector2(s, s))
	match kind:
		"atirador":
			# Soldado de capacete com fuzil comprido.
			ci.draw_rect(Rect2(Vector2(back + 2, -2), Vector2(32, 4)), Color(0.12, 0.12, 0.12))
			ci.draw_rect(Rect2(Vector2(back + 8, -3), Vector2(8, 6)), Color(0.3, 0.2, 0.12))
			ci.draw_rect(Rect2(Vector2(back + 30, -3), Vector2(4, 6)), Color(0.12, 0.12, 0.12))
			ci.draw_circle(Vector2(back + 10, 6), 3.0, Color(0.85, 0.66, 0.5))
			ellipse(ci, Vector2(-1, 0), 8.0, 12.0, Color(0.26, 0.33, 0.2))
			ci.draw_circle(Vector2(0, 0), 7.5, Color(0.33, 0.42, 0.24))
			ci.draw_arc(Vector2(0, 0), 7.5, 0, TAU, 20, Color(0.18, 0.23, 0.13), 1.5)
			ci.draw_circle(Vector2(-1.5, -1.5), 2.2, Color(0.45, 0.55, 0.33))
		"metralhadora":
			# Torreta quadrada com dois canos e caixa de munição.
			for y in [-4.0, 4.0]:
				ci.draw_rect(Rect2(Vector2(back + 6, y - 2.2), Vector2(22, 4.4)), Color(0.13, 0.13, 0.13))
				ci.draw_rect(Rect2(Vector2(back + 24, y - 2.8), Vector2(5, 5.6)), Color(0.22, 0.22, 0.22))
			ci.draw_rect(Rect2(Vector2(-11, -11), Vector2(20, 22)), Color(0.24, 0.25, 0.2))
			ci.draw_rect(Rect2(Vector2(-10, -10), Vector2(18, 20)), Color(0.55, 0.52, 0.3))
			ci.draw_rect(Rect2(Vector2(-6, -6), Vector2(10, 12)), Color(0.44, 0.42, 0.24))
			ci.draw_rect(Rect2(Vector2(-14, 4), Vector2(8, 8)), Color(0.3, 0.36, 0.2))
			for i in 4:
				ci.draw_rect(Rect2(Vector2(-9 + i * 4, -10), Vector2(2, 20)), Color(0, 0, 0, 0.12))
		"lanca_chamas":
			# Dois tanques de combustível e um bico largo.
			ci.draw_rect(Rect2(Vector2(back + 6, -3.5), Vector2(16, 7)), Color(0.2, 0.2, 0.2))
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(back + 20, -4), Vector2(back + 27, -6.5), Vector2(back + 27, 6.5), Vector2(back + 20, 4),
			]), Color(0.3, 0.3, 0.3))
			ci.draw_circle(Vector2(back + 27, 0), 2.5, Color(1.0, 0.6, 0.15))
			for y in [-6.5, 6.5]:
				ellipse(ci, Vector2(-4, y), 9.0, 6.0, Color(0.45, 0.1, 0.07))
				ellipse(ci, Vector2(-4, y), 8.0, 5.0, Color(0.8, 0.2, 0.12))
				ci.draw_rect(Rect2(Vector2(-6, y - 4), Vector2(3, 8)), Color(0.95, 0.8, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
