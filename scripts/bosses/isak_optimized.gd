## Jefe final «Isak Optimizado» (docs/propuesta-mundo-6.md §7; pasos 20-22 de §11,
## 2026-11-04). Datos en data/bosses/isak_optimized.json; arena data/levels/6-final.json
## «Cuarto de Isak». Una copia perfecta de Isak que Eco creo: no duda, no se cansa,
## nunca se para (salvo para recalcular). SIN PUNTO DEBIL: no hay nucleo que el Debug
## revele; la vida del jefe son los aciertos de cada fase (hits_per_phase).
## ARQUITECTURA POR VUELTA (paso 20, §7.9):
## - laps.<n>.phases: ids del registro PHASE_SCRIPTS (duel, cables, airplane), cada
##   uno un FinalPhase en scripts/bosses/final_phases/; laps.<n>.ending: id de
##   ENDING_SCRIPTS (escape_rollback en Caché; trick_rollback y decision reservados).
## - Una vuelta sin entrada en laps (Kernel y Raíz: las decidira el usuario) NO cae
##   en la de Caché: is_lap_designed() falso, get_undesigned_error() «Vuelta sin
##   diseñar (Kernel)», un aviso del sistema en la arena y la pelea no empieza.
## LA COPIA (motor comun a las fases): series FIJAS del kit de Isak (series y
## moves del JSON: A dash -> golpe al suelo -> pulso; B salto + Filo -> laser; C
## Embestida desde la estanteria -> Sismo), cada movimiento con su preparacion, su
## AVISO de 6-12 cuadros y su dano (Sync). Tras cada serie, la pausa de la fase. La
## copia no es solida (es señal): una Area2D del laser (CopyBody) la sigue.
## «LA SEÑAL NO ENTRA» (decision del usuario 2026-11-03): con Isak dentro de la zona
## de un aparato con blocks_attacks (solo en esta arena), ningun ataque le dana
## (glitch en el borde, senal blocked).
## LEGIBILIDAD (§7.2): señal, cuenta y pista con la VOZ INTERIOR DE ISAK
## (interlocutor isak, sin pausa) repetida al fallar y cada repeat_s hasta el primer
## acierto de la fase (legibility.<fase>); Eco distrae (sin pausa).
## Tiempo del mundo: advance(dt) (pruebas: auto_process falso).
class_name IsakOptimized
extends BossBase

signal attack_started(move: StringName)
signal attack_warned(move: StringName)
signal attack_fired(move: StringName)
signal series_started(series_id: String, was_void: bool)
signal series_finished(series_id: String, was_void: bool)
## Un ataque de la copia no entro en la zona sin señal (la señal no entra).
signal blocked
signal hint_said(phase: int, count: int)
signal countdown_ticked(left: int)
## Fase 1.
signal recalc_started
signal stunned
signal step_hit(step: int)
signal copy_deflected
## Fase 2.
signal cable_found(index: int)
signal cable_cut(index: int)
## Fase 3.
signal device_armed(index: int)
signal void_doubt
signal void_miss(index: int)
signal zone_lost
## Final.
signal final_blow
signal kneeled
signal escaped
## El espejo del cuarto se rompe (sfx_mirror_break; paso 25).
signal mirror_broke
## Vuelta sin diseñar (Kernel o Raíz).
signal undesigned(lap: int)

const COPY_SCRIPT_GROUP: StringName = &"isak_optimized_copy"
const OPTIMIZED_SHADER: Shader = preload("res://assets/shaders/optimized_copy.gdshader")
const ISAK_FRAMES: String = "res://scenes/player/isak_frames.tres"
## Animacion de rodillas, pixelandose (tools/build_isak_frames.gd).
const KNEEL_ANIM: StringName = &"kneel"
const PHASE_SCRIPTS: Dictionary = {
	&"duel": preload("res://scripts/bosses/final_phases/final_phase_duel.gd"),
	&"cables": preload("res://scripts/bosses/final_phases/final_phase_cables.gd"),
	&"airplane": preload("res://scripts/bosses/final_phases/final_phase_airplane.gd"),
}
## Finales por vuelta (§7.9): solo el de Caché existe; los reservados van a null.
const ENDING_SCRIPTS: Dictionary = {
	&"escape_rollback": preload("res://scripts/bosses/final_endings/final_ending_escape.gd"),
	&"trick_rollback": null,
	&"decision": null,
}
const STAGE_PREP: StringName = &"prep"
const STAGE_WARN: StringName = &"warn"
const STAGE_ACT: StringName = &"act"
const SPEAKER_ECO: StringName = &""
const SPEAKER_OPTIMIZED: StringName = &"isak_optimized"
const COPY_SIZE: Vector2 = Vector2(32.0, 96.0)
const COPY_COMPRESSED: Vector2 = Vector2(32.0, 40.0)
## help_id por defecto de las piezas (paso 25; la seccion help de data/bosses/isak_optimized.json manda).
const HELP_DEFAULTS: Dictionary = {"boss": &"isak_optimized", "connector": &"final_connector"}

## Id del objeto en el nivel.
@export var object_id: StringName = &""
## Empieza la pelea al terminar la llegada de Isak (la arena); falso en pruebas.
@export var intro_on_arrival: bool = true

var _arena: Dictionary = {}
var _texts: Dictionary = {}
var _lap_cfg: Dictionary = {}
var _tile: float = 64.0
var _time: float = 0.0
var _intro_state: int = 0
var _intro_left: float = 0.0
var _undesigned: bool = false
var _undesigned_error: String = ""
var _phases: Array[FinalPhase] = []
var _current: FinalPhase
var _ending: Node
var _fx: Node2D
var _room_fx: Node2D
var _light: FinalRoomLight
var _sprite: AnimatedSprite2D
var _copy_area: Area2D
var _window_area: Area2D
var _hooked_isak: Isak

