## Bot de Kernel (tanda K1 de docs/propuesta-kernel.md §8, pasos 7-9, 2026-11-04): carga la escena principal
## (scenes/main.tscn, LevelRunner) en un nivel de Kernel real (--level 1-1k|1-2k|1-3k; 1-1k por defecto) y sigue el
## camino que exporta tools/validate_level.py (formato isak-path/1) con la fisica real y las acciones del Input Map,
## nunca Q ni Esc. Extiende el bot de La Nube (tools/cloud_bot.gd), que extiende los de la tienda, el chat, la galeria,
## el 1-3 y la torre: sabe todos los pasos de los Mundos 1-6 (receptores, Posponer, dash, golpe al suelo, Comprimir,
## combos, Modo Avion…), que es lo que piden los parches de Kernel.
## Progreso: quien llega a Kernel tras el rollback de fin de Caché (GameState.lap = 2, todo Caché completado, todo
## el kit con la Combinacion, Eco, Notas, Calc y la Linterna, las capas Caché de los jefes, la Papelera ya
## recuperada) y, para el 1-2k y el 1-3k, los niveles anteriores de Kernel completados; 0 puntos de atencion.
## Comprobaciones: las del bot de La Nube (completa el nivel y vuelve al hub con el en completed_levels; 0 muertes,
## 0 golpes; duracion frente al 40-55 % del objetivo) y, ademas, el nivel carga con lap 2 y el aspecto Kernel.
## Mundo 2 en Kernel (tanda K3, pasos 15-17): la cadena del bot de La Nube no es la del feed (tools/feed_bot.gd extiende
## el del 1-3), asi que en los niveles del Mundo 2 este bot hace lo que hace el del feed: los rayos de los videos
## normales se cruzan en la fase del camino (sin apartarse: el esquive es solo para las Copias de Feed), el compas de
## las Historias con su reloj propio, la defensa del enjambre de clones, el golpe al suelo con su arrimo y la
## comprobacion de lo que rompe, la caida ya hecha por un golpe de pie sobre la fragil, la terminal con cuenta y
## 0 repeticiones de un bucle.
## Mundo 3 en Kernel (tanda K4, pasos 19-21): sin logica nueva (la cadena de La Nube ya hereda la de la galeria).
## Mundo 4 en Kernel (tanda K5, pasos 24-26): la cadena de La Nube hereda la del chat (Linterna, «escribiendo…»,
## zonas «Visto», Troll, Fantasma, Sticker, ola).
## Mundo 5 en Kernel (tanda K6, pasos 28-30): la cadena de La Nube hereda la de la tienda (Ofertas, Suscripciones,
## cajas, cuentas regresivas, combos).
## Mundo 6 en Kernel (tanda K7, paso 32): la cadena de La Nube ya es la suya (Modo Avion, sesiones, nodos, copias).
## Tope de tiempo (tanda K7): si el bot pierde el camino (p. ej. tras una caida en el 5-3k de K6) seguia corriendo sin
## terminar nunca. Ahora, si los cuadros del bot (juego y hub) pasan del objetivo del nivel (target_duration_s, el 100 %:
## la prueba ya falla por encima del 55 %) mas TIMEOUT_SLACK_S, falla limpio con un mensaje y el registro, y emite
## finished(1). --max-s <s> lo cambia. Cuando el bot termina antes no cambia nada.
## Lo lanza tools/play_kernel_bot.gd (uso y argumentos alli).
extends "res://tools/cloud_bot.gd"

const KERNEL_LEVELS: PackedStringArray = ["1-1k", "1-2k", "1-3k", "2-1k", "2-2k", "2-3k", "3-1k", "3-2k", "3-3k",
	"4-1k", "4-2k", "4-3k", "5-1k", "5-2k", "5-3k", "6-1k", "6-2k", "6-3k"]
## Orden de Kernel: los anteriores al nivel del bot quedan completados (los jefes tambien, con su capa Kernel).
const KERNEL_ORDER: PackedStringArray = ["1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk",
	"3-1k", "3-2k", "3-3k", "3-bossk", "4-1k", "4-2k", "4-3k", "4-bossk", "5-1k", "5-2k", "5-3k", "5-bossk",
	"6-1k", "6-2k", "6-3k", "6-bossk"]
## Borde del scroll (tiles bajo los pies) con el que el bot deja de esperar a un video que aun no ha entrado en la
## vista (como tools/feed_bot.gd).
const FEED_IDLE_EDGE_TILES: float = 3.5
## Lo que el bot se acerca a la tarjeta en un golpe al suelo (px; como tools/feed_bot.gd).
const FEED_POUND_NUDGE_PX: float = 12.0
const CACHE_LEVELS: Array[StringName] = [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1",
	&"3-2", &"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
	&"6-3", &"6-boss"]

var _kernel_world: int = 1
var _loop_wraps: int = 0
var _clone_pulses: int = 0
var _loop_connected: bool = false
## Tope de tiempo (s de cuadros del bot) y si ya salto.
var _max_s: float = 0.0
var _timed_out: bool = false
## Holgura sobre el objetivo: llegada, hub y exportacion no cuentan (la exportacion no avanza cuadros).
const TIMEOUT_SLACK_S: float = 60.0


func _ready() -> void:
	super._ready()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.find("--level") < 0:
		_gallery_level = "1-1k"
	var at: int = args.find("--max-s")
	if at >= 0 and at + 1 < args.size():
		_max_s = float(args[at + 1])


func _level_problem() -> String:
	if _profile != "frugal":
		return "el bot de Kernel solo tiene el perfil frugal"
	if not KERNEL_LEVELS.has(_gallery_level):
		return "nivel desconocido: %s (usa --level %s)" % [_gallery_level, "|".join(KERNEL_LEVELS)]
	var file: String = "res://data/levels/%s.json" % _gallery_level
	if not FileAccess.file_exists(file):
		return "el %s aun no existe (data/levels/%s.json)" % [_gallery_level, _gallery_level]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary or int((data as Dictionary).get("lap", 1)) != 2:
		return "el %s no es un nivel de Kernel (lap 2)" % _gallery_level
	_kernel_world = int((data as Dictionary).get("world", 1))
	_target_s = float((data as Dictionary).get("target_duration_s", 0.0))
	if _max_s <= 0.0:
		_max_s = (_target_s if _target_s > 0.0 else 900.0) + TIMEOUT_SLACK_S
	return ""


