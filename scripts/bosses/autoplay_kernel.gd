## Variantes de Kernel de Autoplay (Kernel M2 jefe, 2026-11-10; rehecho como Alerta Mayor de Kernel:
## comportamientos nuevos, no solo numeros). Solo existe con kernel_variants en el objeto autoplay del nivel
## (2-bossk); el jefe de Caché (2-boss, tambien con --lap 2) no la crea. Datos: kernel_variants de
## data/bosses/autoplay.json.
##
## Lo que anade al nucleo de siempre (Debug -> golpe al suelo sobre el cabezal -> pausa -> laser a la pantalla):
## - SIN PAUSA: phases.<n> sustituye claves de phase<n> (huecos entre clips mas cortos, arranque mas corto) y la
##   pausa dura menos (mark_duration_s). Lo aplica Autoplay.phase_data.
## - MIRA DE AVISO (clip «aim»): la pantalla apunta como el Aviso (WarningSign en modo mira de jefe: manual y sin
##   cuerpo, ojo en el centro de la pantalla): la linea sigue a Isak track_s, se bloquea lock_s (gruesa,
##   parpadea, sonido del Aviso) y dispara un rayo fino; la barra no la tapa, el suelo si. Fase 1: clip de su
##   lista. Fase 4: dos escalonadas en cada turno.
## - INVOCACIONES (fases de summon.phases): clones de «Un video mas» (VideoClone) que PERSIGUEN por la barra
##   (chase_speed_px_s, punto REC), con la flecha de aviso warn_frames antes; como mucho max_alive vivos; nunca con
##   la ventana ni en pausa; se van solos a los life_s y todos al abrirse la ventana (queda limpia); un golpe al suelo
##   en la barra los borra a todos.
## - MODO KERNEL (fase 4): rotulo «MODO KERNEL», glitch de pantalla, sonido y linea al empezar (intro_s sin
##   ataques); despues la ARENA CORRUPTA por turnos (tinte rojizo, senal de danado de BrokenMark y cuenta atras
##   3-2-1; parpadeo rapido los ultimos blink_frames; dana active_s al pisarla) con dos miras escalonadas; cada
##   turns_per_window turnos la ventana «Siguiente en 3-2-1» (Autoplay): si llega a 0 sin pausa, Autoplay suelta
##   punish_clips seguidos.
## - Pistas: la voz de Isak (interlocutor isak) explica cada cosa nueva la primera vez y se repite cada
##   hint_repeat_s cuando esa cosa le da, hasta el primer acierto (esquivar una mira, borrar los clones, un turno
##   sin pisar lo corrupto, pausar el «Siguiente»).
## Todo el dano pasa por GameState.apply_enemy_damage (x1,5 en Kernel). Tiempo del mundo: Autoplay la avanza
## (advance) y da los pasos de las miras y los clones (step_attacks) solo sin pausa.
## Arte por codigo (la senal de danado de BrokenMark, el Aviso existente y su mira, el clon del Feed).
class_name AutoplayKernel
extends Node2D

signal kernel_mode_started
signal summon_spawned(clone: VideoClone)
signal summons_cleared(count: int)
signal zone_warned(zone: StringName)
signal zone_activated(zone: StringName)
signal turn_started(index: int)
signal hint_said(kind: StringName)
## Cuenta atras de la arena corrupta: 3, 2, 1 (un numero por cada tercio del aviso; sonido de tic).
signal countdown_tick(value: int)
## La ventana «Siguiente en 3-2-1» llego a 0 sin pausa: Autoplay suelta otro video.
signal next_expired

const WARNING_SCENE: PackedScene = preload("res://scenes/enemies/warning_sign.tscn")
const CLONE_SCENE: PackedScene = preload("res://scenes/enemies/video_clone.tscn")
const ZONE_WARN: StringName = &"warn"
const ZONE_ACTIVE: StringName = &"active"
const P4_INTRO: StringName = &"intro"
const P4_TURN: StringName = &"turn"
const P4_WINDOW: StringName = &"window"
const HINT_AIM: StringName = &"aim"
const HINT_SUMMON: StringName = &"summon"
const HINT_CORRUPT: StringName = &"corrupt"
const HINT_NEXT: StringName = &"next"

