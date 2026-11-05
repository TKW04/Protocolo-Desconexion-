## Con el arte final (AutoSprite, 2026-11-04) el rack es el cuadro de
## MasterNode.get_art_texture() y aqui solo va el LED por codigo encima; sin el,
## aspecto PROVISIONAL por codigo del Nodo Maestro (paleta B del Mundo 6;
## docs/propuesta-mundo-6.md §5; 2026-11-04). Dos capas: `front` falso (detras de
## Isak: el rack, su LED, los cables de las replicas y los sectores del suelo) y
## verdadero (delante: lo que avisa y lo que dana: anillo y cuenta de la ventana,
## carteles, onda de datos, abanicos, columnas de datos, tic del compas, chispa de
## la copia y el brillo de Eco al absorber el sobre). Solo lee la API de MasterNode.
class_name MasterNodeFx
extends Node2D

const BIG_SCALE: float = 4.0
const LABEL_SCALE: float = 2.0

var boss: MasterNode
var front: bool = false
var _font: Font


func _ready() -> void:
	if boss != null:
		var path: String = String((boss.get_config().get("arena", {}) as Dictionary).get("font", ""))
		if ResourceLoader.exists(path):
			_font = load(path) as Font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	if front:
		_draw_front()
	else:
		_draw_back()


# --- Detras de Isak ---

func _draw_back() -> void:
	if boss.is_hidden():
		return
	if boss.get_phase() == 1 and boss.is_fighting():
		_draw_cables()
	if boss.is_mirror_active():
		_draw_rack(boss.get_slot_rect(boss.get_real_slot()), boss.is_led_red(), boss.is_fan_warning(boss.get_real_slot()), false)
		for i: int in boss.get_copy_count():
			_draw_rack(boss.get_copy_rect(i), boss.is_copy_led_red(i), boss.is_fan_warning(boss.get_copy_slot(i)), true, i)
	else:
		_draw_rack(boss.get_rack_rect(), boss.is_led_red(), false, false)


func _draw_rack(r: Rect2, red: bool, warn: bool, copy: bool, copy_index: int = 0) -> void:
	if r.size.x <= 0.0:
		return
	var panel: Color = boss.color("panel_color", Color("#2a3140"))
	var strip := Rect2(r.position.x + 10.0, r.position.y + 14.0, r.size.x - 20.0, 12.0)
	# Arte final (AutoSprite): el dibujo del rack; el LED por codigo va encima de su franja.
	var art: Texture2D = boss.get_art_texture(copy, copy_index)
	if art != null:
		draw_texture(art, boss.get_art_position(r))
		strip = Rect2(r.position + MasterNode.ART_LED_RECT.position, MasterNode.ART_LED_RECT.size)
		if boss.is_defeated():
			return
	else:
		var body: Color = boss.color("body_color", Color("#4a5366"))
		var trim: Color = boss.color("trim_color", Color("#8e98ab"))
		draw_rect(r, body)
		draw_rect(r, trim, false, 4.0)
		var y: float = r.position.y + 40.0
		while y < r.end.y - 20.0:
			draw_rect(Rect2(r.position.x + 12.0, y, r.size.x - 24.0, 20.0), panel)
			draw_rect(Rect2(r.end.x - 26.0, y + 7.0, 6.0, 6.0), boss.color("led_dim_color", Color("#3b5a85")))
			y += 32.0
	# Franja de LED que «mira» a Isak (rojo fijo con la ventana abierta).
	draw_rect(strip, panel)
	if red:
		draw_rect(strip, boss.color("window_color", Color("#ff4a2a")))
	else:
		var isak: Isak = boss.find_isak()
		var t: float = 0.5
		if isak != null:
			var a: Rect2 = boss.get_arena_rect()
			t = clampf((isak.global_position.x - a.position.x) / maxf(a.size.x, 1.0), 0.0, 1.0)
		var x: float = strip.position.x + t * (strip.size.x - 16.0)
		draw_rect(Rect2(x, strip.position.y, 16.0, strip.size.y), boss.color("led_color", Color("#6f9fd8")))
	if warn:
		draw_rect(r.grow(4.0), boss.color("warn_color", Color("#dde3ec")), false, 3.0)
	# Destello del intercambio solo en el provisional: con el arte final ya brilla la
	# animacion swap y los dos juntos dejaban los racks casi blancos (2026-11-04).
	if boss.is_flashing() and art == null:
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.6))


