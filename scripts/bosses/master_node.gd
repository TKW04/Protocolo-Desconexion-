## Nodo Maestro, jefe del Mundo 6 «La Nube» (docs/propuesta-mundo-6.md §5; pasos
## 13-16 de §11, 2026-11-04). Un BossBase con tres fases; datos en
## data/bosses/master_node.json (arena, legibility, data_wave, replicas, mirror,
## defrag, laps, texts, defeat). Arena data/levels/6-boss.json «Centro de datos»
## (20 x 11, camara fija).
##
## - Cuerpo: un rack de servidores de 3 x 6 tiles con una franja de LED que «mira»
##   a Isak. NO es solido (decision del agente, §11.1: se pasa por delante, como el
##   fondo; asi el nucleo se alcanza desde el suelo en las tres fases y el rack no
##   corta el paso entre las repisas). El nucleo de restauracion (WeakPoint) va en
##   su centro, a la altura del celular de Isak de pie, y SOLO esta activo con la
##   ventana abierta: Debug (revela) -> pulso con el Debug activo (marca) -> laser
##   (un golpe por marca y por ventana). Nada mas hace dano.
## - LEGIBILIDAD (§5.2, requisito del usuario; legibility.<fase> del JSON): en cada
##   ventana el LED del rack se pone en ROJO FIJO, un ANILLO late alrededor del
##   nucleo y suena sfx_boss6_window_open (window_opened); una CUENTA grande sobre el
##   rack con su arco que se vacia y countdown_ticked cada segundo (tic); al cerrarse,
##   window_closed (sonido de cierre). Eco dice la PISTA de la fase al empezarla (sin
##   pausa) y la repite al cerrarse una ventana sin golpe o tras repeat_s sin abrir
##   una, hasta el primer golpe de la fase (hint_said). La LLAVE de cada fase brilla.
## - Fase 1 «Réplicas»: dos nodos de servidor (ServerNode, vida 2, sin su onda: la
##   onda es del rack) en las repisas altas, unidos al rack por cables de luz. Uno
##   desconectado se reconecta a los reconnect_s si el otro sigue vivo (parpadea y
##   «Reconectando 3, 2, 1» los ultimos warn_s). Con los dos caidos: «SIN RÉPLICA» y
##   la ventana. Al cerrarse (o tras el golpe), los dos vuelven. Entre medias, la
##   onda de datos del rack a ras de suelo (alternando lados, linea blanca de aviso)
##   y dos Copias de Notificacion de la arena (active_in_phase).
## - Fase 2 «Espejo»: el rack se duplica en los dos huecos (mirror_slots). Cada
##   swap_s se intercambian con un destello («Sincronizando en 3, 2, 1») segun
##   real_slots; tras cada intercambio el REAL queda window_s con el nucleo abierto
##   (LED rojo, anillo y cuenta solo en el real); la copia repite todo delay_s tarde
##   y no suena (el real suena: real_acted). Al cerrarse la ventana cada uno lanza un
##   abanico de proyectiles hacia Isak (la copia, delay_s despues). Un pulso a la
##   copia: chispa gris (copy_hit).
## - Fase 3 «Desfragmentar»: el rack sube fuera de alcance y la arena va al compas
##   (beat_s; beat): en cada tiempo cae una columna de datos (sombra y caida). Los
##   tres sectores del suelo se encienden lit_s cada period_s (sectors_lit); un Sismo
##   con los tres encendidos los rompe a la vez (sectors_broken): el rack baja
##   («Desfragmentando…») y se abre la ventana; un golpe al suelo suelto en un
##   sector lo repone (se apaga restock_s).
## - Llegada: mensaje del sistema (sin voz; el rack no tiene voz y Eco no habla a
##   traves de el) y la pelea a los intro_delay_s. Reaparicion por fase (BossBase).
##   Golpe final: «Restauración fallida.», desarme en pixeles y recompensa propia
##   (BossDefeat con defeat.reward «custom»: play_reward): el sobre sellado
##   msg_6_boss; al tocarlo, Eco vuela a el y lo absorbe cerrado y dice sus dos
##   lineas; despues, el vortice al hub (pagina 3). Sin rollback.
## Arte final del rack con AutoSprite (ART_ANIMS; sin los cuadros, el provisional
## por codigo de MasterNodeFx, paleta B). Tiempo del mundo (advance;
## las pruebas lo llaman a mano con auto_process falso).
class_name MasterNode
extends BossBase

signal attack_started(attack: StringName)
## Un segundo menos en la cuenta de la ventana (`left` segundos enteros que quedan).
signal countdown_ticked(left: int)
## Eco dice la pista de la fase (`count`: veces en esta fase, 1 = al empezarla).
signal hint_said(phase: int, count: int)
signal replica_disconnected(index: int)
signal replica_reconnect_warned(index: int)
signal replica_reconnected(index: int)
## Kernel (tanda K7): la replica del techo baja con un golpe al suelo en una repisa de las replicas.
signal replica_lowered(index: int)
## Aviso de la onda de datos (linea blanca) y onda fuera.
signal wave_warned(side: int)
signal wave_fired(side: int)
## Fase 2: intercambio (el real en `real_slot`), el real actua (suena) y la copia
## lo repite (en silencio).
signal swapped(real_slot: StringName)
signal real_acted
signal copy_acted
signal fan_warned
signal copy_hit
## Fase 3: tiempo del compas, sectores encendidos, rotos y rack abajo.
signal beat
signal sectors_lit
signal sectors_broken
signal sector_restocked(index: int)
signal rack_descended
signal final_blow
signal disarmed
## Recompensa: el sobre sellado recogido y absorbido por Eco.
signal sealed_collected
signal sealed_absorbed

const WEAK_POINT_SCENE: PackedScene = preload("res://scenes/bosses/weak_point.tscn")
const SERVER_NODE_SCENE: PackedScene = preload("res://scenes/levels/server_node.tscn")
const MEMORY_PICKUP_SCENE: PackedScene = preload("res://scenes/levels/memory_pickup.tscn")

const ATTACK_WAVE: StringName = &"data_wave"
const ATTACK_FAN: StringName = &"fan"
const ATTACK_COLUMN: StringName = &"column"
const ATTACK_WINDOW: StringName = &"window"
const SLOT_LEFT: StringName = &"left"
const SLOT_RIGHT: StringName = &"right"
const SPEAKER_ECO: StringName = &""
const KEY_REPLICAS: String = "replicas"
const KEY_REAL_RACK: String = "real_rack"
const KEY_SECTORS: String = "sectors"
## help_id por defecto de las piezas (paso 25; la seccion help de data/bosses/master_node.json manda).
## Arte final con AutoSprite (2026-11-04; tools/import_boss_master_node.py,
## docs/plan-arte-mundo-6.md): anim -> [cuadros, fps, bucle]. idle por defecto;
## window_open al abrirse la ventana (la escotilla se abre y se queda abierta);
## swap tras cada intercambio de la fase 2; rise con el rack subido en la fase 3
## (bucle: reordena sus bahias); descend mientras baja; defeat desde el golpe final
## (se queda en el ultimo). La copia de la fase 2 repite lo del real delay_s tarde.
## Sin los cuadros, el provisional de MasterNodeFx. El LED que mira a Isak (rojo
## con la ventana), el anillo y la cuenta siguen por codigo encima.
const ART_ANIMS: Dictionary = {
	"idle": [24, 10.0, true],
	"window_open": [25, 30.0, false],
	"swap": [25, 25.0, false],
	"rise": [24, 12.0, true],
	"descend": [25, 50.0, false],
	"defeat": [25, 12.0, false],
}
## Esquina del lienzo (272 x 416) respecto a la del rack (arena.rack): lo fija
## tools/import_boss_master_node.py (BODY_OFFSET_PX).
const ART_BODY_OFFSET: Vector2 = Vector2(-40.0, -16.0)
const ART_DIR: String = "res://assets/sprites/bosses/master_node/"
## Franja de LED del arte (respecto al rack): el LED por codigo va encima.
const ART_LED_RECT: Rect2 = Rect2(24.0, 28.0, 144.0, 12.0)

