## Interruptor «Modo Avion» (tipo `airplane_switch` del catalogo del Mundo 6;
## docs/propuesta-mundo-6.md §3.1, paso 1 de §11). Sustituye a la Pausa
## (decision del usuario 2026-11-03: ninguna habilidad nueva para Isak; su
## efecto lo activa un objeto del mapa).
## - Listo: un PULSO de Isak (de cara, gratis) que alcanza su hit_rect lo
##   enciende y abre una ZONA SIN SENAL: circulo fijo de radius_tiles (4)
##   centrado en el pedestal durante active_s (6 s de tiempo del mundo; el
##   Debug la alarga como todo).
## - Activo: anillo de `segments` (6) que se apagan uno por segundo (tick), el
##   ultimo segundo parpadea. Dentro, los nodos de sesion empiezan su cuenta de
##   inactividad (paso 2) y las copias optimizadas pierden el rastro (paso 3):
##   lo consultan con AirplaneSwitch.zone_at(). Eco se atenua mientras Isak
##   esta dentro (EventBus.no_signal_changed).
## - Enfriandose: cooldown_s (8 s) desde que se cierra; despues, listo otra vez
##   (reutilizable sin limite). Un pulso mientras esta activo o enfriandose no
##   hace nada.
## - Al reaparecer Isak (EventBus.player_respawned) vuelve a estar listo.
## NO da invulnerabilidad, no frena el scroll ni la ola de «Visto», no para
## pinchos ni proyectiles ni afecta a enemigos no optimizados. blocks_attacks
## (por defecto false) solo lo usa la arena del jefe final (paso 21: «la senal
## no entra», decision del usuario 2026-11-03).
## El origen del nodo es la esquina superior izquierda de la celda de ABAJO del
## pedestal (la que da el nivel, x, y); el pedestal ocupa esa celda y la de
## encima. Aspecto PROVISIONAL por codigo con el icono del Modo Avion del hub.
class_name AirplaneSwitch
extends Node2D

const GROUP: StringName = &"airplane_switch"
const TILE: float = 64.0

enum State { READY, ACTIVE, COOLING }

## Se ha encendido: empieza la zona sin senal (sfx_w6_airplane_on).
signal opened
## Pasa un segundo entero de la zona; `seconds_left` = segmentos que quedan
## encendidos (sfx_w6_airplane_tick, senal sonora de ritmo).
signal ticked(seconds_left: int)
## Se ha cerrado la zona (sfx_w6_airplane_off); empieza el enfriamiento.
signal closed
## Termina el enfriamiento: listo otra vez (sfx_w6_airplane_ready).
signal became_ready
## Isak entra (true) o sale (false) de la zona.
signal isak_inside_changed(inside: bool)

## Id propio (params.id).
@export var object_id: StringName = &""
## Radio de la zona en tiles (por defecto, el de data/world6_objects.json).
@export var radius_tiles: float = -1.0
## Duracion de la zona (s de tiempo del mundo).
@export var active_s: float = -1.0
## Enfriamiento tras cerrarse (s de tiempo del mundo).
@export var cooldown_s: float = -1.0
## Aspecto: pedestal (niveles), router, laptop o phone (arena final).
@export var device: StringName = &"pedestal"
## La zona deshace los ataques que entran (solo en el jefe final).
@export var blocks_attacks: bool = false
## Encendible (2026-11-04, paso 21 de docs/propuesta-mundo-6.md §7.6): falso = apagado
## e INERTE (sin icono; el pulso no lo enciende). En la arena del jefe final los tres
## aparatos empiezan asi y el jefe los arma uno a uno (set_armed); por defecto true
## (los niveles, sin cambios).
@export var armed: bool = true
## Isak a vigilar (null = se busca en el nivel).
var target: Isak