## Tope de tiempo: tras cada cuadro, si se pasa, falla limpio una sola vez (el lanzador sale con finished).
func _tick(guard: bool = true) -> void:
	await super._tick(guard)
	if _timed_out or _max_s <= 0.0 or _frame < int(_max_s * 60.0):
		return
	_timed_out = true
	_fail("tope de tiempo: %.0f s sin terminar el %s (objetivo %.0f s; el bot perdio el camino en %s)" % [_max_s,
		_gallery_level, _target_s, _where()])
	_release_all()
	Input.action_release(A_WALK)
	print("%s: FALLO" % _bot_label())
	for line: String in _log:
		print("  " + line)
	finished.emit(1)


func _is_test_room() -> bool:
	return false


func _bot_label() -> String:
	return "play_kernel_bot (%s)" % _gallery_level


func _path_cache_file() -> String:
	return "user://kernel_bot_path_%s.json" % _gallery_level


func _setup_progress() -> void:
	GameState.reset_progress()
	GameState.lap = GameState.LAP_NORMAL
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC, GameState.ALLY_LINTERNA]:
		GameState.meet_ally(ally)
	var abilities: Array[StringName] = [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
		GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]
	for ability: StringName in abilities:
		GameState.obtained_abilities[ability] = true
		GameState.seen_notices[ability] = true
		GameState.set_ability_unlocked(ability, true)
	GameState.seen_notices[&"combo_5_2"] = true
	for level: StringName in CACHE_LEVELS:
		GameState.unlock_level(level)
		GameState.mark_level_completed(level)
	GameState.install_hub_upgrade(UPGRADE_4_6)
	for n: int in range(1, 7):
		GameState.memories[StringName("boss_w%d_l1" % n)] = true
	for level: String in KERNEL_ORDER:
		GameState.unlock_level(StringName(level))
		if level == _gallery_level:
			break
		GameState.mark_level_completed(StringName(level))
		if level.ends_with("-bossk"):
			GameState.memories[StringName("boss_w%s_l2" % level.substr(0, 1))] = true
	GameState.attention_points = 0
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.get_debug_energy_max()


func _check_level_loaded() -> bool:
	if not super._check_level_loaded():
		return false
	if _kernel_world == 2 and not _loop_connected:
		_loop_connected = true
		EventBus.loop_wrapped.connect(func(_loop: StringName, count: int) -> void:
			_loop_wraps += 1
			_note("REPETICION del bucle (%d; %s)" % [count, _where()]))
	if GameState.lap != GameState.LAP_NORMAL:
		return _fail("el %s no se juega en Kernel (lap %d)" % [_gallery_level, GameState.lap])
	if _level.find_child("KernelGlitch", true, false) == null:
		return _fail("el %s no tiene la capa KernelGlitch" % _gallery_level)
	return true


## Hub tras un nivel de Kernel: llegada por el vortice; la carpeta de su mundo sigue «extraña».
func _hub() -> bool:
	var hub: HubRoom = _runner.get_hub()
	var limit: int = _frame + 60 * 10
	while _frame < limit and not hub.has_arrived():
		await _tick()
	if not hub.has_arrived():
		return _fail("Isak no llega al hub por el vortice")
	_shot("20_hub")
	await _wait_frames(6)
	var world: Dictionary = HubWorlds.world(StringName("m%d" % _kernel_world))
	_note("hub: carpeta M%d %s (aspecto %s); %s completado %s" % [_kernel_world, String(HubWorlds.folder_state(world)),
		String(HubWorlds.kernel_look(world)), _gallery_level, GameState.is_level_completed(StringName(_gallery_level))])
	return true


## Fase de los clips (wait_phase con clip_cycle_s): ademas de los videos y las Copias de Feed, el Comentarista (M2),
## que en Kernel sale en mundos sin bot del feed (como en tools/feed_bot.gd: su _cycle_t, -1 en la espera inicial).
func _clip_time(node: Node) -> float:
	if node is Commenter:
		var t: Variant = node.get(&"_cycle_t")
		return float(t) if t != null and float(t) >= 0.0 else -1.0
	if node is UploadCloud or node is RefreshSpinner:
		# Enemigos nuevos del M2 en Kernel (2026-11-12): reloj libre desde el inicio del nivel (0 = empieza el aviso),
		# el mismo que exporta el camino en clip_cycle_s (tools/cloud_bot.gd solo conoce los videos: devuelve -1).
		return float(node.call(&"get_cycle_time"))
	return super._clip_time(node)


# --- Tunel de alarmas con el kit completo (1-3k) ---

## Con el kit completo el camino cruza el tunel de alarmas con Filos encadenados y sin esperas de compas: el plan con
## tiempo cuenta con el reloj del tunel, que arranca cuando Isak entra en su zona (RhythmZone, start on_enter). El bot
## llega a cada paso antes que el camino (no espera margenes), asi que, dentro del tunel, antes de cada paso se pone
## en hora: si va adelantado respecto al reloj del camino desde la entrada, espera la diferencia, solo si esta en un
## sitio seguro (fuera de los pasillos de los banners del tunel y de las columnas de sus campanas).
const BELL_HALF_PX: float = 52.0
const TUNNEL_EARLY_TOL_S: float = 0.03
var _tunnel_node: AlarmTunnel = null
var _tunnel_start_frame: int = -1
var _tunnel_path_entry: float = NAN
var _tunnel_syncs: int = 0
var _tunnel_sync_s: float = 0.0


