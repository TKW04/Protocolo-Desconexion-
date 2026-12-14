## Variantes de Kernel de Autoplay «El feed manda» (Kernel M2 jefe; rehechas el 2026-11-12: el Modo Kernel
## anterior copiaba al jefe del M1 —mira de Aviso, invocaciones, arena corrupta por turnos—; ahora todo es del
## feed). Solo existe con kernel_variants en el objeto autoplay del nivel (2-bossk); el jefe de Caché (2-boss,
## tambien con --lap 2) no la crea. Datos: kernel_variants de data/bosses/autoplay.json.
##
## Lo que anade al nucleo de siempre (Debug -> golpe al suelo sobre el cabezal -> pausa -> laser a la pantalla):
## - SIN PAUSA: phases.<n> sustituye claves de phase<n> (huecos entre clips mas cortos, arranque mas corto) y la
##   pausa dura menos (mark_duration_s). Lo aplica Autoplay.phase_data.
## - HISTORIAS (mecanica central, stories): la barra son 5 Historias de 2 tiles. Una Historia CADUCA: su anillo se
##   vacia warn_s (parpadeo rapido los ultimos blink_frames; sigue solida) y despues DESAPARECE off_s (sus tiles del
##   TileMapLayer se borran: Isak cae al suelo) y se vuelve a publicar. Clip «expire»: count_per_phase a la vez (la de
##   Isak si esta en la barra + otras al azar). Nunca con la ventana: al abrirse se restauran todas.
## - REC (clip «rec»): la pantalla graba a Isak record_s (marco «REC ●» y estela de puntos), espera play_delay_s con
##   el «▶» en el inicio y la REPETICION (silueta roja) recorre lo grabado a play_speed veces, loops vueltas; al dar
##   se disuelve y el clip acaba. Castiga quedarse quieto: la Repeticion nace donde estaba Isak.
## - SUBIDA (clip «upload»): «Subiendo…» warn_s con columnas punteadas en todas las parejas de columnas del suelo
##   salvo dos HUECOS (uno sobre la barra y otro en el suelo fuera de la barra, en la mitad contraria); al llenarse
##   caen publicaciones que atraviesan la barra y se rompen en el suelo; dan al tocar (el dash las atraviesa).
## - MODO KERNEL (fase 4): rotulo «MODO KERNEL», glitch, sonido y linea (intro_s sin ataques) y despues HISTORIAS EN
##   DIRECTO (live): cada step_s caduca la Historia siguiente, ida y vuelta por la barra (un hueco que se desliza),
##   mientras siguen los clips de phase4.clips; cada clips_per_cycle clips la ventana «Siguiente en 3-2-1»
##   (Autoplay): las Historias se restauran y el directo se para; a 0 sin pausa, Autoplay suelta punish_clips.
## - Pistas: la voz de Isak (interlocutor isak) explica cada cosa nueva la primera vez y se repite cada
##   hint_repeat_s cuando esa cosa le da (caer por una Historia, la Repeticion, una publicacion), hasta el primer
##   acierto.
## Todo el dano pasa por GameState.apply_enemy_damage (x1,5 en Kernel). Tiempo del mundo: Autoplay la avanza
## (advance) solo sin pausa. Arte por codigo (anillos, silueta, tarjetas); sin AutoSprite.
class_name AutoplayKernel
extends Node2D

signal kernel_mode_started
## Una Historia empieza a caducar / desaparece / vuelve (indice de la Historia, 0 = la de la izquierda).
signal story_expiring(index: int)
signal story_expired(index: int)
signal story_restored(index: int)
## REC: empieza a grabar; la Repeticion empieza a moverse (vuelta 0, 1, ...); la Repeticion da a Isak.
signal rec_started
signal replay_started(loop: int)
signal replay_hit
## Subida: aviso (columnas punteadas); caen las publicaciones (cuantas); una da a Isak.
signal upload_warned
signal upload_dropped(count: int)
signal post_hit
signal hint_said(kind: StringName)
## La ventana «Siguiente en 3-2-1» llego a 0 sin pausa: Autoplay suelta otro video.
signal next_expired

const SEG_LIVE: StringName = &"live"
const SEG_WARN: StringName = &"warn"
const SEG_OFF: StringName = &"off"
const REC_IDLE: StringName = &"idle"
const REC_RECORD: StringName = &"record"
const REC_PLAY: StringName = &"play"
const HINT_STORY: StringName = &"story"
const HINT_REC: StringName = &"rec"
const HINT_UPLOAD: StringName = &"upload"
const HINT_LIVE: StringName = &"live"
const HINT_NEXT: StringName = &"next"
const COLOR_ALERT := Color("#ff4a2a")
const COLOR_LIGHT := Color("#f2f4f8")
const COLOR_STORY := Color("#ffa858")
const COLOR_CARD := Color("#e9e6ff")
const COLOR_NIGHT := Color("#0d0b24")