var boss: Autoplay
var cfg: Dictionary = {}
var _tile: float = 64.0
var _aims: Array[WarningSign] = []
var _aim_hits_seen: Dictionary = {}
var _aim_shots_seen: Dictionary = {}
# Invocaciones.
var _summon_t: float = 0.0
var _clones: Array[Dictionary] = []
var _summon_pending: Array[Dictionary] = []
var _summon_spot_i: int = 0
var _summon_cleared: int = 0
# Fase 4.
var _p4: StringName = &""
var _p4_t: float = 0.0
var _turn: int = 0
var _turns_done: int = 0
var _turn_t: float = 0.0
var _turn_aims: int = 0
var _turn_hit: bool = false
var _last_tick: int = 0
var _zones: Array[Dictionary] = []
var _marks: Dictionary = {}
var _intro_len: float = 0.0
var _banner: CanvasLayer
var _banner_label: Label
var _banner_glitch: Control
var _banner_t: float = -1.0
var _puffs: Array[Dictionary] = []
var _arrows: Array[Vector2] = []
# Pistas.
var _hint_learned: Dictionary = {}
var _hint_said: Dictionary = {}
var _hint_last: Dictionary = {}
var _clock: float = 0.0
var _font: Font
var _corrupt_hits: int = 0
var _aim_fired: int = 0
var _aim_hits: int = 0
var _clone_hits: int = 0
var _next_expired: int = 0


func setup(owner_boss: Autoplay, data: Dictionary) -> void:
	boss = owner_boss
	cfg = data
	_tile = float(World1ObjectsConfig.tile_size())
	name = "Kernel"
	top_level = true
	z_index = 41
	_font = load("res://assets/sprites/ui/text_font.fnt") as Font
	var floor_row: float = float((((boss.get_config().get("arena", {}) as Dictionary).get("lanes", {}) as Dictionary)
		.get("floor", {}) as Dictionary).get("surface_row", 10))
	for i: int in 2:
		var sign := WARNING_SCENE.instantiate() as WarningSign
		sign.name = "Aim%d" % i
		sign.manual = true
		sign.bodyless = true
		sign.overrides = (cfg.get("aim", {}) as Dictionary).duplicate()
		# La barra (de una via) no tapa la mira de la pantalla; el suelo, si.
		sign.pierce_above_y = floor_row * _tile - 2.0
		add_child(sign)
		# Sin proceso propio: la pausa del jefe la congela (step_attacks).
		sign.set_physics_process(false)
		_aims.append(sign)
	EventBus.ground_pound_landed.connect(_on_ground_pound_landed)
	_build_banner()


# --- Consultas (bot y pruebas) ---

func get_aims() -> Array[WarningSign]:
	return _aims


func is_aiming() -> bool:
	for a: WarningSign in _aims:
		if a.is_aiming() or not a.get_beam().is_empty():
			return true
	return false


## Clones invocados vivos (sin eliminar).
func get_clones() -> Array[VideoClone]:
	var out: Array[VideoClone] = []
	for c: Dictionary in _clones:
		var node: Variant = c.get("node")
		if node != null and is_instance_valid(node) and not (node as VideoClone).is_popped() \
				and not (node as Node).is_queued_for_deletion():
			out.append(node as VideoClone)
	return out


## Invocaciones avisadas que aun no han salido: [{at (pies, global), t}].
func get_pending_summons() -> Array[Dictionary]:
	return _summon_pending


func get_summons_cleared() -> int:
	return _summon_cleared


func get_phase4_state() -> StringName:
	return _p4


func get_turn_index() -> int:
	return _turn


func get_turns_done() -> int:
	return _turns_done


## Zonas del turno: [{id, rect (la fila de tiles de la superficie, global), surface_y, state (warn/active),
## left (s del mundo hasta el cambio)}].
func get_zones() -> Array[Dictionary]:
	return _zones


