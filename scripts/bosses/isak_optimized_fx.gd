## Dibujo PROVISIONAL por codigo del jefe final (paso 21 de docs/propuesta-mundo-6.md
## §7; paleta B del Mundo 6 por nombre, arena.<clave>_color de
## data/bosses/isak_optimized.json). Sin AutoSprite: la copia es la hoja de Isak
## tintada (IsakOptimized.CopySprite); aqui va lo demas:
## - el cuarto: muebles (cama, estanteria, escritorio, armario) sobre los tiles, la
##   ventana de la pared izquierda y el espejo de la derecha (roto en el final);
## - los AVISOS de la copia (lineas y franjas en texto_claro: 6-12 cuadros) y sus
##   ataques (plata clara);
## - fase 1: «RECALCULANDO» en el celular de la copia y la CUENTA de tres segmentos
##   sobre su cabeza; aturdida, «ATURDIDA» y la cuenta del aturdido;
## - fase 2: con el Debug, los CABLES de la espalda de la copia a los conectores; los
##   encontrados brillan siempre; el contador «Cables: n/4» arriba;
## - las chispas de «la señal no entra» (ataques que no entran en la zona).
class_name IsakOptimizedFx
extends Node2D

var boss: IsakOptimized
## Que dibuja (paso 25): &"room" solo el cuarto (debajo de la penumbra, z 38),
## &"front" todo lo demas (avisos, ataques, cuentas y cables, por encima: lo jugable
## se ve siempre) y &"all" las dos cosas (sin penumbra).
var layer: StringName = &"all"
var _font: Font


func _ready() -> void:
	if boss != null:
		var path: String = String(boss.arena_value("font", "res://assets/sprites/ui/text_font.fnt"))
		if ResourceLoader.exists(path):
			_font = load(path) as Font


func _c(key: String, fallback: String) -> Color:
	var name: String = String(boss.arena_value(key, ""))
	if name.begins_with("#"):
		return Color.html(name)
	return World6ObjectsConfig.color(name, Color(fallback))


func _draw() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	if layer != &"front":
		_draw_room()
	if layer == &"room":
		return
	_draw_warns()
	_draw_attacks()
	match boss.get_phase():
		1:
			_draw_duel()
		2:
			_draw_cables()
	for s: Dictionary in boss.get_sparks():
		var p: Vector2 = s["pos"]
		var glitch: Color = _c("glitch_color", "#b7a2ff")
		for i: int in 4:
			draw_rect(Rect2(p + Vector2(-14.0 + i * 8.0, -10.0 + (i % 2) * 10.0), Vector2(6.0, 4.0)), glitch)
	var label: String = boss.get_label()
	if not label.is_empty():
		_text(label, boss.get_copy_rect().position + Vector2(-40.0, -40.0), _c("text_color", "#dde3ec"))


func _text(text: String, at: Vector2, color: Color, size: int = 24) -> void:
	if _font == null:
		return
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


# --- El cuarto ---

func _draw_room() -> void:
	var t: float = 64.0
	var dark: Color = _c("night_color", "#0b0e15")
	var body: Color = World6ObjectsConfig.color("gris_torre", Color("#4a5366"))
	var trim: Color = World6ObjectsConfig.color("plata", Color("#8e98ab"))
	# Ventana (pared izquierda) con su reflejo.
	var w: Array = boss.arena_value("window", [0, 3, 3])
	var wr := Rect2(boss.cell(float(w[0]), float(w[1])) + Vector2(16.0, 0.0), Vector2(t - 16.0, float(w[2]) * t))
	draw_rect(wr, _c("window_color", "#1e2430"))
	draw_rect(wr, trim, false, 3.0)
	draw_line(wr.position + Vector2(wr.size.x * 0.5, 0.0), wr.position + Vector2(wr.size.x * 0.5, wr.size.y), trim, 2.0)
	# Espejo de la pared derecha (por el escapa la copia; roto en el final).
	var mr: Rect2 = boss.get_mirror_rect()
	draw_rect(mr, World6ObjectsConfig.color("azul_sombra", Color("#3b5a85")))
	draw_rect(mr, _c("mirror_color", "#8e98ab"), false, 3.0)
	if boss.is_mirror_broken():
		var c: Vector2 = mr.get_center()
		for a: float in [0.4, 1.3, 2.2, 3.4, 4.6, 5.5]:
			draw_line(c, c + Vector2(cos(a), sin(a)) * 60.0, dark, 3.0)
	# Muebles sobre los tiles (solo aspecto).
	var bed: Rect2 = boss.get_furniture_rect("bed")
	draw_rect(Rect2(bed.position + Vector2(0.0, t - 14.0), Vector2(bed.size.x, 14.0)),
		World6ObjectsConfig.color("azul_cable", Color("#6f9fd8")))
	draw_rect(Rect2(bed.position + Vector2(4.0, t - 26.0), Vector2(40.0, 12.0)), trim)
	var shelf: Rect2 = boss.get_furniture_rect("shelf")
	draw_rect(Rect2(shelf.position + Vector2(0.0, t - 6.0), Vector2(shelf.size.x, 6.0)), trim)
	var desk: Rect2 = boss.get_furniture_rect("desk")
	draw_rect(Rect2(desk.position + Vector2(0.0, t), Vector2(desk.size.x, 10.0)), trim)
	draw_rect(Rect2(desk.position + Vector2(4.0, t + 10.0), Vector2(8.0, t - 10.0)), body)
	var ward: Rect2 = boss.get_furniture_rect("wardrobe")
	var ward_body := Rect2(ward.position + Vector2(0.0, t), Vector2(ward.size.x, 4.0 * t))
	draw_rect(ward_body, body)
	draw_rect(ward_body, trim, false, 2.0)
	draw_line(ward_body.position + Vector2(ward_body.size.x * 0.5, 0.0),
		ward_body.position + Vector2(ward_body.size.x * 0.5, ward_body.size.y), trim, 2.0)