# Copia
var _copy_pos: Vector2 = Vector2.ZERO
var _copy_facing: float = -1.0
var _series_id: String = ""
var _series_void: bool = false
var _void_x: float = 0.0
var _series_queue: Array[String] = []
var _series_index: int = -1
var _move: Dictionary = {}
var _gap_left: float = 0.0
var _idle_left: float = 0.0
var _human: int = 0
var _glitch_left: float = 0.0
var _sparks: Array[Dictionary] = []
var _hidden: bool = false
var _label: String = ""
var _label_left: float = 0.0

# Ayudas Q (paso 25)
var _body_help: HelpMarker
var _connector_helps: Array[HelpMarker] = []

# Legibilidad
var _hint_count: int = 0
var _since_hint: float = 0.0
var _phase_success: bool = false
var _last_tick: int = -1
var _distract_left: float = 0.0
var _distract_index: int = 0


func _ready() -> void:
	if boss_id.is_empty():
		boss_id = &"isak_optimized"
	super._ready()
	var cfg: Dictionary = get_config()
	_arena = cfg.get("arena", {})
	_texts = cfg.get("texts", {})
	_tile = World6ObjectsConfig.tile_size()
	_check_lap()
	_build()
	reset_copy()
	EventBus.pulse_fired.connect(_on_pulse_fired)
	EventBus.ground_pound_landed.connect(_on_ground_pound_landed)
	_apply_lap_settings.call_deferred()


func _physics_process(delta: float) -> void:
	if _intro_state == 0 and intro_on_arrival and not is_fighting() and not is_defeated():
		_poll_arrival()
	super._physics_process(delta)


func advance(dt: float) -> void:
	_time += dt
	_label_left = maxf(_label_left - dt, 0.0)
	_glitch_left = maxf(_glitch_left - dt, 0.0)
	for s: Dictionary in _sparks:
		s["t"] = float(s["t"]) - dt
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["t"]) > 0.0)
	_hook_isak()
	if _intro_state == 1:
		_intro_left -= dt
		if _intro_left <= 0.0:
			_intro_state = 2
			start()
	if not is_fighting():
		_refresh()
		return
	super.advance(dt)


# --- Vueltas (paso 20) ---

## La vuelta actual esta diseñada (tiene entrada en laps).
func is_lap_designed() -> bool:
	return not _undesigned


## Error claro de una vuelta sin diseñar (vacio si esta diseñada).
func get_undesigned_error() -> String:
	return _undesigned_error


func get_lap() -> int:
	return lap_override if lap_override > 0 else GameState.lap


func get_lap_config() -> Dictionary:
	return _lap_cfg


func get_phase_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for p: FinalPhase in _phases:
		out.append(p.phase_id)
	return out


func get_phase_module(index: int = 0) -> FinalPhase:
	var i: int = (index if index > 0 else get_phase()) - 1
	return _phases[i] if i >= 0 and i < _phases.size() else null


func get_ending_id() -> StringName:
	return StringName(String(_lap_cfg.get("ending", "")))


func _check_lap() -> void:
	var lap: int = get_lap()
	var laps: Dictionary = get_config().get("laps", {})
	_phases.clear()
	if not laps.has(str(lap)):
		_set_undesigned("%s (%s)" % [String(_texts.get("undesigned", "Vuelta sin diseñar")), HubWorlds.access_name(lap)])
		return
	_lap_cfg = laps[str(lap)]
	var ids: Array = _lap_cfg.get("phases", [])
	if ids.is_empty():
		_set_undesigned("%s (%s): sin fases" % [String(_texts.get("undesigned", "Vuelta sin diseñar")), HubWorlds.access_name(lap)])
		return
	for i: int in ids.size():
		var id := StringName(String(ids[i]))
		var script: Variant = PHASE_SCRIPTS.get(id, null)
		if script == null:
			_set_undesigned("Fase sin diseñar: %s" % id)
			return
		var phase: FinalPhase = (script as GDScript).new() as FinalPhase
		phase.boss = self
		phase.phase_id = id
		phase.index = i + 1
		_phases.append(phase)
	if _phases.size() != get_phase_count():
		_set_undesigned("Vuelta mal definida: %d fases y %d entradas en hits_per_phase" % [_phases.size(), get_phase_count()])
		return
	if not ENDING_SCRIPTS.has(get_ending_id()) or ENDING_SCRIPTS[get_ending_id()] == null:
		_set_undesigned("Final sin diseñar: %s" % get_ending_id())


func _set_undesigned(text: String) -> void:
	_undesigned = true
	_undesigned_error = text
	_phases.clear()
	_lap_cfg = {}


func start() -> void:
	if _undesigned:
		printerr("IsakOptimized: %s" % _undesigned_error)
		_system_line(_undesigned_error)
		undesigned.emit(get_lap())
		return
	super.start()


# --- Consultas (HUD, bot y pruebas) ---

func lap_value(key: String, fallback: Variant) -> Variant:
	return _lap_cfg.get(key, fallback)


func section(key: String) -> Variant:
	return get_config().get(key, {})


func arena_value(key: String, fallback: Variant) -> Variant:
	return _arena.get(key, fallback)


func get_legibility(phase_index: int = 0) -> Dictionary:
	var p: int = phase_index if phase_index > 0 else get_phase()
	return (get_config().get("legibility", {}) as Dictionary).get(str(p), {})


func get_hint_text(phase_index: int = 0) -> String:
	return String((get_legibility(phase_index).get("hint", {}) as Dictionary).get("text", ""))


func get_hint_count() -> int:
	return _hint_count


func is_hint_active() -> bool:
	return is_fighting() and not _phase_success


func frames_s(frames: Variant) -> float:
	return float(frames) / maxf(float(_arena.get("anim_fps", 12.0)), 1.0)


func get_floor_y() -> float:
	return _cell(0, int(_arena.get("floor_row", 9)) + 1).y


func cell(col: float, row: float) -> Vector2:
	return _cell(col, row)


