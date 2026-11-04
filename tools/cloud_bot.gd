## Bot de La Nube (Mundo 6; paso 9 de docs/propuesta-mundo-6.md §11 y §10.3, 2026-11-03): carga la escena principal
## (scenes/main.tscn, LevelRunner) en el nivel real (--level 6-1; 6-1 por defecto; tambien las salas *_test del
## Mundo 6) y sigue el camino que exporta tools/validate_level.py (formato isak-path/1) con la fisica real y las
## acciones del Input Map, nunca Q ni Esc. Extiende el bot de la tienda (tools/mall_bot.gd: combos, cuentas
## regresivas, tiron), que extiende el del chat, el de la galeria, el del 1-3 y el de la torre.
## Pasos nuevos del Mundo 6:
## - `airplane`: pulso de cara al interruptor Modo Avion desde la x del camino; hecho cuando la zona sin senal se abre.
##   Si el interruptor se esta enfriando (8 s tras cerrarse la zona; el validador no lo modela), espera a que vuelva a
##   estar listo y lo anota.
## - `close_session`: quieto en la celda del camino hasta que el nodo de sesion se cierra. Si la zona se cierra antes
##   (el bot llega tarde), vuelve al interruptor, espera su enfriamiento, lo enciende otra vez y vuelve a esperar.
## - `disconnect_node`: pulsos (o golpes al suelo) hasta desconectar el nodo de servidor; el grande, antes, una
##   Embestida (salto en el sitio, Deslizar hacia el nodo y abajo) que rompe la tapa. Cada golpe empieza solo si da
##   tiempo antes de la onda de datos del nodo.
## - `wait_scroll` y `wait_phase` con clips: los del bot del feed (tools/feed_bot.gd), con el scroll de la banda de la
##   camara por secciones (SectionCamera.scroll; el techo solo cuenta con el scroll en marcha).
## Ademas, la ONDA DE DATOS de los nodos de servidor (que el validador no modela como amenaza con tiempo): de pie
## dentro del alcance de la onda de un nodo conectado que avisa, el bot salta en el sitio (la onda va a ras del suelo,
## 40 px, 0,4 s; el aviso dura 0,15 s).
## Comprobaciones: completa el nivel y vuelve al hub con el en completed_levels; 0 muertes, 0 golpes (ni de la onda),
## 0 contactos con el borde del scroll; todos los nodos del camino desconectados y las sesiones cerradas; duracion
## frente al 40-55 % del objetivo. Progreso: El Vendedor vencido (todo el kit, con la Combinacion; Eco, Notas, Calc y
## la Linterna), 0 puntos de atencion.
## Lo lanza tools/play_cloud_bot.gd (uso y argumentos alli).
extends "res://tools/mall_bot.gd"

const CLOUD_LEVELS: PackedStringArray = ["6-1", "6-2", "6-3"]
## Margen (s) que el bot quiere antes de la onda de un nodo para empezar un pulso (pose 0,33 s).
const WAVE_PULSE_LEAD_S: float = 0.55
## Margen a cada lado de la onda de un nodo con el que la defensa salta (px).
const WAVE_GUARD_PX: float = 96.0
## Margen (s) para la Embestida (salto, dash, caida y pose de aterrizaje).
const WAVE_RAM_LEAD_S: float = 1.7
## Cuadros que se mantiene el salto que esquiva la onda (salto entero).
const WAVE_JUMP_FRAMES: int = 26
## Antes del clip siguiente de una Copia de Feed con rayo, segundos con los que el bot sale andando de su espera.
const RAY_LEAD_S: float = 0.45
## Scroll (como tools/feed_bot.gd).
const SCROLL_HEAD_MARGIN_PX: float = 8.0
const SCROLL_EXTRA_PX: float = 24.0
const SCROLL_WAIT_SLACK_S: float = 8.0

var _edge_hits: int = 0
var _edge_connected: Isak
var _world_clock: float = 0.0
var _path_offset: float = NAN
var _scroll_waits: int = 0
var _scroll_late: int = 0
var _skip_index: int = -1
## Mundo 6.
var _last_airplane: Dictionary = {}
var _airplane_on: int = 0
var _cooldown_waits: int = 0
var _cooldown_wait_s: float = 0.0
var _zone_retries: int = 0
var _sessions_closed: PackedStringArray = []
var _nodes_off: PackedStringArray = []
var _node_hits: int = 0
var _wave_dodges: int = 0
var _wave_hits: int = 0
var _wave_jump: int = 0
var _wave_watched: Dictionary = {}
## Esperas de fase de una Copia de Feed con rayo que el bot alarga hasta que el rayo cae.
var _ray_late: int = 0
var _ray_dodges: int = 0
var _card_runs: int = 0
## --late-zone: tras encender el primer interruptor deja cerrarse la zona y lo enciende otra vez (prueba del enfriamiento).
var _late_zone: bool = false


func _ready() -> void:
	super._ready()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_late_zone = args.has("--late-zone")
	if args.find("--level") < 0:
		_gallery_level = "6-1"


func _level_problem() -> String:
	if _profile != "frugal":
		return "el bot de La Nube solo tiene el perfil frugal"
	var file: String = "res://data/levels/%s.json" % _gallery_level
	if not CLOUD_LEVELS.has(_gallery_level) and not _gallery_level.ends_with("_test"):
		return "nivel desconocido: %s (usa --level 6-1 o una sala *_test del Mundo 6)" % _gallery_level
	if not FileAccess.file_exists(file):
		return "el %s aun no existe (data/levels/%s.json)" % [_gallery_level, _gallery_level]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary or int((data as Dictionary).get("world", 0)) != 6:
		return "el %s no es un nivel del Mundo 6" % _gallery_level
	_target_s = float((data as Dictionary).get("target_duration_s", 0.0))
	return ""