var boss: Autoplay
var cfg: Dictionary = {}
var _tile: float = 64.0
var _rng := RandomNumberGenerator.new()
var _font: Font
var _tiles: TileMapLayer
var _bar_y: float = 0.0
var _floor_y: float = 0.0
## Historias: [{index, cols [c0, c1], x0, x1, cx, state, left, warn_total, off_total, cells, saved}].
var _segments: Array[Dictionary] = []
var _expire_ids: Array[int] = []
var _expire_falls_this: int = 0
# REC.
var _rec_state: StringName = REC_IDLE
var _rec_t: float = 0.0
var _points: PackedVector2Array = PackedVector2Array()
var _times: PackedFloat32Array = PackedFloat32Array()
var _loop_index: int = 0
var _loop_t: float = 0.0
var _loops: int = 2
var _fade_rect: Rect2 = Rect2()
var _fade_left: float = 0.0
var _replay_hit_this: bool = false
# Subida.
var _upload_warn_left: float = -1.0
var _upload_gaps: Array[Array] = []
var _upload_cols: Array[Array] = []
var _posts: Array[Dictionary] = []
var _post_hit_this: bool = false
var _pairs: Array[Array] = []
# Fase 4.
var _p4_intro: bool = false
var _p4_t: float = 0.0
var _intro_len: float = 0.0
var _live_on: bool = false
var _live_t: float = 0.0
var _live_next: int = 0
var _live_dir: int = 1
var _live_steps_clean: int = 0
var _banner: CanvasLayer
var _banner_label: Label
var _banner_glitch: Control
var _banner_t: float = -1.0
var _puffs: Array[Dictionary] = []
# Pistas y estadisticas.
var _hint_learned: Dictionary = {}
var _hint_said: Dictionary = {}
var _hint_last: Dictionary = {}
var _clock: float = 0.0
var _story_expires: int = 0
var _story_falls: int = 0
var _rec_count: int = 0
var _replay_hits: int = 0
var _upload_count: int = 0
var _post_hits: int = 0
var _next_expired: int = 0


func setup(owner_boss: Autoplay, data: Dictionary) -> void:
	boss = owner_boss
	cfg = data
	_tile = float(World1ObjectsConfig.tile_size())
	name = "Kernel"
	top_level = true
	z_index = 41
	_font = load("res://assets/sprites/ui/text_font.fnt") as Font
	_rng.seed = int(cfg.get("seed", 2612))
	var arena: Dictionary = boss.get_config().get("arena", {})
	var lanes: Dictionary = arena.get("lanes", {})
	_floor_y = _gx(Vector2(0.0, float((lanes.get("floor", {}) as Dictionary).get("surface_row", 10)) * _tile)).y
	_bar_y = boss.get_bar_surface_y()
	_build_segments(arena)
	_build_pairs(arena)
	_build_banner()
	if is_inside_tree():
		_bind_tiles()


func _ready() -> void:
	if _tiles == null and boss != null:
		_bind_tiles()


## El TileMapLayer del nivel («Tiles»): las Historias que caducan borran sus celdas y las restauran. Autoplay
## anade el nodo antes de setup (su _ready llega sin jefe): se busca al acabar setup.
func _bind_tiles() -> void:
	_tiles = _find_tiles()
	if _tiles != null:
		for s: Dictionary in _segments:
			var saved: Array = []
			for c: Vector2i in s["cells"]:
				saved.append([_tiles.get_cell_source_id(c), _tiles.get_cell_atlas_coords(c), _tiles.get_cell_alternative_tile(c)])
			s["saved"] = saved


func _find_tiles() -> TileMapLayer:
	var node: Node = boss
	while node != null:
		var t := node.get_node_or_null(^"Tiles") as TileMapLayer
		if t != null:
			return t
		node = node.get_parent()
	return null


func _build_segments(arena: Dictionary) -> void:
	var bar: Dictionary = arena.get("bar", {})
	var from_col: int = int(bar.get("from_col", 5))
	var to_col: int = int(bar.get("to_col", 14))
	var row: int = int(bar.get("surface_row", 6))
	var width: int = maxi(int(_stories().get("segment_tiles", 2)), 1)
	var c: int = from_col
	var i: int = 0
	while c <= to_col:
		var c1: int = mini(c + width - 1, to_col)
		var cells: Array[Vector2i] = []
		for k: int in range(c, c1 + 1):
			cells.append(Vector2i(k, row))
		var x0: float = _gx(Vector2(float(c) * _tile, 0.0)).x
		var x1: float = _gx(Vector2(float(c1 + 1) * _tile, 0.0)).x
		_segments.append({"index": i, "cols": [c, c1], "x0": x0, "x1": x1, "cx": (x0 + x1) * 0.5, "state": SEG_LIVE,
			"left": 0.0, "warn_total": 1.0, "off_total": 1.0, "cells": cells, "saved": []})
		c = c1 + 1
		i += 1


func _build_pairs(arena: Dictionary) -> void:
	var fl: Dictionary = (arena.get("lanes", {}) as Dictionary).get("floor", {})
	var bar: Dictionary = arena.get("bar", {})
	var width: int = maxi(int(_upload().get("pair_tiles", 2)), 1)
	var c: int = int(fl.get("from_col", 1))
	var to_col: int = int(fl.get("to_col", 18))
	while c <= to_col:
		var c1: int = mini(c + width - 1, to_col)
		var on_bar: bool = c >= int(bar.get("from_col", 5)) and c1 <= int(bar.get("to_col", 14))
		_pairs.append([c, c1, on_bar])
		c = c1 + 1


# --- Consultas (bot y pruebas) ---

func _stories() -> Dictionary:
	return cfg.get("stories", {})


func _rec() -> Dictionary:
	return cfg.get("rec", {})


func _upload() -> Dictionary:
	return cfg.get("upload", {})


func p4(key: String, fallback: Variant) -> Variant:
	return (cfg.get("phase4", {}) as Dictionary).get(key, fallback)


func _live_cfg() -> Dictionary:
	return p4("live", {})


func hint_text(kind: StringName) -> String:
	return String((cfg.get("texts", {}) as Dictionary).get("hint_" + String(kind), ""))