## Rectangulo de un mueble del JSON ([col, fila de la superficie, ancho]) en globales:
## la franja de la superficie (1 tile de alto encima).
func get_furniture_rect(key: String) -> Rect2:
	var f: Array = _arena.get(key, [0, 0, 1])
	var p: Vector2 = _cell(float(f[0]), float(f[1]))
	return Rect2(p - Vector2(0.0, _tile), Vector2(float(f[2]) * _tile, _tile))


func get_x_range() -> Vector2:
	var r: Array = _arena.get("x_range", [1, 15])
	return Vector2(_cell(float(r[0]) + 0.5, 0).x, _cell(float(r[1]) + 0.5, 0).x)


func get_copy_position() -> Vector2:
	return _copy_pos


func get_copy_facing() -> float:
	return _copy_facing


## Cuerpo de la copia (globales): comprimida en el Filo.
func get_copy_rect() -> Rect2:
	var size: Vector2 = COPY_COMPRESSED if is_compressed_now() else COPY_SIZE
	return Rect2(_copy_pos - Vector2(size.x * 0.5, size.y), size)


func is_compressed_now() -> bool:
	return not _move.is_empty() and StringName(_move["id"]) == &"edge" and StringName(_move["stage"]) != STAGE_PREP


func get_move() -> Dictionary:
	return _move


func get_move_id() -> StringName:
	return StringName(String(_move.get("id", ""))) if not _move.is_empty() else &""


func get_move_stage() -> StringName:
	return StringName(_move.get("stage", &"")) if not _move.is_empty() else &""


func get_move_cfg(id: String) -> Dictionary:
	return (get_config().get("moves", {}) as Dictionary).get(id, {})


func get_series_id() -> String:
	return _series_id


func is_series_running() -> bool:
	return not _series_id.is_empty()


func is_void_series() -> bool:
	return _series_void


func get_void_x() -> float:
	return _void_x


func get_attack_state() -> StringName:
	if is_window_open():
		return &"window"
	return get_move_id() if not _move.is_empty() else ATTACK_NONE


## Humanizacion de la fase 2 (cortes hechos): pausas mas largas, glitch, parpadea tras el tercero.
func get_humanity() -> int:
	return _human


func set_humanity(value: int) -> void:
	_human = value


func is_copy_hidden() -> bool:
	return _hidden


func set_copy_hidden(value: bool) -> void:
	_hidden = value
	_refresh()


func get_label() -> String:
	return _label if _label_left > 0.0 else ""


func get_sparks() -> Array[Dictionary]:
	return _sparks


func is_glitching() -> bool:
	return _glitch_left > 0.0


func glitch(seconds: float = 0.3) -> void:
	_glitch_left = maxf(_glitch_left, seconds)


func get_time() -> float:
	return _time


# --- Final (FinalEndingEscape) ---

var _kneeling: bool = false
var _mirror_broken: bool = false


## Pies de la copia al pie del espejo de la pared (arena.mirror).
func get_mirror_point() -> Vector2:
	var m: Array = _arena.get("mirror", [19, 6, 3])
	return _cell(float(m[0]), float(m[1]) + float(m[2])) + Vector2(12.0, 0.0)


## Rectangulo del espejo de la pared (globales).
func get_mirror_rect() -> Rect2:
	var m: Array = _arena.get("mirror", [19, 6, 3])
	var p: Vector2 = _cell(float(m[0]), float(m[1]))
	return Rect2(p + Vector2(4.0, 0.0), Vector2(_tile - 8.0, float(m[2]) * _tile))


func set_copy_position(pos: Vector2, facing: float = 0.0) -> void:
	_copy_pos = pos
	if facing != 0.0:
		_copy_facing = signf(facing)
	_refresh()


func set_kneeling(value: bool) -> void:
	_kneeling = value
	_refresh()


func is_kneeling() -> bool:
	return _kneeling


func set_mirror_broken(value: bool) -> void:
	if value and not _mirror_broken:
		mirror_broke.emit()
	_mirror_broken = value
	_refresh()


func is_mirror_broken() -> bool:
	return _mirror_broken


func queue_ending_redraw() -> void:
	_refresh()


func get_phase_module_current() -> FinalPhase:
	return _current


func get_ending() -> Node:
	return _ending if _ending != null and is_instance_valid(_ending) else null


func get_copy_sprite() -> AnimatedSprite2D:
	return _sprite


func get_window_area() -> Area2D:
	return _window_area


## Segundos de aviso de un movimiento.
func warn_s(move_id: String) -> float:
	return frames_s(get_move_cfg(move_id).get("warn_frames", 9))


## Zonas con «la señal no entra» (aparatos con blocks_attacks).
func get_devices() -> Array[AirplaneSwitch]:
	var out: Array[AirplaneSwitch] = []
	var ids: Array = (get_config().get("airplane", {}) as Dictionary).get("devices", [])
	var root: Node = _level_root()
	if root == null:
		return out
	for id: Variant in ids:
		for node: Node in _all_nodes(root):
			if node is AirplaneSwitch and String((node as AirplaneSwitch).object_id) == String(id):
				out.append(node as AirplaneSwitch)
				break
	return out


## Isak esta dentro de una zona sin señal que bloquea ataques.
func is_isak_shielded() -> bool:
	for sw: AirplaneSwitch in get_devices():
		if sw.blocks_attacks and sw.is_isak_inside():
			return true
	return false


# --- Pelea ---

func begin_intro() -> void:
	if _intro_state != 0:
		return
	if _undesigned:
		_intro_state = 2
		start()
		return
	var text: String = String(_texts.get("intro", ""))
	if not text.is_empty():
		say(text, SPEAKER_ECO)
	_intro_state = 1
	_intro_left = float(get_config().get("intro_delay_s", 2.0))


func _on_phase_started(phase_index: int) -> void:
	_start_music()
	if _current != null:
		_current.exit()
	cancel_series()
	reset_copy_position_floor()
	_apply_lap_settings()
	BossBase.apply_phase_nodes(_level_root(), phase_index)
	_phase_success = false
	_hint_count = 0
	_since_hint = 0.0
	_last_tick = -1
	_idle_left = 1.0
	_series_index = -1
	_current = get_phase_module(phase_index)
	if _current != null:
		_current.enter()
	say_hint()
	_refresh()


