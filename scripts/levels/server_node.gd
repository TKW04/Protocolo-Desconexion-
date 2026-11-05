## Nodo de servidor (tipo `server_node` del catalogo del Mundo 6;
## docs/propuesta-mundo-6.md §3.2, paso 2 de §11; Doc: el Protocolo de
## Desconexion hecho mecanica). Ajustes en la seccion server_node de
## data/world6_objects.json.
## - Torre SOLIDA que bloquea el paso: normal de 1 x 3 tiles (vida 2) o grande
##   (`size: "large"`, 2 x 5, vida 3).
## - Emite PULSOS DE DATOS: cada interval_s (3 s, tiempo del mundo) una onda
##   horizontal de wave_tiles (1; 2 hasta el 2026-11-04) a cada lado, a ras de suelo, durante wave_s;
##   tocarla quita damage (10) de Sync Rate (Isak.take_hit). AVISO de
##   warn_frames (9) cuadros antes: sus LED pasan de azul a blanco y una linea
##   en el suelo.
## - Se DESCONECTA con el PULSO o el GOLPE AL SUELO: cada uno quita 1 de vida
##   (dos pulsos o golpes, o uno de cada; el grande, 3). El laser rebota
##   (chispa gris, el disparo se consume). Desconectado: se apaga para siempre
##   en el intento (sin colision ni onda) y da energy_drop (+10) de energia.
## - El GRANDE tiene una TAPA que solo cede a una Embestida (combo_landed con
##   COMBO_RAM, como la persiana del Mundo 5); con la tapa puesta pulso y golpe
##   rebotan.
## - Al reaparecer Isak sin desconectarlo, vuelve a su vida y a su ciclo (y la
##   tapa, a su sitio).
## El origen del nodo es la esquina superior izquierda de su celda de arriba.
## Aspecto PROVISIONAL por codigo (paleta del Mundo 6).
class_name ServerNode
extends StaticBody2D

const GROUP: StringName = &"server_node"
const LAYER_WORLD: int = 1
const SIZE_NORMAL: StringName = &"normal"
const SIZE_LARGE: StringName = &"large"
const BY_PULSE: StringName = &"pulse"
const BY_POUND: StringName = &"ground_pound"
const BY_LASER: StringName = &"laser"

## Un golpe valido le quita vida (`remaining` que le queda).
signal hit(by: StringName, remaining: int)
## Un golpe rebota (laser, o pulso / golpe con la tapa puesta).
signal deflected(by: StringName)
## La Embestida ha roto la tapa del nodo grande.
signal lid_broken
## Desconectado para siempre en el intento.
signal disconnected
## Empieza el aviso de la onda.
signal wave_warned
## Sale la onda de datos.
signal wave_fired
## La onda ha alcanzado a Isak.
signal hit_player(damage: float)

@export var object_id: StringName = &""
## normal (1 x 3, vida 2) o large (2 x 5, vida 3, con tapa).
@export var size: StringName = &"normal"
## Desfase del ciclo de la onda (s).
@export var phase_s: float = 0.0
## Falso: sin onda de datos propia (las replicas del Nodo Maestro: la onda es del
## rack; 2026-11-04). Por defecto, la de siempre.
@export var wave_enabled: bool = true
## Isak al que alcanza la onda (null = se busca en el nivel).
var target: Isak

var _cfg: Dictionary = World6ObjectsConfig.section("server_node")
var _health: int = 0
var _lid: bool = false
var _off: bool = false
var _t: float = 0.0
var _warned: bool = false
var _fired: bool = false
var _hit_this_wave: bool = false
var _deflect_left: float = 0.0
var _flash_left: float = 0.0
var _clock: float = 0.0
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
	_restore()
	EventBus.pulse_fired.connect(_on_pulse_fired)
	EventBus.ground_pound_landed.connect(_on_ground_pound_landed)
	EventBus.combo_landed.connect(_on_combo_landed)
	EventBus.player_respawned.connect(_on_player_respawned)


func _physics_process(delta: float) -> void:
	advance(WorldTime.scaled_delta(delta))


