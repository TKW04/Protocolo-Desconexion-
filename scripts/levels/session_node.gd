## Nodo de sesion (tipo `session_node` del catalogo del Mundo 6;
## docs/propuesta-mundo-6.md §3.2 y §3.9, paso 2 de §11). Ajustes en la seccion
## session_node de data/world6_objects.json; la cuenta (session_close_s, 3 s) la
## da la seccion airplane_switch.
## - Torre SOLIDA de 1 x 3 tiles con un reloj de arena: «Sesion activa».
##   Bloquea el paso.
## - SOLO SE CIERRA dentro de la ZONA SIN SENAL de un interruptor Modo Avion
##   (AirplaneSwitch.zone_at con el centro del nodo): mientras esta dentro de una
##   zona abierta, cuenta session_close_s (3 s, tiempo del mundo) de
##   inactividad y se cierra («Sesion cerrada por inactividad») para siempre en
##   el intento: sin colision, abre el paso. Si la zona se cierra antes, la
##   cuenta se pierde.
## - PULSO, GOLPE AL SUELO, LASER Y COMBOS (Embestida y Sismo) LA RENUEVAN
##   (chispa blanca, «Sesion renovada»): la cuenta vuelve a empezar. Fuera de
##   una zona no cae con nada. El Ocultarte no la cierra (no es una zona).
## - Al reaparecer Isak sin cerrarla, la cuenta vuelve a cero.
## El origen del nodo es la esquina superior izquierda de su celda de arriba.
## Aspecto PROVISIONAL por codigo (paleta del Mundo 6).
class_name SessionNode
extends StaticBody2D

const GROUP: StringName = &"session_node"
const LAYER_WORLD: int = 1

## Un gesto la ha renovado (la cuenta vuelve a cero). `by`: pulse, ground_pound,
## laser o el tipo de combo.
signal renewed(by: StringName)
## Se ha cerrado por inactividad (para siempre en el intento).
signal closed
## Empieza a contar dentro de una zona sin senal.
signal countdown_started

@export var object_id: StringName = &""
@export var height_tiles: int = 3

var _cfg: Dictionary = World6ObjectsConfig.section("session_node")
var _idle: float = 0.0
var _counting: bool = false
var _closed: bool = false
var _renew_left: float = 0.0
var _close_left: float = 0.0
var _renewals: int = 0
var _shape: CollisionShape2D


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = LAYER_WORLD
	collision_mask = 0
	_shape = CollisionShape2D.new()
	_shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = get_node_size()
	_shape.shape = rect
	_shape.position = get_node_size() * 0.5
	add_child(_shape)
	EventBus.pulse_fired.connect(_on_pulse_fired)
	EventBus.ground_pound_landed.connect(_on_ground_pound_landed)
	EventBus.combo_landed.connect(_on_combo_landed)
	EventBus.player_respawned.connect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	advance(WorldTime.scaled_delta(delta))


## Avanza `dt` segundos del mundo (cuenta de inactividad y aspecto).
func advance(dt: float) -> void:
	_renew_left = maxf(_renew_left - dt, 0.0)
	_close_left = maxf(_close_left - dt, 0.0)
	if not _closed:
		var inside: bool = is_inside_tree() and AirplaneSwitch.zone_at(get_tree(), get_center()) != null
		if inside:
			if not _counting:
				_counting = true
				countdown_started.emit()
			_idle += dt
			if _idle >= get_close_s():
				_close()
		else:
			_counting = false
			_idle = 0.0
	queue_redraw()


# --- Consultas ---

func get_node_size() -> Vector2:
	var t: float = World6ObjectsConfig.tile_size()
	return Vector2(t, t * float(height_tiles))


func get_node_rect() -> Rect2:
	return Rect2(global_position, get_node_size())


func get_center() -> Vector2:
	return get_node_rect().get_center()


func get_close_s() -> float:
	return float(World6ObjectsConfig.section("airplane_switch").get("session_close_s", 3.0))


## Segundos de inactividad dentro de la zona (0 fuera).
func get_idle_s() -> float:
	return _idle


## Lo que queda de la cuenta (0..1; 1 = recien empezada o sin zona).
func get_hourglass() -> float:
	return 1.0 - clampf(_idle / maxf(get_close_s(), 0.001), 0.0, 1.0)


func is_counting() -> bool:
	return _counting and not _closed


func is_closed() -> bool:
	return _closed


func is_solid() -> bool:
	return not _closed


func get_renewal_count() -> int:
	return _renewals


## Ayuda de Eco: mientras siga activa.
func is_help_available() -> bool:
	return not _closed


# --- Acciones ---

