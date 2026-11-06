## Variantes de Kernel de Alerta Mayor (Kernel M1, 2026-11-06; prueba del usuario del 1-bossk: «está muy
## fácil»). Solo existe con kernel_variants en el objeto alert_major del nivel (1-bossk); el jefe de Caché
## (1-boss, tambien con --lap 2) no la crea. Datos: kernel_variants de data/bosses/alert_major.json.
##
## Lo que anade al nucleo de siempre (el Debug revela, el pulso marca, el laser dana):
## - MIRA DE AVISO: el jefe apunta como el Aviso (WarningSign en modo mira de jefe: manual y sin cuerpo,
##   con el ojo en el centro del cuerpo): la linea sigue a Isak track_s, se bloquea lock_s (gruesa, parpadea,
##   sonido del Aviso) y dispara un rayo fino. Fase 1: una cada aim_every_s mientras flota (nunca escupiendo,
##   barriendo ni con la ventana; los barridos esperan). Fase 4: dos escalonadas en cada turno.
## - INVOCACIONES (fase 2): Avisos de verdad (WarningSign de los niveles, vida summon.health) en summon.spots,
##   con la flecha de aviso del jefe warn_frames antes; como mucho max_alive vivos; se van solos a los life_s
##   y todos cuando el jefe baja a su plataforma (la ventana queda limpia).
## - MODO KERNEL (fase 4): rotulo «MODO KERNEL», glitch de pantalla, sonido y linea al empezar (intro_s sin
##   ataques); despues la ARENA CORRUPTA por turnos: cada turno marca sus zonas (tinte rojizo, senal de
##   danado de BrokenMark y cuenta atras 3-2-1; parpadeo rapido los ultimos blink_frames), luego danan active_s
##   al pisarlas, con dos miras escalonadas; cada turns_per_window turnos el jefe baja a window_spot y abre la
##   ventana (sin corrupcion ni miras mientras dura).
## - Pistas: la voz de Isak (interlocutor isak) explica cada cosa nueva la primera vez y se repite cada
##   hint_repeat_s cuando esa cosa le da, hasta el primer acierto (esquivar una mira, aturdir o derrotar un
##   Aviso invocado, un turno sin pisar lo corrupto).
## Todo el dano pasa por GameState.apply_enemy_damage (x1,5 en Kernel). Tiempo del mundo (advance del jefe).
## Arte por codigo (la senal de danado de f00b4cfb, el Aviso existente y su mira).
class_name AlertMajorKernel
extends Node2D

signal kernel_mode_started
signal summon_spawned(sign: WarningSign)
signal zone_warned(zone: StringName)
signal zone_activated(zone: StringName)
signal turn_started(index: int)
signal hint_said(kind: StringName)
## Cuenta atras de la arena corrupta: 3, 2, 1 (un numero por cada tercio del aviso; sonido de tic).
signal countdown_tick(value: int)

const WARNING_SCENE: PackedScene = preload("res://scenes/enemies/warning_sign.tscn")
const ZONE_WARN: StringName = &"warn"
const ZONE_ACTIVE: StringName = &"active"
const P4_INTRO: StringName = &"intro"
const P4_TURN: StringName = &"turn"
const P4_WINDOW: StringName = &"window"
const HINT_AIM: StringName = &"aim"
const HINT_SUMMON: StringName = &"summon"
const HINT_CORRUPT: StringName = &"corrupt"

var boss: AlertMajor
var cfg: Dictionary = {}
var _tile: float = 64.0
var _aims: Array[WarningSign] = []
var _aim_t: float = 0.0
var _aim_hits_seen: Dictionary = {}
var _aim_shots_seen: Dictionary = {}
# Fase 2.
var _summon_t: float = 0.0
var _summons: Array[Dictionary] = []
var _summon_pending: Array[Dictionary] = []
var _summon_spot_i: int = 0
var _summon_hits_seen: Dictionary = {}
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
# Pistas.
var _hint_learned: Dictionary = {}
var _hint_said: Dictionary = {}
var _hint_last: Dictionary = {}
var _clock: float = 0.0
var _font: Font
var _corrupt_hits: int = 0
var _aim_fired: int = 0
var _aim_hits: int = 0