# --- Avisos y ataques ---

func _draw_warns() -> void:
	var warn: Color = _c("warn_color", "#dde3ec")
	for s: Dictionary in boss.get_warn_shapes():
		if s.has("line"):
			var pts: Array = s["line"]
			_dashed(pts[0], pts[1], warn, 3.0)
		elif s.has("rect"):
			draw_rect(s["rect"], warn)
		elif s.has("circle"):
			draw_arc(s["circle"], float(s["radius"]), 0.0, TAU, 32, warn, 2.0)


func _dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var length: float = a.distance_to(b)
	if length <= 0.0:
		return
	var dir: Vector2 = (b - a) / length
	var d: float = 0.0
	while d < length:
		draw_line(a + dir * d, a + dir * minf(d + 12.0, length), color, width)
		d += 20.0


func _draw_attacks() -> void:
	var col: Color = _c("attack_color", "#c4cbd8")
	col.a = 0.85
	for s: Dictionary in boss.get_attack_shapes():
		if s.has("rect"):
			if boss.get_move_id() == &"dash" or boss.get_move_id() == &"ram":
				continue
			draw_rect(s["rect"], col)
		elif s.has("center"):
			draw_arc(s["center"], float(s["radius"]), 0.0, TAU, 32, col, 6.0)


# --- Fase 1: recalculando y aturdida ---

func _draw_duel() -> void:
	var phase := boss.get_phase_module() as FinalPhaseDuel
	if phase == null or not boss.is_window_open():
		return
	var r: Rect2 = boss.get_copy_rect()
	var total: float = float(boss.lap_value("stun_s" if phase.is_stunned() else "recalc_s", 1.5))
	var left: float = boss.get_window_time_left()
	var segments: int = 3
	var lit: int = clampi(ceili(left / maxf(total, 0.01) * float(segments) - 0.001), 0, segments)
	var on: Color = _c("text_color", "#dde3ec")
	var off: Color = _c("dim_text_color", "#7d8698")
	for i: int in segments:
		draw_rect(Rect2(r.position + Vector2(-12.0 + i * 20.0, -22.0), Vector2(16.0, 8.0)), on if i < lit else off)
	if phase.is_stunned():
		_text("ATURDIDA", r.position + Vector2(-34.0, -30.0), on)
		var c: Vector2 = r.position + Vector2(r.size.x * 0.5, 6.0)
		for i: int in 3:
			var a: float = boss.get_time() * 6.0 + i * TAU / 3.0
			draw_circle(c + Vector2(cos(a) * 18.0, sin(a) * 6.0), 3.0, on)
	else:
		# El rotulo en su celular (la copia se para en seco).
		var phone: Vector2 = r.position + Vector2(r.size.x * 0.5 + boss.get_copy_facing() * 14.0, 40.0)
		draw_rect(Rect2(phone - Vector2(6.0, 9.0), Vector2(12.0, 18.0)), on)


# --- Fase 2: cables ---

func _draw_cables() -> void:
	var phase := boss.get_phase_module() as FinalPhaseCables
	if phase == null:
		return
	var revealed: bool = DebugMode.get_intensity() > 0.0
	var back: Vector2 = boss.get_copy_rect().get_center() - Vector2(boss.get_copy_facing() * 10.0, 10.0)
	var cable: Color = _c("cable_color", "#a9c6ec")
	var connector: Color = _c("connector_color", "#c4cbd8")
	var pulse_a: float = 0.6 + 0.4 * sin(boss.get_time() * 6.0)
	for i: int in phase.get_cable_count():
		if phase.is_cut(i):
			continue
		var rect: Rect2 = phase.get_rect(i)
		if revealed:
			draw_line(back, rect.get_center(), cable, 2.0)
		if revealed or phase.is_found(i):
			var c: Color = connector
			if phase.is_found(i):
				c.a = pulse_a
				draw_rect(rect.grow(4.0), Color(cable, 0.35 * pulse_a))
			draw_rect(rect, c)
	var done: int = phase.get_cuts()
	_text("Cables: %d/%d" % [done, phase.get_cable_count()], Vector2(560.0, 176.0), _c("text_color", "#dde3ec"))