## Zona corrupta en la superficie de `feet` (x de los pies), o {}. `active_only`: solo las que danan ya.
func zone_at(feet: Vector2, active_only: bool = true, margin: float = 0.0) -> Dictionary:
	for z: Dictionary in _zones:
		if active_only and z["state"] != ZONE_ACTIVE:
			continue
		var r: Rect2 = z["rect"]
		if absf(feet.y - float(z["surface_y"])) <= 6.0 and feet.x >= r.position.x - margin and feet.x <= r.end.x + margin:
			return z
	return {}


## Cuenta atras visible de una zona (3, 2, 1; 0 activa).
func zone_countdown(z: Dictionary) -> int:
	if z.get("state") != ZONE_WARN:
		return 0
	return ceili(float(z["left"]) / maxf(_warn_s() / 3.0, 0.01))


func is_banner_visible() -> bool:
	return _banner != null and _banner.visible


func get_banner_time() -> float:
	return _banner_t


func get_corrupt_hits() -> int:
	return _corrupt_hits


func get_aim_fired() -> int:
	return _aim_fired


func get_aim_hits() -> int:
	return _aim_hits


func get_clone_hits() -> int:
	return _clone_hits


func get_next_expired() -> int:
	return _next_expired


func hint_text(kind: StringName) -> String:
	return String((cfg.get("texts", {}) as Dictionary).get("hint_" + String(kind), ""))


func text(key: String, fallback: String = "") -> String:
	return String((cfg.get("texts", {}) as Dictionary).get(key, fallback))


func p4(key: String, fallback: Variant) -> Variant:
	return (cfg.get("phase4", {}) as Dictionary).get(key, fallback)


## Ojo de la mira (global): centro de la pantalla + eye_px.
func eye_point() -> Vector2:
	var e: Array = cfg.get("eye_px", [0.0, 40.0])
	return boss.get_screen_rect().get_center() + Vector2(float(e[0]), float(e[1]))


# --- Ciclo ---

## Todo fuera (cambio de fase, reaparicion, golpe final).
func reset() -> void:
	for a: WarningSign in _aims:
		a.cancel_aim()
	for c: Dictionary in _clones:
		var node: Variant = c.get("node")
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_clones.clear()
	_summon_pending.clear()
	_arrows.clear()
	_zones.clear()
	_clear_marks()
	_p4 = &""
	_banner_t = -1.0
	if _banner != null:
		_banner.visible = false
	queue_redraw()


func phase_started(phase_index: int, restarted: bool) -> void:
	reset()
	var sm: Dictionary = _summon_cfg()
	_summon_t = float(sm.get("every_s", 6.0)) - float(sm.get("first_s", 2.0))
	if phase_index == 4:
		_p4 = P4_INTRO
		_p4_t = 0.0
		_turn = 0
		_turns_done = 0
		_intro_len = float(p4("restart_intro_s" if restarted else "intro_s", 2.5))
		_banner_t = 0.0
		_banner.visible = true
		kernel_mode_started.emit()
		boss.attack_started.emit(&"kernel_mode")


## Cada paso de la pelea sin pausa (todas las fases): miras, invocaciones, pistas y efectos.
func advance(dt: float) -> void:
	_clock += dt
	var eye: Vector2 = eye_point()
	for a: WarningSign in _aims:
		if not a.is_locked():
			a.place_eye(eye)
		_watch_aim(a)
	if summons_active():
		_advance_summon_timer(dt)
	_advance_pending(dt)
	age_clones(dt)
	_watch_clones()
	if _banner_t >= 0.0:
		_banner_t += dt
		_update_banner()
	for p: Dictionary in _puffs:
		p["t"] = float(p["t"]) + dt
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.35)
	queue_redraw()


## Avanza las miras y los clones `real` s reales (Autoplay._step_attacks: la pausa los congela).
func step_attacks(real: float) -> void:
	for a: WarningSign in _aims:
		a.step(real)
	for c: VideoClone in get_clones():
		c.step(real)


## Las invocaciones estan activas: fase de summon.phases, sin ventana ni pausa.
func summons_active() -> bool:
	var on: bool = false
	for p: Variant in _summon_cfg().get("phases", []):
		on = on or int(p) == boss.get_phase()
	return on and boss.is_fighting() and not boss.is_window_open() and not boss.is_paused()