func setup(owner_boss: AlertMajor, data: Dictionary) -> void:
	boss = owner_boss
	cfg = data
	_tile = float(World1ObjectsConfig.tile_size())
	name = "Kernel"
	top_level = true
	z_index = 2
	_font = load("res://assets/sprites/ui/text_font.fnt") as Font
	for i: int in 2:
		var sign := WARNING_SCENE.instantiate() as WarningSign
		sign.name = "Aim%d" % i
		sign.manual = true
		sign.bodyless = true
		sign.overrides = (cfg.get("aim", {}) as Dictionary).duplicate()
		# Las plataformas de la arena no tapan la mira del jefe (el suelo, si).
		var floor_row: float = float(((boss.get_config().get("arena", {}) as Dictionary).get("lanes", {}) as Dictionary) \
			.get("floor", {}).get("surface_row", 10))
		sign.pierce_above_y = floor_row * _tile - 2.0
		add_child(sign)
		_aims.append(sign)
	_build_banner()


# --- Consultas (bot y pruebas) ---

func get_aims() -> Array[WarningSign]:
	return _aims


func is_aiming() -> bool:
	for a: WarningSign in _aims:
		if a.is_aiming() or not a.get_beam().is_empty():
			return true
	return false


## Avisos invocados vivos (sin derrotar ni ido).
func get_summons() -> Array[WarningSign]:
	var out: Array[WarningSign] = []
	for s: Dictionary in _summons:
		var node: Variant = s.get("node")
		if node != null and is_instance_valid(node) and not (node as WarningSign).is_defeated():
			out.append(node as WarningSign)
	return out


## Invocaciones avisadas que aun no han salido: [{at (pies, global), t}].
func get_pending_summons() -> Array[Dictionary]:
	return _summon_pending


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


## Zona corrupta que dana ahora en la superficie de `feet` (x de los pies), o {}.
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


func get_corrupt_hits() -> int:
	return _corrupt_hits


func get_aim_fired() -> int:
	return _aim_fired


func get_aim_hits() -> int:
	return _aim_hits


func hint_text(kind: StringName) -> String:
	return String((cfg.get("texts", {}) as Dictionary).get("hint_" + String(kind), ""))


func p4(key: String, fallback: Variant) -> Variant:
	return (cfg.get("phase4", {}) as Dictionary).get(key, fallback)


# --- Ciclo ---

## Todo fuera (cambio de fase, reaparicion, golpe final).
func reset() -> void:
	for a: WarningSign in _aims:
		a.cancel_aim()
	for s: Dictionary in _summons:
		var node: Variant = s.get("node")
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_summons.clear()
	_summon_pending.clear()
	_zones.clear()
	_clear_marks()
	_p4 = &""
	_banner_t = -1.0
	if _banner != null:
		_banner.visible = false
	queue_redraw()


func phase_started(phase_index: int, restarted: bool) -> void:
	reset()
	_aim_t = 0.0
	match phase_index:
		1:
			_aim_t = float(_section(1).get("aim_every_s", 5.0)) - float(_section(1).get("aim_first_s", 3.0))
		2:
			var sm: Dictionary = _summon_cfg()
			_summon_t = float(sm.get("every_s", 7.0)) - float(sm.get("first_s", 2.5))
		4:
			_p4 = P4_INTRO
			_p4_t = 0.0
			_turn = 0
			_turns_done = 0
			_intro_len = float(p4("restart_intro_s" if restarted else "intro_s", 2.5))
			_banner_t = 0.0
			_banner.visible = true
			kernel_mode_started.emit()
			boss.attack_started.emit(&"kernel_mode")


## Cada paso de la pelea (todas las fases): miras, invocaciones, zonas, pistas y efectos.
func advance(dt: float) -> void:
	_clock += dt
	var eye: Vector2 = boss.get_body_center() + Vector2(0.0, 40.0)
	for a: WarningSign in _aims:
		if not a.is_locked():
			a.place_eye(eye)
		_watch_aim(a)
	_advance_summons(dt)
	if _banner_t >= 0.0:
		_banner_t += dt
		_update_banner()
	for p: Dictionary in _puffs:
		p["t"] = float(p["t"]) + dt
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.35)
	queue_redraw()