func text(key: String, fallback: String = "") -> String:
	return String((cfg.get("texts", {}) as Dictionary).get(key, fallback))


## Historias de la barra: [{index, cols, x0, x1, cx, state (live / warn / off), left (s del mundo hasta el cambio),
## warn_total, off_total}].
func get_segments() -> Array[Dictionary]:
	return _segments


## Indice de la Historia bajo la x global `x` (-1 fuera de la barra).
func segment_at(x: float) -> int:
	for s: Dictionary in _segments:
		if x >= float(s["x0"]) and x < float(s["x1"]):
			return int(s["index"])
	return -1


func segment_state(i: int) -> StringName:
	if i < 0 or i >= _segments.size():
		return SEG_LIVE
	return StringName(String(_segments[i]["state"]))


## Segundos del mundo hasta que la Historia `i` deja de ser solida (INF si esta viva; 0 si ya no lo es).
func segment_solid_left(i: int) -> float:
	if i < 0 or i >= _segments.size():
		return INF
	var s: Dictionary = _segments[i]
	match s["state"]:
		SEG_WARN:
			return float(s["left"])
		SEG_OFF:
			return 0.0
	return INF


## La Historia `i` sostiene ahora (viva o avisando).
func is_segment_solid(i: int) -> bool:
	return segment_state(i) != SEG_OFF


## Los tiles de la Historia `i` estan en el TileMapLayer del nivel (pruebas; sin TileMapLayer, lo que diga el estado).
func segment_tiles_present(i: int) -> bool:
	if i < 0 or i >= _segments.size():
		return false
	if _tiles == null or not is_instance_valid(_tiles):
		return is_segment_solid(i)
	for c: Vector2i in _segments[i]["cells"]:
		if _tiles.get_cell_source_id(c) == -1:
			return false
	return true


## Fraccion del anillo que queda (1 viva, 0 caducada).
func segment_ring(i: int) -> float:
	if i < 0 or i >= _segments.size():
		return 1.0
	var s: Dictionary = _segments[i]
	if s["state"] == SEG_WARN:
		return clampf(float(s["left"]) / maxf(float(s["warn_total"]), 0.01), 0.0, 1.0)
	return 0.0 if s["state"] == SEG_OFF else 1.0


func get_expiring_count() -> int:
	var n: int = 0
	for s: Dictionary in _segments:
		if s["state"] != SEG_LIVE:
			n += 1
	return n


## Clip «expire» en marcha (alguna de sus Historias aun avisa).
func is_expire_busy() -> bool:
	for i: int in _expire_ids:
		if _segments[i]["state"] == SEG_WARN:
			return true
	return false


## REC: grabando / reproduciendo / clip en marcha.
func get_rec_state() -> StringName:
	return _rec_state


func is_recording() -> bool:
	return _rec_state == REC_RECORD


func is_replaying() -> bool:
	return _rec_state == REC_PLAY


func is_rec_busy() -> bool:
	return _rec_state != REC_IDLE


func get_record_points() -> PackedVector2Array:
	return _points


## La Repeticion se esta moviendo (no en la espera inicial ni entre vueltas).
func is_ghost_active() -> bool:
	return _rec_state == REC_PLAY and _loop_t >= _loop_wait() and _points.size() >= 1


## Caja global de la Repeticion (Rect2() si no se mueve).
func get_ghost_rect() -> Rect2:
	if not is_ghost_active():
		return Rect2()
	var size: Vector2 = _ghost_size()
	return Rect2(_ghost_center() - size * 0.5, size)


## Velocidad de la Repeticion (px/s del mundo).
func get_ghost_velocity() -> Vector2:
	if not is_ghost_active():
		return Vector2.ZERO
	var t: float = _rec_time()
	var i: int = _segment_index(t)
	if i < 0:
		return Vector2.ZERO
	var span: float = _times[i + 1] - _times[i]
	if span <= 0.0:
		return Vector2.ZERO
	return (_points[i + 1] - _points[i]) / span * float(_rec().get("play_speed", 1.6))


## Centro de la Repeticion `ahead` s del mundo mas adelante (su recorrido ya se conoce; el bot lo usa).
func ghost_center_in(ahead: float) -> Vector2:
	if _rec_state != REC_PLAY or _points.is_empty():
		return Vector2.INF
	var t: float = maxf(_loop_t + ahead - _loop_wait(), 0.0) * float(_rec().get("play_speed", 1.6))
	return _center_at(t)


## Segundos hasta que la Repeticion empieza a moverse en la vuelta actual (0 si ya se mueve o no reproduce).
func get_replay_left() -> float:
	if _rec_state != REC_PLAY:
		return 0.0
	return maxf(_loop_wait() - _loop_t, 0.0)


func get_replay_loop() -> int:
	return _loop_index


func get_play_start() -> Vector2:
	return _points[0] if not _points.is_empty() else Vector2.INF


func get_fade_rect() -> Rect2:
	return _fade_rect if _fade_left > 0.0 else Rect2()


## Subida: avisando (columnas punteadas) / publicaciones cayendo / clip en marcha.
func is_upload_warning() -> bool:
	return _upload_warn_left > 0.0


func is_upload_busy() -> bool:
	return _upload_warn_left > 0.0 or not _posts.is_empty()


func get_upload_warn_left() -> float:
	return maxf(_upload_warn_left, 0.0)


## Huecos de la Subida en marcha: [[x0, x1] globales] (uno sobre la barra y otro en el suelo).
func get_upload_gaps() -> Array[Array]:
	return _upload_gaps