## Clip «aim»: empieza la mira `i`. Falso si no ve a Isak (el clip acaba ya).
func start_aim(i: int = 0) -> bool:
	if i < 0 or i >= _aims.size():
		return false
	var a: WarningSign = _aims[i]
	a.place_eye(eye_point())
	if a.begin_aim():
		_say_hint_once(HINT_AIM)
		return true
	return false


## Fase 4 (Autoplay en el estado «kernel»): intro y turnos de la arena corrupta. Verdadero cuando toca la
## ventana «Siguiente en 3-2-1» (Autoplay la abre).
func phase4_step(dt: float) -> bool:
	match _p4:
		P4_INTRO:
			_p4_t += dt
			if _p4_t >= 1.4 and not _hint_said.has(HINT_CORRUPT):
				_say_hint_once(HINT_CORRUPT)
			if _p4_t >= _intro_len:
				_begin_turn()
		P4_TURN:
			return _advance_turn(dt)
	return false


## Fase 4: tras la ventana (y los videos de castigo, si los hubo) siguen los turnos.
func phase4_resume() -> void:
	if _p4 == P4_WINDOW or _p4 == &"":
		_turns_done = 0
		_begin_turn()


## Fase 4: la ventana «Siguiente» se cierra. `paused`: se pauso a tiempo (acierto).
func phase4_window_closed(paused: bool) -> void:
	if paused:
		_hint_learned[HINT_NEXT] = true
		return
	_next_expired += 1
	next_expired.emit()
	_repeat_hint(HINT_NEXT)


## Se abre una ventana (cualquier fase): los clones invocados se van (la ventana queda limpia, como en Alerta Mayor
## de Kernel al bajar el jefe).
func window_opened() -> void:
	for c: VideoClone in get_clones():
		_puffs.append({"at": c.get_body_rect().get_center(), "t": 0.0})
		c.queue_free()
	_summon_pending.clear()
	_arrows.clear()


## Fase 4: se abre la ventana «Siguiente» (la pista la primera vez).
func phase4_window_opened() -> void:
	_p4 = P4_WINDOW
	_say_hint_once(HINT_NEXT)


# --- Interno: miras ---

func _watch_aim(a: WarningSign) -> void:
	var shots: int = a.get_shot_count()
	if shots == int(_aim_shots_seen.get(a.name, 0)):
		return
	_aim_shots_seen[a.name] = shots
	_aim_fired += 1
	var hits: int = a.get_hit_count()
	if hits != int(_aim_hits_seen.get(a.name, 0)):
		_aim_hits_seen[a.name] = hits
		_aim_hits += 1
		_repeat_hint(HINT_AIM)
	else:
		_hint_learned[HINT_AIM] = true


# --- Interno: invocaciones ---

func _summon_cfg() -> Dictionary:
	return cfg.get("summon", {})


func _advance_summon_timer(dt: float) -> void:
	var sm: Dictionary = _summon_cfg()
	_summon_t += dt
	if _summon_t < float(sm.get("every_s", 6.0)):
		return
	if get_clones().size() + _summon_pending.size() >= int(sm.get("max_alive", 2)):
		return
	var spots: Array = sm.get("spots", [])
	if spots.is_empty():
		return
	# El sitio mas lejano de Isak (si esta libre); si no, el siguiente.
	var isak: Isak = boss.find_isak()
	var order: Array = []
	for k: int in spots.size():
		order.append(spots[(_summon_spot_i + k) % spots.size()])
	if isak != null:
		order.sort_custom(func(a: Array, b: Array) -> bool:
			return absf(float(a[0]) * _tile - isak.global_position.x) > absf(float(b[0]) * _tile - isak.global_position.x))
	for s: Array in order:
		var p := _spot_global(s)
		if not _spot_taken(p):
			_summon_spot_i = (_summon_spot_i + 1) % spots.size()
			_summon_t = 0.0
			_summon_pending.append({"at": p, "t": 0.0})
			_arrows.append(p)
			boss.attack_started.emit(&"summon")
			_say_hint_once(HINT_SUMMON)
			return


func _spot_global(s: Array) -> Vector2:
	var parent := boss.get_parent() as Node2D
	var local := Vector2(float(s[0]) * _tile, float(s[1]) * _tile)
	return parent.to_global(local) if parent != null else local