func _on_phase_restarted(phase_index: int) -> void:
	for charger: Charger in _chargers():
		charger.make_ready()
	_on_phase_started(phase_index)


func _on_advance(dt: float) -> void:
	var isak: Isak = find_isak()
	var frozen: bool = isak != null and isak.is_frozen()
	if not frozen:
		if _current != null:
			_current.advance(dt)
		_advance_auto(dt)
		_advance_series(dt)
		_check_hits()
	_advance_hint(dt)
	_advance_ticks()
	_update_areas()
	_refresh()


func _on_window_closed() -> void:
	_last_tick = -1


func _on_core_hit(_remaining_hits: int) -> void:
	_phase_success = true


func _on_defeated() -> void:
	_stop_music()
	if _current != null:
		_current.exit()
	cancel_series()
	_label_left = 0.0
	final_blow.emit()
	_refresh()
	if defeat_sequence:
		_begin_ending.call_deferred()


func _begin_ending() -> void:
	if _ending != null or not is_inside_tree():
		return
	var script: Variant = ENDING_SCRIPTS.get(get_ending_id(), null)
	if script == null:
		printerr("IsakOptimized: final sin diseñar: %s" % get_ending_id())
		return
	_ending = (script as GDScript).new() as Node
	_ending.name = "FinalEnding"
	_ending.set(&"boss", self)
	var root: Node = _level_root()
	(root if root != null else self).add_child(_ending)


# --- La copia: series y movimientos ---

## Coloca la copia en su celda de salida.
func reset_copy() -> void:
	var c: Array = _arena.get("copy_cell", [10, 9])
	_copy_pos = _cell(float(c[0]) + 0.5, float(c[1]) + 1.0)
	_copy_facing = -1.0
	_move = {}
	_refresh()


func reset_copy_position_floor() -> void:
	_copy_pos.y = get_floor_y()


## Siguiente serie de la fase en su orden fijo (phase_series.<fase>, en bucle).
func next_series_id() -> String:
	var list: Array = (get_config().get("phase_series", {}) as Dictionary).get(str(get_phase()), ["A"])
	_series_index = (_series_index + 1) % maxi(list.size(), 1)
	return String(list[_series_index])


## Empieza la serie `id` contra Isak o, con `void_x` (un numero), contra ese punto
## del suelo (la serie al vacio de la fase 3). Falso si no existe.
func start_series(id: String, void_target: Variant = null) -> bool:
	var series: Dictionary = get_config().get("series", {})
	if not series.has(id):
		return false
	_series_id = id
	_series_void = void_target != null
	_void_x = float(void_target) if void_target != null else 0.0
	_series_queue.clear()
	for m: Variant in series[id]:
		_series_queue.append(String(m))
	_move = {}
	_gap_left = 0.0
	series_started.emit(id, _series_void)
	return true


## Corta la serie en curso (la copia queda en el suelo).
func cancel_series() -> void:
	_series_id = ""
	_series_void = false
	_series_queue.clear()
	_move = {}
	_copy_pos.y = get_floor_y()


## Corta el movimiento en curso si aun no dana (preparacion o aviso). Verdadero si lo corto.
func cancel_if_not_acting() -> bool:
	if not is_series_running() or (not _move.is_empty() and StringName(_move["stage"]) == STAGE_ACT):
		return false
	cancel_series()
	return true


## Pausa antes de la proxima serie (s del mundo).
func set_idle(seconds: float) -> void:
	_idle_left = seconds


## Pausa entre series de la fase actual (la fase 2 suma por corte).
func get_series_gap() -> float:
	var gaps: Array = lap_value("series_gap_s", [1.0, 2.5, 1.6])
	var g: float = float(gaps[clampi(get_phase() - 1, 0, gaps.size() - 1)])
	if get_phase() == 2:
		g += float(lap_value("cut_gap_add_s", 0.5)) * float(_human)
	return g


func _advance_auto(dt: float) -> void:
	if is_series_running() or _current == null or _current.copy_mode() != &"":
		return
	_idle_left -= dt
	if _idle_left <= 0.0:
		start_series(next_series_id())


func _advance_series(dt: float) -> void:
	if _series_id.is_empty():
		return
	if _move.is_empty():
		_gap_left -= dt
		if _gap_left > 0.0:
			return
		if _series_queue.is_empty():
			var id: String = _series_id
			var was_void: bool = _series_void
			_series_id = ""
			_series_void = false
			_idle_left = get_series_gap()
			series_finished.emit(id, was_void)
			if _current != null:
				_current.on_series_finished(id, was_void)
			return
		_begin_move(_series_queue.pop_front())
		return
	_advance_move(dt)


func _target_x() -> float:
	if _series_void:
		return _void_x
	var isak: Isak = find_isak()
	return isak.global_position.x if isak != null else _copy_pos.x


func _clamp_x(x: float) -> float:
	var r: Vector2 = get_x_range()
	return clampf(x, r.x, r.y)


func _begin_move(id: String) -> void:
	var cfg: Dictionary = get_move_cfg(id)
	var tx: float = _target_x()
	if tx != _copy_pos.x:
		_copy_facing = signf(tx - _copy_pos.x)
	_move = {"id": id, "stage": STAGE_PREP, "t": 0.0, "hit": false, "blocked": false,
		"from": _copy_pos, "prep_s": float(cfg.get("prep_s", 0.0)), "warn_s": warn_s(id),
		"act_s": float(cfg.get("act_s", 0.3)), "target_x": tx}
	match id:
		"ram":
			var shelf: Rect2 = get_furniture_rect("shelf")
			_move["perch"] = Vector2(shelf.get_center().x, shelf.end.y)
		"edge":
			_move["band_y"] = float(_arena.get("edge_band_y_px", 488.0))
	attack_started.emit(StringName(id))
	if float(_move["prep_s"]) <= 0.0:
		_enter_warn()