func _is_test_room() -> bool:
	return not CLOUD_LEVELS.has(_gallery_level)


func _bot_label() -> String:
	return "play_cloud_bot (%s)" % _gallery_level


func _path_cache_file() -> String:
	return "user://cloud_bot_path_%s.json" % _gallery_level


## Quien acaba de vencer a El Vendedor (y, para el 6-2 y el 6-3, de completar los niveles anteriores del Mundo 6),
## con 0 puntos de atencion.
func _setup_progress() -> void:
	GameState.reset_progress()
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC, GameState.ALLY_LINTERNA]:
		GameState.meet_ally(ally)
	var abilities: Array[StringName] = [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
		GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]
	for ability: StringName in abilities:
		GameState.obtained_abilities[ability] = true
		GameState.seen_notices[ability] = true
		GameState.set_ability_unlocked(ability, true)
	GameState.seen_notices[&"combo_5_2"] = true
	for level: StringName in [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1", &"3-2",
			&"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss"]:
		GameState.unlock_level(level)
		GameState.mark_level_completed(level)
	GameState.install_hub_upgrade(UPGRADE_4_6)
	for n: int in range(1, 6):
		GameState.memories[StringName("boss_w%d_l1" % n)] = true
	for level: String in CLOUD_LEVELS:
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
	if not GameState.is_ability_obtained(GameState.ABILITY_COMBO):
		return _fail("el bot empieza el %s sin la Combinacion" % _gallery_level)
	for node: Node in _level.get_node(^"Objects").get_children():
		if node is ServerNode:
			_watch_server(node as ServerNode)
	return true


func _watch_server(server: ServerNode) -> void:
	if _wave_watched.has(server):
		return
	_wave_watched[server] = true
	var label: String = String(server.object_id) if not String(server.object_id).is_empty() else String(server.name)
	server.hit_player.connect(func(damage: float) -> void:
		_wave_hits += 1
		_note("ONDA de %s alcanza a Isak (-%.0f de Sync; %s)" % [label, damage, _where()]))
	server.hit.connect(func(_by: StringName, _remaining: int) -> void: _node_hits += 1)
	server.disconnected.connect(func() -> void: _nodes_off.append(label))


func _check_completed() -> bool:
	var ok: bool = super._check_completed()
	var want_nodes: PackedStringArray = []
	var want_sessions: PackedStringArray = []
	for step: Dictionary in _steps:
		var id: String = String(step.get("target", {}).get("id", ""))
		match String(step.get("action", "")):
			"disconnect_node":
				want_nodes.append(id)
			"close_session":
				want_sessions.append(id)
	_note("NUBE: muertes %d, golpes %d (de la onda %d), contactos con el borde %d, esperas del scroll %d (%d ya pasadas), interruptores %d (enfriamientos esperados %d, %.1f s; zonas repetidas %d), sesiones cerradas %d de %d, nodos desconectados %d de %d (%d golpes validos), Embestidas %d, saltos sobre la onda %d, rayos de Copia de Feed esperados %d / esquivados %d, dashes %d; energia minima %.0f" % [
		_deaths, _hits, _wave_hits, _edge_hits, _scroll_waits, _scroll_late, _airplane_on, _cooldown_waits,
		_cooldown_wait_s, _zone_retries, _sessions_closed.size(), want_sessions.size(), _nodes_off.size(),
		want_nodes.size(), _node_hits, _rams, _wave_dodges, _ray_late, _ray_dodges, _dashes, _min_energy])
	if not ok:
		return false
	if _hits > 0:
		return _fail("Isak recibe %d golpe(s) (el camino no tiene ninguno)" % _hits)
	if _edge_hits > 0:
		return _fail("Isak toca el borde del scroll %d vez/veces" % _edge_hits)
	for id: String in want_nodes:
		if not _nodes_off.has(id):
			return _fail("el nodo de servidor %s no queda desconectado" % id)
	for id: String in want_sessions:
		if not _sessions_closed.has(id):
			return _fail("el nodo de sesion %s no queda cerrado" % id)
	return true


## Hub tras un nivel de La Nube: llegada por el vortice; la carpeta M6 sigue abierta.
func _hub() -> bool:
	var hub: HubRoom = _runner.get_hub()
	var limit: int = _frame + 60 * 10
	while _frame < limit and not hub.has_arrived():
		await _tick()
	if not hub.has_arrived():
		return _fail("Isak no llega al hub por el vortice")
	_shot("20_hub")
	await _wait_frames(6)
	var m6: Dictionary = HubWorlds.world(&"m6")
	_note("hub: carpeta M6 %s; %s completado %s" % [String(HubWorlds.folder_state(m6)), _gallery_level,
		GameState.is_level_completed(StringName(_gallery_level))])
	return true


# --- Servicios de cada cuadro ---

func _refresh() -> void:
	super._refresh()
	if _isak != null and _edge_connected != _isak:
		_edge_connected = _isak
		_isak.scroll_edge_hit.connect(func(damaged: bool) -> void:
			_edge_hits += 1
			_note("CONTACTO con el borde del scroll (%s; dano %s; Sync %.0f)" % [_where(), damaged, GameState.sync_rate]))