## Columnas con publicacion (avisando o cayendo): [[x0, x1] globales].
func get_upload_columns() -> Array[Array]:
	return _upload_cols


## Publicaciones que caen: [{rect (global), vy}].
func get_posts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _posts:
		if not bool(p.get("done", false)):
			out.append({"rect": _post_rect(p), "vy": float(_upload().get("fall_speed_px_s", 480.0))})
	return out


## Fase 4: Historias en directo en marcha (fuera de la ventana y de la pausa).
func is_live() -> bool:
	return _live_on


func get_live_next() -> int:
	return _live_next


func get_live_direction() -> int:
	return _live_dir


func is_intro() -> bool:
	return _p4_intro


func is_banner_visible() -> bool:
	return _banner != null and _banner.visible


func get_banner_time() -> float:
	return _banner_t


func get_story_expires() -> int:
	return _story_expires


func get_story_falls() -> int:
	return _story_falls


func get_rec_count() -> int:
	return _rec_count


func get_replay_hits() -> int:
	return _replay_hits


func get_upload_count() -> int:
	return _upload_count


func get_post_hits() -> int:
	return _post_hits


func get_next_expired() -> int:
	return _next_expired


# --- Ciclo ---

## Todo fuera (cambio de fase, reaparicion, golpe final).
func reset() -> void:
	restore_all()
	_expire_ids.clear()
	_clear_rec()
	_rec_state = REC_IDLE
	_fade_left = 0.0
	_posts.clear()
	_upload_warn_left = -1.0
	_upload_gaps.clear()
	_upload_cols.clear()
	_live_on = false
	_p4_intro = false
	_banner_t = -1.0
	if _banner != null:
		_banner.visible = false
	queue_redraw()


func phase_started(phase_index: int, restarted: bool) -> void:
	reset()
	_rng.seed = int(cfg.get("seed", 2612)) + phase_index * 101
	_live_next = 0
	_live_dir = 1
	_live_t = 0.0
	_live_steps_clean = 0
	if phase_index == 4:
		_p4_intro = true
		_p4_t = 0.0
		_intro_len = float(p4("restart_intro_s" if restarted else "intro_s", 2.5))
		_banner_t = 0.0
		_banner.visible = true
		kernel_mode_started.emit()
		boss.attack_started.emit(&"kernel_mode")


## Fase 4 (Autoplay en el estado «kernel»): la intro sin ataques. Verdadero cuando acaba (empiezan los clips y el
## directo).
func intro_step(dt: float) -> bool:
	if not _p4_intro:
		return true
	_p4_t += dt
	if _p4_t >= _intro_len:
		_p4_intro = false
		set_live(true)
		_say_hint_once(HINT_LIVE)
		return true
	return false


## Fase 4: Historias en directo (se para con la ventana y se reanuda al cerrarse).
func set_live(on: bool) -> void:
	if on and not _live_on:
		_live_t = float(_live_cfg().get("step_s", 1.4)) * 0.5
	_live_on = on


## Se abre una ventana (cualquier fase): todas las Historias vuelven (hay que poder golpear el cabezal) y el directo
## se para; REC y Subida en curso se cancelan.
func window_opened() -> void:
	restore_all()
	_expire_ids.clear()
	_live_on = false
	if _rec_state != REC_IDLE:
		_clear_rec()
		_rec_state = REC_IDLE
	_posts.clear()
	_upload_warn_left = -1.0
	_upload_cols.clear()
	_upload_gaps.clear()
	queue_redraw()


## Fase 4: se abre la ventana «Siguiente» (la pista la primera vez).
func phase4_window_opened() -> void:
	_say_hint_once(HINT_NEXT)


## Fase 4: la ventana «Siguiente» se cierra. `paused`: se pauso a tiempo (acierto). El directo sigue.
func phase4_window_closed(paused: bool) -> void:
	set_live(true)
	if paused:
		_hint_learned[HINT_NEXT] = true
		return
	_next_expired += 1
	next_expired.emit()
	_repeat_hint(HINT_NEXT)


## Cada paso de la pelea sin pausa (todas las fases): Historias, REC, Subida, pistas y efectos.
func advance(dt: float) -> void:
	_clock += dt
	_advance_segments(dt)
	if _live_on and boss.is_fighting() and not boss.is_window_open():
		_advance_live(dt)
	_advance_rec(dt)
	_advance_upload(dt)
	_fade_left = maxf(_fade_left - dt, 0.0)
	if _banner_t >= 0.0:
		_banner_t += dt
		_update_banner()
	for p: Dictionary in _puffs:
		p["t"] = float(p["t"]) + dt
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 0.35)
	queue_redraw()


# --- Historias ---

## Clip «expire»: count_per_phase Historias caducan (la de Isak si esta en la barra + otras al azar entre las vivas).
## Falso si no hay ninguna viva.
func start_expire() -> bool:
	var st: Dictionary = _stories()
	var counts: Array = st.get("count_per_phase", [2, 2, 2, 1])
	var p: int = clampi(boss.get_phase() - 1, 0, counts.size() - 1)
	var count: int = maxi(int(counts[p]) if not counts.is_empty() else 2, 1)
	var live: Array[int] = []
	for s: Dictionary in _segments:
		if s["state"] == SEG_LIVE:
			live.append(int(s["index"]))
	if live.is_empty():
		return false
	var chosen: Array[int] = []
	var isak: Isak = boss.find_isak()
	if isak != null and _isak_on_bar(isak):
		var mine: int = segment_at(isak.global_position.x)
		if live.has(mine):
			chosen.append(mine)
			live.erase(mine)
	while chosen.size() < count and not live.is_empty():
		var k: int = _rng.randi_range(0, live.size() - 1)
		chosen.append(live[k])
		live.remove_at(k)
	_expire_ids = chosen
	_expire_falls_this = 0
	for i: int in chosen:
		_expire_segment(i, float(st.get("warn_s", 1.5)), float(st.get("off_s", 2.0)))
	_say_hint_once(HINT_STORY)
	boss.attack_started.emit(&"expire_warn")
	return true