func _do_step(s: Dictionary) -> bool:
	# Tras una Embestida que aterriza mas adelante (tools/mall_bot.gd, _resume_after_landing) los pasos saltados no
	# pasan por el bot de La Nube, que antes de un movimiento vuelve andando a su celda de salida (2-2k, tanda K3).
	if _skip_until > _step_index:
		return true
	# Comprimirse y recuperar el tamano en la misma celda sin moverse (el plan lo deja a veces delante de un salto al
	# compas de una Historia, 2-3k): no cambia nada salvo el tiempo, que el plan cuenta (0,42 s); el bot lo espera
	# quieto (si no, salta antes de tiempo y la Historia se apaga a mitad del salto).
	if _kernel_world == 2 and String(s.get("action", "")) == "pinch" and _step_index + 1 < _steps.size():
		var nxt: Dictionary = _steps[_step_index + 1]
		if String(nxt.get("action", "")) == "unpinch" and nxt.get("at") == s.get("at"):
			_skip_until = _step_index + 2
			var pause_s: float = float(s.get("duration_s", 0.0)) + float(nxt.get("duration_s", 0.0))
			var started: int = _frame
			var at: Vector2 = _px(s["at"])
			# Tras un dash Isak sigue resbalando: vuelve, a pasitos, a la x de despegue del paso siguiente (si no, lo
			# hace el salto con su frenada y llega tarde a la Historia).
			var after: Dictionary = _steps[_step_index + 2] if _step_index + 2 < _steps.size() else {}
			var goal_x: float = float(after.get("takeoff_x_px", at.x))
			var steps_left: int = 30
			while steps_left > 0 and absf(_isak.global_position.x - goal_x) > 4.0 and _isak.is_on_floor():
				_set_axis(signf(goal_x - _isak.global_position.x) * 0.35)
				await _tick()
				steps_left -= 1
			_set_axis(0.0)
			var left: float = pause_s - float(_frame - started) / 60.0
			if left > 0.0:
				await _wait_s(left)
			return true
	_watch_tunnel()
	if _tunnel_start_frame >= 0 and not is_nan(_tunnel_path_entry) and s.has("t_world") \
			and _tunnel_node.is_started():
		var path_elapsed: float = float(s["t_world"]) - _tunnel_path_entry
		if path_elapsed > 0.0 and path_elapsed < 40.0 and _in_tunnel_span(s):
			var plan_t: float = _plan_tunnel_t(path_elapsed)
			var cycle: float = _tunnel_node.get_cycle_s()
			var bot_t: float = float(_tunnel_node.get(&"_t"))
			var wait: float = fposmod(plan_t - bot_t, cycle)
			if wait > TUNNEL_EARLY_TOL_S and wait < cycle - TUNNEL_EARLY_TOL_S \
					and _safe_to_wait(_isak.global_position.x, wait):
				_tunnel_syncs += 1
				_tunnel_sync_s += wait
				if _verbose:
					_note("paso %d: en compas con el tunel (camino %.2f s del ciclo, bot %.2f s), espera %.2f s (%s)" % [
						_step_index, plan_t, bot_t, wait, _where()])
				_set_axis(0.0)
				await _wait_s(wait)
	return await super._do_step(s)


## El paso empieza o acaba dentro de la zona del tunel.
func _in_tunnel_span(s: Dictionary) -> bool:
	var rect: Rect2 = _tunnel_node.get_zone_rect()
	var xs: Array[float] = [_isak.global_position.x]
	if s.has("to"):
		xs.append(_px(s["to"]).x)
	for x: float in xs:
		if x >= rect.position.x - TILE and x <= rect.end.x + TILE:
			return true
	return false


## Tiempo dentro del ciclo del tunel (su _t) que tenia el camino `elapsed` s despues de entrar: simula una vez el
## reloj del tunel con la columna mas avanzada del camino (cada tramo, su cycle_s), como AlarmTunnel, cuadro a cuadro.
var _plan_t_cache: PackedFloat32Array = []


func _plan_tunnel_t(elapsed: float) -> float:
	if _plan_t_cache.is_empty():
		_build_plan_t_cache()
	var i: int = clampi(int(round(elapsed * 60.0)), 0, _plan_t_cache.size() - 1)
	return _plan_t_cache[i]


func _build_plan_t_cache() -> void:
	var t: float = 0.0
	var max_col: int = -1
	var dt: float = 1.0 / 60.0
	var k: int = 0
	var x: float = 0.0
	for frame: int in 60 * 40:
		var now: float = _tunnel_path_entry + frame * dt
		while k < _steps.size() and (not _steps[k].has("t_world") or float(_steps[k]["t_world"]) + maxf(float(_steps[k].get("duration_s", 0.0)), 0.0) < now):
			if _steps[k].has("to"):
				x = _px(_steps[k]["to"]).x
			k += 1
		if k < _steps.size() and _steps[k].has("t_world"):
			var st: Dictionary = _steps[k]
			var a: float = _px(st["from"]).x if st.has("from") else x
			var b: float = _px(st["to"]).x if st.has("to") else a
			var d: float = maxf(float(st.get("duration_s", 0.0)), 0.001)
			x = lerpf(a, b, clampf((now - float(st["t_world"])) / d, 0.0, 1.0))
		max_col = maxi(max_col, floori(x / TILE))
		var index: int = 0
		for i: int in _tunnel_node.stages.size():
			if max_col >= int((_tunnel_node.stages[i] as Dictionary).get("x_from", 0)):
				index = i
		var cycle: float = 1.0
		if not _tunnel_node.stages.is_empty():
			cycle = maxf(float((_tunnel_node.stages[index] as Dictionary).get("cycle_s", 1.0)), 0.05)
		_plan_t_cache.append(t)
		t += dt
		while t >= cycle:
			t -= cycle


func _watch_tunnel() -> void:
	if _tunnel_node != null and is_instance_valid(_tunnel_node) or _level == null:
		return
	for node: Node in _level.get_node(^"Objects").get_children():
		if node is AlarmTunnel:
			_tunnel_node = node as AlarmTunnel
			_tunnel_node.started.connect(func() -> void:
				if _tunnel_start_frame < 0:
					_tunnel_start_frame = _frame)
			_tunnel_path_entry = _path_entry_time(_tunnel_node)
			return


## Segundo (tiempo del mundo) del camino en que Isak entra en la zona del tunel.
func _path_entry_time(tunnel: AlarmTunnel) -> float:
	var x0: float = tunnel.get_zone_rect().position.x
	for st: Dictionary in _steps:
		if not st.has("from") or not st.has("to") or not st.has("t_world"):
			continue
		var a: float = _px(st["from"]).x
		var b: float = _px(st["to"]).x
		if a < x0 and b >= x0:
			var f: float = (x0 - a) / maxf(b - a, 1.0)
			return float(st["t_world"]) + f * float(st.get("duration_s", 0.0))
	return NAN


## Fuera de las columnas de las campanas y de los pasillos de los banners con compas.
func _hazard_free(x: float) -> bool:
	for node: Node in _level.get_node(^"Enemies").get_children():
		if node is AlarmBell and absf((node as AlarmBell).global_position.x - x) <= BELL_HALF_PX:
			return false
		if node is SpamBanner and (node as SpamBanner).get_rhythm() != null:
			var rect: Rect2 = (node as SpamBanner).get_corridor_rect()
			if x >= rect.position.x - TILE * 0.5 and x <= rect.end.x + TILE * 0.5:
				return false
	return true