var _config: Dictionary = World6ObjectsConfig.section("airplane_switch")
var _state: int = State.READY
var _time_left: float = 0.0
var _cooldown_left: float = 0.0
var _clock: float = 0.0
var _last_tick: int = 0
var _isak_inside: bool = false
var _icon: Texture2D
var _activations: int = 0
## El jefe final senala el aparato que toca (parpadea, con una flecha la primera vez).
var _highlight: bool = false
var _arrow: bool = false
## Desconectado para siempre en el intento (su LED se apaga).
var _disconnected: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if radius_tiles <= 0.0:
		radius_tiles = float(_config.get("radius_tiles", 4))
	if active_s <= 0.0:
		active_s = float(_config.get("active_s", 6.0))
	if cooldown_s < 0.0:
		cooldown_s = float(_config.get("cooldown_s", 8.0))
	var icon_path: String = String(_config.get("icon", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_icon = load(icon_path) as Texture2D
	EventBus.pulse_fired.connect(receive_pulse)
	EventBus.player_respawned.connect(_on_player_respawned)
	z_index = -1


func _exit_tree() -> void:
	if _isak_inside:
		_isak_inside = false
		EventBus.no_signal_changed.emit(_any_other_holds_isak())


func _physics_process(delta: float) -> void:
	advance(WorldTime.scaled_delta(delta))


## Avanza `dt` segundos de tiempo del mundo (zona, enfriamiento y aspecto).
func advance(dt: float) -> void:
	_clock += dt
	match _state:
		State.ACTIVE:
			_time_left = maxf(_time_left - dt, 0.0)
			var lit: int = get_lit_segments()
			if lit < _last_tick:
				_last_tick = lit
				ticked.emit(lit)
			if _time_left <= 0.0:
				_close()
		State.COOLING:
			_cooldown_left = maxf(_cooldown_left - dt, 0.0)
			if _cooldown_left <= 0.0:
				_state = State.READY
				became_ready.emit()
	_update_isak_inside()
	queue_redraw()


# --- Consultas ---

func get_state() -> int:
	return _state


func is_ready() -> bool:
	return _state == State.READY


func is_active() -> bool:
	return _state == State.ACTIVE


func is_cooling() -> bool:
	return _state == State.COOLING


func get_time_left() -> float:
	return _time_left


func get_cooldown_left() -> float:
	return _cooldown_left


func get_activation_count() -> int:
	return _activations


## Progreso del enfriamiento: 0 recien cerrado, 1 listo.
func get_cooldown_progress() -> float:
	if _state != State.COOLING:
		return 1.0
	return 1.0 - _cooldown_left / maxf(cooldown_s, 0.001)


## Segmentos del anillo encendidos (uno por segundo que queda, redondeando
## hacia arriba; 0 cerrado).
func get_lit_segments() -> int:
	if _state != State.ACTIVE:
		return 0
	var segments: int = get_segment_count()
	return clampi(ceili(_time_left / maxf(active_s, 0.001) * float(segments) - 0.0001), 0, segments)


func get_segment_count() -> int:
	return maxi(1, int(_config.get("segments", 6)))


## El ultimo segundo parpadea.
func is_blinking() -> bool:
	return _state == State.ACTIVE and _time_left <= active_s / float(get_segment_count())


func get_radius_px() -> float:
	return radius_tiles * TILE


## Centro de la zona (global): el centro del pedestal.
func get_zone_center() -> Vector2:
	return global_position + Vector2(TILE * 0.5, 0.0)


## `point` (global) esta dentro de la zona sin senal ahora (solo activa).
func contains_point(point: Vector2) -> bool:
	return _state == State.ACTIVE and point.distance_to(get_zone_center()) <= get_radius_px()


## Isak (su centro) esta dentro de la zona ahora.
func is_isak_inside() -> bool:
	return _isak_inside


func get_hit_rect() -> Rect2:
	var r: Array = _config.get("hit_rect", [8, 8, 48, 120])
	return Rect2(global_position + Vector2(float(r[0]), float(r[1]) - TILE), Vector2(float(r[2]), float(r[3])))


## Ayuda de Eco (HelpCatalog.is_help_live): lo usado sigue ayudando.
func is_help_available() -> bool:
	return true


## Interruptor activo cuya zona contiene `point` (null si ninguno). Lo usan los
## nodos de sesion y las copias optimizadas.
static func zone_at(tree: SceneTree, point: Vector2) -> AirplaneSwitch:
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var sw := node as AirplaneSwitch
		if sw != null and sw.contains_point(point):
			return sw
	return null


## Isak esta en alguna zona sin senal.
static func isak_in_no_signal(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GROUP):
		var sw := node as AirplaneSwitch
		if sw != null and sw.is_isak_inside():
			return true
	return false


# --- Acciones ---

## Pulso de Isak (EventBus.pulse_fired). Verdadero si se ha encendido ahora.
func receive_pulse(area: Area2D) -> bool:
	if not armed or _state != State.READY or not PulseReceiver.pulse_reaches(area, get_hit_rect()):
		return false
	activate()
	return true


## Enciende la zona (sin comprobar el alcance: lo usan el pulso y las pruebas).
func activate() -> void:
	if _state != State.READY:
		return
	_state = State.ACTIVE
	_time_left = active_s
	_last_tick = get_segment_count()
	_activations += 1
	opened.emit()
	_update_isak_inside()
	queue_redraw()


## Arma o desarma el aparato (jefe final): desarmado, inerte y sin zona.
func set_armed(value: bool) -> void:
	armed = value and not _disconnected
	if not armed and _state == State.ACTIVE:
		_close()
	queue_redraw()


func is_armed() -> bool:
	return armed


## Lo senala el jefe final (parpadeo; `arrow`: flecha corta encima, la primera vez).
func set_highlight(value: bool, arrow: bool = false) -> void:
	_highlight = value
	_arrow = value and arrow
	queue_redraw()


func is_highlighted() -> bool:
	return _highlight


## Desconectado para siempre en el intento (jefe final: tras su serie al vacio).
func set_disconnected(value: bool = true) -> void:
	_disconnected = value
	if value:
		_highlight = false
		_arrow = false
		armed = false
	queue_redraw()


func is_disconnected() -> bool:
	return _disconnected


## Cierra ya la zona abierta (jefe final: Isak sale antes de la serie al vacio) y
## empieza el enfriamiento. Falso si no estaba abierta.
func force_close() -> bool:
	if _state != State.ACTIVE:
		return false
	_close()
	_update_isak_inside()
	queue_redraw()
	return true


## Vuelve a estar listo ya (al reaparecer Isak y en la arena del jefe).
func reset() -> void:
	_state = State.READY
	_time_left = 0.0
	_cooldown_left = 0.0
	_update_isak_inside()
	queue_redraw()


func _close() -> void:
	_state = State.COOLING
	_time_left = 0.0
	_cooldown_left = cooldown_s
	closed.emit()
	if cooldown_s <= 0.0:
		_state = State.READY
		became_ready.emit()


func _on_player_respawned(_at: Vector2, _after_death: bool) -> void:
	reset()


func _find_isak() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _update_isak_inside() -> void:
	var isak: Isak = _find_isak()
	var inside: bool = isak != null and contains_point(isak.global_position + Vector2(0.0, -48.0))
	if inside == _isak_inside:
		return
	_isak_inside = inside
	isak_inside_changed.emit(inside)
	EventBus.no_signal_changed.emit(inside or _any_other_holds_isak())


func _any_other_holds_isak() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		if node != self and node is AirplaneSwitch and (node as AirplaneSwitch).is_isak_inside():
			return true
	return false


# --- Dibujo (PROVISIONAL por codigo) ---

func _c(key: String, fallback: String) -> Color:
	var colors: Dictionary = _config.get("colors", {})
	return World6ObjectsConfig.color(String(colors.get(key, "")), Color(fallback))


func _draw() -> void:
	var center: Vector2 = Vector2(TILE * 0.5, 0.0)
	if _state == State.ACTIVE:
		_draw_zone(center)
	if device != &"pedestal" and not device.is_empty():
		_draw_device()
		return
	# Pedestal de 1 x 2 tiles: base y pantalla.
	var body := Rect2(Vector2(12.0, -TILE + 8.0), Vector2(40.0, TILE * 2.0 - 8.0))
	draw_rect(body, _c("body", "#4a5366"))
	draw_rect(body, _c("body_edge", "#8e98ab"), false, 2.0)
	var screen := Rect2(Vector2(4.0, -TILE + 4.0), Vector2(56.0, 44.0))
	draw_rect(screen, _c("screen", "#141822"))
	draw_rect(screen, _c("body_edge", "#8e98ab"), false, 2.0)
	var icon_color: Color = _c("icon_ready", "#dde3ec")
	match _state:
		State.READY:
			var period: float = maxf(float(_config.get("ready_pulse_s", 2.0)), 0.1)
			icon_color.a = 0.75 + 0.25 * sin(_clock * TAU / period)
		State.COOLING:
			icon_color = _c("icon_cooling", "#7d8698")
	if _state == State.ACTIVE and is_blinking():
		var hz: float = float(_config.get("last_blink_hz", 4.0))
		if fmod(_clock * hz, 1.0) > 0.5:
			icon_color.a = 0.3
	var icon_center: Vector2 = screen.get_center()
	if _icon != null:
		var size: Vector2 = _icon.get_size() * float(_config.get("icon_scale", 2))
		draw_texture_rect(_icon, Rect2(icon_center - size * 0.5, size), false, icon_color)
	else:
		draw_circle(icon_center, 10.0, icon_color)
	if _state == State.ACTIVE:
		_draw_ring(icon_center)
	elif _state == State.COOLING:
		var bar := Rect2(Vector2(8.0, -TILE + 40.0), Vector2(48.0, 4.0))
		draw_rect(bar, _c("zone_dim", "#0b0e15"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * get_cooldown_progress(), bar.size.y)), _c("bar", "#6f9fd8"))


func _draw_zone(center: Vector2) -> void:
	var radius: float = get_radius_px()
	var dim: Color = _c("zone_dim", "#0b0e15")
	dim.a = float(_config.get("zone_dim_alpha", 0.15))
	draw_circle(center, radius, dim)
	var edge: Color = _c("zone_edge", "#dde3ec")
	var dash: float = float(_config.get("dash_px", 12))
	var gap: float = float(_config.get("gap_px", 8))
	var step: float = (dash + gap) / radius
	var a: float = 0.0
	while a < TAU:
		draw_arc(center, radius, a, minf(a + dash / radius, TAU), 4, edge, 2.0)
		a += step


func _draw_ring(center: Vector2) -> void:
	var segments: int = get_segment_count()
	var lit: int = get_lit_segments()
	var radius: float = float(_config.get("ring_radius_px", 30))
	var width: float = float(_config.get("ring_width_px", 4))
	var ring: Color = _c("ring", "#dde3ec")
	var off: Color = _c("icon_cooling", "#7d8698")
	var span: float = TAU / float(segments)
	for i: int in segments:
		var start: float = -PI * 0.5 + span * float(i) + 0.08
		draw_arc(center, radius, start, start + span - 0.16, 6, ring if i < lit else off, width)


## Aparatos del cuarto de Isak (jefe final; PROVISIONAL por codigo): router en la
## estanteria, portatil en el escritorio y el celular sobre la cama, apoyados en el
## suelo de su celda. Inertes: apagados y sin icono; armados: el icono del avion
## (que parpadea si el jefe lo senala, con una flecha la primera vez); desconectados:
## LED apagado para siempre.
func _draw_device() -> void:
	var body_color: Color = _c("body", "#4a5366")
	var edge: Color = _c("body_edge", "#8e98ab")
	var screen_color: Color = _c("screen", "#141822")
	var icon_center := Vector2(TILE * 0.5, TILE - 44.0)
	match device:
		&"router":
			var box := Rect2(Vector2(8.0, TILE - 18.0), Vector2(48.0, 18.0))
			draw_rect(box, body_color)
			draw_rect(box, edge, false, 2.0)
			draw_line(Vector2(14.0, TILE - 18.0), Vector2(10.0, TILE - 34.0), edge, 2.0)
			draw_line(Vector2(50.0, TILE - 18.0), Vector2(54.0, TILE - 34.0), edge, 2.0)
			draw_rect(Rect2(Vector2(44.0, TILE - 12.0), Vector2(6.0, 4.0)), _led_color())
		&"laptop":
			var screen := Rect2(Vector2(10.0, TILE - 44.0), Vector2(44.0, 32.0))
			draw_rect(screen, screen_color)
			draw_rect(screen, edge, false, 2.0)
			draw_rect(Rect2(Vector2(4.0, TILE - 12.0), Vector2(56.0, 8.0)), body_color)
			draw_rect(Rect2(Vector2(48.0, TILE - 10.0), Vector2(5.0, 3.0)), _led_color())
			icon_center = screen.get_center()
		&"phone":
			var phone := Rect2(Vector2(20.0, TILE - 10.0), Vector2(28.0, 8.0))
			draw_rect(phone, body_color)
			# La pantalla del celular: la luz del cuarto mientras no este en Modo Avion.
			var light: Color = _c("icon_ready", "#dde3ec") if not _disconnected else screen_color
			draw_rect(Rect2(Vector2(22.0, TILE - 9.0), Vector2(24.0, 5.0)), light)
	if not armed:
		return
	var icon_color: Color = _c("icon_ready", "#dde3ec")
	if _state == State.COOLING:
		icon_color = _c("icon_cooling", "#7d8698")
	if _highlight and _state == State.READY and fmod(_clock * 3.0, 1.0) > 0.5:
		icon_color.a = 0.25
	if _state == State.ACTIVE and is_blinking() and fmod(_clock * float(_config.get("last_blink_hz", 4.0)), 1.0) > 0.5:
		icon_color.a = 0.3
	if _icon != null:
		var size: Vector2 = _icon.get_size() * float(_config.get("icon_scale", 2))
		draw_texture_rect(_icon, Rect2(icon_center - size * 0.5, size), false, icon_color)
	else:
		draw_circle(icon_center, 10.0, icon_color)
	if _state == State.ACTIVE:
		_draw_ring(icon_center)
	if _arrow and _state == State.READY:
		var tip := icon_center + Vector2(0.0, -26.0)
		var bob: float = sin(_clock * 6.0) * 3.0
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-8.0, -12.0 + bob), tip + Vector2(8.0, -12.0 + bob),
			tip + Vector2(0.0, bob)]), _c("icon_ready", "#dde3ec"))


func _led_color() -> Color:
	if _disconnected:
		return _c("icon_cooling", "#7d8698").darkened(0.5)
	return _c("bar", "#6f9fd8")