## La Historia `i` empieza a caducar (si esta viva).
func _expire_segment(i: int, warn_s: float, off_s: float) -> void:
	if i < 0 or i >= _segments.size():
		return
	var s: Dictionary = _segments[i]
	if s["state"] != SEG_LIVE:
		return
	s["state"] = SEG_WARN
	s["left"] = warn_s
	s["warn_total"] = warn_s
	s["off_total"] = off_s
	_story_expires += 1
	story_expiring.emit(i)


func _advance_segments(dt: float) -> void:
	var isak: Isak = boss.find_isak()
	for s: Dictionary in _segments:
		if s["state"] == SEG_LIVE:
			continue
		s["left"] = float(s["left"]) - dt
		if float(s["left"]) > 0.0:
			continue
		if s["state"] == SEG_WARN:
			# Caduca: sus tiles se borran; si Isak estaba encima, cae.
			var on_it: bool = isak != null and _isak_on_bar(isak) and segment_at(isak.global_position.x) == int(s["index"])
			s["state"] = SEG_OFF
			s["left"] = float(s["off_total"])
			_set_cells(s, false)
			_puffs.append({"at": Vector2(float(s["cx"]), _bar_y + 8.0), "t": 0.0})
			story_expired.emit(int(s["index"]))
			boss.attack_started.emit(&"expire")
			if on_it:
				_story_falls += 1
				_expire_falls_this += 1
				_live_steps_clean = 0
				_repeat_hint(HINT_LIVE if _live_on else HINT_STORY)
		else:
			# Se vuelve a publicar.
			s["state"] = SEG_LIVE
			s["left"] = 0.0
			_set_cells(s, true)
			story_restored.emit(int(s["index"]))
			if _expire_ids.has(int(s["index"])):
				_expire_ids.erase(int(s["index"]))
				if _expire_ids.is_empty() and _expire_falls_this == 0 and not _live_on:
					_hint_learned[HINT_STORY] = true


func _advance_live(dt: float) -> void:
	var lc: Dictionary = _live_cfg()
	_live_t += dt
	var step: float = maxf(float(lc.get("step_s", 1.4)), 0.2)
	if _live_t < step:
		return
	_live_t -= step
	if _segments.is_empty():
		return
	if _live_next < 0 or _live_next >= _segments.size():
		_live_next = clampi(_live_next, 0, _segments.size() - 1)
	if _segments[_live_next]["state"] != SEG_LIVE:
		# Aun no ha vuelto (la vuelta en un extremo): lo intenta en el paso siguiente sin saltarsela.
		return
	_expire_segment(_live_next, float(lc.get("warn_s", 1.5)), float(lc.get("off_s", 1.4)))
	_live_steps_clean += 1
	if _live_steps_clean >= _segments.size():
		_hint_learned[HINT_LIVE] = true
	# Ida y vuelta por la barra.
	if _segments.size() > 1:
		if _live_next + _live_dir < 0 or _live_next + _live_dir >= _segments.size():
			_live_dir = -_live_dir
		_live_next += _live_dir


## Todas las Historias vuelven ya.
func restore_all() -> void:
	for s: Dictionary in _segments:
		if s["state"] == SEG_LIVE:
			continue
		var was_off: bool = s["state"] == SEG_OFF
		s["state"] = SEG_LIVE
		s["left"] = 0.0
		if was_off:
			_set_cells(s, true)
			story_restored.emit(int(s["index"]))


func _set_cells(s: Dictionary, solid: bool) -> void:
	if _tiles == null or not is_instance_valid(_tiles):
		return
	var cells: Array = s["cells"]
	var saved: Array = s["saved"]
	for k: int in cells.size():
		var c: Vector2i = cells[k]
		if solid:
			if k < saved.size():
				var d: Array = saved[k]
				_tiles.set_cell(c, int(d[0]), d[1] as Vector2i, int(d[2]))
		else:
			_tiles.erase_cell(c)
	# Que la fisica lo vea ya (las pruebas avanzan a mano, sin cuadro de fisica del motor).
	_tiles.update_internals()


func _isak_on_bar(isak: Isak) -> bool:
	return isak.is_on_floor() and absf(isak.global_position.y - _bar_y) < 10.0 and segment_at(isak.global_position.x) >= 0


# --- REC ---

## Clip «rec»: la pantalla empieza a grabar a Isak. Falso sin Isak.
func start_rec() -> bool:
	var isak: Isak = boss.find_isak()
	if isak == null or isak.is_dead():
		return false
	_clear_rec()
	var loops: Array = _rec().get("loops_per_phase", [2, 2, 2, 3])
	var p: int = clampi(boss.get_phase() - 1, 0, loops.size() - 1)
	_loops = maxi(int(loops[p]) if not loops.is_empty() else 2, 1)
	_rec_state = REC_RECORD
	_rec_t = 0.0
	_replay_hit_this = false
	_record_point()
	_rec_count += 1
	rec_started.emit()
	_say_hint_once(HINT_REC)
	return true


func _clear_rec() -> void:
	_points = PackedVector2Array()
	_times = PackedFloat32Array()
	_loop_index = 0
	_loop_t = 0.0
	_rec_t = 0.0