## Quieto en `x` durante `seconds` no le alcanza ninguna onda de campana ni barrido de banner con compas.
func _safe_to_wait(x: float, seconds: float) -> bool:
	if _hazard_free(x):
		return true
	var n: int = maxi(int(seconds * 30.0), 1)
	for k: int in n + 1:
		var dt: float = seconds * float(k) / float(n)
		for node: Node in _level.get_node(^"Enemies").get_children():
			if node is AlarmBell:
				var bell := node as AlarmBell
				if absf(bell.global_position.x - x) > BELL_HALF_PX:
					continue
				var t: float = fposmod(bell.get_cycle_time() + dt, bell.get_cycle_s())
				if t >= bell.get_warn_s() - 0.1 and t < bell.get_warn_s() + bell.wave_s + 0.1:
					return false
			elif node is SpamBanner and (node as SpamBanner).get_rhythm() != null:
				var banner := node as SpamBanner
				var rect: Rect2 = banner.get_corridor_rect()
				if x < rect.position.x - TILE * 0.5 or x > rect.end.x + TILE * 0.5:
					continue
				var t2: float = fposmod(banner.get_cycle_time() + dt, banner.get_interval_s())
				if t2 >= banner.get_rest_s() + banner.get_warn_s() - 0.1 or t2 < 0.1:
					return false
	return true


# --- Mundo 2 en Kernel (tanda K3): lo del bot del feed (tools/feed_bot.gd) sobre la cadena de La Nube ---

func _check_completed() -> bool:
	var ok: bool = super._check_completed()
	if _kernel_world != 2:
		return ok
	_note("FEED: repeticiones de bucle %d, pulsos a clones %d, golpes al suelo %d, compresiones %d" % [_loop_wraps,
		_clone_pulses, _pounds, _pinches])
	_note("FEED KERNEL: pulsos a Grabadoras %d, esquivas de Repeticiones %d, esquivas de publicaciones %d, esquivas de refrescos %d, golpes de los tres %d" % [
		_rec_pulses, _rec_dodges, _post_dodges, _band_dodges, _m2_hit_total])
	if ok and _loop_wraps > 0:
		return _fail("un bucle se repite %d vez/veces (el camino lo resuelve a la primera)" % _loop_wraps)
	return ok


## En el Mundo 2 solo las Copias de Feed se esquivan: los rayos de los videos normales se cruzan en la fase del camino.
func _ray_videos() -> Array[Node]:
	var out: Array[Node] = super._ray_videos()
	if _kernel_world == 2:
		return out.filter(func(n: Node) -> bool: return OptimizedCopy.is_optimized(n))
	return out


## wait_phase con clips en el Mundo 2 (como tools/feed_bot.gd): sale cuando el clip del primero llega a su segundo del
## ciclo, sin apartarse del rayo (el camino ya cruza en su fase); junta el wait_scroll siguiente.
func _wait_phase(s: Dictionary) -> bool:
	var clips: Dictionary = s.get("clip_cycle_s", {})
	if _kernel_world != 2 or clips.is_empty():
		return await super._wait_phase(s)
	for id: String in clips:
		var first: Node = _object(id)
		if first != null and OptimizedCopy.is_optimized(first):
			return await super._wait_phase(s)
		break
	var at: Vector2 = _px(s["at"])
	if not await _walk_to(at.x, at.y):
		return false
	var period: float = float(s.get("period_s", 2.5))
	var shift: float = 0.0
	var need: float = INF
	if _step_index + 1 < _steps.size() and String(_steps[_step_index + 1].get("action", "")) == "wait_scroll":
		var scroll: Dictionary = _steps[_step_index + 1]
		shift = float(scroll.get("seconds", 0.0))
		need = _ceiling_needed_chain(_next_move(_step_index + 2))
		_skip_index = _step_index + 1
	var ref: Node = null
	var ref_t: float = 0.0
	for id: String in clips:
		ref = _object(id)
		if ref != null:
			ref_t = fposmod(float(clips[id]) + shift, period)
			break
	if ref == null:
		await _wait_s(float(s.get("seconds", 0.0)) + shift)
		return true
	var started: int = _frame
	var idle: Array[bool] = [false]
	var rushed: Array[bool] = [false]
	var ok: bool = await _wait_until(func() -> bool:
		if not _ceiling_ok(need):
			return false
		var t: float = _clip_time(ref)
		if t < 0.0:
			var camera: ScrollCamera = _scroll_camera()
			if camera != null and (camera.get_bottom() - _isak.global_position.y) / TILE < FEED_IDLE_EDGE_TILES:
				idle[0] = true
				return true
			return false
		if ref is UploadCloud or ref is RefreshSpinner:
			# Enemigos nuevos del M2 en Kernel (2026-11-12): el bot llega a los tramos altos unos segundos tarde
			# respecto al camino (esperas del scroll ya pasadas, replanificaciones) y una espera de fase con el borde
			# encima lo alcanza; con el borde a menos de FEED_IDLE_EDGE_TILES sigue sin esperar y la defensa
			# (deslizar, salto) se encarga de la publicacion o del refresco.
			var camera: ScrollCamera = _scroll_camera()
			if camera != null and not camera.is_parked() \
					and (camera.get_bottom() - _isak.global_position.y) / TILE < FEED_IDLE_EDGE_TILES:
				rushed[0] = true
				return true
		var r: float = fposmod(ref_t - t, period)
		if r > period - LATE_TOL_S:
			r -= period
		return r <= 0.0, period * 4.0 + shift + 4.0)
	if idle[0]:
		_note("paso %d: %s aun fuera de la vista (parado): sigue sin esperar su fase" % [_step_index, ref.name])
	elif rushed[0]:
		_note("paso %d: el borde del scroll esta encima: sigue sin esperar la fase de %s (%s)" % [_step_index, ref.name,
			_where()])
	elif _verbose or not ok:
		_note("fase de los clips en el paso %d tras %.2f s%s" % [_step_index, (_frame - started) / 60.0,
			" (junta la espera del scroll de %.2f s)" % shift if shift > 0.0 else ""])
	if not ok:
		_note("paso %d: no se encuentra la fase de los clips" % _step_index)
	return ok


## Compas de una Historia (metronomo «_historia_<id>» del plan): su reloj propio, en el ciclo actual o el siguiente.
func _wait_beat(s: Dictionary) -> bool:
	var rid: String = String(s.get("rhythm", ""))
	if not rid.begins_with("_historia_"):
		return await super._wait_beat(s)
	var card := _object(rid.trim_prefix("_historia_")) as StoryCard
	var zone: RhythmZone = card.get_own_clock() if card != null else null
	if zone == null or not zone.is_started():
		return await _wait_beat_on(s, zone)
	var copy: Dictionary = s.duplicate(true)
	var beat: Dictionary = copy.get("beat", {})
	var cycle: int = zone.get_cycle_count()
	if float(beat.get("cycle_time_s", 0.0)) < zone.get_cycle_time() - LATE_TOL_S:
		cycle += 1
	beat["cycle"] = cycle
	copy["beat"] = beat
	return await _wait_beat_on(copy, zone)