## Fase 1: una mira cada aim_every_s mientras flota. `can_start`: el jefe no escupe, no barre ni va a bajar.
## Verdadero mientras una mira esta en curso (el jefe no empieza barridos ni baja).
func phase1_step(dt: float, can_start: bool) -> bool:
	if is_aiming():
		return true
	_aim_t += dt
	if can_start and _aim_t >= float(_section(1).get("aim_every_s", 5.0)):
		if _start_aim(0):
			_aim_t = 0.0
			return true
	return false


## Fase 2: invocaciones mientras flota.
func phase2_step(dt: float) -> void:
	var sm: Dictionary = _summon_cfg()
	_summon_t += dt
	if _summon_t < float(sm.get("every_s", 7.0)):
		return
	if get_summons().size() + _summon_pending.size() >= int(sm.get("max_alive", 2)):
		return
	var spots: Array = sm.get("spots", [])
	if spots.is_empty():
		return
	var at: Vector2 = Vector2.ZERO
	var found: bool = false
	for k: int in spots.size():
		var s: Array = spots[(_summon_spot_i + k) % spots.size()]
		var p := Vector2(float(s[0]) * _tile, float(s[1]) * _tile)
		if not _spot_taken(p):
			at = p
			_summon_spot_i = (_summon_spot_i + k + 1) % spots.size()
			found = true
			break
	if not found:
		return
	_summon_t = 0.0
	_summon_pending.append({"at": at, "t": 0.0})
	boss.add_kernel_warning({"kind": "arrow_down", "id": "summon_%d_%d" % [int(at.x), int(at.y)], "at": at + Vector2(0.0, -40.0)})
	boss.attack_started.emit(&"summon")
	_say_hint_once(HINT_SUMMON)


## El jefe baja a su plataforma (fase 2): los Avisos invocados se van (la ventana queda limpia).
func on_perch() -> void:
	for s: Dictionary in _summons:
		_dismiss(s)
	for p: Dictionary in _summon_pending:
		boss.remove_kernel_warning("summon_%d_%d" % [int((p["at"] as Vector2).x), int((p["at"] as Vector2).y)])
	_summon_pending.clear()


## Fase 4: intro, turnos de la arena corrupta y la bajada a la ventana.
func phase4_step(dt: float) -> void:
	match _p4:
		P4_INTRO:
			_p4_t += dt
			if _p4_t >= 1.4 and not _hint_said.has(HINT_CORRUPT):
				_say_hint_once(HINT_CORRUPT)
			if _p4_t >= _intro_len:
				_begin_turn()
		P4_TURN:
			_advance_turn(dt)
		P4_WINDOW:
			pass


## Fase 4: el jefe ha vuelto a flotar tras la ventana: siguen los turnos.
func phase4_resume() -> void:
	if _p4 == P4_WINDOW:
		_turns_done = 0
		_begin_turn()


# --- Interno: miras ---

func _start_aim(i: int) -> bool:
	if i < 0 or i >= _aims.size():
		return false
	var a: WarningSign = _aims[i]
	a.place_eye(boss.get_body_center() + Vector2(0.0, 40.0))
	if a.begin_aim():
		_say_hint_once(HINT_AIM)
		return true
	return false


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
	return (_section(2).get("summon", {}) as Dictionary)


func _section(phase_index: int) -> Dictionary:
	return cfg.get("phase%d" % phase_index, {})


func _spot_taken(p: Vector2) -> bool:
	for s: WarningSign in get_summons():
		if (s.get_meta(&"summon_spot", Vector2.INF) as Vector2).distance_to(p) < 8.0:
			return true
	for q: Dictionary in _summon_pending:
		if (q["at"] as Vector2).distance_to(p) < 8.0:
			return true
	return false