func _enter_warn() -> void:
	_move["stage"] = STAGE_WARN
	_move["t"] = 0.0
	var id: String = String(_move["id"])
	var tx: float = _target_x()
	var cfg: Dictionary = get_move_cfg(id)
	var start: Vector2 = _copy_pos
	if tx != start.x:
		_copy_facing = signf(tx - start.x)
	match id:
		"dash":
			var length: float = float(cfg.get("length_tiles", 4.0)) * _tile
			_move["to_x"] = _clamp_x(start.x + clampf(tx - start.x, -length, length))
		"edge":
			var over: float = float(cfg.get("over_tiles", 2.0)) * _tile
			_move["to_x"] = _clamp_x(tx + _copy_facing * over)
		"ram":
			_move["to_x"] = _clamp_x(tx)
			_copy_facing = signf(float(_move["to_x"]) - _copy_pos.x) if float(_move["to_x"]) != _copy_pos.x else _copy_facing
	_move["start"] = start
	attack_warned.emit(StringName(id))


func _advance_move(dt: float) -> void:
	_move["t"] = float(_move["t"]) + dt
	var id: String = String(_move["id"])
	var t: float = float(_move["t"])
	var floor_y: float = get_floor_y()
	match StringName(_move["stage"]):
		STAGE_PREP:
			var p: float = clampf(t / maxf(float(_move["prep_s"]), 0.001), 0.0, 1.0)
			var from: Vector2 = _move["from"]
			match id:
				"edge":
					_copy_pos = Vector2(from.x, lerpf(floor_y, float(_move["band_y"]) + COPY_COMPRESSED.y * 0.5, p))
				"ram":
					var perch: Vector2 = _move["perch"]
					_copy_pos = from.lerp(perch, p) + Vector2(0.0, -sin(p * PI) * 60.0)
				"pound", "quake":
					_copy_pos = Vector2(from.x, floor_y - sin(p * PI) * 40.0)
				_:
					_copy_pos = Vector2(from.x, floor_y)
			if t >= float(_move["prep_s"]):
				_enter_warn()
		STAGE_WARN:
			if t >= float(_move["warn_s"]):
				_move["stage"] = STAGE_ACT
				_move["t"] = 0.0
				attack_fired.emit(StringName(id))
		STAGE_ACT:
			var p: float = clampf(t / maxf(float(_move["act_s"]), 0.001), 0.0, 1.0)
			var start: Vector2 = _move.get("start", _copy_pos)
			match id:
				"dash":
					_copy_pos = Vector2(lerpf(start.x, float(_move["to_x"]), p), floor_y)
				"edge":
					_copy_pos = Vector2(lerpf(start.x, float(_move["to_x"]), p), start.y)
				"ram":
					_copy_pos = start.lerp(Vector2(float(_move["to_x"]), floor_y), p)
			if t >= float(_move["act_s"]):
				_end_move()


func _end_move() -> void:
	_copy_pos.y = get_floor_y()
	_copy_pos.x = _clamp_x(_copy_pos.x)
	_move = {}
	_gap_left = float(get_config().get("move_gap_s", 0.25))


# --- Dano ---

## Formas que danan ahora (globales): lista de {rect} o {center, radius}.
func get_attack_shapes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _move.is_empty() or StringName(_move["stage"]) != STAGE_ACT:
		return out
	var id: String = String(_move["id"])
	var cfg: Dictionary = get_move_cfg(id)
	var floor_y: float = get_floor_y()
	match id:
		"dash", "ram":
			out.append({"rect": get_copy_rect()})
		"pound":
			var r: float = float(cfg.get("radius_tiles", 1.5)) * _tile
			var h: float = float(cfg.get("height_px", 28.0))
			out.append({"rect": Rect2(_copy_pos.x - r, floor_y - h, r * 2.0, h)})
		"pulse":
			out.append({"center": _copy_pos + Vector2(0.0, -48.0), "radius": float(cfg.get("radius_px", 96.0))})
		"edge":
			var start: Vector2 = _move.get("start", _copy_pos)
			var band: float = float(cfg.get("band_px", 32.0))
			var x0: float = minf(start.x, _copy_pos.x) - 16.0
			var x1: float = maxf(start.x, _copy_pos.x) + 16.0
			out.append({"rect": Rect2(x0, float(_move["band_y"]) - band * 0.5, x1 - x0, band)})
		"laser":
			var thick: float = float(cfg.get("thick_px", 16.0))
			var y: float = floor_y - float(_arena.get("laser_dy_px", 58.0))
			var wall: float = _cell(1, 0).x if _copy_facing < 0.0 else _cell(float(int(_arena.get("x_range", [1, 15])[1]) + 1), 0).x
			out.append({"rect": Rect2(minf(_copy_pos.x, wall), y - thick * 0.5, absf(wall - _copy_pos.x), thick)})
		"quake":
			var h: float = float(cfg.get("height_px", 40.0))
			out.append({"rect": Rect2(_cell(1, 0).x, floor_y - h, _cell(19, 0).x - _cell(1, 0).x, h)})
	return out


## Lo que avisa ahora (para el dibujo y el bot): {kind, ...}.
func get_warn_shapes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _move.is_empty() or StringName(_move["stage"]) != STAGE_WARN:
		return out
	var id: String = String(_move["id"])
	var cfg: Dictionary = get_move_cfg(id)
	var floor_y: float = get_floor_y()
	match id:
		"dash":
			out.append({"line": [Vector2(_copy_pos.x, floor_y - 4.0), Vector2(float(_move["to_x"]), floor_y - 4.0)]})
		"pound":
			var r: float = float(cfg.get("radius_tiles", 1.5)) * _tile
			out.append({"rect": Rect2(_copy_pos.x - r, floor_y - 6.0, r * 2.0, 6.0)})
		"pulse":
			var p: float = clampf(float(_move["t"]) / maxf(float(_move["warn_s"]), 0.001), 0.0, 1.0)
			out.append({"circle": _copy_pos + Vector2(0.0, -48.0), "radius": float(cfg.get("radius_px", 96.0)) * (0.5 + 0.5 * p)})
		"edge":
			out.append({"line": [Vector2(_copy_pos.x, float(_move["band_y"])), Vector2(float(_move["to_x"]), float(_move["band_y"]))]})
		"laser":
			var y: float = floor_y - float(_arena.get("laser_dy_px", 58.0))
			var wall: float = _cell(1, 0).x if _copy_facing < 0.0 else _cell(float(int(_arena.get("x_range", [1, 15])[1]) + 1), 0).x
			out.append({"line": [Vector2(_copy_pos.x, y), Vector2(wall, y)]})
		"ram":
			out.append({"line": [_copy_pos, Vector2(float(_move["to_x"]), floor_y)]})
		"quake":
			out.append({"rect": Rect2(_cell(1, 0).x, floor_y - 6.0, _cell(19, 0).x - _cell(1, 0).x, 6.0)})
	return out