func _record_point() -> void:
	var isak: Isak = boss.find_isak()
	var p: Vector2
	if isak != null and not isak.is_dead():
		p = LevelLookup.isak_body_rect(isak).get_center()
	elif not _points.is_empty():
		p = _points[_points.size() - 1]
	else:
		return
	_points.append(p)
	_times.append(_rec_t)


func _advance_rec(dt: float) -> void:
	match _rec_state:
		REC_RECORD:
			_rec_t += dt
			_record_point()
			if _rec_t >= float(_rec().get("record_s", 1.5)):
				_loop_index = 0
				_loop_t = 0.0
				_rec_state = REC_PLAY if _points.size() >= 1 else REC_IDLE
				if _rec_state == REC_PLAY:
					boss.attack_started.emit(&"replay_warn")
		REC_PLAY:
			var was_waiting: bool = _loop_t < _loop_wait()
			_loop_t += dt
			if was_waiting and _loop_t >= _loop_wait():
				replay_started.emit(_loop_index)
				boss.attack_started.emit(&"replay")
			if _loop_t < _loop_wait():
				return
			if _check_ghost_hit():
				return
			if _rec_time() >= _rec_duration():
				_loop_index += 1
				_loop_t = 0.0
				if _loop_index >= _loops:
					_rec_state = REC_IDLE
					if not _replay_hit_this:
						_hint_learned[HINT_REC] = true


func _loop_wait() -> float:
	return float(_rec().get("play_delay_s", 0.5)) if _loop_index == 0 else float(_rec().get("loop_gap_s", 0.3))


func _rec_duration() -> float:
	return float(_times[_times.size() - 1]) if not _times.is_empty() else 0.0


func _rec_time() -> float:
	return maxf(_loop_t - _loop_wait(), 0.0) * float(_rec().get("play_speed", 1.6))


func _segment_index(t: float) -> int:
	var n: int = _times.size()
	if n < 2:
		return -1
	return clampi(_times.bsearch(t, true) - 1, 0, n - 2)


func _center_at(t: float) -> Vector2:
	var i: int = _segment_index(t)
	if i < 0:
		return _points[0] if not _points.is_empty() else Vector2.INF
	var span: float = _times[i + 1] - _times[i]
	var k: float = clampf((t - _times[i]) / span, 0.0, 1.0) if span > 0.0 else 1.0
	return _points[i].lerp(_points[i + 1], k)


func _ghost_center() -> Vector2:
	return _center_at(_rec_time())


func _ghost_size() -> Vector2:
	var gs: Array = _rec().get("ghost_size_px", [40.0, 72.0])
	return Vector2(float(gs[0]), float(gs[1]))


## Parte de Isak que cuenta para la Repeticion y las publicaciones (su caja sin hurt_inset).
func get_hurt_rect(isak: Isak) -> Rect2:
	var r: Rect2 = LevelLookup.isak_body_rect(isak)
	var hi: Array = _rec().get("hurt_inset_px", [6.0, 8.0])
	return Rect2(r.position + Vector2(float(hi[0]), float(hi[1])),
		Vector2(maxf(r.size.x - float(hi[0]) * 2.0, 2.0), maxf(r.size.y - float(hi[1]), 2.0)))


func _check_ghost_hit() -> bool:
	var isak: Isak = boss.find_isak()
	if isak == null or isak.is_dead():
		return false
	var ghost: Rect2 = get_ghost_rect()
	if not ghost.has_area() or not ghost.intersects(get_hurt_rect(isak)):
		return false
	var push: float = signf(isak.global_position.x - ghost.get_center().x)
	if not isak.take_hit(push if push != 0.0 else 1.0):
		return false
	GameState.apply_enemy_damage(float(_rec().get("contact_damage", 10.0)))
	_replay_hits += 1
	_replay_hit_this = true
	_fade_rect = ghost
	_fade_left = float(_rec().get("fade_s", 0.3))
	_rec_state = REC_IDLE
	replay_hit.emit()
	_repeat_hint(HINT_REC)
	return true


# --- Subida ---

## Clip «upload»: aviso con columnas punteadas y dos huecos (uno sobre la barra, otro en el suelo en la mitad
## contraria); las publicaciones caen al acabar el aviso.
func start_upload() -> bool:
	if _pairs.is_empty():
		return false
	var bar_pairs: Array[Array] = []
	var floor_pairs: Array[Array] = []
	for pr: Array in _pairs:
		if bool(pr[2]):
			bar_pairs.append(pr)
		else:
			floor_pairs.append(pr)
	var gaps: Array[Array] = []
	var mid: float = boss.get_screen_rect().get_center().x
	if not bar_pairs.is_empty():
		var g: Array = bar_pairs[_rng.randi_range(0, bar_pairs.size() - 1)]
		gaps.append(g)
		var gx: float = (_col_x(int(g[0])) + _col_x(int(g[1]) + 1)) * 0.5
		var side: Array[Array] = []
		for pr: Array in floor_pairs:
			var px: float = (_col_x(int(pr[0])) + _col_x(int(pr[1]) + 1)) * 0.5
			if (px > mid) == (gx <= mid):
				side.append(pr)
		if side.is_empty():
			side = floor_pairs
		if not side.is_empty():
			gaps.append(side[_rng.randi_range(0, side.size() - 1)])
	elif not floor_pairs.is_empty():
		gaps.append(floor_pairs[_rng.randi_range(0, floor_pairs.size() - 1)])
	_upload_gaps.clear()
	_upload_cols.clear()
	for pr: Array in _pairs:
		var rng_x: Array = [_col_x(int(pr[0])), _col_x(int(pr[1]) + 1)]
		if gaps.has(pr):
			_upload_gaps.append(rng_x)
		else:
			_upload_cols.append(rng_x)
	_upload_warn_left = float(_upload().get("warn_s", 1.2))
	_post_hit_this = false
	_upload_count += 1
	upload_warned.emit()
	boss.attack_started.emit(&"upload_warn")
	_say_hint_once(HINT_UPLOAD)
	return true