func _tick(guard: bool = true) -> void:
	await super._tick(guard)
	if _play_started and _runner != null and not get_tree().paused and not _runner.is_in_hub():
		_world_clock += WorldTime.scaled_delta(1.0 / 60.0)


## Defensa: la onda de datos de un nodo de servidor que avisa con Isak de pie en su alcance -> salto en el sitio
## (como un jugador). Despues, la de la tienda.
func _guard() -> void:
	_wave_guard()
	if _wave_near():
		return
	super._guard()


## Con la onda de un nodo a punto de salir y Isak en su alcance, la defensa de la tienda no remata ni pulsa: la pose
## del laser o del pulso le quita el control y no saltaria la onda (2026-11-03: golpe de nodo_3 en el 6-1 rematando
## una Copia de Notificacion aturdida).
func _wave_near() -> bool:
	if _isak == null or not is_instance_valid(_level):
		return false
	for node: Node in _level.get_node(^"Objects").get_children():
		var server := node as ServerNode
		if server != null and not server.is_disconnected() and _in_wave(server, 56.0) \
				and _time_to_wave(server) < WAVE_PULSE_LEAD_S + 0.2:
			return true
	return false


func _wave_guard() -> void:
	if _isak == null or not is_instance_valid(_level) or _runner == null or _runner.is_in_hub():
		return
	if _wave_jump > 0:
		_wave_jump -= 1
		if _wave_jump == 0:
			_release_jump()
		return
	if not _has_control() or not _isak.is_on_floor() or _isak.is_dashing() or _isak.is_comboing():
		return
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	for node: Node in _level.get_node(^"Objects").get_children():
		var server := node as ServerNode
		if server == null or server.is_disconnected() or not server.is_warning():
			continue
		# Mas ancho que la onda: andando (corriendo, 2026-11-03: nodo_3 del 6-1) hacia ella, el salto sale antes de
		# entrar.
		if not body.intersects(server.get_wave_rect().grow_individual(WAVE_GUARD_PX, 6.0, WAVE_GUARD_PX, 6.0)):
			continue
		if not _isak.can_jump():
			_note("onda de %s con Isak sin poder saltar (%s; estado %s)" % [server.name, _where(), _isak.get_state_name()])
			return
		Input.action_press(A_JUMP)
		_wave_jump = WAVE_JUMP_FRAMES
		_wave_dodges += 1
		if _verbose:
			_note("salto sobre la onda de %s (%s)" % [server.name, _where()])
		return


## Segundos de mundo hasta que sale la onda del nodo (0 si avisa o esta saliendo; INF desconectado).
func _time_to_wave(server: ServerNode) -> float:
	if server.is_disconnected():
		return INF
	if server.is_warning() or server.is_wave():
		return 0.0
	return maxf(server.get_interval_s() - server.get_wave_s() - float(server.get(&"_t")), 0.0)


## Isak esta (o estara, con `grow`) en el alcance de la onda del nodo.
func _in_wave(server: ServerNode, grow: float = 8.0) -> bool:
	return LevelLookup.isak_body_rect(_isak).intersects(server.get_wave_rect().grow(grow))


## Espera (quieto; la defensa salta la onda) hasta que quedan `lead` segundos antes de la onda del nodo, o Isak no
## esta en su alcance.
func _wait_wave_gap(server: ServerNode, lead: float) -> bool:
	return await _wait_until(func() -> bool:
		return not _in_wave(server) or (_time_to_wave(server) >= lead and _isak.is_on_floor() and _wave_jump == 0 \
			and _has_control()), server.get_interval_s() * 2.0 + 1.0)


# --- Pasos ---

func _do_extra_step(s: Dictionary, action: String) -> bool:
	match action:
		"wait_scroll":
			if _step_index == _skip_index:
				return true
			return await _wait_scroll(s)
		"airplane":
			return await _airplane_step(s)
		"close_session":
			return await _session_step(s)
		"disconnect_node":
			return await _server_step(s)
		"resist_pull":
			# Copias de Tienda (6-3, paso 12): tiran con pull_scale 1,5 y el validador modela la Oferta de siempre
			# (peso 1). Andando contra el tiron real Isak casi no avanza (220 x 0,45 - 90 = 9 px/s); corriendo va a
			# lo que el camino supone andando (360 x 0,45 - 90 = 72 = 220 x 0,6 - 60), asi que el bot corre.
			var dir: float = signf(_px(s["to"]).x - _px(s["from"]).x)
			if _continues(_step_index + 1, dir):
				return await _walk_through(_px(s["to"]).x, _px(s["to"]).y, dir, true)
			return await _walk_to(_px(s["to"]).x, _px(s["to"]).y, true)
	return await super._do_extra_step(s, action)


func _pulse_done(kind: String, node: Node, s: Dictionary) -> bool:
	if kind == "airplane_switch":
		return node is AirplaneSwitch and (node as AirplaneSwitch).is_active()
	return super._pulse_done(kind, node, s)