## Aviso (Kernel M1, 2026-11-05): como un jugador. Si apunta y esta al alcance del pulso, pulso (lo aturde y
## cancela el disparo). Si no, se espera al BLOQUEO y, justo antes del disparo, si el rayo bloqueado le daria (el
## bot no va al cuadro del camino: llega antes o despues), se desliza (invulnerable). Andando, el propio movimiento
## lo saca (el validador lo comprueba con holgura). Verdadero si actua.
var _warning_dodges: int = 0
var _warning_pulses: int = 0
var _warning_seen: Dictionary = {}
var _warning_shots: Dictionary = {}
var _warning_hits: Dictionary = {}
var _warning_hit_total: int = 0


func _guard_warnings() -> bool:
	if not _has_control() or not is_instance_valid(_level):
		return false
	var me: Rect2 = LevelLookup.isak_body_rect(_isak)
	for node: Node in get_tree().get_nodes_in_group(WarningSign.TYPE_GROUP):
		var sign := node as WarningSign
		if sign == null:
			continue
		var shots: int = sign.get_shot_count()
		if shots != int(_warning_shots.get(sign.name, 0)):
			_warning_shots[sign.name] = shots
			var hits: int = sign.get_hit_count()
			var hit_now: bool = hits != int(_warning_hits.get(sign.name, 0))
			_warning_hits[sign.name] = hits
			if hit_now:
				_warning_hit_total += 1
			_note("Aviso %s dispara: %s (%s)" % [sign.name, "LE DA" if hit_now else "esquivado", _where()])
		if not sign.is_aiming():
			continue
		if not _warning_seen.has(sign.name):
			_warning_seen[sign.name] = true
			_note("Aviso %s apunta (%s)" % [sign.name, _where()])
		if _can_pulse_now() and _in_pulse_range(sign.get_body_rect(), 0.9, _isak.facing):
			_tap(A_PULSE)
			_guard_lock = 4
			_warning_pulses += 1
			_note("defensa: pulso al Aviso %s (%s)" % [sign.name, _where()])
			return true
		# Al bloquearse (no antes: la mira lo seguiria), si el rayo bloqueado le daria quieto, sale de la linea.
		if not sign.is_locked():
			continue
		var seg: Array = sign.get_beam_segment()
		if not WarningSign.segment_hits_rect(seg[0], seg[1], sign.beam_half_width_px + 6.0, me):
			continue
		# Justo antes del disparo (como un jugador que espera al bloqueo): Deslizar hacia donde mira. El dash es
		# invulnerable desde su primer cuadro (0,3 s) y saca a Isak de la linea; el bot vuelve despues a su camino.
		# Tambien andando: con un rayo poco inclinado andar no saca a Isak (es alto). Si el dash lo saca de una
		# repisa, el bot replanifica desde donde cae (siempre hacia donde sigue el camino).
		if sign.get_fire_left() > 0.12 or _isak.is_dashing() \
				or _isak.get_dash_cooldown_left() > 0.0 \
				or GameState.debug_energy < 10.0 or DebugMode.is_engaged():
			continue
		# Hacia donde va (andando, la direccion mantenida; quieto, hacia donde mira), sin meterse en otro enemigo.
		if _enemy_in_dash(signf(_isak.velocity.x) if absf(_isak.velocity.x) > 40.0 else signf(_isak.facing)):
			continue
		_tap(A_DASH)
		_guard_lock = 3
		_warning_dodges += 1
		_note("esquiva el rayo del Aviso %s deslizandose (%s)" % [sign.name, _where()])
		return true
	return false


## Con un Aviso cerca (a su vista + 2 tiles), no se para a rematar enemigos aturdidos: sigue el camino al ritmo del
## validador, que es el que comprueba que su movimiento esquiva los rayos.
func _try_finish(node: Node, rect: Rect2) -> bool:
	for sign: Node in get_tree().get_nodes_in_group(WarningSign.TYPE_GROUP):
		var ws := sign as WarningSign
		if ws.is_aiming() or (not ws.is_defeated() and ws.get_eye_point().distance_to(_isak.global_position) \
				<= (ws.sight_tiles + 2.0) * TILE):
			return false
	return super._try_finish(node, rect)


## Un enemigo peligroso en el tramo del dash (3,5 tiles hacia `dir`, en la fila de Isak).
func _enemy_in_dash(dir: float) -> bool:
	var me: Rect2 = LevelLookup.isak_body_rect(_isak)
	var span := Rect2(me.position.x + (0.0 if dir > 0.0 else -224.0), me.position.y, me.size.x + 224.0, me.size.y)
	for node: Node in _enemies():
		if node is WarningSign or not node.has_method(&"is_dangerous") or not bool(node.call(&"is_dangerous")):
			continue
		if node.has_method(&"get_body_rect") and span.intersects(node.call(&"get_body_rect") as Rect2):
			return true
	return false


# --- Enemigos nuevos del M2 en Kernel (2026-11-12): Grabadora REC, Subida y Refresco ---

const REC_DODGE_S: float = 0.25
const POST_DODGE_S: float = 0.3
## Salto 0,2 s antes del refresco: con la banda de 1 fila los pies estan > 64 px por encima entre los 0,075 y los
## 0,68 s del salto, y el refresco dura 0,4 s (de 0,2 a 0,6).
const BAND_DODGE_S: float = 0.2
var _rec_pulses: int = 0
var _rec_dodges: int = 0
var _post_dodges: int = 0
var _band_dodges: int = 0
var _m2_hit_total: int = 0
var _m2_hits: Dictionary = {}
var _rec_seen: Dictionary = {}


## Golpes recibidos de los tres (se apuntan en el log al cambiar).
func _watch_m2_hits() -> void:
	for node: Node in _enemies():
		if not (node is RecRecorder or node is UploadCloud or node is RefreshSpinner):
			continue
		var hits: int = int(node.call(&"get_hit_count"))
		if hits != int(_m2_hits.get(node.name, 0)):
			_m2_hits[node.name] = hits
			_m2_hit_total += 1
			_note("%s LE DA a Isak (%s)" % [node.name, _where()])


## Deslizar hacia `dir` si se puede (invulnerable 0,3 s desde el primer cuadro).
func _dodge_dash(dir: float, why: String) -> bool:
	if dir == 0.0 or _isak.is_dashing() or _isak.get_dash_cooldown_left() > 0.0 or GameState.debug_energy < 10.0 \
			or DebugMode.is_engaged() or _isak.is_compressed() or not _isak.is_on_floor():
		return false
	if _enemy_in_dash(dir):
		return false
	_tap(A_DASH)
	_guard_lock = 3
	_note("esquiva %s deslizandose (%s)" % [why, _where()])
	return true