func _spot_taken(p: Vector2) -> bool:
	for q: Dictionary in _summon_pending:
		if (q["at"] as Vector2).distance_to(p) < 8.0:
			return true
	for c: VideoClone in get_clones():
		if c.global_position.distance_to(p) < _tile:
			return true
	return false


func _advance_pending(dt: float) -> void:
	if _summon_pending.is_empty():
		return
	if boss.is_paused():
		return
	var sm: Dictionary = _summon_cfg()
	var warn: float = boss.frames_s(sm.get("warn_frames", 9))
	for q: Dictionary in _summon_pending.duplicate():
		q["t"] = float(q["t"]) + dt
		if float(q["t"]) >= warn:
			_summon_pending.erase(q)
			_arrows.erase(q["at"])
			_spawn_clone(q["at"], sm)


func _spawn_clone(at: Vector2, sm: Dictionary) -> void:
	var clone := CLONE_SCENE.instantiate() as VideoClone
	clone.name = "KernelClone_%d" % Time.get_ticks_usec()
	var bar: Dictionary = (boss.get_config().get("arena", {}) as Dictionary).get("bar", {})
	var x0: float = float(bar.get("from_col", 5)) * _tile
	var x1: float = float(int(bar.get("to_col", 14)) + 1) * _tile
	var parent := boss.get_parent() as Node2D
	var lo: Vector2 = parent.to_global(Vector2(x0, 0.0)) if parent != null else Vector2(x0, 0.0)
	var hi: Vector2 = parent.to_global(Vector2(x1, 0.0)) if parent != null else Vector2(x1, 0.0)
	clone.start_direction = 1.0 if at.x < (lo.x + hi.x) * 0.5 else -1.0
	boss.get_attacks_root().add_child(clone)
	clone.set_physics_process(false)
	clone.global_position = at
	var half: float = clone.body_size.x * 0.5
	clone.patrol_min_x = lo.x + half
	clone.patrol_max_x = hi.x - half
	clone.target = boss.find_isak()
	clone.chase_speed_px_s = float(sm.get("chase_speed_px_s", 130.0))
	# Persigue con los pies de Isak en la barra (una franja de su ancho hasta un tile por encima).
	clone.chase_rect = Rect2(lo.x, at.y - _tile * 1.5, hi.x - lo.x, _tile * 1.5 + 2.0)
	HelpCatalog.tag(clone, &"video_clone")
	clone.hit_player.connect(func(_amount: float) -> void:
		_clone_hits += 1
		_repeat_hint(HINT_SUMMON))
	_clones.append({"node": clone, "t": 0.0})
	_puffs.append({"at": at + Vector2(0.0, -24.0), "t": 0.0})
	summon_spawned.emit(clone)


## Quita de la lista los clones ya liberados.
func _watch_clones() -> void:
	_clones = _clones.filter(func(c: Dictionary) -> bool:
		var node: Variant = c.get("node")
		return node != null and is_instance_valid(node) and not (node as Node).is_queued_for_deletion())


## Golpe al suelo en la barra (EventBus): borra todos los clones invocados.
func _on_ground_pound_landed(rect: Rect2, _source: Node2D) -> void:
	if not boss.is_fighting():
		return
	var bar_y: float = boss.get_bar_surface_y()
	if rect.end.y < bar_y - _tile or rect.position.y > bar_y + _tile * 0.5:
		return
	var n: int = 0
	for c: VideoClone in get_clones():
		c.pop()
		n += 1
	if n > 0:
		_summon_cleared += n
		_hint_learned[HINT_SUMMON] = true
		summons_cleared.emit(n)


## Los clones se van solos a los life_s (tiempo del mundo sin pausa).
func age_clones(dt: float) -> void:
	var life: float = float(_summon_cfg().get("life_s", 12.0))
	for c: Dictionary in _clones:
		c["t"] = float(c["t"]) + dt
		var node: Variant = c.get("node")
		if life > 0.0 and float(c["t"]) >= life and node != null and is_instance_valid(node) \
				and not (node as VideoClone).is_popped():
			_puffs.append({"at": (node as VideoClone).get_body_rect().get_center(), "t": 0.0})
			(node as Node).queue_free()