func _draw_cables() -> void:
	var rack: Rect2 = boss.get_rack_rect()
	var cable: Color = boss.color("cable_color", Color("#a9c6ec"))
	var hz: float = float(boss.section("replicas").get("cable_pulse_hz", 1.5))
	var replicas: Array[ServerNode] = boss.get_replicas()
	for i: int in replicas.size():
		var rr: Rect2 = boss.get_replica_rect(i)
		var from := Vector2(rr.get_center().x, rr.position.y + 16.0)
		var to := Vector2(rack.position.x if from.x < rack.position.x else rack.end.x, rack.position.y + 30.0)
		if boss.is_replica_connected(i):
			var a: float = 0.55 + 0.45 * sin(boss.get_time() * TAU * hz)
			draw_line(from, to, Color(cable, a), 4.0)
			draw_rect(rr.grow(4.0), Color(cable, a), false, 2.0)
		elif boss.is_reconnect_warning(i):
			if int(boss.get_time() * 6.0) % 2 == 0:
				draw_dashed_line(from, to, cable, 2.0, 10.0)


## Sectores del suelo (delante de las baldosas): encendidos, el bloque en azul
## palido que late con una columna de luz encima y su contorno; apagados, un
## contorno tenue; repuestos (golpe suelto), oscuros.
func _draw_sectors() -> void:
	var lit_color: Color = boss.color("sector_color", Color("#a9c6ec"))
	var dim: Color = boss.color("dim_text_color", Color("#7d8698"))
	var text_c: Color = boss.color("text_color", Color("#dde3ec"))
	for i: int in boss.get_sector_cols().size():
		var r: Rect2 = boss.get_sector_rect(i)
		if boss.is_sector_lit(i):
			var a: float = 0.65 + 0.35 * sin(boss.get_time() * TAU * 3.0)
			draw_rect(r, Color(lit_color, a))
			for k: int in 4:
				draw_rect(Rect2(r.position.x + 8.0, r.position.y - 24.0 * float(k + 1), r.size.x - 16.0, 24.0),
					Color(lit_color, a * (0.45 - 0.1 * float(k))))
			draw_rect(r, text_c, false, 3.0)
		else:
			draw_rect(r.grow(-2.0), Color(dim, 0.6), false, 2.0)


# --- Delante de Isak ---

func _draw_front() -> void:
	var text_c: Color = boss.color("text_color", Color("#dde3ec"))
	if boss.is_fighting() and boss.get_phase() == 3:
		_draw_sectors()
	if boss.is_fighting():
		_draw_wave()
		_draw_shots()
		_draw_column()
		_draw_beat()
		if boss.is_window_open():
			_draw_window()
		var label: String = boss.get_label()
		if not label.is_empty():
			# Debajo del cuadro de Eco (arriba, hasta y ~ 170) y encima de la cuenta.
			var r: Rect2 = boss.get_rack_rect()
			var at := Vector2(r.get_center().x, maxf(r.position.y - 28.0, 200.0))
			if boss.get_phase() == 3 and boss.is_rack_up() and not boss.is_window_open():
				at.y = 300.0
			_text(label, at, LABEL_SCALE, text_c)
		if boss.is_spark_visible():
			var c: Rect2 = boss.get_copy_rect()
			var p := Vector2(c.get_center().x, boss.get_core_point().y)
			for k: int in 6:
				var ang: float = TAU * float(k) / 6.0
				draw_line(p, p + Vector2(cos(ang), sin(ang)) * 18.0, boss.color("copy_color", Color("#8e98ab")), 3.0)
	if boss.get_absorb_left() >= 0.0:
		var eco: Node2D = boss.find_eco()
		if eco != null:
			var k: float = clampf(boss.get_absorb_left(), 0.0, 1.0)
			draw_arc(eco.global_position, 22.0 + 10.0 * (1.0 - k), 0.0, TAU, 32, Color(1, 1, 1, 0.4 + 0.5 * k), 3.0)