## Avanza `dt` segundos del mundo (ciclo de la onda, dano y aspecto).
func advance(dt: float) -> void:
	_clock += dt
	_deflect_left = maxf(_deflect_left - dt, 0.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	if not _off and wave_enabled:
		_t += dt
		var cycle: float = get_interval_s()
		while _t >= cycle:
			_t -= cycle
			_warned = false
			_fired = false
			_hit_this_wave = false
		if not _warned and is_warning():
			_warned = true
			wave_warned.emit()
		if is_wave() and not _fired:
			_fired = true
			wave_fired.emit()
		if is_wave() and not _hit_this_wave:
			var isak: Isak = _find_player()
			if isak != null and LevelLookup.isak_body_rect(isak).intersects(get_wave_rect()):
				_hit_this_wave = true
				if isak.take_hit(signf(isak.global_position.x - get_node_rect().get_center().x)):
					var damage: float = float(_cfg.get("damage", 10.0))
					GameState.apply_enemy_damage(damage)
					hit_player.emit(GameState.scaled_enemy_damage(damage))
	queue_redraw()


# --- Consultas ---

func is_large() -> bool:
	return size == SIZE_LARGE


func get_node_size() -> Vector2:
	var key: String = "large_tiles" if is_large() else "normal_tiles"
	var tiles: Array = _cfg.get(key, [2, 5] if is_large() else [1, 3])
	var t: float = World6ObjectsConfig.tile_size()
	return Vector2(float(tiles[0]) * t, float(tiles[1]) * t)


func get_node_rect() -> Rect2:
	return Rect2(global_position, get_node_size())


func get_max_health() -> int:
	return int(_cfg.get("large_health" if is_large() else "health", 3 if is_large() else 2))


func get_health() -> int:
	return _health


func has_lid() -> bool:
	return _lid


func is_disconnected() -> bool:
	return _off


func is_solid() -> bool:
	return not _off


func get_interval_s() -> float:
	return maxf(float(_cfg.get("interval_s", 3.0)), get_warn_s() + get_wave_s() + 0.01)


func get_warn_s() -> float:
	return float(_cfg.get("warn_frames", 9)) / float(_cfg.get("anim_fps", 60.0))


func get_wave_s() -> float:
	return float(_cfg.get("wave_s", 0.4))


## Esta avisando (LED en blanco y linea en el suelo): los warn_frames cuadros
## antes de la onda. El ciclo acaba con la onda: aviso y onda al final.
func is_warning() -> bool:
	var wave_at: float = get_interval_s() - get_wave_s()
	return wave_enabled and not _off and _t >= wave_at - get_warn_s() and _t < wave_at


## La onda esta fuera (dana): los ultimos wave_s del ciclo.
func is_wave() -> bool:
	return wave_enabled and not _off and _t >= get_interval_s() - get_wave_s()


## Onda en coordenadas globales: wave_tiles a cada lado, a ras del suelo de su base.
func get_wave_rect() -> Rect2:
	var t: float = World6ObjectsConfig.tile_size()
	var reach: float = float(_cfg.get("wave_tiles", 2)) * t
	var height: float = float(_cfg.get("wave_height_px", 40.0))
	var r: Rect2 = get_node_rect()
	return Rect2(Vector2(r.position.x - reach, r.end.y - height), Vector2(r.size.x + reach * 2.0, height))


## Ayuda de Eco: mientras siga conectado.
func is_help_available() -> bool:
	return not _off


# --- Acciones ---

## Un pulso o un golpe al suelo que lo alcanza. Verdadero si le quita vida.
func register_hit(by: StringName) -> bool:
	if _off:
		return false
	if _lid:
		_deflect(by)
		return false
	_health = maxi(_health - 1, 0)
	_flash_left = float(_cfg.get("flash_s", 0.2))
	hit.emit(by, _health)
	if _health <= 0:
		_disconnect()
	return true


## Interfaz del laser: rebota (chispa gris; el disparo se consume).
func on_laser_hit(_damage: float, _source: Node) -> void:
	if not _off:
		_deflect(BY_LASER)


## Embestida sobre la tapa del nodo grande: la rompe.
func break_lid() -> bool:
	if _off or not _lid:
		return false
	_lid = false
	lid_broken.emit()
	return true


## Estado inicial (reaparicion): vida, tapa y ciclo; desconectado sigue apagado.
func reset() -> void:
	if not _off:
		_restore()


## Vuelve a conectarlo (replicas del Nodo Maestro, 2026-11-04): solido, con su
## vida y su ciclo. Los nodos de los niveles no lo usan (desconectado = para
## siempre en el intento).
func reconnect() -> void:
	_off = false
	collision_layer = LAYER_WORLD
	if _shape != null:
		_shape.set_deferred(&"disabled", false)
	_restore()
	queue_redraw()


# --- Interno ---

func _restore() -> void:
	_health = get_max_health()
	_lid = is_large()
	_t = fmod(maxf(phase_s, 0.0), get_interval_s())
	_warned = false
	_fired = false
	_hit_this_wave = false


func _disconnect() -> void:
	_off = true
	collision_layer = 0
	if _shape != null:
		_shape.set_deferred(&"disabled", true)
	GameState.add_debug_energy(float(_cfg.get("energy_drop", 10.0)))
	disconnected.emit()


func _deflect(by: StringName) -> void:
	_deflect_left = float(_cfg.get("deflect_s", 0.25))
	deflected.emit(by)


func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _on_pulse_fired(area: Area2D) -> void:
	if not _off and PulseReceiver.pulse_reaches(area, get_node_rect()):
		register_hit(BY_PULSE)


func _on_ground_pound_landed(rect: Rect2, _source: Node2D) -> void:
	if not _off and rect.intersects(get_node_rect()):
		register_hit(BY_POUND)


func _on_combo_landed(kind: StringName, rect: Rect2, _source: Node2D) -> void:
	if kind == Isak.COMBO_RAM and rect.intersects(get_node_rect().grow(4.0)):
		break_lid()


func _on_player_respawned(_at: Vector2, _after_death: bool) -> void:
	reset()


# --- Dibujo (PROVISIONAL por codigo) ---

func _c(name: String, fallback: String) -> Color:
	return World6ObjectsConfig.color(name, Color(fallback))


func _draw() -> void:
	var s: Vector2 = get_node_size()
	var body := Rect2(Vector2.ZERO, s)
	if _off:
		draw_rect(body, _c("cielo_medio", "#1e2430"))
		draw_rect(body, _c("gris_torre", "#4a5366"), false, 2.0)
		return
	draw_rect(body, _c("gris_torre", "#4a5366"))
	draw_rect(body, _c("plata", "#8e98ab"), false, 2.0)
	# LED: uno por punto de vida; azul, blanco en el aviso, destello al recibir.
	var led_on: Color = _c("azul_palido", "#a9c6ec") if is_warning() else _c("azul_cable", "#6f9fd8")
	if is_warning():
		led_on = _c("texto_claro", "#dde3ec")
	if _flash_left > 0.0:
		led_on = _c("texto_claro", "#dde3ec")
	var max_hp: int = get_max_health()
	for i: int in max_hp:
		var p := Vector2(s.x * 0.5, 20.0 + float(i) * 18.0)
		draw_circle(p, 5.0, led_on if i < _health else _c("cielo_fondo", "#141822"))
	if _lid:
		draw_rect(Rect2(Vector2(-2.0, -6.0), Vector2(s.x + 4.0, 14.0)), _c("plata_clara", "#c4cbd8"))
		draw_rect(Rect2(Vector2(-2.0, -6.0), Vector2(s.x + 4.0, 14.0)), _c("nube_noche", "#0b0e15"), false, 1.0)
	var local_wave: Rect2 = get_wave_rect()
	local_wave.position -= global_position
	if is_warning():
		draw_line(Vector2(local_wave.position.x, s.y - 2.0), Vector2(local_wave.end.x, s.y - 2.0),
			_c("texto_claro", "#dde3ec"), 2.0)
	if is_wave():
		var wave_color: Color = _c("azul_palido", "#a9c6ec")
		wave_color.a = 0.55
		draw_rect(local_wave, wave_color)
	if _deflect_left > 0.0:
		var grey: Color = _c("texto_tenue", "#7d8698")
		var c := Vector2(s.x * 0.5, s.y * 0.5)
		for a: float in [0.0, 45.0, 90.0, 135.0]:
			var d := Vector2(14.0, 0.0).rotated(deg_to_rad(a))
			draw_line(c - d, c + d, grey, 2.0)