# --- Interno: arena corrupta (fase 4) ---

func _warn_s() -> float:
	return float(p4("warn_s", 3.0))


func _begin_turn() -> void:
	_p4 = P4_TURN
	_turn_t = 0.0
	_turn_aims = 0
	_turn_hit = false
	_last_tick = 0
	_zones.clear()
	_clear_marks()
	var turns: Array = p4("turns", [])
	var zones: Dictionary = p4("zones", {})
	if turns.is_empty():
		return
	var parent := boss.get_parent() as Node2D
	for zid: Variant in turns[_turn % turns.size()]:
		var spec: Array = zones.get(String(zid), [])
		if spec.size() < 3:
			continue
		var a := Vector2(float(spec[0]) * _tile, float(spec[2]) * _tile)
		var b := Vector2((float(spec[1]) + 1.0) * _tile, float(spec[2]) * _tile)
		if parent != null:
			a = parent.to_global(a)
			b = parent.to_global(b)
		var z: Dictionary = {"id": StringName(String(zid)), "rect": Rect2(a.x, a.y, b.x - a.x, _tile), "surface_y": a.y,
			"state": ZONE_WARN, "left": _warn_s()}
		_zones.append(z)
		var mark := BrokenMark.attach(self, BrokenMark.KIND_DAMAGED, Vector2((a.x + b.x) * 0.5, a.y - 40.0))
		_marks[z["id"]] = mark
		var label := Label.new()
		label.name = "Countdown_%s" % String(zid)
		if _font != null:
			label.add_theme_font_override(&"font", _font)
		label.add_theme_font_size_override(&"font_size", 12)
		label.add_theme_color_override(&"font_color", Color("#f2f4f8"))
		label.add_theme_color_override(&"font_outline_color", Color("#a3221c"))
		label.add_theme_constant_override(&"outline_size", 4)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(24.0, 16.0)
		label.scale = Vector2(3.0, 3.0)
		label.position = Vector2((a.x + b.x) * 0.5 - 36.0, a.y - 118.0)
		label.z_index = 6
		add_child(label)
		_marks[StringName("label_" + String(zid))] = label
		zone_warned.emit(z["id"])
	turn_started.emit(_turn)
	boss.attack_started.emit(&"corrupt_warn")


## Verdadero cuando el turno acaba y toca la ventana.
func _advance_turn(dt: float) -> bool:
	_turn_t += dt
	var warn: float = _warn_s()
	var active: float = float(p4("active_s", 2.4))
	var gap: float = float(p4("gap_s", 0.6))
	for z: Dictionary in _zones:
		if _turn_t < warn:
			z["state"] = ZONE_WARN
			z["left"] = warn - _turn_t
			var lab: Variant = _marks.get(StringName("label_" + String(z["id"])))
			if lab != null and is_instance_valid(lab):
				(lab as Label).text = str(zone_countdown(z))
		elif _turn_t < warn + active:
			if z["state"] != ZONE_ACTIVE:
				z["state"] = ZONE_ACTIVE
				zone_activated.emit(z["id"])
				if _marks.has(z["id"]) and is_instance_valid(_marks[z["id"]]):
					(_marks[z["id"]] as BrokenMark).flash()
				var lab2: Variant = _marks.get(StringName("label_" + String(z["id"])))
				if lab2 != null and is_instance_valid(lab2):
					(lab2 as Label).text = ""
			z["left"] = warn + active - _turn_t
	if _turn_t < warn and not _zones.is_empty():
		var n: int = ceili((warn - _turn_t) / maxf(warn / 3.0, 0.01))
		if n != _last_tick:
			_last_tick = n
			countdown_tick.emit(n)
	if _turn_t >= warn and _turn_t - dt < warn:
		boss.attack_started.emit(&"corrupt")
	var aim_at: float = float(p4("aim_at_s", 1.6))
	var stagger: float = float(p4("aim_stagger_s", 0.6))
	while _turn_aims < int(p4("aims_per_turn", 2)) and _turn_t >= aim_at + stagger * float(_turn_aims):
		start_aim(_turn_aims)
		_turn_aims += 1
	if _turn_t >= warn and _turn_t < warn + active:
		_check_corrupt_damage()
	if _turn_t >= warn + active and not _zones.is_empty():
		_zones.clear()
		_clear_marks()
		if not _turn_hit:
			_hint_learned[HINT_CORRUPT] = true
	if _turn_t >= warn + active + gap and not is_aiming():
		_turn += 1
		_turns_done += 1
		if _turns_done >= int(p4("turns_per_window", 2)):
			_p4 = P4_WINDOW
			return true
		_begin_turn()
	return false