func _draw_window() -> void:
	var ring: Color = boss.color("ring_color", Color("#ff4a2a"))
	var core: Vector2 = boss.get_core_point()
	var beat_r: float = 30.0 + 6.0 * sin(boss.get_time() * TAU * 2.0)
	draw_arc(core, beat_r, 0.0, TAU, 40, ring, 4.0)
	draw_arc(core, beat_r + 10.0, 0.0, TAU, 40, Color(ring, 0.4), 2.0)
	# La cuenta dentro del rack, sobre el nucleo (no la tapa el cuadro de Eco).
	var r: Rect2 = boss.get_rack_rect()
	var center := Vector2(r.get_center().x, r.position.y + 96.0)
	var text_c: Color = boss.color("text_color", Color("#dde3ec"))
	draw_circle(center, 34.0, Color(boss.color("panel_color", Color("#2a3140")), 0.85))
	draw_arc(center, 34.0, -PI * 0.5, -PI * 0.5 + TAU * boss.get_countdown_fraction(), 40, ring, 5.0)
	_text(str(boss.get_countdown()), center + Vector2(0.0, 2.0), BIG_SCALE, text_c)


func _draw_wave() -> void:
	var warn: Rect2 = boss.get_wave_warn_rect()
	if warn.size.x > 0.0 and int(boss.get_time() * 10.0) % 2 == 0:
		draw_rect(warn, boss.color("warn_color", Color("#dde3ec")))
	var w: Rect2 = boss.get_wave_rect()
	if w.size.x > 0.0:
		draw_rect(w, boss.color("column_color", Color("#c4cbd8")))
		draw_rect(w, boss.color("led_color", Color("#6f9fd8")), false, 2.0)


func _draw_shots() -> void:
	var fill: Color = boss.color("column_color", Color("#c4cbd8"))
	var rim: Color = boss.color("led_color", Color("#6f9fd8"))
	for shot: Dictionary in boss.get_shots():
		draw_circle(shot["pos"], 10.0, fill)
		draw_arc(shot["pos"], 10.0, 0.0, TAU, 16, rim, 2.0)


func _draw_column() -> void:
	var col: Dictionary = boss.get_column()
	if col.is_empty():
		return
	var r: Rect2 = boss.get_column_rect(int(col["col"]))
	if int(col["stage"]) == 1:
		if int(boss.get_time() * 10.0) % 2 == 0:
			draw_rect(Rect2(r.position.x + 4.0, r.end.y - 8.0, r.size.x - 8.0, 8.0),
				boss.color("warn_color", Color("#dde3ec")))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 10.0), Color(boss.color("column_color", Color.WHITE), 0.5))
	else:
		draw_rect(r.grow_individual(-8.0, 0.0, -8.0, 0.0), boss.color("column_color", Color("#c4cbd8")))


func _draw_beat() -> void:
	if boss.get_phase() != 3 or not boss.is_rack_up():
		return
	var beat_s: float = float(boss.lap_value("beat_s", 1.6))
	var since: float = beat_s - boss.get_beat_left()
	var a: Rect2 = boss.get_arena_rect()
	var p := Vector2(a.get_center().x, a.position.y + 24.0)
	var lit: bool = since < 0.18
	draw_circle(p, 10.0 if lit else 6.0, boss.color("text_color" if lit else "dim_text_color", Color.WHITE))


func _text(text: String, center: Vector2, text_scale: float, c: Color) -> void:
	if _font == null:
		return
	var size: Vector2 = _font.get_string_size(text)
	draw_set_transform(center - size * text_scale * 0.5 + Vector2(0.0, size.y * text_scale * 0.75), 0.0,
		Vector2(text_scale, text_scale))
	draw_string(_font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