func _advance_upload(dt: float) -> void:
	if _upload_warn_left > 0.0:
		_upload_warn_left -= dt
		if _upload_warn_left <= 0.0:
			_upload_warn_left = 0.0
			_drop_posts()
		return
	if _posts.is_empty():
		return
	var speed: float = float(_upload().get("fall_speed_px_s", 480.0))
	var isak: Isak = boss.find_isak()
	var hurt: Rect2 = get_hurt_rect(isak) if isak != null and not isak.is_dead() else Rect2()
	var size: Vector2 = _post_size()
	for p: Dictionary in _posts:
		if bool(p.get("done", false)):
			continue
		p["y"] = float(p["y"]) + speed * dt
		var r: Rect2 = _post_rect(p)
		if r.end.y >= _floor_y:
			p["done"] = true
			_puffs.append({"at": Vector2(float(p["x"]), _floor_y - size.y * 0.5), "t": 0.0})
			continue
		if hurt.has_area() and r.intersects(hurt):
			var push: float = signf(isak.global_position.x - r.get_center().x)
			if isak.take_hit(push if push != 0.0 else 1.0):
				GameState.apply_enemy_damage(float(_upload().get("contact_damage", 10.0)))
				_post_hits += 1
				_post_hit_this = true
				p["done"] = true
				_puffs.append({"at": r.get_center(), "t": 0.0})
				post_hit.emit()
				_repeat_hint(HINT_UPLOAD)
	var all_done: bool = _posts.all(func(p: Dictionary) -> bool: return bool(p.get("done", false)))
	if all_done:
		_posts.clear()
		_upload_cols.clear()
		_upload_gaps.clear()
		if not _post_hit_this:
			_hint_learned[HINT_UPLOAD] = true


func _drop_posts() -> void:
	var top: float = _gx(Vector2(0.0, float(_upload().get("spawn_row", 1)) * _tile)).y
	_posts.clear()
	for rng_x: Array in _upload_cols:
		_posts.append({"x": (float(rng_x[0]) + float(rng_x[1])) * 0.5, "y": top, "done": false})
	upload_dropped.emit(_posts.size())
	boss.attack_started.emit(&"upload")


func _post_size() -> Vector2:
	var ps: Array = _upload().get("post_size_px", [48.0, 48.0])
	return Vector2(float(ps[0]), float(ps[1]))


func _post_rect(p: Dictionary) -> Rect2:
	var size: Vector2 = _post_size()
	return Rect2(float(p["x"]) - size.x * 0.5, float(p["y"]), size.x, size.y)


func _col_x(col: int) -> float:
	return _gx(Vector2(float(col) * _tile, 0.0)).x


func _gx(p: Vector2) -> Vector2:
	var parent := boss.get_parent() as Node2D
	return parent.to_global(p) if parent != null else p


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


# --- Dibujo: anillos de las Historias, REC y Repeticion, columnas y publicaciones de la Subida ---

func _process(_delta: float) -> void:
	if get_expiring_count() > 0 or _rec_state != REC_IDLE or is_upload_busy() or not _puffs.is_empty() or _fade_left > 0.0:
		queue_redraw()


func _blink_on(t: float, hz: float = 4.0) -> bool:
	return int(floor(t * hz)) % 2 == 0