## Grabadora REC: los pulsos que la aturden mientras graba los pone el camino (tools/rec_model.py); un pulso de mas
## al final de una espera de fase retrasaria la salida (la pose del pulso) y rompia el cruce de los rayos del Tramo 2
## del 2-1k. La defensa solo actua con la Repeticion en marcha (o a punto de salir) cerca de Isak: pulso si esta al
## alcance; si no, se desliza alejandose de ella.
func _guard_recorders() -> bool:
	var me: Rect2 = LevelLookup.isak_body_rect(_isak)
	for node: Node in get_tree().get_nodes_in_group(RecRecorder.TYPE_GROUP):
		var rec := node as RecRecorder
		if rec == null or rec.is_defeated() or rec.is_stunned():
			continue
		if rec.is_recording() and not _rec_seen.has(rec.name):
			_rec_seen[rec.name] = true
			_note("Grabadora %s graba a Isak (%s)" % [rec.name, _where()])
		if rec.is_recording() and _in_wait_step() and _can_pulse_now() and _isak.is_on_floor() \
				and _in_pulse_range(rec.get_body_rect(), 0.9, _isak.facing):
			# Quieto en una espera y grabado: pulso ya (lo que hace el camino; el bot llega a la espera con otro
			# desfase y la Repeticion le saldria antes del paso de pulso).
			_tap(A_PULSE)
			_guard_lock = 4
			_rec_pulses += 1
			_note("defensa: pulso a la Grabadora %s que graba la espera (%s)" % [rec.name, _where()])
			return true
		if not rec.is_playing():
			continue
		var ghost: Rect2 = rec.get_ghost_rect()
		var vel: Vector2 = rec.get_ghost_velocity()
		if ghost.size == Vector2.ZERO:
			# Aun no se mueve («▶» en el punto de inicio): la amenaza es ese punto, si sale en menos de 0,6 s.
			var points: PackedVector2Array = rec.get_record_points()
			if points.is_empty() or rec.get_play_left() > 0.6:
				continue
			ghost = Rect2(points[0] - Vector2(20.0, 36.0), Vector2(40.0, 72.0))
			vel = Vector2.ZERO
		var ahead: Rect2 = Rect2(ghost.position + vel * REC_DODGE_S, ghost.size).merge(ghost)
		if not ahead.grow(TILE).intersects(me):
			continue
		if _can_pulse_now() and _isak.is_on_floor() and _in_pulse_range(rec.get_body_rect(), 0.9, _isak.facing):
			_tap(A_PULSE)
			_guard_lock = 4
			_rec_pulses += 1
			_note("defensa: pulso a la Grabadora %s con su Repeticion encima (%s)" % [rec.name, _where()])
			return true
		if not ahead.grow(8.0).intersects(me):
			continue
		var away: float = signf(me.get_center().x - ghost.get_center().x)
		if away == 0.0:
			away = -signf(vel.x) if vel.x != 0.0 else signf(_isak.facing)
		# Solo si el dash no lo saca de la repisa (2-3k: caia de la tarjeta de la fila 85 y la Repeticion le daba).
		var feet: Vector2 = _isak.global_position
		if _walkable(feet.x, feet.x + away * DASH_PX, feet.y) \
				and _dodge_dash(away, "la Repeticion de la Grabadora %s" % rec.name):
			_rec_dodges += 1
			return true
	return false


const DASH_PX: float = 192.0


## El paso en curso es una espera (quieto en su celda).
func _in_wait_step() -> bool:
	if _step_index < 0 or _step_index >= _steps.size():
		return false
	return String(_steps[_step_index].get("action", "")).begins_with("wait")


## Subida: una publicacion que cae sobre la columna de Isak y llega en POST_DODGE_S -> deslizar hacia donde va.
func _guard_uploads() -> bool:
	var me: Rect2 = LevelLookup.isak_body_rect(_isak)
	for node: Node in get_tree().get_nodes_in_group(UploadCloud.TYPE_GROUP):
		var cloud := node as UploadCloud
		if cloud == null or not cloud.is_post_falling():
			continue
		var post: Rect2 = cloud.get_post_rect()
		if post.size == Vector2.ZERO or post.end.x < me.position.x - 4.0 or post.position.x > me.end.x + 4.0:
			continue
		if post.end.y > me.position.y + 4.0:
			continue
		var gap: float = me.position.y - post.end.y
		var speed: float = maxf(cloud.get_post_velocity().y, 1.0)
		if gap / speed > POST_DODGE_S:
			continue
		var dir: float = signf(_isak.velocity.x) if absf(_isak.velocity.x) > 40.0 else signf(_isak.facing)
		if _dodge_dash(dir, "la publicacion de la Subida %s" % cloud.name) \
				or _dodge_dash(-dir, "la publicacion de la Subida %s (al reves)" % cloud.name):
			_post_dodges += 1
			return true
	return false


## Refresco: de pie en su banda con el refresco a punto de empezar -> deslizar hacia el borde mas cercano si queda a
## un dash (3 tiles); si no, un salto (sale de la banda en la cumbre).
func _guard_refreshes() -> bool:
	var me: Rect2 = LevelLookup.isak_body_rect(_isak)
	for node: Node in get_tree().get_nodes_in_group(RefreshSpinner.TYPE_GROUP):
		var sp := node as RefreshSpinner
		if sp == null or sp.is_defeated() or sp.is_stunned() or not sp.is_warning():
			continue
		var band: Rect2 = sp.get_band_rect()
		if not band.intersects(me):
			continue
		var left: float = sp.get_warn_left()
		if left > BAND_DODGE_S or left <= 0.0:
			continue
		var to_left: float = me.end.x - band.position.x
		var to_right: float = band.end.x - me.position.x
		# Primero hacia donde va (o mira): un dash hacia atras lo saca de la tarjeta (2-2k, Tramo 4).
		var going: float = signf(_isak.velocity.x) if absf(_isak.velocity.x) > 40.0 else signf(_isak.facing)
		for dir: float in [going, -going]:
			var dist: float = to_right if dir > 0.0 else to_left
			if dist <= TILE * 3.0 and _dodge_dash(dir, "el refresco de %s" % sp.name):
				_band_dodges += 1
				return true
		if _isak.is_on_floor() and _isak.can_jump():
			_tap(A_JUMP)
			_guard_lock = 3
			_band_dodges += 1
			_note("salta ante el refresco de %s (%s)" % [sp.name, _where()])
			return true
	return false


func _pulse_done(kind: String, node: Node, s: Dictionary) -> bool:
	if kind == "rec_recorder":
		return node is RecRecorder and ((node as RecRecorder).is_stunned() or (node as RecRecorder).is_defeated())
	return super._pulse_done(kind, node, s)


