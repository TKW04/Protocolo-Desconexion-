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
## Lo lanza tools/play_kernel_bot.gd (uso y argumentos alli).
extends "res://tools/cloud_bot.gd"

const KERNEL_LEVELS: PackedStringArray = ["1-1k", "1-2k", "1-3k"]
const CACHE_LEVELS: Array[StringName] = [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1",
	&"3-2", &"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
	&"6-3", &"6-boss"]

var _kernel_world: int = 1


func _ready() -> void:
	super._ready()
	if OS.get_cmdline_user_args().find("--level") < 0:
		_gallery_level = "1-1k"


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
	return ""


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
	for level: String in KERNEL_LEVELS:
		GameState.unlock_level(StringName(level))
		if level == _gallery_level:
			break
		GameState.mark_level_completed(StringName(level))
	GameState.attention_points = 0
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.get_debug_energy_max()


func _check_level_loaded() -> bool:
	if not super._check_level_loaded():
		return false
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