const HELP_DEFAULTS: Dictionary = {"boss": &"master_node_boss", "replica": &"master_node_replica",
	"mirror": &"master_node_mirror", "sector": &"master_node_sector"}

## Id del objeto en el nivel.
@export var object_id: StringName = &""
## Empieza la pelea al terminar la llegada de Isak (la arena); falso en pruebas.
@export var intro_on_arrival: bool = true
## Variantes de Kernel (tanda K7 de docs/propuesta-kernel.md; §5.8 de docs/propuesta-mundo-6.md): la seccion
## kernel_variants de data/bosses/master_node.json (tercera replica en el techo, dos copias en el Espejo, sector que
## enciende un nodo de sesion). La pone el nivel (params del objeto master_node de 6-bossk); Caché, sin ella.
@export var kernel_variants: bool = false

var _arena: Dictionary = {}
var _texts: Dictionary = {}
var _lap: Dictionary = {}
var _tile: float = 64.0
var _time: float = 0.0
var _intro_state: int = 0
var _intro_left: float = 0.0
var _core: WeakPoint
var _back: MasterNodeFx
var _front: MasterNodeFx
var _body_tex: Texture2D
var _off: bool = false
var _hidden: bool = false
var _burst: PixelBurst
var _defeat_seq: BossDefeat
var _attack: StringName = &""
# Arte final
var _textures: Dictionary = {}
var _art_window_at: float = -INF
var _art_off_at: float = INF

# Legibilidad
var _window_hit: bool = false
var _phase_hit: bool = false
var _hint_count: int = 0
var _since_window: float = 0.0
var _last_tick: int = -1
var _window_total: float = 0.0
var _label: String = ""
var _label_left: float = 0.0

# Fase 1
var _replicas: Array[ServerNode] = []
var _down_t: Array[float] = []
var _warned_reconnect: Array[bool] = []
var _wave_left: float = 0.0
var _wave_side: int = -1
var _wave_stage: int = 0
var _wave_t: float = 0.0
var _wave_hit: bool = false

# Fase 2
var _real_slot: StringName = SLOT_LEFT
var _swap_index: int = -1
var _swap_left: float = 0.0
var _since_swap: float = 999.0
var _flash_left: float = 0.0
var _fans: Array[Dictionary] = []
var _shots: Array[Dictionary] = []
## Copias del Espejo: la i se enciende de _swap_at + delay_i a _close_at + delay_i (Caché: una, delay_s).
var _swap_at: float = INF
var _close_at: float = INF
var _spark_left: float = 0.0
var _copy_echoes: Array[float] = []
## Kernel: indice de la replica del techo (-1 sin ella) y si ya esta bajada.
var _ceiling_index: int = -1
var _ceiling_lowered: bool = false

# Fase 3
var _lift: float = 0.0
var _descending: bool = false
var _beat_left: float = 0.0
var _beat_index: int = 0
var _column: Dictionary = {}
var _sector_clock: float = 0.0
var _lit_prev: bool = false
var _restock: Array[float] = [0.0, 0.0, 0.0]

# Recompensa
var _sealed: MemoryPickup
# Ayudas Q (paso 25)
var _body_help: HelpMarker
var _mirror_help: HelpMarker
var _sector_helps: Array[HelpMarker] = []
var _reward_done: Callable = Callable()
var _absorb_left: float = -1.0
var _eco_line: int = -1


func _ready() -> void:
	if boss_id.is_empty():
		boss_id = &"master_node"
	super._ready()
	var cfg: Dictionary = get_config()
	_arena = cfg.get("arena", {})
	_texts = cfg.get("texts", {})
	_tile = World6ObjectsConfig.tile_size()
	_lap = _lap_entry()
	_build()
	EventBus.pulse_fired.connect(_on_pulse_fired)
	EventBus.combo_landed.connect(_on_combo_landed)
	EventBus.ground_pound_landed.connect(_on_ground_pound_landed)
	_apply_lap_settings.call_deferred()


func _physics_process(delta: float) -> void:
	if _intro_state == 0 and intro_on_arrival and not is_fighting() and not is_defeated():
		_poll_arrival()
	super._physics_process(delta)


func advance(dt: float) -> void:
	_time += dt
	_label_left = maxf(_label_left - dt, 0.0)
	_spark_left = maxf(_spark_left - dt, 0.0)
	if _intro_state == 1:
		_intro_left -= dt
		if _intro_left <= 0.0:
			_intro_state = 2
			start()
	if _absorb_left >= 0.0:
		_absorb_left -= dt
		if _absorb_left < 0.0:
			_absorb_left = -1.0
			sealed_absorbed.emit()
			_say_eco_line(0)
	if not is_fighting():
		_refresh()
		return
	super.advance(dt)


# --- Consultas (HUD, bot y pruebas) ---

func get_core() -> WeakPoint:
	return _core


func get_attack_state() -> StringName:
	if is_window_open():
		return ATTACK_WINDOW
	return _attack if not _attack.is_empty() else ATTACK_NONE


func lap_value(key: String, fallback: Variant) -> Variant:
	return _lap.get(key, fallback)


func section(key: String) -> Dictionary:
	return get_config().get(key, {})


## Seccion de kernel_variants (vacia en Caché o sin el flag del nivel).
func variant(key: String) -> Dictionary:
	if not kernel_variants:
		return {}
	return (get_config().get("kernel_variants", {}) as Dictionary).get(key, {})


## Ventana de la fase `phase_index` en el acceso actual (s del mundo).
func get_window_s(phase_index: int = 0) -> float:
	var p: int = phase_index if phase_index > 0 else get_phase()
	var list: Array = lap_value("window_s", [6.0, 5.0, 6.0])
	return float(list[clampi(p - 1, 0, list.size() - 1)])


## Reglas de legibilidad de la fase (legibility.<fase>).
func get_legibility(phase_index: int = 0) -> Dictionary:
	var p: int = phase_index if phase_index > 0 else get_phase()
	return (get_config().get("legibility", {}) as Dictionary).get(str(p), {})


func get_hint_text(phase_index: int = 0) -> String:
	return String((get_legibility(phase_index).get("hint", {}) as Dictionary).get("text", ""))


func get_hint_count() -> int:
	return _hint_count


## La pista se sigue diciendo (aun no hay golpe en la fase).
func is_hint_active() -> bool:
	return is_fighting() and not _phase_hit


func frames_s(frames: Variant) -> float:
	return float(frames) / maxf(float(_arena.get("anim_fps", 12.0)), 1.0)


func get_floor_y() -> float:
	return _cell(0, int(_arena.get("floor_row", 9)) + 1).y


func get_arena_rect() -> Rect2:
	return Rect2(_cell(1, 1), Vector2(18.0 * _tile, 9.0 * _tile))


## Rack de las fases 1 y 3 en su sitio de abajo (global).
func get_base_rack_rect() -> Rect2:
	var r: Array = _arena.get("rack", [8, 4, 3, 6])
	return Rect2(_cell(int(r[0]), int(r[1])), Vector2(float(r[2]) * _tile, float(r[3]) * _tile))


## Hueco `slot` de la fase 2 (global).
func get_slot_rect(slot: StringName) -> Rect2:
	var slots: Dictionary = get_mirror_slots()
	var base: Rect2 = get_base_rack_rect()
	var col: int = int(slots.get(String(slot), 4))
	return Rect2(Vector2(_cell(col, 0).x, base.position.y), base.size)


## Rack real ahora (global): el hueco del real en la fase 2; en la 3, subido segun
## lo que haya subido.
func get_rack_rect() -> Rect2:
	if get_phase() == 2 and is_fighting():
		return get_slot_rect(_real_slot)
	var base: Rect2 = get_base_rack_rect()
	if get_phase() == 3:
		base.position.y -= float(_arena.get("rack_up_rows", 6)) * _tile * _lift
	return base


func get_real_slot() -> StringName:
	return _real_slot