## Cualquier gesto que la alcanza: renueva la sesion (la cuenta vuelve a cero).
## Verdadero si contaba (no estaba cerrada).
func renew(by: StringName) -> bool:
	if _closed:
		return false
	_idle = 0.0
	_renewals += 1
	_renew_left = float(_cfg.get("renew_flash_s", 0.6))
	renewed.emit(by)
	return true


## Interfaz del laser: la renueva (el disparo se consume).
func on_laser_hit(_damage: float, _source: Node) -> void:
	renew(&"laser")


## Estado inicial (reaparicion): cuenta a cero; cerrada sigue cerrada.
func reset() -> void:
	if not _closed:
		_idle = 0.0
		_counting = false


## Vuelve a abrir un nodo cerrado (lo usa el Nodo Maestro de Kernel al cerrarse cada ventana de la fase 3; tanda K7):
## solido, sin cuenta. En los niveles no se llama (cerrado, para siempre en el intento).
func reopen() -> void:
	if not _closed:
		reset()
		return
	_closed = false
	_idle = 0.0
	_counting = false
	_close_left = 0.0
	collision_layer = LAYER_WORLD
	if _shape != null:
		_shape.set_deferred(&"disabled", false)
	queue_redraw()


# --- Interno ---

func _close() -> void:
	_closed = true
	_counting = false
	_close_left = float(_cfg.get("closed_label_s", 1.5))
	collision_layer = 0
	if _shape != null:
		_shape.set_deferred(&"disabled", true)
	closed.emit()


func _on_pulse_fired(area: Area2D) -> void:
	if not _closed and PulseReceiver.pulse_reaches(area, get_node_rect()):
		renew(&"pulse")


func _on_ground_pound_landed(rect: Rect2, _source: Node2D) -> void:
	if not _closed and rect.intersects(get_node_rect()):
		renew(&"ground_pound")


func _on_combo_landed(kind: StringName, rect: Rect2, _source: Node2D) -> void:
	if not _closed and rect.intersects(get_node_rect()):
		renew(kind)


func _on_player_respawned(_at: Vector2, _after_death: bool) -> void:
	reset()


# --- Dibujo (PROVISIONAL por codigo) ---

func _c(name: String, fallback: String) -> Color:
	return World6ObjectsConfig.color(name, Color(fallback))


func _draw() -> void:
	var s: Vector2 = get_node_size()
	var font: Font = ThemeDB.fallback_font
	if _closed:
		if _close_left > 0.0:
			draw_string(font, Vector2(-40.0, s.y * 0.5), String(_cfg.get("closed_label", "Sesion cerrada")),
				HORIZONTAL_ALIGNMENT_CENTER, s.x + 80.0, 10, _c("texto_claro", "#dde3ec"))
		draw_rect(Rect2(Vector2.ZERO, s), _c("gris_torre", "#4a5366"), false, 1.0)
		return
	draw_rect(Rect2(Vector2.ZERO, s), _c("gris_jugable", "#2a3140"))
	draw_rect(Rect2(Vector2.ZERO, s), _c("plata", "#8e98ab"), false, 2.0)
	# Reloj de arena: arena arriba que baja con la cuenta.
	var c := Vector2(s.x * 0.5, s.y * 0.5)
	var w: float = 18.0
	var h: float = 26.0
	var glass: Color = _c("texto_claro", "#dde3ec")
	draw_polyline(PackedVector2Array([c + Vector2(-w, -h), c + Vector2(w, -h), c + Vector2(-w, h),
		c + Vector2(w, h), c + Vector2(-w, -h)]), glass, 2.0)
	var sand: Color = _c("azul_cable", "#6f9fd8")
	var k: float = get_hourglass()
	var top_h: float = h * k
	draw_colored_polygon(PackedVector2Array([c + Vector2(-w * k, -top_h), c + Vector2(w * k, -top_h), c]), sand)
	if 1.0 - k > 0.01:
		var bottom_h: float = h * (1.0 - k)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-w, h), c + Vector2(w, h),
			c + Vector2(w * (1.0 - k), h - bottom_h), c + Vector2(-w * (1.0 - k), h - bottom_h)]), sand)
	var label: String = String(_cfg.get("active_label", "Sesion activa"))
	if _renew_left > 0.0:
		label = String(_cfg.get("renewed_label", "Sesion renovada"))
		var spark: Color = _c("texto_claro", "#dde3ec")
		for a: float in [0.0, 45.0, 90.0, 135.0]:
			var d := Vector2(16.0, 0.0).rotated(deg_to_rad(a))
			draw_line(c - d, c + d, spark, 2.0)
	draw_string(font, Vector2(-40.0, -6.0), label, HORIZONTAL_ALIGNMENT_CENTER, s.x + 80.0, 9,
		_c("texto_claro", "#dde3ec"))