## Defensa del enjambre: un clon peligroso que se acerca por la fila de Isak al alcance del pulso -> pulso.
func _guard() -> void:
	if _kernel_world == 2 and is_instance_valid(_level):
		_watch_m2_hits()
	if _guard_lock == 0 and _guard_warnings():
		return
	if _kernel_world == 2 and _has_control() and is_instance_valid(_level) and _guard_lock == 0:
		if _guard_recorders() or _guard_uploads() or _guard_refreshes():
			return
	if _kernel_world == 2 and _has_control() and _can_pulse_now() and is_instance_valid(_level) and _guard_lock == 0:
		for zone: Node in _level.get_node(^"Objects").get_children():
			if not zone is CloneZone:
				continue
			for clone: Node in zone.get_children():
				# Tambien el aturdido que esta a punto de despertarse junto a Isak (2-2k: Isak esperaba el compas de la
				# Historia de pie junto a un clon aturdido y este le dio al despertar).
				if not clone is VideoClone or not ((clone as VideoClone).is_dangerous() \
						or (clone as VideoClone).is_anticipating()):
					continue
				var rect: Rect2 = (clone as VideoClone).get_body_rect()
				if absf(rect.get_center().y - (_isak.global_position.y - 32.0)) > TILE:
					continue
				var toward: float = signf(rect.get_center().x - _isak.global_position.x)
				# Despegando hacia una Historia (2-2k): un pulso con el clon aun lejos retrasa el salto y la tarjeta
				# se apaga; solo si ya esta encima.
				if _jumping and not _in_pulse_range(rect, 0.5, _isak.facing):
					continue
				if _in_pulse_range(rect, 0.9, _isak.facing):
					_tap(A_PULSE)
					_guard_lock = 4
					_clone_pulses += 1
					if _clone_pulses == 1 or _verbose:
						_note("defensa: pulso al clon %s (%s)" % [clone.name, _where()])
					return
				if _axis == 0.0 and toward != 0.0 and toward != signf(_isak.facing) and _in_pulse_range(rect, 0.9, toward):
					_tap(A_RIGHT if toward > 0.0 else A_LEFT)
					_guard_lock = 3
					return
	super._guard()


## Golpe al suelo del Mundo 2 (como tools/feed_bot.gd): arrimo a la tarjeta, Debug segun el paso y lo que rompe.
func _pound_step(s: Dictionary) -> bool:
	if _kernel_world != 2:
		return await super._pound_step(s)
	var at: Vector2 = _px(s["at"])
	var x: float = float(s.get("shot", {}).get("x", at.x))
	if s.has("x_px") and not s.has("shot"):
		x = clampf(float(s["x_px"]) + signf(float(s.get("facing", 0))) * FEED_POUND_NUDGE_PX, at.x - TILE * 0.5 + 6.0,
			at.x + TILE * 0.5 - 6.0)
	if DebugMode.is_active() and not bool(s.get("debug", false)):
		await _debug_off()
	elif bool(s.get("debug", false)) and not DebugMode.is_active():
		await _debug_on(s)
	if not await _walk_to(x, at.y):
		return false
	var wait_cd: int = 120
	while wait_cd > 0 and (not _has_control() or _isak.get_ground_pound_cooldown_left() > 0.0):
		await _tick()
		wait_cd -= 1
	if bool(s.get("air", false)):
		await _press_jump()
		var rise: int = 60
		while rise > 0 and (_isak.is_on_floor() or _isak.velocity.y < 0.0):
			await _tick()
			rise -= 1
		_release_jump()
	Input.action_press(A_DOWN)
	var started: bool = await _wait_until(func() -> bool: return _isak.is_ground_pounding(),
		float(s.get("hold_s", 0.35)) + 1.0)
	Input.action_release(A_DOWN)
	if not started:
		_note("paso %d: el golpe al suelo no sale (%s; %s)" % [_step_index, String(_isak.ground_pound_denial()), _where()])
		return false
	_pounds += 1
	await _wait_until(func() -> bool: return not _isak.is_ground_pounding() and _has_control() and _isak.is_on_floor(), 3.0)
	var intact: PackedStringArray = []
	for id: Variant in s.get("breaks", []):
		var node: Node = _object(String(id))
		if node == null:
			continue
		var done: bool = (node.has_method(&"is_broken") and node.call(&"is_broken")) \
			or (node.has_method(&"is_solid") and not node.call(&"is_solid"))
		if not done:
			intact.append(String(id))
	if _verbose:
		_note("golpe al suelo %d en %s" % [_pounds, _where()])
	if not intact.is_empty():
		_note("paso %d: el golpe no rompe %s" % [_step_index, ", ".join(intact)])
		return false
	return true


## Un golpe al suelo de pie sobre la fragil ya hizo la caida del camino (como tools/feed_bot.gd).
func _jump(s: Dictionary, action: String) -> bool:
	if _kernel_world == 2 and action == "fall" and _isak.is_on_floor() and absf(_isak.global_position.y - _px(s["to"]).y) < 4.0 \
			and absf(_px(s["from"]).y - _px(s["to"]).y) > 4.0:
		return await _walk_to(_px(s["to"]).x, _px(s["to"]).y)
	return await super._jump(s, action)


## Aviso (Kernel M1): en el aire no se esquiva (el bot no se desliza en un salto), asi que, como un jugador, no
## despega con un Aviso a punto de disparar: espera quieto en el despegue al disparo (la defensa se desliza
## entonces si el rayo le daria) y despues salta. Maximo 1,5 s.
func _wait_warning_shot(action: String) -> void:
	if action == "fall":
		return
	var waited: int = 0
	while waited < 90:
		var pending: bool = false
		for node: Node in get_tree().get_nodes_in_group(WarningSign.TYPE_GROUP):
			var sign := node as WarningSign
			if sign != null and sign.is_aiming():
				pending = true
		if not pending:
			if waited > 0:
				_note("espera al disparo del Aviso antes de saltar (%.2f s; %s)" % [waited / 60.0, _where()])
			return
		_set_axis(0.0)
		await _tick()
		waited += 1