## Paso `airplane`: espera el enfriamiento si hace falta y enciende el interruptor con el pulso de cara.
func _airplane_step(s: Dictionary) -> bool:
	var id: String = String(s.get("target", {}).get("id", ""))
	var sw := _object(id) as AirplaneSwitch
	if sw == null:
		return _fail("paso %d: no hay interruptor Modo Avion %s" % [_step_index, id])
	_last_airplane[id] = s
	if sw.is_active():
		_note("paso %d: la zona de %s ya esta abierta (quedan %.1f s)" % [_step_index, id, sw.get_time_left()])
		return true
	var at: Vector2 = _px(s["at"])
	if not await _walk_to(_pulse_stand_x(sw, at, float(s.get("x_px", at.x)), float(s.get("facing", 1))), at.y):
		return false
	if sw.is_cooling():
		var started: int = _play_frames
		_cooldown_waits += 1
		var ready: bool = await _wait_until(func() -> bool: return sw.is_ready(), sw.get_cooldown_left() + 2.0)
		_cooldown_wait_s += (_play_frames - started) / 60.0
		_note("interruptor %s enfriandose: espera %.1f s (%s)" % [id, (_play_frames - started) / 60.0,
			"listo" if ready else "SIGUE ENFRIANDOSE"])
		if not ready:
			return false
	if not await _pulse_step(s):
		return false
	_airplane_on += 1
	if _late_zone and _airplane_on == 1:
		# --late-zone (prueba del enfriamiento): deja que la zona se cierre y enciende otra vez el interruptor, que
		# espera su enfriamiento.
		_note("--late-zone: espera a que la zona de %s se cierre (%.1f s) y lo vuelve a encender" % [id, sw.get_time_left()])
		await _wait_until(func() -> bool: return not sw.is_active(), sw.get_time_left() + 1.0)
		return await _airplane_step(s)
	if _verbose:
		_note("Modo Avion %s encendido (%s)" % [id, _where()])
	return true


## Paso `close_session`: quieto en su celda hasta que el nodo de sesion se cierra; si la zona se cierra antes, vuelve
## a encender el interruptor (con su enfriamiento) y lo intenta otra vez.
func _session_step(s: Dictionary) -> bool:
	var id: String = String(s.get("target", {}).get("id", ""))
	var node := _object(id) as SessionNode
	var sw_id: String = String(s.get("switch", ""))
	var sw := _object(sw_id) as AirplaneSwitch
	if node == null or sw == null:
		return _fail("paso %d: sesion %s o interruptor %s inexistente" % [_step_index, id, sw_id])
	var at: Vector2 = _px(s["at"])
	for attempt: int in 3:
		if not await _walk_to(at.x, at.y):
			return false
		_set_axis(0.0)
		var left: float = sw.get_time_left()
		var started: int = _play_frames
		await _wait_until(func() -> bool: return node.is_closed() or not sw.is_active(),
			float(s.get("seconds", 3.0)) + 4.0)
		if node.is_closed():
			_sessions_closed.append(id)
			_note("sesion %s cerrada en %.1f s (zona de %s con %.1f s al llegar)" % [id, (_play_frames - started) / 60.0,
				sw_id, left])
			return true
		_zone_retries += 1
		_note("la zona de %s se cierra antes de cerrar %s (intento %d; %s)" % [sw_id, id, attempt + 1, _where()])
		var air: Dictionary = _last_airplane.get(sw_id, {})
		if air.is_empty():
			return _fail("paso %d: no hay paso del interruptor %s para repetirlo" % [_step_index, sw_id])
		var keep: int = _step_index
		if not await _airplane_step(air):
			return false
		_step_index = keep
	return _fail("paso %d: la sesion %s no se cierra" % [_step_index, id])


## Paso `disconnect_node`: (Embestida a la tapa del grande y) pulsos o golpes al suelo hasta desconectarlo, cada uno
## empezado solo si da tiempo antes de la onda.
func _server_step(s: Dictionary) -> bool:
	var id: String = String(s.get("target", {}).get("id", ""))
	var server := _object(id) as ServerNode
	if server == null:
		return _fail("paso %d: no hay nodo de servidor %s" % [_step_index, id])
	if server.is_disconnected():
		return true
	var at: Vector2 = _px(s["at"])
	var facing: float = float(s.get("facing", 1))
	var how: String = String(s.get("with", "pulse"))
	# Con el pulso va directo a su sitio fuera de la onda (2026-11-04: el centro de la celda del camino puede caer
	# dentro de la onda de 1 tile).
	var first_x: float = at.x
	if how == "pulse" and not bool(s.get("cap", false)):
		first_x = _server_stand_x(server, float(s.get("x_px", at.x)), facing)
	if not await _walk_to(first_x, at.y):
		return false
	if bool(s.get("cap", false)) and server.has_lid():
		for attempt: int in 2:
			if not await _wait_wave_gap(server, WAVE_RAM_LEAD_S):
				return _fail("paso %d: sin hueco entre ondas de %s para la Embestida" % [_step_index, id])
			var dir: float = signf(server.get_node_rect().get_center().x - _isak.global_position.x)
			var ram_step: Dictionary = {"at": s["at"], "ram": {"dir": dir, "x0": _isak.global_position.x,
				"dash_after_s": 0.2, "dash_frames": 1, "land_px": [at.x, at.y]}, "breaks": []}
			if not await _ram_step(ram_step):
				return false
			if not server.has_lid():
				_note("Embestida: tapa de %s rota (%s; energia %.0f)" % [id, _where(), GameState.debug_energy])
				break
			_note("paso %d: la Embestida no rompe la tapa de %s (%s)" % [_step_index, id, _where()])
			if not await _walk_to(at.x, at.y):
				return false
		if server.has_lid():
			return _fail("paso %d: la tapa de %s sigue puesta" % [_step_index, id])
	var stand: float = float(s.get("x_px", at.x)) if how != "pulse" else _server_stand_x(server, float(s.get("x_px", at.x)), facing)
	var tries: int = 0
	while not server.is_disconnected() and tries < int(s.get("hits", 2)) + 4:
		tries += 1
		if absf(_isak.global_position.x - stand) > WALK_TOL or absf(_isak.global_position.y - at.y) > ROW_TOL:
			if not await _walk_to(stand, at.y):
				return false
		if not await _wait_wave_gap(server, WAVE_PULSE_LEAD_S if how == "pulse" else 0.9):
			return _fail("paso %d: sin hueco entre ondas de %s" % [_step_index, id])
		var before: int = server.get_health()
		if how == "pulse":
			await _face(facing)
			await _wait_can_pulse()
			_tap(A_PULSE)
		else:
			_hold(A_DOWN, true)
		await _wait_until(func() -> bool: return server.get_health() < before or server.is_disconnected(), 0.8)
		if how != "pulse":
			_hold(A_DOWN, false)
			await _settle()
	if not server.is_disconnected():
		return _fail("paso %d: %s sigue conectado (vida %d)" % [_step_index, id, server.get_health()])
	if _verbose:
		_note("nodo %s desconectado con %d intento(s) (%s; energia %.0f)" % [id, tries, _where(), GameState.debug_energy])
	return true