func _check_corrupt_damage() -> void:
	var isak: Isak = boss.find_isak()
	if isak == null or isak.is_dead() or not isak.is_on_floor():
		return
	var half: float = isak.get_hitbox_size().x * 0.5 - 6.0
	var z: Dictionary = zone_at(isak.global_position, true, half)
	if z.is_empty():
		return
	var r: Rect2 = z["rect"]
	var push: float = signf(isak.global_position.x - r.get_center().x)
	if isak.take_hit(push if push != 0.0 else 1.0):
		GameState.apply_enemy_damage(float(p4("contact_damage", 10.0)))
		_corrupt_hits += 1
		_turn_hit = true
		_repeat_hint(HINT_CORRUPT)


func _clear_marks() -> void:
	for m: Variant in _marks.values():
		if is_instance_valid(m):
			(m as Node).queue_free()
	_marks.clear()


# --- Pistas (voz de Isak) ---

func _say_hint_once(kind: StringName) -> void:
	if _hint_said.has(kind):
		return
	_hint_said[kind] = true
	_say_hint(kind)


func _repeat_hint(kind: StringName) -> void:
	if _hint_learned.get(kind, false):
		return
	var every: float = float((cfg.get("texts", {}) as Dictionary).get("hint_repeat_s", 8.0))
	if _clock - float(_hint_last.get(kind, -INF)) < every:
		return
	_say_hint(kind)


func _say_hint(kind: StringName) -> void:
	var line: String = hint_text(kind)
	if line.is_empty():
		return
	_hint_last[kind] = _clock
	hint_said.emit(kind)
	var box: Node = boss._text_box()
	if box != null:
		box.call(&"show_line", line, -1.0, false, &"isak", false)
	else:
		EventBus.eco_line_requested.emit(line, -1.0, false)


# --- Rotulo «MODO KERNEL» ---

func _build_banner() -> void:
	_banner = CanvasLayer.new()
	_banner.name = "KernelBanner"
	_banner.layer = 9
	_banner.visible = false
	add_child(_banner)
	_banner_glitch = _GlitchRect.new()
	(_banner_glitch as _GlitchRect).owner_kernel = self
	_banner_glitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_glitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(_banner_glitch)
	_banner_label = Label.new()
	_banner_label.text = text("kernel_banner", "MODO KERNEL")
	if _font != null:
		_banner_label.add_theme_font_override(&"font", _font)
	_banner_label.add_theme_font_size_override(&"font_size", 12)
	_banner_label.add_theme_color_override(&"font_color", Color("#f2f4f8"))
	_banner_label.add_theme_color_override(&"font_outline_color", Color("#a3221c"))
	_banner_label.add_theme_constant_override(&"outline_size", 3)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.size = Vector2(320.0, 24.0)
	_banner_label.scale = Vector2(4.0, 4.0)
	_banner_label.position = Vector2(0.0, 150.0)
	_banner.add_child(_banner_label)


func _update_banner() -> void:
	var dur: float = maxf(_intro_len, 0.5)
	if _banner_t >= dur:
		_banner_t = -1.0
		_banner.visible = false
		return
	var reduced: bool = GameState.reduce_low_sync_effects
	var blink: bool = int(floor(_banner_t * 6.0)) % 2 == 0
	_banner_label.modulate.a = 1.0 if (reduced or blink or _banner_t > dur * 0.6) else 0.55
	var jitter: float = 0.0 if reduced else (6.0 if int(floor(_banner_t * 20.0)) % 3 == 0 else 0.0)
	_banner_label.position = Vector2(jitter, 150.0)
	_banner_glitch.queue_redraw()