## Terminal con cuenta (countdown_s): quieto hasta que la cuenta termina.
func _wait_step(s: Dictionary) -> bool:
	var target: Dictionary = s.get("target", {})
	if String(target.get("type", "")) != "exit_terminal":
		return await super._wait_step(s)
	var terminal := _object(String(target.get("id", ""))) as ExitTerminal
	var at: Vector2 = _px(s["at"])
	if not await _walk_to(at.x, at.y):
		return false
	if terminal == null:
		await _wait_s(float(s.get("seconds", 0.0)))
		return true
	var counting: bool = await _wait_until(func() -> bool: return terminal.get_state() >= ExitTerminal.State.COUNTDOWN, 1.5)
	var ok: bool = await _wait_until(func() -> bool: return terminal.get_state() >= ExitTerminal.State.BOOT,
		float(s.get("seconds", 3.0)) + 2.0)
	if ok:
		_terminal_frames = _play_frames
	_note("terminal %s: cuenta %s y %s (%s)" % [target.get("id", "?"), "empezada" if counting else "SIN EMPEZAR",
		"terminada" if ok else "SIN TERMINAR", _where()])
	return ok



## Dash aereo con salto «en el sitio» (jump.speed stand) del Mundo 2 (2-3k, patron 13 del Tramo 3: de una Historia a
## la fragil): el bot del 1-3 toma carrerilla (26 px hacia atras) y salta andando, y la Historia se apaga antes de
## despegar. Aqui salta donde esta (si esta junto al despegue), en vertical, y desliza a los dash_after_s del camino.
func _dash_step(s: Dictionary) -> bool:
	var dir: float = float(s.get("dir", 1))
	var stand: bool = String((s.get("jump", {}) as Dictionary).get("speed", "")) == "stand"
	if _kernel_world != 2 or not bool(s.get("air", false)) or not stand or not _isak.is_on_floor() \
			or absf(_isak.global_position.x - float(s.get("takeoff_x_px", _isak.global_position.x))) > 28.0:
		return await super._dash_step(s)
	var to: Vector2 = _px(s["to"])
	if DebugMode.is_active():
		await _debug_off()
	if not await _wait_dash_ready():
		return false
	_set_axis(0.0)
	await _press_jump()
	var frames: int = roundi(float(s.get("dash_after_s", 0.2)) * 60.0)
	var held: int = 0
	while held < frames:
		_set_axis(0.0)
		await _tick()
		if not get_tree().paused:
			held += 1
	_set_axis(dir)
	_tap(A_DASH)
	var started: bool = await _wait_until(func() -> bool: return _isak.is_dashing(), 0.1)
	_release_jump()
	if not started:
		_note("paso %d: el dash no sale (%s; %s)" % [_step_index, String(_isak.dash_denial()), _where()])
		_set_axis(0.0)
		return false
	_dashes += 1
	var budget: int = 60 * 3
	var left_floor: bool = false
	while budget > 0:
		await _tick()
		budget -= 1
		if _isak.is_dead():
			return false
		if not _isak.is_on_floor():
			left_floor = true
		elif left_floor and not _isak.is_dashing():
			break
		_set_axis(dir if _isak.is_dashing() else 0.0)
	_set_axis(0.0)
	var ok: bool = _isak.is_on_floor() and absf(_isak.global_position.y - to.y) < ROW_TOL
	_note("dash %d (aereo, en el sitio): llega a %s" % [_dashes, _where()])
	return ok


## Sticker del Mundo 4 en Kernel (tanda K5: persigue x1,15). El bot del chat espera en la x del camino a que llegue
## y, si al pulsar no lo tiene al alcance, vuelve a la x del camino mirando hacia donde dice el camino: con el
## Sticker mas rapido eso le daba tiempo a inflarse y explotar por detras (4-1k, Piso 2). Aqui: si duerme, se acerca
## hasta despertarlo; despues se gira hacia el y espera a que se infle o entre al alcance; si se infla (quieto) fuera
## del alcance, se acerca hasta tenerlo; y pulsa como el bot del chat.
func _sticker_pulse_now(sticker: Sticker) -> bool:
	if sticker.is_stunned() or sticker.is_defeated() or sticker.is_exploded():
		return await super._sticker_pulse_now(sticker)
	var dir: float = signf(sticker.get_body_rect().get_center().x - _isak.global_position.x)
	if dir == 0.0:
		dir = _isak.facing
	if sticker.get_state() == Sticker.STATE_SLEEP:
		_set_axis(dir)
		await _wait_until(func() -> bool: return sticker.get_state() != Sticker.STATE_SLEEP, 1.5)
		_set_axis(0.0)
	await _face(dir)
	await _wait_until(func() -> bool:
		return sticker.is_inflating() or sticker.is_stunned() or sticker.is_defeated() \
			or _in_pulse_range(sticker.get_body_rect(), 0.9, dir), 3.0)
	if sticker.is_inflating() and not _in_pulse_range(sticker.get_body_rect(), 0.9, dir):
		_set_axis(dir)
		await _wait_until(func() -> bool:
			return _in_pulse_range(sticker.get_body_rect(), 0.8, dir) or not sticker.is_inflating(), 0.4)
		_set_axis(0.0)
	return await super._sticker_pulse_now(sticker)


## Pulso con Isak comprimido (Mundo 4 en Kernel, tanda K5): comprimido no hay pulso (Isak.can_pulse) y el camino del
## 4-3k pulsa al Troll que acecha en la madrugada nada mas aterrizar de un Filo, que termina comprimido: primero pide
## el tamaño (si un techo no lo deja, sigue igual tras 0,6 s) y despues pulsa como siempre.
func _pulse_step(s: Dictionary) -> bool:
	if _isak.is_compressed():
		_set_axis(0.0)
		if not _isak.is_uncompress_pending():
			_tap(A_PINCH)
		await _wait_until(func() -> bool: return not _isak.is_compressed(), 0.6)
	return await super._pulse_step(s)


## Tras un dash que esquiva el rayo de un Aviso, Isak puede quedar MAS ADELANTE del camino (cae de una repisa hacia
## donde sigue): si el replanificado de siempre (hacia atras) no encuentra paso, se busca hacia delante (hasta 8
## pasos) uno cuyo origen este en la fila de Isak y a su alcance andando.
func _replan(failed: int) -> int:
	var best: int = await super._replan(failed)
	if best >= 0 or _warning_dodges == 0 or not _has_control():
		return best
	var pos: Vector2 = _isak.global_position
	for j: int in range(failed + 1, mini(failed + 9, _steps.size())):
		var s: Dictionary = _steps[j]
		var origin: Vector2 = _px(s["from"]) if s.has("from") else (_px(s["at"]) if s.has("at") else Vector2.INF)
		if origin == Vector2.INF or absf(origin.y - pos.y) > ROW_TOL or not _walkable(pos.x, origin.x, pos.y):
			continue
		_note("replanifica hacia delante tras el rayo del Aviso: sigue desde el paso %d (%s)" % [j, _where()])
		if s.has("from") and not await _walk_to(origin.x, origin.y):
			return -1
		return j
	return -1