# --- Tarjetas con cuenta ---

## De pie sobre una tarjeta con cuenta (la frágil de la banda: cae poco despues de pisarla), el camino la cruza
## andando con poco margen y la aceleracion desde el aterrizaje se lo come: el bot salta antes y corriendo (como un
## jugador: Isak corre por defecto).
## Un tramo andando sobre una tarjeta con cuenta seguido de un salto en la misma direccion: el bot no lo anda; el
## salto despega corriendo desde donde esta (ver _jump).
func _do_step(s: Dictionary) -> bool:
	var act: String = String(s.get("action", ""))
	if act in ["walk", "jump", "dash"] and s.has("from") and s.has("to"):
		if not await _clear_rays_before(s):
			return false
	if String(s.get("action", "")) == "walk" and _on_timed_now() and s.has("from") and s.has("to"):
		var dir: float = signf(_px(s["to"]).x - _px(s["from"]).x)
		var k: int = _step_index + 1
		if k < _steps.size() and String(_steps[k].get("action", "")) == "jump" \
				and float(_steps[k].get("direction", 0)) == dir and _steps[k].get("target_x_px", null) == null:
			_card_runs += 1
			if _verbose:
				_note("paso %d: sobre la tarjeta con cuenta, el salto siguiente despega corriendo (%s)" % [_step_index, _where()])
			return true
	return await super._do_step(s)


func _on_timed_now() -> bool:
	return _isak != null and _isak.is_on_floor() and _on_timed_card(_isak.global_position)


# --- Saltos bajo una tarjeta solida (como tools/feed_bot.gd) ---

const HEAD_PROBE_PX: Vector2 = Vector2(12.0, 40.0)
var _jumping: bool = false


func _jump(s: Dictionary, action: String) -> bool:
	if action == "jump" and _on_timed_now() and s.get("target_x_px", null) == null:
		var dir: float = float(s.get("direction", 1))
		s = s.duplicate(true)
		s["speed"] = "run"
		var tk: float = float(s.get("takeoff_x_px", _isak.global_position.x))
		if (tk - _isak.global_position.x) * dir > 48.0:
			s["takeoff_x_px"] = _isak.global_position.x + dir * 48.0
	_jumping = true
	var ok: bool = await super._jump(s, action)
	_jumping = false
	return ok


func _press_jump() -> void:
	var dir: float = signf(_axis)
	if _jumping and dir != 0.0 and _isak.is_on_floor() \
			and _isak.test_move(_isak.global_transform, Vector2(dir * HEAD_PROBE_PX.x * 2.0, -HEAD_PROBE_PX.y * 1.5)):
		super._set_axis(0.0)
	await super._press_jump()


## Subiendo bajo una tarjeta solida (la frágil de la banda), la direccion espera a que la cabeza pase por su lado.
func _set_axis(a: float) -> void:
	if _jumping and a != 0.0 and _isak != null and not _isak.is_on_floor() and _isak.velocity.y < 0.0 \
			and _isak.test_move(_isak.global_transform, Vector2(signf(a) * HEAD_PROBE_PX.x, -HEAD_PROBE_PX.y)) \
			and not _isak.test_move(_isak.global_transform, Vector2(0.0, -HEAD_PROBE_PX.y)):
		a = 0.0
	if a != 0.0 and _ray_ahead(signf(a)):
		a = 0.0
	super._set_axis(a)


## Andando hacia un rayo de una Copia de Feed que avisa o cae (2026-11-04: tres a la vez), el bot se para antes de
## entrar (como un jugador que ve las lineas); si ya esta dentro de uno, sigue para salir.
func _ray_ahead(dir: float) -> bool:
	if _isak == null or not _isak.is_on_floor() or not is_instance_valid(_level):
		return false
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	var ahead := Rect2(body.position + Vector2(dir * 40.0, 0.0), body.size)
	var hits_now: bool = false
	var hits_ahead: bool = false
	for video: Node in _ray_videos():
		for bell: AlarmBell in (video as AutoplayVideo).get_ray_bells():
			if not (bell.is_warning() or bell.is_wave()):
				continue
			var rect: Rect2 = bell.get_wave_rect()
			if body.grow(4.0).intersects(rect):
				hits_now = true
			elif ahead.intersects(rect):
				hits_ahead = true
	return hits_ahead and not hits_now