## Huecos del Espejo: los del arena; con las variantes de Kernel, tres (izquierda, centro y derecha).
func get_mirror_slots() -> Dictionary:
	var slots: Dictionary = variant("mirror").get("slots", {})
	return slots if not slots.is_empty() else _arena.get("mirror_slots", {"left": 4, "right": 13})


## Huecos de las copias (todos menos el del real, en el orden de get_mirror_slots).
func get_copy_slots() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: Variant in get_mirror_slots().keys():
		if StringName(String(key)) != _real_slot:
			out.append(StringName(String(key)))
	return out


## Retraso de cada copia (s): Caché, una con mirror.delay_s; Kernel, copy_delays_s.
func get_copy_delays() -> Array[float]:
	var out: Array[float] = []
	var list: Array = variant("mirror").get("copy_delays_s", [])
	if list.is_empty():
		out.append(float(section("mirror").get("delay_s", 1.0)))
	else:
		for d: Variant in list:
			out.append(float(d))
	return out


func get_copy_count() -> int:
	return mini(get_copy_slots().size(), get_copy_delays().size())


func get_copy_slot(index: int = 0) -> StringName:
	var slots: Array[StringName] = get_copy_slots()
	return slots[clampi(index, 0, slots.size() - 1)] if not slots.is_empty() else SLOT_LEFT


func get_copy_delay(index: int = 0) -> float:
	var list: Array[float] = get_copy_delays()
	return list[clampi(index, 0, list.size() - 1)]


## Copia `index` de la fase 2 (Rect2() fuera de ella).
func get_copy_rect(index: int = 0) -> Rect2:
	if get_phase() != 2 or not is_fighting():
		return Rect2()
	return get_slot_rect(get_copy_slot(index))


func is_mirror_active() -> bool:
	return get_phase() == 2 and is_fighting()


## Nucleo: centro del rack real, a la altura del celular de Isak de pie.
func get_core_point() -> Vector2:
	var r: Rect2 = get_rack_rect()
	return Vector2(r.get_center().x, get_floor_y() - float(_arena.get("core_dy_px", 58.0)))


## LED del rack en rojo fijo (ventana) y el de la copia (repite delay_s tarde).
func is_led_red() -> bool:
	return is_window_open()


func is_copy_led_red(index: int = 0) -> bool:
	var d: float = get_copy_delay(index)
	return is_mirror_active() and _time >= _swap_at + d and _time < _close_at + d


## Cuenta de la ventana: segundos enteros que quedan (0 cerrada).
func get_countdown() -> int:
	return ceili(get_window_time_left() - 0.0001) if is_window_open() else 0


## Fraccion del arco de la cuenta (1 llena al abrir, 0 al cerrarse).
func get_countdown_fraction() -> float:
	if not is_window_open() or _window_total <= 0.0:
		return 0.0
	return clampf(get_window_time_left() / _window_total, 0.0, 1.0)


## Cartel de la ventana o del estado («SIN RÉPLICA», «Reconectando 3»…).
func get_label() -> String:
	if is_window_open():
		return String((get_legibility().get("signal", {}) as Dictionary).get("label", ""))
	return _label if _label_left > 0.0 else ""


func get_replicas() -> Array[ServerNode]:
	var out: Array[ServerNode] = []
	for node: ServerNode in _replicas:
		if is_instance_valid(node):
			out.append(node)
	return out


func is_replica_connected(index: int) -> bool:
	return index >= 0 and index < _replicas.size() and is_instance_valid(_replicas[index]) \
		and not _replicas[index].is_disconnected()


## Segundos para que la replica `index` se reconecte (INF si esta conectada o no va a
## volver porque la otra tambien cayo).
func get_reconnect_left(index: int) -> float:
	if index < 0 or index >= _down_t.size() or _down_t[index] < 0.0 or is_window_open():
		return INF
	return maxf(float(lap_value("reconnect_s", 10.0)) - _down_t[index], 0.0)


func is_reconnect_warning(index: int) -> bool:
	return get_reconnect_left(index) <= float(section("replicas").get("warn_s", 3.0))


func get_replica_rect(index: int) -> Rect2:
	var list: Array = _arena.get("replicas", [])
	if index == _ceiling_index and index >= 0:
		var cfg: Dictionary = variant("replicas")
		var c: Array = cfg.get("lowered" if _ceiling_lowered else "ceiling", [9, 1])
		return Rect2(_cell(int(c[0]), int(c[1])), Vector2(_tile, 3.0 * _tile))
	if index < 0 or index >= list.size():
		return Rect2()
	var cell: Array = list[index]
	return Rect2(_cell(int(cell[0]), int(cell[1])), Vector2(_tile, 3.0 * _tile))


## Kernel: indice de la replica del techo (-1 sin ella) y si esta bajada.
func get_ceiling_index() -> int:
	return _ceiling_index


func is_ceiling_lowered() -> bool:
	return _ceiling_lowered


## Repisas que bajan la replica del techo con un golpe al suelo (global; vacio sin ella).
func get_pound_shelf_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _ceiling_index < 0:
		return out
	for sh: Variant in _arena.get("replica_shelves", []):
		var a: Array = sh
		out.append(Rect2(_cell(int(a[0]), int(a[1])), Vector2(float(a[2]) * _tile, _tile)))
	return out


## Onda de datos (fase 1): 0 nada, 1 aviso, 2 fuera.
func get_wave_stage() -> int:
	return _wave_stage


func get_wave_side() -> int:
	return _wave_side


## Lo que dana de la onda (global; Rect2() si no esta fuera).
func get_wave_rect() -> Rect2:
	if _wave_stage != 2:
		return Rect2()
	var cfg: Dictionary = section("data_wave")
	var w: float = float(cfg.get("width_px", 96.0))
	var h: float = float(cfg.get("height_px", 28.0))
	var r: Rect2 = get_base_rack_rect()
	var speed: float = float(cfg.get("speed_px_s", 520.0))
	var front: float
	if _wave_side < 0:
		front = r.position.x - _wave_t * speed
		return Rect2(front, get_floor_y() - h, minf(w, r.position.x - front), h)
	front = r.end.x + _wave_t * speed
	var x0: float = maxf(front - w, r.end.x)
	return Rect2(x0, get_floor_y() - h, front - x0, h)


## Linea de aviso de la onda (global; Rect2() sin aviso).
func get_wave_warn_rect() -> Rect2:
	if _wave_stage != 1:
		return Rect2()
	var r: Rect2 = get_base_rack_rect()
	var a: Rect2 = get_arena_rect()
	if _wave_side < 0:
		return Rect2(a.position.x, get_floor_y() - 4.0, r.position.x - a.position.x, 4.0)
	return Rect2(r.end.x, get_floor_y() - 4.0, a.end.x - r.end.x, 4.0)


func get_swap_left() -> float:
	return _swap_left if is_mirror_active() else INF


func get_shots() -> Array[Dictionary]:
	return _shots


## Abanicos que se preparan: [{left_s, copy, dir, origin}].
func get_pending_fans() -> Array[Dictionary]:
	return _fans


func is_flashing() -> bool:
	return _flash_left > 0.0


func is_rack_up() -> bool:
	return get_phase() == 3 and is_fighting() and _lift > 0.001


func is_descending() -> bool:
	return _descending


func get_lift() -> float:
	return _lift


## Columna de datos: {col, stage (1 sombra, 2 cae), t} (vacia sin columna).
func get_column() -> Dictionary:
	return _column


func get_column_rect(col: int) -> Rect2:
	var top: float = _cell(0, 1).y
	return Rect2(Vector2(_cell(col, 0).x, top), Vector2(_tile, get_floor_y() - top))


func get_beat_left() -> float:
	return _beat_left


func get_next_column() -> int:
	var cols: Array = _arena.get("data_columns", [5, 14, 9])
	return int(cols[_beat_index % maxi(cols.size(), 1)]) if not cols.is_empty() else -1