static func shape_hits(shape: Dictionary, body: Rect2) -> bool:
	if shape.has("rect"):
		return (shape["rect"] as Rect2).intersects(body)
	if shape.has("center"):
		var c: Vector2 = shape["center"]
		var closest := Vector2(clampf(c.x, body.position.x, body.end.x), clampf(c.y, body.position.y, body.end.y))
		return c.distance_to(closest) <= float(shape["radius"])
	return false


func _check_hits() -> void:
	if _move.is_empty() or bool(_move["hit"]) or StringName(_move["stage"]) != STAGE_ACT:
		return
	var isak: Isak = find_isak()
	if isak == null or isak.is_dead() or isak.is_warping():
		return
	var body: Rect2 = LevelLookup.isak_body_rect(isak)
	for shape: Dictionary in get_attack_shapes():
		if not shape_hits(shape, body):
			continue
		if is_isak_shielded():
			if not bool(_move["blocked"]):
				_move["blocked"] = true
				_spark(body.get_center())
				blocked.emit()
			return
		_move["hit"] = true
		var dir: float = signf(isak.global_position.x - _copy_pos.x)
		if isak.take_hit(dir if dir != 0.0 else _copy_facing):
			GameState.apply_enemy_damage(float(get_move_cfg(String(_move["id"])).get("damage", 10.0)))
		return


func _spark(at: Vector2) -> void:
	_sparks.append({"pos": at, "t": 0.35})


# --- Lo que hace Isak ---

func _on_pulse_fired(area: Area2D) -> void:
	if not is_fighting() or _current == null:
		return
	_current.on_pulse(area)


func _on_ground_pound_landed(rect: Rect2, _source: Node2D) -> void:
	if not is_fighting() or _current == null:
		return
	_current.on_ground_pound(rect)


func _on_copy_laser(damage: float, _source: Node) -> void:
	if not is_fighting() or _current == null:
		return
	if not _current.on_copy_laser(damage):
		_spark(get_copy_rect().get_center())
		copy_deflected.emit()


func _on_window_laser(_damage: float, _source: Node) -> void:
	if not is_fighting() or _current == null:
		return
	_current.on_window_laser()


func _on_isak_hurt() -> void:
	if is_fighting() and _current != null:
		_current.on_isak_hurt()


func _hook_isak() -> void:
	var isak: Isak = find_isak()
	if isak == _hooked_isak:
		return
	if _hooked_isak != null and is_instance_valid(_hooked_isak) and _hooked_isak.hurt.is_connected(_on_isak_hurt):
		_hooked_isak.hurt.disconnect(_on_isak_hurt)
	_hooked_isak = isak
	if isak != null:
		isak.hurt.connect(_on_isak_hurt)


# --- Legibilidad ---

## Dice la pista de la fase con la voz interior de Isak (sin pausa, arriba).
func say_hint() -> void:
	var text: String = get_hint_text()
	if text.is_empty() or not is_fighting() or _phase_success:
		return
	_hint_count += 1
	_since_hint = 0.0
	say(text, StringName(String(get_config().get("hint_speaker", "isak"))), false, true)
	hint_said.emit(get_phase(), _hint_count)


## Un fallo repite la pista (repeat_on_miss) si aun no hay acierto en la fase.
func hint_miss() -> void:
	if bool((get_legibility().get("hint", {}) as Dictionary).get("repeat_on_miss", true)):
		say_hint()


func _advance_hint(dt: float) -> void:
	if _phase_success:
		return
	_since_hint += dt
	var repeat: float = float((get_legibility().get("hint", {}) as Dictionary).get("repeat_s", 20.0))
	if repeat > 0.0 and _since_hint >= repeat:
		say_hint()


func _advance_ticks() -> void:
	if not is_window_open():
		_last_tick = -1
		return
	var left: int = ceili(get_window_time_left() - 0.0001)
	if _last_tick >= 0 and left < _last_tick and left > 0:
		countdown_ticked.emit(left)
	_last_tick = left


## Mensaje en el cuadro de texto (no importante salvo `important`). Sin cuadro, por EventBus.
func say(text: String, speaker: StringName, important: bool = false, top: bool = true, duration_s: float = -1.0) -> void:
	var box: Node = _text_box()
	if box != null:
		box.call(&"show_line", text, duration_s, important, speaker, top)
	else:
		EventBus.eco_line_requested.emit(text, -1.0, important)


## Frase corta de la copia (sin pausa, 2 s: no retrasa las pistas en la cola).
func say_copy(text: String) -> void:
	say(text, SPEAKER_OPTIMIZED, false, true, float(get_config().get("copy_line_s", 2.0)))


## Linea importante que llama a `done` al cerrarse (o enseguida sin cuadro de texto).
func say_and_wait(text: String, speaker: StringName, done: Callable) -> void:
	var box: Node = _text_box()
	if box == null:
		EventBus.eco_line_requested.emit(text, -1.0, true)
		done.call()
		return
	var state: Dictionary = {"started": false}
	var wanted: String = GameState.apply_nickname(text)
	state["start"] = func(t: String, sp: StringName) -> void:
		if sp == speaker and t == wanted:
			state["started"] = true
	state["finish"] = func(sp: StringName) -> void:
		if not bool(state["started"]) or sp != speaker:
			return
		box.disconnect(&"line_started", state["start"])
		box.disconnect(&"line_finished", state["finish"])
		done.call()
	box.connect(&"line_started", state["start"])
	box.connect(&"line_finished", state["finish"])
	box.call(&"show_line", text, -1.0, true, speaker, true)