class _GlitchRect extends Control:
	var owner_kernel: AutoplayKernel

	func _draw() -> void:
		if owner_kernel == null:
			return
		var t: float = owner_kernel.get_banner_time()
		if t < 0.0:
			return
		var reduced: bool = GameState.reduce_low_sync_effects
		var vp: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(0.0, 140.0, vp.x, 116.0), Color(0.04, 0.05, 0.1, 0.7))
		draw_rect(Rect2(0.0, 140.0, vp.x, 3.0), Color("#ff4a2a"))
		draw_rect(Rect2(0.0, 253.0, vp.x, 3.0), Color("#ff4a2a"))
		if reduced or t > 0.9:
			return
		# Glitch: franjas desplazadas (ambar del Debug del Mundo 2 y alerta) el primer segundo.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7252 + int(floor(t * 15.0))
		for i: int in 9:
			var y: float = rng.randf_range(0.0, vp.y)
			var h: float = rng.randf_range(2.0, 10.0)
			var c: Color = Color("#ffa858") if i % 2 == 0 else Color("#ff4a2a")
			c.a = 0.35
			draw_rect(Rect2(rng.randf_range(-80.0, 80.0), y, vp.x, h), c)


# --- Dibujo: zonas, flechas de las invocaciones y «pop» ---

func _process(_delta: float) -> void:
	if not _zones.is_empty() or not _puffs.is_empty() or not _arrows.is_empty():
		queue_redraw()


func _draw() -> void:
	var warn_c := Color("#ff4a2a")
	var light := Color("#f2f4f8")
	var blink_s: float = float(p4("blink_frames", 9)) / 12.0
	var t_real: float = Time.get_ticks_msec() / 1000.0
	for z: Dictionary in _zones:
		var r: Rect2 = z["rect"]
		if z["state"] == ZONE_WARN:
			var fast: bool = float(z["left"]) <= blink_s
			var on: bool = int(floor(t_real * (12.0 if fast else 4.0))) % 2 == 0
			draw_rect(r, Color(warn_c, 0.38 if on else 0.18))
			_dashed_outline(r, Color(warn_c, 0.95 if on else 0.6))
			draw_rect(Rect2(r.position.x, r.position.y - 6.0, r.size.x, 6.0), Color(warn_c, 0.9 if on else 0.45))
		else:
			draw_rect(r, Color(warn_c, 0.62))
			var k: int = int(floor(t_real * 10.0))
			var x: float = r.position.x + float((k * 37) % 23) * 3.0
			while x < r.end.x:
				draw_rect(Rect2(x, r.position.y + float((k + int(x)) % 5) * 6.0, 10.0, 4.0), Color(light, 0.7))
				x += 40.0
			draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), light)
	# Flecha de aviso de cada invocacion: apunta a sus pies, parpadea.
	var on_a: bool = int(floor(t_real * 8.0)) % 2 == 0
	for at: Vector2 in _arrows:
		var tip: Vector2 = at + Vector2(0.0, -48.0)
		var c := Color(warn_c, 1.0 if on_a else 0.55)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-16.0, -18.0), tip + Vector2(16.0, -18.0)]), c)
		draw_rect(Rect2(tip + Vector2(-5.0, -40.0), Vector2(10.0, 22.0)), c)
		draw_circle(at + Vector2(-20.0, -70.0), 5.0, Color(warn_c, 0.9))
	for p: Dictionary in _puffs:
		var f: float = clampf(float(p["t"]) / 0.35, 0.0, 1.0)
		draw_arc(p["at"], 18.0 + 30.0 * f, 0.0, TAU, 20, Color(light, 1.0 - f), 3.0)


func _dashed_outline(r: Rect2, c: Color) -> void:
	var x: float = r.position.x
	while x < r.end.x:
		draw_rect(Rect2(x, r.position.y, 10.0, 3.0), c)
		draw_rect(Rect2(x, r.end.y - 3.0, 10.0, 3.0), c)
		x += 18.0
	draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), c)
	draw_rect(Rect2(r.end.x - 3.0, r.position.y, 3.0, r.size.y), c)