func _draw() -> void:
	var t_real: float = Time.get_ticks_msec() / 1000.0
	var st: Dictionary = _stories()
	var ring_r: float = float(st.get("ring_radius_px", 14.0))
	var below: float = float(st.get("ring_below_px", 30.0))
	var blink_s: float = float(st.get("blink_frames", 9)) / 12.0
	# Historias.
	for s: Dictionary in _segments:
		var state: StringName = s["state"]
		if state == SEG_LIVE:
			continue
		var x0: float = float(s["x0"])
		var x1: float = float(s["x1"])
		var cx: float = float(s["cx"])
		var ring_at := Vector2(cx, _bar_y + below)
		if state == SEG_WARN:
			var frac: float = segment_ring(int(s["index"]))
			var fast: bool = float(s["left"]) <= blink_s
			var on: bool = _blink_on(t_real, 12.0 if fast else 4.0)
			var c := Color(COLOR_ALERT if fast else COLOR_STORY, 1.0 if on else 0.55)
			draw_arc(ring_at, ring_r + 3.0, 0.0, TAU, 24, Color(COLOR_NIGHT, 0.8), 6.0)
			draw_arc(ring_at, ring_r + 3.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 24, c, 4.0)
			var top := Rect2(x0 + 2.0, _bar_y - 4.0, x1 - x0 - 4.0, 8.0)
			draw_rect(top, Color(c, 0.75 if on else 0.35))
			_dashed_outline(Rect2(x0, _bar_y, x1 - x0, _tile * 0.5), Color(c, 0.9 if on else 0.5))
		else:
			# Caducada: el hueco (contorno punteado) y el anillo vacio.
			draw_arc(ring_at, ring_r + 3.0, 0.0, TAU, 24, Color(COLOR_NIGHT, 0.5), 6.0)
			draw_arc(ring_at, ring_r + 3.0, 0.0, TAU, 24, Color(COLOR_LIGHT, 0.25), 2.0)
			var on_off: bool = _blink_on(t_real, 2.0)
			_dashed_outline(Rect2(x0, _bar_y, x1 - x0, _tile * 0.5), Color(COLOR_LIGHT, 0.35 if on_off else 0.2))
			draw_line(ring_at + Vector2(-5.0, -5.0), ring_at + Vector2(5.0, 5.0), Color(COLOR_ALERT, 0.8), 2.0)
			draw_line(ring_at + Vector2(-5.0, 5.0), ring_at + Vector2(5.0, -5.0), Color(COLOR_ALERT, 0.8), 2.0)
	# REC.
	if _rec_state == REC_RECORD:
		for i: int in range(0, _points.size(), 4):
			draw_circle(_points[i], 3.0, Color(COLOR_ALERT, 0.75))
		var isak: Isak = boss.find_isak()
		if isak != null and _blink_on(_rec_t):
			var body: Rect2 = LevelLookup.isak_body_rect(isak).grow(8.0)
			draw_rect(body, COLOR_ALERT, false, 2.0)
			draw_circle(body.position + Vector2(-6.0, -10.0), 4.0, COLOR_ALERT)
			if _font != null:
				draw_string(_font, body.position + Vector2(4.0, -6.0), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COLOR_ALERT)
	elif _rec_state == REC_PLAY:
		if is_ghost_active():
			var g: Rect2 = get_ghost_rect()
			draw_rect(g, Color(COLOR_ALERT, 0.55))
			draw_rect(g, Color(COLOR_ALERT.darkened(0.3), 0.9), false, 2.0)
			# Trazo de lo que le queda por recorrer (tenue).
			var t0: float = _rec_time()
			var i0: int = maxi(_segment_index(t0), 0)
			var pts := PackedVector2Array()
			for i: int in range(i0, _points.size(), 3):
				pts.append(_points[i])
			if pts.size() >= 2:
				draw_polyline(pts, Color(COLOR_ALERT, 0.3), 2.0)
		elif not _points.is_empty() and _blink_on(get_replay_left(), 6.0):
			var p: Vector2 = _points[0]
			var s: float = 12.0
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.6, -s), p + Vector2(s, 0.0), p + Vector2(-s * 0.6, s)]), COLOR_NIGHT)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.4, -s * 0.7), p + Vector2(s * 0.7, 0.0),
				p + Vector2(-s * 0.4, s * 0.7)]), COLOR_LIGHT)
	var fade: Rect2 = get_fade_rect()
	if fade.has_area():
		var k: float = _fade_left / maxf(float(_rec().get("fade_s", 0.3)), 0.001)
		draw_rect(fade.grow((1.0 - k) * 10.0), Color(COLOR_ALERT, 0.55 * k))
	# Subida: columnas punteadas (aviso) y publicaciones.
	if _upload_warn_left > 0.0:
		var top: float = _gx(Vector2(0.0, float(_upload().get("spawn_row", 1)) * _tile)).y
		var on_u: bool = _blink_on(t_real, 6.0)
		for rng_x: Array in _upload_cols:
			var cx: float = (float(rng_x[0]) + float(rng_x[1])) * 0.5
			var y: float = top
			while y < _floor_y:
				draw_rect(Rect2(cx - 1.5, y, 3.0, 8.0), Color(COLOR_ALERT, 0.8 if on_u else 0.45))
				y += 16.0
			draw_rect(Rect2(float(rng_x[0]) + 4.0, _floor_y - 4.0, float(rng_x[1]) - float(rng_x[0]) - 8.0, 4.0), Color(COLOR_ALERT, 0.7))
		for rng_x: Array in _upload_gaps:
			draw_rect(Rect2(float(rng_x[0]) + 4.0, _floor_y - 4.0, float(rng_x[1]) - float(rng_x[0]) - 8.0, 4.0), Color(COLOR_STORY, 0.9))
	for p: Dictionary in _posts:
		if bool(p.get("done", false)):
			continue
		var r: Rect2 = _post_rect(p)
		draw_rect(r.grow(2.0), COLOR_NIGHT)
		draw_rect(r, COLOR_CARD)
		var inner: Rect2 = Rect2(r.position + Vector2(8.0, 8.0), r.size - Vector2(16.0, 20.0))
		draw_rect(inner, Color("#8f8ac9"))
		draw_circle(inner.position + Vector2(10.0, 9.0), 4.0, COLOR_LIGHT)
		draw_colored_polygon(PackedVector2Array([inner.end - Vector2(inner.size.x, 0.0), inner.end,
			inner.end - Vector2(inner.size.x * 0.5, inner.size.y * 0.6)]), Color("#5a56a0"))
	for p: Dictionary in _puffs:
		var f: float = clampf(float(p["t"]) / 0.35, 0.0, 1.0)
		draw_arc(p["at"], 18.0 + 30.0 * f, 0.0, TAU, 20, Color(COLOR_LIGHT, 1.0 - f), 3.0)


func _dashed_outline(r: Rect2, c: Color) -> void:
	var x: float = r.position.x
	while x < r.end.x:
		draw_rect(Rect2(x, r.position.y, 10.0, 3.0), c)
		draw_rect(Rect2(x, r.end.y - 3.0, 10.0, 3.0), c)
		x += 18.0
	draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), c)
	draw_rect(Rect2(r.end.x - 3.0, r.position.y, 3.0, r.size.y), c)