## Eco distrae (sin pausa) cada airplane.distract_s en la fase 3.
func distract() -> void:
	var lines: Array = _texts.get("distract", [])
	if lines.is_empty():
		return
	say(String(lines[_distract_index % lines.size()]), SPEAKER_ECO)
	_distract_index += 1


func flash_label(text: String, seconds: float) -> void:
	_label = text
	_label_left = seconds


func _system_line(text: String) -> void:
	var cfg: Dictionary = (World1ObjectsConfig.section("memory_pickup").get("notice", {}) as Dictionary).duplicate()
	cfg["top_px"] = float(_arena.get("system_top_px", 190.0))
	var host: Node = _level_root()
	MemoryNotice.show_lines(PackedStringArray([GameState.apply_nickname(text)]), cfg, host if host != null else self)


# --- Construccion ---

func _build() -> void:
	var frames: SpriteFrames = load(ISAK_FRAMES) as SpriteFrames if ResourceLoader.exists(ISAK_FRAMES) else null
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "CopySprite"
	_sprite.sprite_frames = frames
	_sprite.top_level = true
	# Por delante del cuarto dibujado (IsakOptimizedFx, z 40): la copia es señal, pasa por delante de los muebles.
	_sprite.z_index = 41
	# Halo plateado fino y saturacion +15 % (§7.1; paso 25): assets/shaders/optimized_copy.gdshader.
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = OPTIMIZED_SHADER
	_sprite.material = shader_mat
	add_child(_sprite)
	if frames != null and frames.has_animation(&"idle"):
		_sprite.play(&"idle")
	_copy_area = _make_laser_target("CopyBody", COPY_SIZE, _on_copy_laser)
	var w: Array = (get_config().get("cables", {}) as Dictionary).get("list", [])
	var window_rect := Rect2(64.0, 192.0, 14.0, 192.0)
	for c: Variant in w:
		if c is Dictionary and String((c as Dictionary).get("gesture", "")) == "laser_window":
			var r: Array = (c as Dictionary).get("window_rect", [64, 192, 14, 192])
			window_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	_window_area = _make_laser_target("WindowReflector", window_rect.size, _on_window_laser)
	_window_area.global_position = arena_point(window_rect.get_center())
	_window_area.monitorable = false
	var fx_script: GDScript = load("res://scripts/bosses/isak_optimized_fx.gd") as GDScript
	_fx = fx_script.new() as Node2D
	_fx.name = "IsakOptimizedFx"
	_fx.set(&"boss", self)
	_fx.set(&"layer", &"front")
	_fx.top_level = true
	_fx.z_index = 40
	add_child(_fx)
	# Penumbra del cuarto (paso 25, §7.3): el cuarto dibujado debajo (z 38), la penumbra
	# con el cono del celular (z 39) y los avisos encima (z 40).
	_room_fx = fx_script.new() as Node2D
	_room_fx.name = "IsakOptimizedRoom"
	_room_fx.set(&"boss", self)
	_room_fx.set(&"layer", &"room")
	_room_fx.top_level = true
	_room_fx.z_index = 38
	add_child(_room_fx)
	_light = FinalRoomLight.new()
	_light.name = "RoomLight"
	_light.boss = self
	_light.top_level = true
	_light.z_index = 39
	_light.visible = bool((_arena.get("light", {}) as Dictionary).get("enabled", true))
	add_child(_light)
	_build_helps()
	_refresh()


func _make_laser_target(node_name: String, size: Vector2, on_hit: Callable) -> Area2D:
	var area := _LaserTarget.new()
	area.name = node_name
	area.on_hit = on_hit
	area.top_level = true
	area.collision_layer = 4
	area.collision_mask = 0
	area.add_to_group(&"laser_activatable")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	area.add_child(shape)
	add_child(area)
	return area


## Un punto de la arena (px desde la esquina del nivel) en globales.
func arena_point(p: Vector2) -> Vector2:
	var parent := get_parent() as Node2D
	var root := _level_root() as Node2D
	if root != null:
		return root.to_global(p)
	return parent.to_global(p) if parent != null else p


func _update_areas() -> void:
	if _copy_area != null:
		var r: Rect2 = get_copy_rect()
		_copy_area.global_position = r.get_center()
		((_copy_area.get_child(0) as CollisionShape2D).shape as RectangleShape2D).size = r.size
		_copy_area.monitorable = not _hidden


func _refresh() -> void:
	if _sprite != null:
		_sprite.global_position = _copy_pos + Vector2(0.0, -64.0)
		_sprite.flip_h = _copy_facing < 0.0
		_sprite.visible = not _hidden
		var t: Array = _arena.get("copy_tint", [0.86, 0.98, 1.25, 1.0])
		var tint := Color(float(t[0]), float(t[1]), float(t[2]), float(t[3]))
		if _glitch_left > 0.0 and fmod(_time * 20.0, 1.0) > 0.5:
			tint = tint.lerp(World6ObjectsConfig.color(String(_arena.get("glitch_color", "debug_lavanda")), Color("#b7a2ff")), 0.7)
		_sprite.modulate = tint
		_set_anim(_anim_for_state())
	if _sprite != null and _sprite.material is ShaderMaterial:
		var halo: Dictionary = _arena.get("halo", {})
		var mat := _sprite.material as ShaderMaterial
		mat.set_shader_parameter(&"pulse", 0.5 + 0.5 * sin(_time * TAU / maxf(float(halo.get("pulse_s", 1.6)), 0.1)))
		mat.set_shader_parameter(&"saturation", float(halo.get("saturation", 1.15)))
		mat.set_shader_parameter(&"halo_color", World6ObjectsConfig.color(String(halo.get("color", "plata_clara")), Color("#c4cbd8")))
		mat.set_shader_parameter(&"halo_alpha", float(halo.get("alpha", 0.9)))
		# Humanizada (tras el cuarto corte) y de rodillas, el halo se apaga.
		mat.set_shader_parameter(&"halo_enabled", not _kneeling)
	if _fx != null:
		_fx.queue_redraw()
	if _room_fx != null:
		_room_fx.queue_redraw()
	if _light != null and _light.visible:
		_light.place(arena_point(Vector2.ZERO), Vector2(20.0, 11.0) * _tile)
		_light.refresh()
	_place_helps()