## X de los pies (por el lado del nodo del camino) desde la que el pulso (centrado en el celular, pulse_radius_px)
## alcanza el nodo mirando a `facing`:
## la del camino si alcanza; si no, la mas cercana a ella sin pegarse al nodo. Hallazgo del paso 9: el camino de
## nodos_test pulsa desde 3 tiles (fuera del radio real).
## Siempre FUERA de la onda del nodo (2026-11-04, como el plan de tools/world6_model.py, server_pulse_shot): un
## jugador no pulsa desde dentro de la onda; si el pulso real no llegara desde fuera, el paso falla.
func _server_stand_x(server: ServerNode, path_x: float, facing: float) -> float:
	var rect: Rect2 = server.get_node_rect()
	var wave: Rect2 = server.get_wave_rect()
	var off: float = absf(_isak.pulse_effect_origin.x) * facing
	var reach: float = _isak.abilities.pulse_radius_px - 12.0
	var half: float = _isak.hitbox_size.x * 0.5 + 4.0
	if path_x < rect.get_center().x:
		return clampf(path_x, rect.position.x - reach - off, minf(rect.position.x - half, wave.position.x - half - 2.0))
	return clampf(path_x, maxf(rect.end.x + half, wave.end.x + half + 2.0), rect.end.x + reach - off)


# --- Scroll de la banda (como tools/feed_bot.gd) ---

func _scroll_camera() -> ScrollCamera:
	if _isak == null:
		return null
	var sections: SectionCamera = _isak.get_section_camera()
	if sections != null:
		return sections.scroll if sections.edge_active() else null
	return _isak.get_scroll_camera()


func _next_move(index: int) -> Dictionary:
	var debug: bool = false
	for j: int in range(index, _steps.size()):
		var n: Dictionary = _steps[j]
		var action: String = String(n.get("action", ""))
		if action == "debug_on":
			debug = true
		if n.has("from") and n.has("to"):
			return {"step": n, "index": j, "debug": debug}
		if action == "goal":
			break
	return {}


func _ceiling_needed(move: Dictionary) -> float:
	var n: Dictionary = move.get("step", {})
	if n.is_empty():
		return INF
	var feet: float = minf(_px(n["from"]).y, _px(n["to"]).y)
	# Camara por secciones: al salir de la banda por arriba el techo de carga solo cuenta con los pies dentro
	# (move_ceiling de tools/scroll_model.py): el salto que sale no lo espera.
	var sections: SectionCamera = _isak.get_section_camera() if _isak != null else null
	if sections != null and feet < sections.band().x:
		return INF
	return feet - _isak.hitbox_size.y - SCROLL_HEAD_MARGIN_PX - SCROLL_EXTRA_PX


func _ceiling_needed_chain(move: Dictionary) -> float:
	var need: float = _ceiling_needed(move)
	var guard: int = 8
	while not move.is_empty() and guard > 0 and _on_timed_card(_px(move["step"]["to"])):
		move = _next_move(int(move["index"]) + 1)
		need = minf(need, _ceiling_needed(move))
		guard -= 1
	return need


func _on_timed_card(feet: Vector2) -> bool:
	if not is_instance_valid(_level):
		return false
	for node: Node in _level.get_node(^"Objects").get_children():
		if node is ReminderPlatform and (node as ReminderPlatform).get_card_rect().grow(2.0).has_point(feet + Vector2(0.0, 1.0)):
			return true
	return false


func _ceiling_ok(need: float) -> bool:
	var camera: ScrollCamera = _scroll_camera()
	return camera == null or camera.ceiling_y() <= need


func _wait_scroll(s: Dictionary) -> bool:
	var at: Vector2 = _px(s["at"])
	if absf(_isak.global_position.y - at.y) >= ROW_TOL or absf(_isak.global_position.x - at.x) > TILE * 0.5:
		if not await _walk_to(at.x, at.y):
			return false
	_set_axis(0.0)
	var move: Dictionary = _next_move(_step_index + 1)
	var need: float = _ceiling_needed_chain(move)
	var seconds: float = float(s.get("seconds", 0.0))
	var path_end: float = float(s.get("t_world", 0.0)) + seconds
	var timed: bool = bool(move.get("debug", false)) and not is_nan(_path_offset)
	var start_clock: float = _world_clock
	var arrived_ok: bool = _ceiling_ok(need) and (not timed or _world_clock >= path_end + _path_offset)
	var ok: bool = await _wait_dodging(at, func() -> bool:
		return _ceiling_ok(need) and (not timed or _world_clock >= path_end + _path_offset), seconds + SCROLL_WAIT_SLACK_S)
	_scroll_waits += 1
	if arrived_ok:
		_scroll_late += 1
	if not timed:
		_path_offset = _world_clock - path_end
	if _verbose or not ok:
		var camera: ScrollCamera = _scroll_camera()
		_note("espera del scroll %d (%s): %.2f s (camino %.2f s)%s; techo %.0f, necesita %.0f" % [_step_index,
			String(s.get("reason", "")), _world_clock - start_clock, seconds, " ya pasada al llegar" if arrived_ok else "",
			camera.ceiling_y() if camera != null else NAN, need])
	if not ok:
		_note("paso %d: el techo de carga no deja pasar el movimiento siguiente" % _step_index)
	return ok