func get_sector_cols() -> Array[int]:
	var out: Array[int] = []
	for c: Variant in _arena.get("sectors", [3, 9, 16]):
		out.append(int(c))
	return out


## Bloque de suelo del sector `index` (global).
func get_sector_rect(index: int) -> Rect2:
	var cols: Array[int] = get_sector_cols()
	if index < 0 or index >= cols.size():
		return Rect2()
	return Rect2(_cell(cols[index], int(_arena.get("floor_row", 9)) + 1), Vector2(_tile, _tile))


## Los sectores estan encendidos (fase 3, con el rack arriba y sin ventana).
func are_sectors_lit() -> bool:
	if get_phase() != 3 or not is_fighting() or is_window_open() or _descending or _lift < 0.999:
		return false
	var cfg: Dictionary = section("defrag")
	var first: float = float(cfg.get("first_lit_s", 3.0))
	if _sector_clock < first:
		return false
	return fmod(_sector_clock - first, float(cfg.get("period_s", 10.0))) < float(cfg.get("lit_s", 4.0))


func is_sector_lit(index: int) -> bool:
	return are_sectors_lit() and index >= 0 and index < _restock.size() and _restock[index] <= 0.0 \
		and (index != get_session_sector() or is_sector_session_closed())


## Kernel: el sector que enciende el nodo de sesion (-1 sin variante).
func get_session_sector() -> int:
	var cfg: Dictionary = variant("defrag")
	return int(cfg.get("sector_index", -1)) if not cfg.is_empty() else -1


func get_sector_session() -> SessionNode:
	var id: String = String(variant("defrag").get("session_id", ""))
	if id.is_empty() or not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(SessionNode.GROUP):
		if n is SessionNode and String((n as SessionNode).object_id) == id:
			return n as SessionNode
	return null


func get_sector_switch() -> AirplaneSwitch:
	var id: String = String(variant("defrag").get("switch_id", ""))
	if id.is_empty() or not is_inside_tree():
		return null
	for n: Node in get_tree().get_nodes_in_group(AirplaneSwitch.GROUP):
		if n is AirplaneSwitch and String((n as AirplaneSwitch).object_id) == id:
			return n as AirplaneSwitch
	return null


## El nodo de sesion del sector esta cerrado (sin variante: siempre).
func is_sector_session_closed() -> bool:
	if get_session_sector() < 0:
		return true
	var node: SessionNode = get_sector_session()
	return node != null and node.is_closed()


func _reset_sector_session() -> void:
	var node: SessionNode = get_sector_session()
	if node != null and node.is_closed():
		node.reopen()


## Segundos que les quedan encendidos (0 apagados).
func get_sectors_lit_left() -> float:
	if not are_sectors_lit():
		return 0.0
	var cfg: Dictionary = section("defrag")
	var into: float = fmod(_sector_clock - float(cfg.get("first_lit_s", 3.0)), float(cfg.get("period_s", 10.0)))
	return float(cfg.get("lit_s", 4.0)) - into


## Segundos hasta que se vuelvan a encender (0 encendidos).
func get_sectors_next_s() -> float:
	if are_sectors_lit():
		return 0.0
	var cfg: Dictionary = section("defrag")
	var first: float = float(cfg.get("first_lit_s", 3.0))
	if _sector_clock < first:
		return first - _sector_clock
	var period: float = float(cfg.get("period_s", 10.0))
	return period - fmod(_sector_clock - first, period)


## Lo que se debe ver brillar ahora (la llave de la fase, regla 4).
func is_key_glowing() -> bool:
	match String(get_legibility().get("key", "")):
		KEY_REPLICAS:
			for i: int in _replicas.size():
				if is_replica_connected(i):
					return true
			return false
		KEY_REAL_RACK:
			return is_window_open()
		KEY_SECTORS:
			return are_sectors_lit()
	return false


func get_time() -> float:
	return _time


func is_hidden() -> bool:
	return _hidden


func is_spark_visible() -> bool:
	return _spark_left > 0.0


func get_sealed_pickup() -> MemoryPickup:
	return _sealed if _sealed != null and is_instance_valid(_sealed) else null


func get_body_texture() -> Texture2D:
	return _body_tex


# --- Arte final (AutoSprite, 2026-11-04; docs/plan-arte-mundo-6.md) ---

## El rack se ve con el arte final (cuadros de tools/import_boss_master_node.py).
func has_final_art() -> bool:
	return _art_texture(["idle", 0]) != null


## [animacion, cuadro] del arte final del rack real (`copy` falso) o de la copia de
## la fase 2 (`copy` verdadero: lo mismo que el real delay_s tarde).
func get_art_frame(copy: bool = false, copy_index: int = 0) -> Array:
	var delay: float = get_copy_delay(copy_index) if copy else 0.0
	var t: float = _time - delay
	if _off:
		return ["defeat", _art_cell("defeat", _time - _art_off_at)]
	if get_phase() == 3 and is_fighting():
		if _descending:
			return ["descend", _art_progress("descend", 1.0 - _lift)]
		if is_window_open():
			return ["window_open", _art_cell("window_open", _time - _art_window_at)]
		if _lift > 0.001:
			return ["rise", _art_cell("rise", _time)]
	var red: bool = is_copy_led_red(copy_index) if copy else is_window_open()
	if get_phase() == 2 and is_fighting():
		# Tras cada intercambio, el destello (swap) y despues la escotilla se abre.
		var since: float = _since_swap - delay
		var swap_s: float = _art_duration("swap")
		if since >= 0.0 and since < swap_s:
			return ["swap", _art_cell("swap", since)]
		if red:
			return ["window_open", _art_cell("window_open", since - swap_s)]
	elif red:
		return ["window_open", _art_cell("window_open", _time - _art_window_at)]
	return ["idle", _art_cell("idle", t)]


## Textura del cuadro que toca (null sin el arte final).
func get_art_texture(copy: bool = false, copy_index: int = 0) -> Texture2D:
	return _art_texture(get_art_frame(copy, copy_index))


## Esquina de arriba a la izquierda del lienzo para el rack `r` (global).
func get_art_position(r: Rect2) -> Vector2:
	return (r.position + ART_BODY_OFFSET).round()


func _art_duration(anim: String) -> float:
	var spec: Array = ART_ANIMS[anim]
	return float(spec[0]) / maxf(float(spec[1]), 1.0)


func _art_progress(anim: String, f: float) -> int:
	var n: int = int(ART_ANIMS[anim][0])
	return clampi(floori(clampf(f, 0.0, 1.0) * float(n)), 0, n - 1)


## Cuadro de `anim` `since` segundos despues de empezar (bucle o se queda en el ultimo).
func _art_cell(anim: String, since: float) -> int:
	var spec: Array = ART_ANIMS[anim]
	var n: int = int(spec[0])
	var i: int = floori(maxf(since, 0.0) * float(spec[1]))
	return posmod(i, n) if bool(spec[2]) else clampi(i, 0, n - 1)