## Penumbra del cuarto (pruebas y capturas).
func get_room_light() -> FinalRoomLight:
	return _light


# --- Ayudas Q (paso 25 de docs/propuesta-mundo-6.md §11; Eco no ayuda: §7.2) ---

## help_id de la pieza `key` (boss, connector): seccion help de data/bosses/isak_optimized.json.
func help_id(key: String) -> StringName:
	return StringName(String((get_config().get("help", {}) as Dictionary).get(key, HELP_DEFAULTS.get(key, ""))))


## La copia ayuda mientras se ve y hasta el golpe final.
func is_body_help_available() -> bool:
	return not _undesigned and not _hidden and not is_defeated()


## Un conector ayuda en la fase 2 una vez encontrado con el Debug y mientras no se corte.
func is_connector_help_available(index: int) -> bool:
	if not is_fighting() or get_phase() != 2:
		return false
	var cables := get_phase_module(2) as FinalPhaseCables
	return cables != null and index < cables.get_cable_count() and cables.is_found(index) and not cables.is_cut(index)


func _build_helps() -> void:
	_body_help = _make_help_marker("BodyHelp", is_body_help_available, help_id("boss"))
	_connector_helps.clear()
	var n: int = ((get_config().get("cables", {}) as Dictionary).get("list", []) as Array).size()
	for i: int in n:
		_connector_helps.append(_make_help_marker("ConnectorHelp%d" % i, is_connector_help_available.bind(i),
			help_id("connector")))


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
		_body_help.global_position = get_copy_rect().get_center()
	var cables := get_phase_module(2) as FinalPhaseCables
	for i: int in _connector_helps.size():
		if cables != null and i < cables.get_cable_count():
			_connector_helps[i].global_position = cables.get_rect(i).get_center()


func _anim_for_state() -> StringName:
	if _kneeling:
		# De rodillas, pixelandose (AutoSprite, 2026-11-04; docs/plan-arte-mundo-6.md);
		# sin los cuadros, la muerte de Isak.
		if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(KNEEL_ANIM):
			return KNEEL_ANIM
		return &"death"
	if is_defeated() and get_ending() != null:
		return &"walk" if int(_ending.call(&"get_stage")) == FinalEndingEscape.Stage.WALK else &"idle"
	if _move.is_empty():
		if _current != null and _current.copy_mode() == &"stunned":
			return &"hurt"
		return &"idle"
	var stage := StringName(_move["stage"])
	match String(_move["id"]):
		"dash":
			return &"dash" if stage == STAGE_ACT else &"idle"
		"pound":
			return &"ground_pound_air" if stage != STAGE_ACT else &"ground_pound_land"
		"pulse":
			return &"pulse"
		"edge":
			return &"combo_edge" if stage != STAGE_PREP else &"jump_rise"
		"laser":
			return &"laser"
		"ram":
			return &"combo_ram" if stage == STAGE_ACT else &"jump_apex"
		"quake":
			return &"combo_quake_land" if stage == STAGE_ACT else &"combo_quake_air"
	return &"idle"


func _set_anim(anim: StringName) -> void:
	if _sprite == null or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(anim):
		return
	if _sprite.animation != anim:
		_sprite.play(anim)
	# Nunca parpadea (§7.1): en idle, siempre el primer cuadro; tras el tercer corte (fase 2)
	# si parpadea: se humaniza.
	if anim == &"idle":
		if _human >= 3 and fmod(_time, 3.0) < 0.15:
			_sprite.frame = mini(1, _sprite.sprite_frames.get_frame_count(anim) - 1)
		else:
			_sprite.frame = 0
		_sprite.pause()
	elif not _sprite.is_playing():
		_sprite.play(anim)


func _apply_lap_settings() -> void:
	apply_charger_cooldown(float(lap_value("charger_cooldown_s", -1.0)))


func _poll_arrival() -> void:
	var isak: Isak = find_isak()
	if isak == null or isak.is_warping() or isak.is_dead():
		return
	begin_intro()


func _cell(col: float, row: float) -> Vector2:
	var p := Vector2(col * _tile, row * _tile)
	var root := _level_root() as Node2D
	return root.to_global(p) if root != null else p


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(node)
		for child: Node in node.get_children():
			stack.append(child)
	return out


# --- Musica (paso 25 de docs/propuesta-mundo-6.md §9.3) ---

var _music: FinalBossMusic


## Musica de la pelea (null fuera de ella).
func get_music() -> FinalBossMusic:
	return _music if _music != null and is_instance_valid(_music) else null


func _start_music() -> void:
	if _music == null or not is_instance_valid(_music):
		_music = FinalBossMusic.new()
		_music.name = "FinalBossMusic"
		add_child(_music)


func _stop_music() -> void:
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
	_music = null


## Marca de una ayuda Q de una pieza del jefe sin nodo propio (la copia, los
## conectores): solo ayuda mientras `available` diga que se ve.
class HelpMarker extends Node2D:
	var available: Callable

	func is_help_available() -> bool:
		return available.is_valid() and bool(available.call())


## Diana del laser de Isak (la copia y la ventana): reenvia on_laser_hit.
class _LaserTarget:
	extends Area2D
	var on_hit: Callable

	func on_laser_hit(damage: float, source: Node) -> void:
		if on_hit.is_valid():
			on_hit.call(damage, source)