func _advance_summons(dt: float) -> void:
	var sm: Dictionary = _summon_cfg()
	var warn: float = boss.frames_s(sm.get("warn_frames", 9))
	for q: Dictionary in _summon_pending.duplicate():
		q["t"] = float(q["t"]) + dt
		if float(q["t"]) >= warn:
			_summon_pending.erase(q)
			boss.remove_kernel_warning("summon_%d_%d" % [int((q["at"] as Vector2).x), int((q["at"] as Vector2).y)])
			_spawn_summon(q["at"], sm)
	var life: float = float(sm.get("life_s", 10.0))
	for s: Dictionary in _summons:
		s["t"] = float(s["t"]) + dt
		var node: Variant = s.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var sign := node as WarningSign
		var hits: int = sign.get_hit_count()
		if hits != int(s.get("hits", 0)):
			s["hits"] = hits
			_repeat_hint(HINT_SUMMON)
		if sign.is_stunned() or sign.is_defeated():
			_hint_learned[HINT_SUMMON] = true
		if float(s["t"]) >= life and not sign.is_aiming() and not sign.is_defeated():
			_dismiss(s)
	_summons = _summons.filter(func(s: Dictionary) -> bool:
		var node: Variant = s.get("node")
		return node != null and is_instance_valid(node) and not (node as Node).is_queued_for_deletion())


func _spawn_summon(at: Vector2, sm: Dictionary) -> void:
	var sign := WARNING_SCENE.instantiate() as WarningSign
	sign.name = "Summon_%d" % Time.get_ticks_usec()
	sign.overrides = {"health": float(sm.get("health", 2)), "patrol_range_px": float(sm.get("patrol_range_px", 64.0))}
	sign.start_delay_s = float(sm.get("start_delay_s", 1.0))
	sign.position = at
	sign.set_meta(&"summon_spot", at)
	HelpCatalog.tag(sign, &"warning_sign")
	boss.get_attacks_root().add_child(sign)
	_summons.append({"node": sign, "t": 0.0, "hits": 0})
	_puffs.append({"at": at + Vector2(0.0, -32.0), "t": 0.0})
	summon_spawned.emit(sign)


func _dismiss(s: Dictionary) -> void:
	var node: Variant = s.get("node")
	if node == null or not is_instance_valid(node):
		return
	var sign := node as WarningSign
	if not sign.is_defeated():
		_puffs.append({"at": sign.get_center(), "t": 0.0})
	sign.queue_free()


# --- Interno: arena corrupta (fase 4) ---

func _warn_s() -> float:
	return float(p4("warn_s", 2.4))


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
	for zid: Variant in turns[_turn % turns.size()]:
		var spec: Array = zones.get(String(zid), [])
		if spec.size() < 3:
			continue
		var x0: float = float(spec[0]) * _tile
		var x1: float = (float(spec[1]) + 1.0) * _tile
		var y: float = float(spec[2]) * _tile
		var z: Dictionary = {"id": StringName(String(zid)), "rect": Rect2(x0, y, x1 - x0, _tile), "surface_y": y,
			"state": ZONE_WARN, "left": _warn_s()}
		_zones.append(z)
		var mark := BrokenMark.attach(self, BrokenMark.KIND_DAMAGED, Vector2((x0 + x1) * 0.5, y - 40.0))
		_marks[z["id"]] = mark
		# Cuenta atras: numero grande encima de la senal (fuente de textos a escala 3).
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
		label.position = Vector2((x0 + x1) * 0.5 - 36.0, y - 118.0)
		label.z_index = 6
		add_child(label)
		_marks[StringName("label_" + String(zid))] = label
		zone_warned.emit(z["id"])
	turn_started.emit(_turn)
	boss.attack_started.emit(&"corrupt_warn")