## wait_phase de las Copias de Feed (clip_cycle_s): sale cuando el clip llega a su segundo del ciclo; si el paso
## siguiente es un wait_scroll, lo junta (techo y fase desplazada). Sin clips, la de siempre.
func _wait_phase(s: Dictionary) -> bool:
	var clips: Dictionary = s.get("clip_cycle_s", {})
	if clips.is_empty():
		return await super._wait_phase(s)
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
	var ray_after: float = -1.0
	for id: String in clips:
		ref = _object(id)
		if ref != null:
			ref_t = fposmod(float(clips[id]) + shift, period)
			# Rayo de una Copia de Feed: cae en la columna de Isak al empezar el clip. Quieto en la celda de espera (el
			# bot llega con otro desfase que el camino), el rayo lo apunta: el bot sale andando poco antes de que
			# empiece el clip siguiente (RAY_LEAD_S), asi el rayo apunta a una columna que deja atras; si el clip de
			# ahora ya lo apunta, se aparta (_ray_dodge_x).
			# Con varios rayos (Copia de Feed del Mundo 6, 2026-11-04) salir andando al empezar el clip lleva a la
			# columna de un rayo de al lado: el bot sigue la fase del camino, que ya los cuenta (tools/level_plan.py).
			if ref is AutoplayVideo and (ref as AutoplayVideo).get_clip() == AutoplayVideo.CLIP_RAY \
					and (ref as AutoplayVideo).ray_count <= 1:
				ray_after = period - RAY_LEAD_S
				_ray_late += 1
			break
	if ref == null:
		await _wait_s(float(s.get("seconds", 0.0)) + shift)
		return true
	var started: int = _frame
	var idle: Array[bool] = [false]
	var ready := func() -> bool:
		if not _ceiling_ok(need):
			return false
		var t: float = _clip_time(ref)
		if t < 0.0:
			var camera: ScrollCamera = _scroll_camera()
			if camera == null or (camera.get_bottom() - _isak.global_position.y) / TILE < 3.5:
				idle[0] = true
				return true
			return false
		if ray_after >= 0.0:
			# Sale con el rayo ya caido en este clip (antes del siguiente, andando).
			return t >= ray_after and t <= period - 0.2 and not _ray_locked(ref)
		var r: float = fposmod(ref_t - t, period)
		if r > period - LATE_TOL_S:
			r -= period
		return r <= 0.0
	var ok: bool = false
	var limit: int = _frame + int((period * 4.0 + shift + 4.0) * 60.0)
	while _frame < limit:
		var dodge: float = _ray_dodge_x(ref)
		if not is_nan(dodge):
			_ray_dodges += 1
			_note("rayo de %s apuntado a Isak quieto: se aparta a x=%.0f (%s)" % [ref.name, dodge, _where()])
			if not await _walk_to(dodge, at.y):
				return false
			continue
		if ready.call():
			ok = true
			break
		_set_axis(0.0)
		await _tick()
	if idle[0]:
		_note("paso %d: %s aun fuera de la vista (parado): sigue sin esperar su fase" % [_step_index, ref.name])
	elif _verbose or not ok:
		_note("fase de los clips en el paso %d tras %.2f s%s" % [_step_index, (_frame - started) / 60.0,
			" (junta la espera del scroll de %.2f s)" % shift if shift > 0.0 else ""])
	if not ok:
		_note("paso %d: no se encuentra la fase de los clips" % _step_index)
	return ok


## Espera quieto en `at` a que `done` se cumpla (hasta `seconds`); si el rayo de una Copia de Feed apunta a Isak, se
## aparta de su columna y, cuando cae, vuelve a `at`.
func _wait_dodging(at: Vector2, done: Callable, seconds: float) -> bool:
	var limit: int = _frame + int(seconds * 60.0) + 1
	while _frame < limit:
		var moved: bool = false
		for video: Node in _ray_videos():
			var dodge: float = _ray_dodge_x(video)
			if is_nan(dodge):
				continue
			_ray_dodges += 1
			_note("rayo de %s apuntado a Isak quieto: se aparta a x=%.0f (%s)" % [video.name, dodge, _where()])
			if not await _walk_to(dodge, at.y):
				return false
			var bells: Array[AlarmBell] = (video as AutoplayVideo).get_ray_bells()
			await _wait_until(func() -> bool: return bells.all(func(b: AlarmBell) -> bool:
				return not b.is_warning() and not b.is_wave()), 2.0)
			if not await _walk_to(at.x, at.y):
				return false
			limit += 30
			moved = true
			break
		if moved:
			continue
		if done.call():
			return true
		_set_axis(0.0)
		await _tick()
	return bool(done.call())