func _art_texture(frame: Array) -> Texture2D:
	var file_name: String = "master_node_%s_%02d.png" % [frame[0], int(frame[1])]
	if not _textures.has(file_name):
		var path: String = ART_DIR + file_name
		_textures[file_name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[file_name]


# --- Pelea ---

func begin_intro() -> void:
	if _intro_state != 0:
		return
	var text: String = String(_texts.get("intro", ""))
	if not text.is_empty():
		_system_line(text)
	_intro_state = 1
	_intro_left = float(get_config().get("intro_delay_s", 2.0))


func _on_phase_started(phase_index: int) -> void:
	_start_music()
	_clear_attacks()
	_apply_lap_settings()
	BossBase.apply_phase_nodes(_level_root(), phase_index)
	_window_hit = false
	_phase_hit = false
	_hint_count = 0
	_since_window = 0.0
	_last_tick = -1
	match phase_index:
		1:
			_setup_replicas()
			_wave_left = float(section("data_wave").get("first_delay_s", 2.5))
			_wave_side = _isak_side()
		2:
			_free_replicas()
			_swap_index = -1
			_real_slot = StringName(_real_slots()[0]) if not _real_slots().is_empty() else SLOT_LEFT
			_real_slot = SLOT_RIGHT if _real_slot == SLOT_LEFT else SLOT_LEFT
			_swap_left = float(section("mirror").get("first_swap_s", 2.0))
			_since_swap = 999.0
		3:
			_free_replicas()
			_lift = 1.0
			_descending = false
			_beat_left = float(section("defrag").get("first_beat_s", 1.0))
			_beat_index = 0
			_sector_clock = 0.0
			_lit_prev = false
	if phase_index > 1:
		var line: String = String((_texts.get("phase_lines", {}) as Dictionary).get(str(phase_index), ""))
		if not line.is_empty():
			_system_line(line)
	_say_hint()
	_update_core()
	_refresh()


func _on_phase_restarted(phase_index: int) -> void:
	for charger: Charger in _chargers():
		charger.make_ready()
	_on_phase_started(phase_index)


func _on_advance(dt: float) -> void:
	var isak: Isak = find_isak()
	var frozen: bool = isak != null and isak.is_frozen()
	_flash_left = maxf(_flash_left - dt, 0.0)
	if not frozen:
		match get_phase():
			1:
				_advance_replicas(dt)
				_advance_wave(dt)
			2:
				_advance_mirror(dt)
			3:
				_advance_defrag(dt)
		_advance_shots(dt)
	_advance_hint(dt)
	_advance_ticks()
	_update_core()
	_refresh()


func _on_window_opened(duration_s: float) -> void:
	_art_window_at = _time
	_window_total = duration_s
	_window_hit = false
	_since_window = 0.0
	_last_tick = get_countdown()
	_attack = &""
	attack_started.emit(ATTACK_WINDOW)
	_update_core()


func _on_window_closed() -> void:
	_update_core()
	_since_window = 0.0
	if not _window_hit and not _phase_hit and is_fighting():
		_say_hint()
	match get_phase():
		1:
			_reconnect_all()
			_wave_left = float(section("data_wave").get("first_delay_s", 2.5))
		2:
			_queue_fans()
			_close_at = _time
		3:
			_reset_sector_session()
			_descending = false
			_lift = 1.0
			_sector_clock = 0.0
			_lit_prev = false
			_beat_left = float(section("defrag").get("first_beat_s", 1.0))
	_window_hit = false


func _on_core_hit(_remaining_hits: int) -> void:
	_window_hit = true
	_phase_hit = true
	if is_window_open():
		close_window()


func _on_defeated() -> void:
	_stop_music()
	_clear_attacks()
	_free_replicas()
	_attack = &""
	_core.set_enabled(false)
	# El golpe final cierra la ventana y _on_window_closed vuelve a subir el rack de
	# la fase 3: se queda abajo, en su sitio visible, para defeat y el desarme
	# (2026-11-04; antes defeat se veia medio fuera de pantalla).
	_lift = 0.0
	_descending = false
	_off = true
	_art_off_at = _time
	var line: String = String(_texts.get("final_system", ""))
	if not line.is_empty():
		_system_line(line)
	_refresh()
	final_blow.emit()
	if defeat_sequence:
		_begin_defeat.call_deferred()


func _begin_defeat() -> void:
	if _defeat_seq != null or not is_inside_tree():
		return
	var root: Node = _level_root()
	var id: String = (root as GeneratedLevel).level_id if root is GeneratedLevel else ""
	if id.is_empty():
		id = String(GameState.current_level)
	_defeat_seq = BossDefeat.begin(self, root, id)


func get_defeat() -> BossDefeat:
	return _defeat_seq if _defeat_seq != null and is_instance_valid(_defeat_seq) else null


## Desarme en pixeles (BossDefeat): el rack se deshace.
func play_disarm() -> PixelBurst:
	var cfg: Dictionary = section("defeat").get("pixels", {})
	_core.set_enabled(false)
	_hidden = true
	var root: Node = _level_root()
	# Con el arte final se suelta el ultimo cuadro de defeat (apagado y vacio).
	var last: Texture2D = _art_texture(["defeat", int(ART_ANIMS["defeat"][0]) - 1])
	var tex: Texture2D = last if last != null else _body_tex
	var at: Vector2 = get_rack_rect().get_center()
	if last != null:
		at = get_art_position(get_rack_rect()) + last.get_size() * 0.5
	_burst = PixelBurst.spawn(tex, at, 1.0, root if root != null else self, cfg)
	disarmed.emit()
	_refresh()
	return _burst


func get_pixel_burst() -> PixelBurst:
	return _burst if _burst != null and is_instance_valid(_burst) else null


## Recompensa propia (BossDefeat, defeat.reward «custom»; §5.9): el sobre sellado.
## Al tocarlo, Eco lo absorbe y dice sus lineas; despues `done`. En una revancha
## (ya obtenido) no hay sobre ni lineas.
func play_reward(done: Callable) -> void:
	_reward_done = done
	var cfg: Dictionary = section("defeat")
	var id: StringName = get_reward_memory_id()
	if not MemoryCatalog.shared().has(id) or GameState.has_memory(id):
		_finish_reward()
		return
	var cell: Array = cfg.get("sealed_cell", [9, 8])
	_sealed = MEMORY_PICKUP_SCENE.instantiate() as MemoryPickup
	_sealed.name = "SealedMessage"
	_sealed.memory_id = id
	_sealed.object_id = &"sealed_message"
	var root: Node = _level_root()
	(root if root != null else self).add_child(_sealed)
	_sealed.global_position = _cell(int(cell[0]), int(cell[1]))
	_sealed.collected.connect(_on_sealed_collected)


## Lo que suelta el rack al vencerlo: Caché, el sobre sellado (defeat.sealed_memory); Kernel, el fragmento 6
## (kernel_variants.reward.memory, la esquina del sobre).
func get_reward_memory_id() -> StringName:
	var kernel: String = String(variant("reward").get("memory", ""))
	if not kernel.is_empty():
		return StringName(kernel)
	return StringName(String(section("defeat").get("sealed_memory", "msg_6_boss")))


## Kernel: el fragmento no lo ve Eco (no lo absorbe ni habla): tras recogerlo, el aviso del fragmento y la salida.
func is_reward_fragment() -> bool:
	return not String(variant("reward").get("memory", "")).is_empty()


func _on_sealed_collected(_memory_id: StringName) -> void:
	sealed_collected.emit()
	if is_reward_fragment():
		get_tree().create_timer(float(variant("reward").get("exit_after_s", 2.0)), false).timeout.connect(_finish_reward)
		return
	var eco: EcoCompanion = find_eco()
	if eco != null and _sealed != null and is_instance_valid(_sealed):
		eco.set_guide_point(_sealed.global_position + _sealed.get_pickup_rect().get_center())
	_absorb_left = float(section("defeat").get("absorb_s", 1.0))


## Eco absorbiendo el sobre (brilla en blanco; la esfera no cambia): segundos que quedan.
func get_absorb_left() -> float:
	return _absorb_left


func _say_eco_line(index: int) -> void:
	var lines: Array = _texts.get("eco_lines", [])
	if index >= lines.size():
		_finish_reward()
		return
	_eco_line = index
	var text: String = String(lines[index])
	var box: Node = _text_box()
	if box == null:
		EventBus.eco_line_requested.emit(text, -1.0, true)
		_say_eco_line(index + 1)
		return
	_watch_line_speaker(box, GameState.apply_nickname(text), SPEAKER_ECO, func() -> void: _say_eco_line(index + 1))
	box.call(&"show_line", text, -1.0, true, SPEAKER_ECO)


func _finish_reward() -> void:
	var eco: EcoCompanion = find_eco()
	if eco != null:
		eco.clear_guide_point()
	_eco_line = -1
	if _reward_done.is_valid():
		var done: Callable = _reward_done
		_reward_done = Callable()
		done.call()


## Como BossBase._watch_line, para otro interlocutor (Eco).
func _watch_line_speaker(box: Node, text: String, speaker: StringName, done: Callable) -> void:
	var state: Dictionary = {"started": false}
	state["start"] = func(t: String, sp: StringName) -> void:
		if sp == speaker and t == text:
			state["started"] = true
	state["finish"] = func(sp: StringName) -> void:
		if not bool(state["started"]) or sp != speaker:
			return
		box.disconnect(&"line_started", state["start"])
		box.disconnect(&"line_finished", state["finish"])
		done.call()
	box.connect(&"line_started", state["start"])
	box.connect(&"line_finished", state["finish"])


# --- Legibilidad ---

func _say_hint() -> void:
	var text: String = get_hint_text()
	if text.is_empty() or not is_fighting():
		return
	_hint_count += 1
	var box: Node = _text_box()
	if box != null:
		box.call(&"show_line", text, -1.0, false, SPEAKER_ECO, true)
	else:
		EventBus.eco_line_requested.emit(text, -1.0, false)
	hint_said.emit(get_phase(), _hint_count)


func _advance_hint(dt: float) -> void:
	if is_window_open() or _phase_hit:
		return
	_since_window += dt
	var hint: Dictionary = get_legibility().get("hint", {})
	var repeat: float = float(hint.get("repeat_s", 20.0))
	if repeat > 0.0 and _since_window >= repeat:
		_since_window = 0.0
		_say_hint()


func _advance_ticks() -> void:
	if not is_window_open():
		_last_tick = -1
		return
	var left: int = get_countdown()
	if _last_tick >= 0 and left < _last_tick and left > 0:
		countdown_ticked.emit(left)
	_last_tick = left


func _flash_label(text: String, seconds: float) -> void:
	_label = text
	_label_left = seconds


func _system_line(text: String) -> void:
	# El aviso del sistema de los mensajes, mas abajo (top_px de arena.system_top_px): arriba
	# va la pista de Eco.
	var cfg: Dictionary = (World1ObjectsConfig.section("memory_pickup").get("notice", {}) as Dictionary).duplicate()
	cfg["top_px"] = float(_arena.get("system_top_px", 190.0))
	var lines: PackedStringArray = [GameState.apply_nickname(text)]
	var host: Node = _level_root()
	MemoryNotice.show_lines(lines, cfg, host if host != null else self)


# --- Fase 1: replicas y onda de datos ---

func _setup_replicas() -> void:
	_free_replicas()
	var list: Array = _arena.get("replicas", [])
	for i: int in list.size():
		var node := SERVER_NODE_SCENE.instantiate() as ServerNode
		node.name = "Replica%d" % i
		node.object_id = StringName("replica_%d" % i)
		node.wave_enabled = false
		node.top_level = true
		add_child(node)
		node.global_position = get_replica_rect(i).position
		node.disconnected.connect(_on_replica_disconnected.bind(i))
		HelpCatalog.tag(node, help_id("replica"))
		_replicas.append(node)
		_down_t.append(-1.0)
		_warned_reconnect.append(false)
	_ceiling_index = -1
	_ceiling_lowered = false
	if not variant("replicas").is_empty():
		_ceiling_index = _replicas.size()
		var node := SERVER_NODE_SCENE.instantiate() as ServerNode
		node.name = "Replica%d" % _ceiling_index
		node.object_id = StringName("replica_%d" % _ceiling_index)
		node.wave_enabled = false
		node.top_level = true
		add_child(node)
		node.global_position = get_replica_rect(_ceiling_index).position
		node.disconnected.connect(_on_replica_disconnected.bind(_ceiling_index))
		HelpCatalog.tag(node, help_id("replica"))
		_replicas.append(node)
		_down_t.append(-1.0)
		_warned_reconnect.append(false)


## Kernel: baja la replica del techo (golpe al suelo en una repisa de las replicas).
func lower_ceiling_replica() -> void:
	if _ceiling_index < 0 or _ceiling_lowered or _ceiling_index >= _replicas.size():
		return
	_ceiling_lowered = true
	if is_instance_valid(_replicas[_ceiling_index]):
		_replicas[_ceiling_index].global_position = get_replica_rect(_ceiling_index).position
	replica_lowered.emit(_ceiling_index)


func _raise_ceiling_replica() -> void:
	if _ceiling_index < 0 or not _ceiling_lowered:
		return
	_ceiling_lowered = false
	if _ceiling_index < _replicas.size() and is_instance_valid(_replicas[_ceiling_index]):
		_replicas[_ceiling_index].global_position = get_replica_rect(_ceiling_index).position


func _free_replicas() -> void:
	for node: ServerNode in _replicas:
		if is_instance_valid(node):
			node.queue_free()
	_replicas.clear()
	_down_t.clear()
	_warned_reconnect.clear()
	_ceiling_index = -1
	_ceiling_lowered = false


func _on_replica_disconnected(index: int) -> void:
	if index < _down_t.size():
		_down_t[index] = 0.0
		_warned_reconnect[index] = false
	replica_disconnected.emit(index)


func _advance_replicas(dt: float) -> void:
	if _replicas.is_empty() or is_window_open():
		return
	var reconnect: float = float(lap_value("reconnect_s", 10.0))
	var warn: float = float(section("replicas").get("warn_s", 3.0))
	var all_down: bool = true
	for i: int in _replicas.size():
		if is_replica_connected(i):
			all_down = false
	if all_down:
		_wave_stage = 0
		_flash_label(String((get_legibility(1).get("signal", {}) as Dictionary).get("label", "")), 1.0)
		open_window(get_window_s(1))
		return
	for i: int in _replicas.size():
		if _down_t[i] < 0.0:
			continue
		_down_t[i] += dt
		var left: float = reconnect - _down_t[i]
		if left <= warn:
			if not _warned_reconnect[i]:
				_warned_reconnect[i] = true
				replica_reconnect_warned.emit(i)
			_flash_label(String(_texts.get("reconnect", "Reconectando %d")) % maxi(ceili(left), 1), 0.2)
		if left <= 0.0:
			_reconnect(i)


func _reconnect(index: int) -> void:
	if index >= _replicas.size() or not is_instance_valid(_replicas[index]):
		return
	if _replicas[index].is_disconnected():
		_replicas[index].reconnect()
	if index == _ceiling_index:
		_raise_ceiling_replica()
	_down_t[index] = -1.0
	_warned_reconnect[index] = false
	replica_reconnected.emit(index)


func _reconnect_all() -> void:
	for i: int in _replicas.size():
		_reconnect(i)


func _advance_wave(dt: float) -> void:
	if is_window_open():
		_wave_stage = 0
		return
	var cfg: Dictionary = section("data_wave")
	match _wave_stage:
		0:
			_wave_left -= dt
			if _wave_left <= 0.0:
				_wave_stage = 1
				_wave_t = 0.0
				_attack = ATTACK_WAVE
				attack_started.emit(ATTACK_WAVE)
				wave_warned.emit(_wave_side)
		1:
			_wave_t += dt
			if _wave_t >= frames_s(cfg.get("warn_frames", 9)):
				_wave_stage = 2
				_wave_t = 0.0
				_wave_hit = false
				wave_fired.emit(_wave_side)
		2:
			_wave_t += dt
			var r: Rect2 = get_wave_rect()
			var isak: Isak = find_isak()
			if not _wave_hit and isak != null and not isak.is_dead() and r.size.x > 0.0 \
					and r.intersects(LevelLookup.isak_body_rect(isak)):
				if _hurt(isak, float(cfg.get("damage", 10.0)), float(_wave_side)):
					_wave_hit = true
			var a: Rect2 = get_arena_rect()
			var front: float = r.position.x if _wave_side < 0 else r.end.x
			if (_wave_side < 0 and front <= a.position.x) or (_wave_side > 0 and front >= a.end.x) or r.size.x <= 0.0:
				_wave_stage = 0
				_attack = &""
				_wave_side = -_wave_side
				_wave_left = float(cfg.get("interval_s", 3.5))


# --- Fase 2: espejo ---

func _real_slots() -> Array:
	var list: Array = variant("mirror").get("real_slots", [])
	return list if not list.is_empty() else section("mirror").get("real_slots", ["left", "right"])


func _advance_mirror(dt: float) -> void:
	_since_swap += dt
	_swap_left -= dt
	var cfg: Dictionary = section("mirror")
	var sync_s: float = float(cfg.get("sync_count_s", 3.0))
	if not is_window_open() and _swap_left <= sync_s and _swap_left > 0.0:
		_flash_label(String(_texts.get("sync", "Sincronizando en %d")) % maxi(ceili(_swap_left), 1), 0.2)
	if _swap_left <= 0.0:
		_swap()
	var keep: Array[float] = []
	for at: float in _copy_echoes:
		if _time >= at:
			copy_acted.emit()
		else:
			keep.append(at)
	_copy_echoes = keep
	_advance_fans(dt)


func _swap() -> void:
	var cfg: Dictionary = section("mirror")
	var slots: Array = _real_slots()
	_swap_index += 1
	if not slots.is_empty():
		_real_slot = StringName(String(slots[_swap_index % slots.size()]))
	_swap_left = float(lap_value("swap_s", 8.0))
	_since_swap = 0.0
	_flash_left = float(cfg.get("flash_s", 0.3))
	_swap_at = _time
	_close_at = INF
	_place_core()
	swapped.emit(_real_slot)
	real_acted.emit()
	_copy_echoes.clear()
	for i: int in get_copy_count():
		_copy_echoes.append(_time + get_copy_delay(i))
	open_window(get_window_s(2))


func _queue_fans() -> void:
	var cfg: Dictionary = section("mirror")
	var warn: float = frames_s((cfg.get("fan", {}) as Dictionary).get("warn_frames", 9))
	_fans.append({"left_s": warn, "copy": false, "slot": _real_slot, "warned": false, "warn_s": warn})
	for i: int in get_copy_count():
		_fans.append({"left_s": warn + get_copy_delay(i), "copy": true, "slot": get_copy_slot(i), "warned": false,
			"warn_s": warn})
	_attack = ATTACK_FAN
	attack_started.emit(ATTACK_FAN)


func _advance_fans(dt: float) -> void:
	var cfg: Dictionary = (section("mirror").get("fan", {}) as Dictionary)
	var keep: Array[Dictionary] = []
	for fan: Dictionary in _fans:
		fan["left_s"] = float(fan["left_s"]) - dt
		if not bool(fan["warned"]) and float(fan["left_s"]) <= float(fan["warn_s"]):
			fan["warned"] = true
			if not bool(fan["copy"]):
				fan_warned.emit()
		if float(fan["left_s"]) > 0.0:
			keep.append(fan)
			continue
		_fire_fan(StringName(fan["slot"]), bool(fan["copy"]), cfg)
	_fans = keep
	if _fans.is_empty() and _attack == ATTACK_FAN and _shots.is_empty():
		_attack = &""


## Abanico que esta avisando (el aviso de 9 cuadros) del hueco `slot`.
func is_fan_warning(slot: StringName) -> bool:
	for fan: Dictionary in _fans:
		if StringName(fan["slot"]) == slot and float(fan["left_s"]) <= float(fan["warn_s"]):
			return true
	return false


func _fire_fan(slot: StringName, is_copy: bool, cfg: Dictionary) -> void:
	var r: Rect2 = get_slot_rect(slot)
	var isak: Isak = find_isak()
	var dir: float = 1.0
	if isak != null:
		dir = 1.0 if isak.global_position.x >= r.get_center().x else -1.0
	var origin := Vector2(r.get_center().x + dir * r.size.x * 0.5, get_floor_y() - float(cfg.get("y_dy_px", 44.0)))
	var speed: float = float(cfg.get("speed_px_s", 300.0))
	for a: Variant in cfg.get("angles_deg", [0.0, -14.0, -28.0]):
		var rad: float = deg_to_rad(float(a))
		_shots.append({"pos": origin, "vel": Vector2(dir * cos(rad), sin(rad)) * speed, "copy": is_copy,
			"travel": 0.0, "hit": false})
	if is_copy:
		copy_acted.emit()
	else:
		real_acted.emit()


func _advance_shots(dt: float) -> void:
	if _shots.is_empty():
		return
	var cfg: Dictionary = (section("mirror").get("fan", {}) as Dictionary)
	var radius: float = float(cfg.get("radius_px", 10.0))
	var range_px: float = float(cfg.get("range_px", 1200.0))
	var area: Rect2 = get_arena_rect()
	var isak: Isak = find_isak()
	var body: Rect2 = LevelLookup.isak_body_rect(isak) if isak != null and not isak.is_dead() else Rect2()
	var keep: Array[Dictionary] = []
	for shot: Dictionary in _shots:
		var v: Vector2 = shot["vel"]
		shot["pos"] = (shot["pos"] as Vector2) + v * dt
		shot["travel"] = float(shot["travel"]) + v.length() * dt
		var p: Vector2 = shot["pos"]
		if body.size.x > 0.0 and not bool(shot["hit"]) and body.grow(radius).has_point(p):
			if _hurt(isak, float(cfg.get("damage", 10.0)), signf(v.x)):
				shot["hit"] = true
				continue
		if area.grow(8.0).has_point(p) and float(shot["travel"]) < range_px and p.y < get_floor_y():
			keep.append(shot)
	_shots = keep


# --- Fase 3: desfragmentar ---

func _advance_defrag(dt: float) -> void:
	var cfg: Dictionary = section("defrag")
	if _descending:
		_lift = maxf(_lift - dt / maxf(float(cfg.get("descend_s", 0.5)), 0.01), 0.0)
		if _lift <= 0.0:
			_descending = false
			_place_core()
			rack_descended.emit()
			open_window(get_window_s(3))
		return
	if is_window_open():
		return
	for i: int in _restock.size():
		_restock[i] = maxf(_restock[i] - dt, 0.0)
	_sector_clock += dt
	var lit: bool = are_sectors_lit()
	if lit and not _lit_prev:
		sectors_lit.emit()
	_lit_prev = lit
	_beat_left -= dt
	if _beat_left <= 0.0:
		_beat_left += float(lap_value("beat_s", 1.6))
		beat.emit()
		_column = {"col": get_next_column(), "stage": 1, "t": 0.0, "hit": false}
		_beat_index += 1
		_attack = ATTACK_COLUMN
		attack_started.emit(ATTACK_COLUMN)
	if not _column.is_empty():
		_column["t"] = float(_column["t"]) + dt
		var warn: float = frames_s(cfg.get("warn_frames", 9))
		if int(_column["stage"]) == 1 and float(_column["t"]) >= warn:
			_column["stage"] = 2
			_column["t"] = 0.0
		elif int(_column["stage"]) == 2:
			var isak: Isak = find_isak()
			var r: Rect2 = get_column_rect(int(_column["col"]))
			if not bool(_column["hit"]) and isak != null and not isak.is_dead() \
					and r.intersects(LevelLookup.isak_body_rect(isak)):
				if _hurt(isak, float(cfg.get("damage", 10.0)), signf(isak.global_position.x - r.get_center().x)):
					_column["hit"] = true
			if float(_column["t"]) >= float(cfg.get("fall_s", 0.35)):
				_column = {}
				_attack = &""


## Rectangulo de cada sector para la onda de los golpes (a ras del suelo).
func _sector_hit_rect(index: int) -> Rect2:
	var r: Rect2 = get_sector_rect(index)
	return Rect2(r.position.x, r.position.y - 40.0, r.size.x, 72.0)


func _on_combo_landed(kind: StringName, rect: Rect2, _source: Node2D) -> void:
	if kind != Isak.COMBO_QUAKE or not is_fighting() or get_phase() != 3:
		return
	for i: int in get_sector_cols().size():
		if not is_sector_lit(i) or not rect.intersects(_sector_hit_rect(i)):
			return
	break_sectors()


## Los tres sectores caen a la vez: el rack baja y se abre la ventana.
func break_sectors() -> void:
	if get_phase() != 3 or not are_sectors_lit():
		return
	sectors_broken.emit()
	_column = {}
	_attack = &""
	_descending = true
	_flash_label(String((get_legibility(3).get("signal", {}) as Dictionary).get("label", "")), 1.0)


func _on_ground_pound_landed(rect: Rect2, _source: Node2D) -> void:
	if is_fighting() and get_phase() == 1 and _ceiling_index >= 0 and not _ceiling_lowered and not is_window_open():
		for shelf: Rect2 in get_pound_shelf_rects():
			if rect.intersects(shelf):
				lower_ceiling_replica()
				break
	if not is_fighting() or get_phase() != 3 or not are_sectors_lit():
		return
	for i: int in get_sector_cols().size():
		if is_sector_lit(i) and rect.intersects(_sector_hit_rect(i)):
			_restock[i] = float(section("defrag").get("restock_s", 0.5))
			sector_restocked.emit(i)


# --- Pulso a la copia ---

func _on_pulse_fired(area: Area2D) -> void:
	if not is_mirror_active() or area == null:
		return
	for i: int in get_copy_count():
		if PulseReceiver.pulse_reaches(area, get_copy_rect(i)):
			_spark_left = 0.25
			copy_hit.emit()
			return


# --- Nucleo ---

func _update_core() -> void:
	if _core == null:
		return
	var want: bool = is_fighting() and is_window_open()
	if want != _core.is_enabled():
		if want:
			_place_core()
		_core.set_enabled(want)


func _place_core() -> void:
	if _core != null:
		_core.global_position = get_core_point()


# --- Construccion y limpieza ---

func _build() -> void:
	_body_tex = _make_body_texture()
	_core = WEAK_POINT_SCENE.instantiate() as WeakPoint
	_core.name = "RestoreCore"
	_core.top_level = true
	add_child(_core)
	set_weak_point(_core)
	_place_core()
	_core.set_enabled(false)
	_back = MasterNodeFx.new()
	_back.name = "RackBody"
	_back.boss = self
	_back.front = false
	_back.top_level = true
	_back.z_index = -1
	add_child(_back)
	_front = MasterNodeFx.new()
	_front.name = "MasterNodeFx"
	_front.boss = self
	_front.front = true
	_front.top_level = true
	_front.z_index = 40
	add_child(_front)
	_build_helps()
	_refresh()


func _clear_attacks() -> void:
	_attack = &""
	_wave_stage = 0
	_wave_t = 0.0
	_fans.clear()
	_shots.clear()
	_column = {}
	_restock = [0.0, 0.0, 0.0]
	_swap_at = INF
	_close_at = INF
	_copy_echoes.clear()
	_descending = false
	_label_left = 0.0


func _make_body_texture() -> Texture2D:
	var r: Rect2 = get_base_rack_rect()
	var w: int = maxi(int(r.size.x), 8)
	var h: int = maxi(int(r.size.y), 8)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(color("body_color", Color("#4a5366")))
	var trim: Color = color("trim_color", Color("#8e98ab"))
	img.fill_rect(Rect2i(0, 0, w, 4), trim)
	img.fill_rect(Rect2i(0, 0, 4, h), trim)
	img.fill_rect(Rect2i(w - 4, 0, 4, h), trim)
	var panel: Color = color("panel_color", Color("#2a3140"))
	for y: int in range(24, h - 16, 32):
		img.fill_rect(Rect2i(12, y, w - 24, 20), panel)
	return ImageTexture.create_from_image(img)


func _refresh() -> void:
	if _back != null:
		_back.queue_redraw()
	if _front != null:
		_front.queue_redraw()
	_place_helps()


# --- Ayudas Q (paso 25 de docs/propuesta-mundo-6.md §11, §5.10) ---

## help_id de la pieza `key` (boss, replica, mirror, sector): seccion help de
## data/bosses/master_node.json.
func help_id(key: String) -> StringName:
	return StringName(String((get_config().get("help", {}) as Dictionary).get(key, HELP_DEFAULTS.get(key, ""))))


## El rack ayuda toda la pelea (y antes de empezar); tras el golpe final, no.
func is_body_help_available() -> bool:
	return not _off and not _hidden and not is_defeated()


## La copia del Espejo ayuda en la fase 2.
func is_mirror_help_available() -> bool:
	return not _off and is_mirror_active()


## Los sectores ayudan en la fase 3.
func is_sector_help_available(_index: int) -> bool:
	return not _off and is_fighting() and get_phase() == 3


func _build_helps() -> void:
	_body_help = _make_help_marker("BodyHelp", is_body_help_available, help_id("boss"))
	_mirror_help = _make_help_marker("MirrorHelp", is_mirror_help_available, help_id("mirror"))
	_sector_helps.clear()
	for i: int in get_sector_cols().size():
		_sector_helps.append(_make_help_marker("SectorHelp%d" % i, is_sector_help_available.bind(i), help_id("sector")))


func _make_help_marker(node_name: String, available: Callable, id: StringName) -> HelpMarker:
	var marker := HelpMarker.new()
	marker.name = node_name
	marker.top_level = true
	marker.available = available
	add_child(marker)
	HelpCatalog.tag(marker, id)
	return marker


func _place_helps() -> void:
	if _body_help != null:
		_body_help.global_position = get_rack_rect().get_center()
	if _mirror_help != null:
		var copy: Rect2 = get_copy_rect()
		_mirror_help.global_position = copy.get_center() if copy.size != Vector2.ZERO \
			else get_slot_rect(get_copy_slot()).get_center()
	for i: int in _sector_helps.size():
		_sector_helps[i].global_position = get_sector_rect(i).get_center()


# --- Musica (paso 25 de docs/propuesta-mundo-6.md §9.3) ---

var _music: MasterNodeMusic


## Musica de la pelea (null fuera de ella).
func get_music() -> MasterNodeMusic:
	return _music if _music != null and is_instance_valid(_music) else null


func _start_music() -> void:
	if _music == null or not is_instance_valid(_music):
		_music = MasterNodeMusic.new()
		_music.name = "MasterNodeMusic"
		add_child(_music)


func _stop_music() -> void:
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
	_music = null


## Marca de una ayuda Q de una pieza del jefe sin nodo propio (el rack, la copia
## del Espejo, los sectores): solo ayuda mientras `available` diga que se ve.
class HelpMarker extends Node2D:
	var available: Callable

	func is_help_available() -> bool:
		return available.is_valid() and bool(available.call())


# --- Utilidades ---

func color(key: String, fallback: Color) -> Color:
	var value: String = String(_arena.get(key, ""))
	if value.is_empty():
		return fallback
	if value.begins_with("#"):
		return Color.html(value)
	return World6ObjectsConfig.color(value, fallback)


func _hurt(isak: Isak, damage: float, direction: float) -> bool:
	if not isak.take_hit(direction):
		return false
	GameState.apply_enemy_damage(damage)
	return true


func _isak_side() -> int:
	var isak: Isak = find_isak()
	if isak == null:
		return -1
	return -1 if isak.global_position.x < get_base_rack_rect().get_center().x else 1


func find_eco() -> EcoCompanion:
	var root: Node = _level_root()
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is EcoCompanion:
			return node as EcoCompanion
		for child: Node in node.get_children():
			stack.append(child)
	return null


func _poll_arrival() -> void:
	var isak: Isak = find_isak()
	if isak == null or isak.is_warping() or isak.is_dead():
		return
	begin_intro()


func _lap_entry() -> Dictionary:
	var lap: int = lap_override if lap_override > 0 else GameState.lap
	var laps: Dictionary = get_config().get("laps", {})
	return laps.get(str(lap), laps.get("1", {}))


func _apply_lap_settings() -> void:
	apply_charger_cooldown(float(lap_value("charger_cooldown_s", -1.0)))


func _cell(col: int, row: int) -> Vector2:
	var p := Vector2(float(col) * _tile, float(row) * _tile)
	var parent := get_parent() as Node2D
	return parent.to_global(p) if parent != null else p