func _advance_turn(dt: float) -> void:
	_turn_t += dt
	var warn: float = _warn_s()
	var active: float = float(p4("active_s", 2.4))
	var gap: float = float(p4("gap_s", 0.8))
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
	# Miras escalonadas del turno.
	var aim_at: float = float(p4("aim_at_s", 1.4))
	var stagger: float = float(p4("aim_stagger_s", 0.5))
	while _turn_aims < int(p4("aims_per_turn", 2)) and _turn_t >= aim_at + stagger * float(_turn_aims):
		_start_aim(_turn_aims)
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
			boss.kernel_descend_to_window(StringName(String(p4("window_spot", "floor_center"))))
		else:
			_begin_turn()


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
	var text: String = hint_text(kind)
	if text.is_empty():
		return
	_hint_last[kind] = _clock
	hint_said.emit(kind)
	var box: Node = boss._text_box()
	if box != null:
		box.call(&"show_line", text, -1.0, false, &"isak", false)
	else:
		EventBus.eco_line_requested.emit(text, -1.0, false)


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
	_banner_label.text = String((cfg.get("texts", {}) as Dictionary).get("kernel_banner", "MODO KERNEL"))
	if _font != null:
		_banner_label.add_theme_font_override(&"font", _font)
	_banner_label.add_theme_font_size_override(&"font_size", 12)
	_banner_label.add_theme_color_override(&"font_color", Color("#f2f4f8"))
	_banner_label.add_theme_color_override(&"font_outline_color", Color("#a3221c"))
	_banner_label.add_theme_constant_override(&"outline_size", 3)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.size = Vector2(320.0, 24.0)
	_banner_label.scale = Vector2(4.0, 4.0)
	_banner_label.position = Vector2(640.0 - 640.0, 150.0)
	_banner.add_child(_banner_label)


func get_banner_time() -> float:
	return _banner_t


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
	var owner_kernel: AlertMajorKernel

	func _draw() -> void:
		if owner_kernel == null:
			return
		var t: float = owner_kernel.get_banner_time()
		if t < 0.0:
			return
		var reduced: bool = GameState.reduce_low_sync_effects
		var vp: Vector2 = get_viewport_rect().size
		# Franja oscura detras del rotulo.
		draw_rect(Rect2(0.0, 140.0, vp.x, 116.0), Color(0.04, 0.05, 0.1, 0.7))
		draw_rect(Rect2(0.0, 140.0, vp.x, 3.0), Color("#ff4a2a"))
		draw_rect(Rect2(0.0, 253.0, vp.x, 3.0), Color("#ff4a2a"))
		if reduced or t > 0.9:
			return
		# Glitch: franjas desplazadas (cian del Debug y alerta) el primer segundo.
		var seed_i: int = int(floor(t * 15.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7151 + seed_i
		for i: int in 9:
			var y: float = rng.randf_range(0.0, vp.y)
			var h: float = rng.randf_range(2.0, 10.0)
			var c: Color = Color("#3dfff5") if i % 2 == 0 else Color("#ff4a2a")
			c.a = 0.35
			draw_rect(Rect2(rng.randf_range(-80.0, 80.0), y, vp.x, h), c)


# --- Dibujo de las zonas y de los «pop» ---

func _process(_delta: float) -> void:
	if not _zones.is_empty() or not _puffs.is_empty():
		queue_redraw()


func _draw() -> void:
	var warn_c := Color("#ff4a2a")
	var light := Color("#f2f4f8")
	var fps: float = 12.0
	var blink_s: float = float(p4("blink_frames", 9)) / fps
	var t_real: float = Time.get_ticks_msec() / 1000.0
	for z: Dictionary in _zones:
		var r: Rect2 = z["rect"]
		if z["state"] == ZONE_WARN:
			var fast: bool = float(z["left"]) <= blink_s
			var on: bool = int(floor(t_real * (12.0 if fast else 4.0))) % 2 == 0
			draw_rect(r, Color(warn_c, 0.38 if on else 0.18))
			_dashed_outline(r, Color(warn_c, 0.95 if on else 0.6))
			# Franja sobre la superficie (lo que se pisa), que se lee aunque la fila de tiles quede abajo.
			draw_rect(Rect2(r.position.x, r.position.y - 6.0, r.size.x, 6.0), Color(warn_c, 0.9 if on else 0.45))
		else:
			draw_rect(r, Color(warn_c, 0.62))
			# Glitch de Kernel: rayas que saltan por la zona danada.
			var k: int = int(floor(t_real * 10.0))
			var x: float = r.position.x + float((k * 37) % 23) * 3.0
			while x < r.end.x:
				draw_rect(Rect2(x, r.position.y + float((k + int(x)) % 5) * 6.0, 10.0, 4.0), Color(light, 0.7))
				x += 40.0
			draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), light)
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