## Copias de Feed con varios rayos (2026-11-04): antes de un movimiento cuyo recorrido (de los pies de salida a los de
## llegada, con la altura del cuerpo) cruza un rayo que avisa o cae, el bot espera a que caiga (y, si el rayo lo
## apunta quieto, se aparta como en las esperas). El camino ya los cuenta; esto corrige el desfase del bot.
func _clear_rays_before(s: Dictionary) -> bool:
	if _isak == null or not is_instance_valid(_level) or _on_timed_now():
		return true  # sobre una tarjeta que cae no se espera
	var videos: Array[Node] = _ray_videos()
	var a: Vector2 = _px(s["from"])
	var b: Vector2 = _px(s["to"])
	var half: float = _isak.hitbox_size.x * 0.5 + 8.0
	var top: float = minf(a.y, b.y) - _isak.hitbox_size.y - 16.0
	var sweep := Rect2(Vector2(minf(a.x, b.x) - half, top), Vector2(absf(a.x - b.x) + half * 2.0, maxf(a.y, b.y) - top))
	# Saltos y dashes que acaban junto a un nodo de servidor (onda de 1 tile desde el 2026-11-04): no salen si la
	# onda llega antes de aterrizar y apartarse (en el aire no se salta).
	var air: bool = String(s.get("action", "")) != "walk"
	var limit: int = _frame + 240
	while _frame < limit:
		var blocked: bool = false
		if air:
			for node: Node in _level.get_node(^"Objects").get_children():
				var server := node as ServerNode
				if server != null and not server.is_disconnected() \
						and sweep.intersects(server.get_wave_rect().grow(24.0)) \
						and _time_to_wave(server) < float(s.get("duration_s", 1.0)) + 0.5:
					blocked = true
		for video: Node in videos:
			var dodge: float = _ray_dodge_x(video)
			if not is_nan(dodge):
				_ray_dodges += 1
				_note("rayo de %s apuntado a Isak antes del paso %d: se aparta a x=%.0f (%s)" % [video.name, _step_index,
					dodge, _where()])
				if not await _walk_to(dodge, _isak.global_position.y):
					return false
				blocked = true
				break
			for bell: AlarmBell in (video as AutoplayVideo).get_ray_bells():
				if (bell.is_warning() or bell.is_wave()) and sweep.intersects(bell.get_wave_rect()):
					blocked = true
			# Un clip que empieza con Isak en el aire apunta adonde no puede apartarse: el bot espera en el suelo
			# a que empiece (y se aparta del rayo que lo apunta) si el siguiente llega durante el movimiento.
			var vid := video as AutoplayVideo
			var ct: float = _clip_time(vid)
			if ct >= 0.0 and air and (vid.get_view_rect().grow(TILE * 2.0).intersects(sweep)):
				var to_clip: float = vid.get_clip_s() - ct
				if to_clip > 0.0 and to_clip < float(s.get("duration_s", 1.0)) + 0.25:
					blocked = true
		if not blocked:
			break
		_set_axis(0.0)
		await _tick()
	if _isak.global_position.distance_to(a) > TILE * 0.6:
		return await _walk_to(a.x, a.y)
	return true


func _ray_videos() -> Array[Node]:
	var out: Array[Node] = []
	if not is_instance_valid(_level):
		return out
	for node: Node in _level.get_node(^"Enemies").get_children():
		if node is AutoplayVideo and (node as AutoplayVideo).get_clip() == AutoplayVideo.CLIP_RAY \
				and not (node as AutoplayVideo).is_broken():
			out.append(node)
	return out


## El rayo de la Copia de Feed `video` avisa (o cae) sobre Isak.
## Con varios rayos (Copia de Feed del Mundo 6, 2026-11-04), cualquiera de ellos.
func _ray_locked(video: Node) -> bool:
	if not video is AutoplayVideo:
		return false
	for bell: AlarmBell in (video as AutoplayVideo).get_ray_bells():
		if (bell.is_warning() or bell.is_wave()) \
				and LevelLookup.isak_body_rect(_isak).grow(6.0).intersects(bell.get_wave_rect()):
			return true
	return false


## X de los pies (en la misma plataforma) fuera de la columna del rayo de la Copia de Feed `video` si el rayo avisa
## sobre Isak; NAN si no hace falta apartarse.
func _ray_dodge_x(video: Node) -> float:
	if not video is AutoplayVideo or _isak == null or not _isak.is_on_floor():
		return NAN
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	var rects: Array[Rect2] = []
	var rect := Rect2()
	for bell: AlarmBell in (video as AutoplayVideo).get_ray_bells():
		if bell.is_warning():
			rects.append(bell.get_wave_rect())
			if body.grow(6.0).intersects(bell.get_wave_rect()):
				rect = bell.get_wave_rect()
	if not rect.has_area():
		return NAN
	var first: float = signf(body.get_center().x - rect.get_center().x)
	if first == 0.0:
		first = 1.0
	for d: float in [first, -first]:
		var x: float = rect.end.x + body.size.x * 0.5 + 12.0 if d > 0.0 else rect.position.x - body.size.x * 0.5 - 12.0
		var spot := Rect2(Vector2(x - body.size.x * 0.5, body.position.y), body.size).grow(6.0)
		if rects.any(func(r: Rect2) -> bool: return spot.intersects(r)):
			continue
		if _walkable(_isak.global_position.x, x, _isak.global_position.y):
			return x
	return NAN


func _clip_time(node: Node) -> float:
	if node is AutoplayVideo:
		var video := node as AutoplayVideo
		if video.is_broken() or video.is_stunned() or video.get_state() == AutoplayVideo.STATE_IDLE:
			return -1.0
		return video.get_clip_time()
	return -1.0


# --- Copias con mas vida (2026-11-04) ---

## La Copia de Notificacion aguanta 4 disparos: el bot solo la remata si le sobra energia para todos y para lo que
## queda del camino (40); si no, la deja aturdida y sigue (como un jugador que no se para a matarlas todas).
func _try_finish(node: Node, rect: Rect2) -> bool:
	if node is AlertBubble and OptimizedCopy.is_optimized(node):
		var need: float = _isak.abilities.laser_energy_cost * ceilf((node as AlertBubble).get_health()) + 40.0
		if GameState.debug_energy < need:
			return false
	return super._try_finish(node, rect)
