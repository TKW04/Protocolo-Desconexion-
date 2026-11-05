## Bot del jefe Nodo Maestro (paso 17 de docs/propuesta-mundo-6.md §11, 2026-11-04;
## §10.3). Carga la escena principal (scenes/main.tscn, LevelRunner) en la arena
## 6-boss real y pelea con el Isak real pulsando SOLO acciones del Input Map
## (move_left / move_right, move_down, jump, walk, pulse, laser, debug,
## gesture_swipe, gesture_pinch y ui_accept para cerrar las lineas importantes);
## nunca Q ni pause, nunca teletransporta, no toca GameState durante la pelea ni
## llama a la API de dano del jefe. Como los bots de los Mundos 1-5 es REACTIVO:
## una politica por fase que cada cuadro lee la API de MasterNode / BossBase /
## WeakPoint (get_phase, is_window_open, get_core_point, get_replicas,
## get_wave_rect, get_shots, get_real_slot, get_column, are_sectors_lit…).
##
## Geometria (arena 20 x 11; rack de 3 x 6 NO solido en las columnas 8-10): repisas
## bajas de una via en la fila 8 (1-4 y 15-18), repisas de las replicas en la 6
## (2-4 y 15-17) con su nodo de servidor (columnas 3 y 16), suelo en la 10.
## - Fase 1 «Réplicas»: remata las dos Copias de Notificacion (pulso + laser), sube
##   a la repisa de cada replica y la desconecta con dos pulsos (la mas cercana
##   primero, la otra antes de la reconexion); con «SIN RÉPLICA», al suelo junto al
##   nucleo: Debug, pulso que marca, soltar el Debug y laser. Salta la onda de datos.
## - Fase 2 «Espejo»: espera en el centro (entre los dos huecos); en la ventana va al
##   real (el del LED rojo y la cuenta) y golpea; los abanicos los cruza con el dash.
## - Fase 3 «Desfragmentar»: espera fuera de las columnas de datos; con los sectores
##   encendidos, Sismo (Comprimir, salto en el sitio y abajo); con el rack abajo,
##   golpea.
## Perfiles (--profile): ideal (pelea limpia), clumsy (torpe: validation_model de
## data/bosses/master_node.json: ventanas perdidas con early_debug_s de Debug,
## debug_s por ventana y un laser fallado antes de marcar) e idle (quieto: debe
## perder). Accesos (--lap 1|2|3).
## Mide la duracion de la pelea frente a la franja de Caché del ideal (110-170 s,
## §10.3), golpes, muertes, ventanas, pistas de Eco por fase, energia minima, y al
## final: el mensaje sellado msg_6_boss sin guardar, las dos lineas de Eco y la
## llegada al hub por la pagina 3 con 6-boss completado. Usa user://bot_save.json.
## Lo lanza tools/play_boss_bot.gd -- --boss master_node; lo ejecuta
## tests/test_master_node_bot.gd.
## --kernel (tanda K7 de docs/propuesta-kernel.md, paso 32): la arena 6-bossk de Kernel (lap 2 y las variantes de
## kernel_variants) con el progreso de quien llega a Kernel y completa los Mundos 1-5 de Kernel y 6-1k, 6-2k y 6-3k:
## fase 1 con la replica del techo (golpe al suelo en la repisa de una replica para bajarla y pulso desde el suelo),
## fase 2 con dos copias (el real es el del nucleo: get_core_point), fase 3 con el nodo de sesion del sector del
## centro (pulso al interruptor Modo Avion de la repisa de la derecha y quieto en la zona hasta que se cierra, antes del
## Sismo). Comprueba el fragmento 6 (msg_6_boss_f6) sin guardar, la carpeta M6 completada en Kernel y estable (jefe y
## fragmento) y los 6/6 fragmentos con los cinco anteriores. Lo ejecuta tests/test_kernel_boss.gd.
extends Node

signal finished(code: int)

const MAIN_SCENE: String = "res://scenes/main.tscn"
const BOT_SAVE_PATH: String = "user://bot_save.json"
const BOSS_DATA: String = "res://data/bosses/master_node.json"
const LEVEL_DATA: String = "res://data/levels/6-boss.json"
const LEVEL_ID: String = "6-boss"
const SEALED_ID: StringName = &"msg_6_boss"
const UPGRADE_4_6: StringName = &"hub_update_4_6"
const A_LEFT: StringName = &"move_left"
const A_RIGHT: StringName = &"move_right"
const A_DOWN: StringName = &"move_down"
const A_JUMP: StringName = &"jump"
const A_WALK: StringName = &"walk"
const A_PULSE: StringName = &"pulse"
const A_LASER: StringName = &"laser"
const A_DEBUG: StringName = &"debug"
const A_DASH: StringName = &"gesture_swipe"
const A_PINCH: StringName = &"gesture_pinch"
const A_ACCEPT: StringName = &"ui_accept"
const ALL_ACTIONS: Array[StringName] = [A_LEFT, A_RIGHT, A_DOWN, A_JUMP, A_WALK, A_PULSE, A_LASER, A_DEBUG, A_DASH,
	A_PINCH]
const ACCESS_NAMES: Dictionary = {1: "Caché", 2: "Kernel", 3: "Raíz"}
const IDEAL_CACHE_S: Vector2 = Vector2(110.0, 170.0)
const MAX_FIGHT_S: float = 600.0
const MAX_IDLE_S: float = 1200.0
const MAX_AFTER_S: float = 90.0
const LINE_READ_FRAMES: int = 10
const PULSE_RADIUS: float = 96.0
const REACH_MARGIN: float = 12.0
const RECHARGE_BELOW: Dictionary = {"ideal": 45.0, "clumsy": 55.0}
const SERVICE_PX: float = 52.0
const S_FLOOR: StringName = &"floor"
const S_LOW: StringName = &"low"
const S_HIGH: StringName = &"high"
const S_AIR: StringName = &"air"

var _profile: String = "ideal"
var _lap: int = 1
var _kernel: bool = false
var _pounds: int = 0
var _sessions_closed: int = 0
var _session_noted: bool = false
var _lowered: int = 0
var _verbose: bool = false
var _trace: bool = false
var _model: Dictionary = {}
var _boss_cfg: Dictionary = {}

var _runner: LevelRunner
var _level: Node
var _isak: Isak
var _boss: MasterNode
var _tile: float = 64.0
var _floor_y: float = 640.0
var _low_y: float = 512.0
var _high_y: float = 384.0
## Repisas por lado (-1 / +1): x de su borde de fuera y de dentro.
var _low: Dictionary = {}
var _high: Dictionary = {}

var _axis: float = 0.0
var _run: bool = false
var _jump: bool = false
var _down: bool = false
var _debug_hold: bool = false
var _debug_want: bool = false
var _taps: Array[StringName] = []
var _held_taps: Array[StringName] = []
var _debug_tap_cd: int = 0
var _laser_cd: int = 0
var _pulse_cd: int = 0
var _dash_tap_cd: int = 0
var _pinch_cd: int = 0
var _frame: int = 0
var _jumping: bool = false
var _jump_frames: int = 0
var _air: Dictionary = {}
var _quake: int = 0
var _line_key: String = ""
var _line_frame: int = 0
var _hooked: bool = false
var _started: bool = false
var _defeated: bool = false
var _done: bool = false
var _after_frames: int = 0
var _game_over: bool = false
var _win_index: int = -1
var _win_missed: int = 0
var _win_debug_s: float = 0.0
var _recharging: bool = false
var _replica_target: int = -1

var _fight_frames: int = 0
var _hits: int = 0
var _hit_causes: Dictionary = {}
var _deaths: int = 0
var _min_energy: float = INF
var _min_energy_window: float = INF
var _debug_cut_in_window: int = 0
var _was_debug_active: bool = false
var _dashes: int = 0
var _lasers: int = 0
var _pulses: int = 0
var _quakes: int = 0
var _charges: int = 0
var _copy_hits: int = 0
var _hints: Dictionary = {}
var _windows: Dictionary = {}
var _phase_frames: Dictionary = {}
var _eco_lines: int = 0
var _sealed_seen: bool = false
var _log: PackedStringArray = []
var _last_phase: int = 0
var _last_counter: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--profile")
	if at >= 0 and at + 1 < args.size():
		_profile = args[at + 1]
	at = args.find("--lap")
	if at >= 0 and at + 1 < args.size():
		_lap = clampi(int(args[at + 1]), 1, 3)
	_verbose = args.has("--verbose") or args.has("--trace")
	_trace = args.has("--trace")
	_kernel = args.has("--kernel")
	if _kernel:
		_lap = 2
	if not _profile in ["ideal", "clumsy", "idle"]:
		_note("perfil desconocido «%s» (ideal, clumsy, idle)" % _profile)
		_finish(false)
		return
	_boss_cfg = JSON.parse_string(FileAccess.get_file_as_string(BOSS_DATA))
	_model = _boss_cfg.get("validation_model", {})
	var env_path: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	GameState.use_save_path(BOT_SAVE_PATH if env_path.is_empty() else env_path, true)
	GameState.reset_progress()
	GameSettings.use_path("user://tool_settings.cfg")
	_setup_progress()
	EventBus.player_died.connect(func() -> void: _deaths += 1)
	EventBus.rollback_applied.connect(func(_r: Dictionary) -> void: _game_over = true)
	EventBus.charger_used.connect(func(_id: StringName, _a: float) -> void: _charges += 1)
	EventBus.dash_started.connect(func(_d: float) -> void: _dashes += 1)
	EventBus.laser_fired.connect(func(_p: Node2D) -> void: _lasers += 1)
	EventBus.pulse_fired.connect(func(_a: Area2D) -> void: _pulses += 1)
	EventBus.combo_started.connect(func(kind: StringName) -> void:
		if kind == Isak.COMBO_QUAKE:
			_quakes += 1)
	_runner = (load(MAIN_SCENE) as PackedScene).instantiate() as LevelRunner
	_runner.start_level_id = _level_id()
	add_child(_runner)
	_note("perfil %s, acceso %s (vuelta %d)" % [_profile, ACCESS_NAMES[_lap], _lap])


## Progreso de quien acaba de completar el 6-3: Eco, Notas, Calc y la Linterna, las
## siete habilidades, los avisos vistos, la actualizacion del hub, los recuerdos de
## los jefes 1-5 y la fila del Nodo Maestro desbloqueada, en la vuelta pedida.
func _level_id() -> String:
	return "6-bossk" if _kernel else LEVEL_ID


func _setup_progress() -> void:
	GameState.lap = _lap
	if _kernel:
		_setup_kernel_progress()
		return
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC, GameState.ALLY_LINTERNA]:
		GameState.meet_ally(ally)
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
			GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]:
		GameState.obtain_ability(ability)
		GameState.seen_notices[ability] = true
	GameState.seen_notices[&"combo_5_2"] = true
	for id: StringName in [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1", &"3-2",
			&"3-3", &"3-boss"]:
		GameState.unlock_level(id)
		GameState.mark_level_completed(id)
	GameState.install_hub_upgrade(UPGRADE_4_6)
	for id: StringName in [&"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
			&"6-3"]:
		GameState.unlock_level(id)
		GameState.mark_level_completed(id)
	GameState.unlock_level(&"6-boss")
	for n: int in [1, 2, 3, 4, 5]:
		GameState.obtain_memory(StringName("boss_w%d_l1" % n))


# --- Bucle ---

func _physics_process(delta: float) -> void:
	if _done:
		return
	_release_taps()
	_frame += 1
	_refresh()
	if _runner == null:
		return
	_axis = 0.0
	_run = false
	_down = false
	_debug_want = false
	var paused: bool = get_tree().paused
	if is_instance_valid(_level) and _level != null:
		var box := _level.get_node_or_null(^"EcoTextBox") as EcoTextBox
		if box != null:
			_confirm_line(box)
	if _defeated:
		_after_defeat()
		_update_jump()
		_apply_inputs()
		return
	if _game_over:
		_end_game_over()
		return
	if paused or _isak == null or _boss == null:
		_jump = false
		_debug_want = DebugMode.is_active()
		_apply_inputs()
		return
	if _boss.is_fighting():
		if not _started:
			_started = true
			_note("pelea: empieza (%s)" % _boss.get_counter_label())
		_fight_frames += 1
		_phase_frames[_boss.get_phase()] = int(_phase_frames.get(_boss.get_phase(), 0)) + 1
		_measure(delta)
		if _profile != "idle":
			_fight()
		if _trace and _fight_frames % 15 == 0:
			_trace_line()
		if _fight_frames > int(MAX_FIGHT_S * 60.0) and _profile != "idle":
			_note("FALLO: sin golpe final a los %.0f s (fase %d, %s)" % [MAX_FIGHT_S, _boss.get_phase(),
				_boss.get_counter_label()])
			_finish(false)
			return
		if _profile == "idle" and _fight_frames > int(MAX_IDLE_S * 60.0):
			_note("FALLO: quieto sigue vivo a los %.0f s" % MAX_IDLE_S)
			_finish(false)
			return
	_update_jump()
	_apply_inputs()


func _refresh() -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	var level: Node = _runner.get_level() if not _runner.is_in_hub() else null
	if level != _level:
		_level = level
		_isak = null
		_boss = null
		_hooked = false
	if _level == null or not is_instance_valid(_level):
		return
	if _isak == null or not is_instance_valid(_isak):
		_isak = _level.get_node_or_null(^"Isak") as Isak
		if _isak != null:
			_isak.hurt.connect(_on_hurt)
	if not _hooked:
		for node: Node in _all_nodes(_level):
			if node is MasterNode:
				_boss = node as MasterNode
				break
		if _boss != null:
			_hook_boss()


func _hook_boss() -> void:
	_hooked = true
	_tile = World6ObjectsConfig.tile_size()
	_floor_y = _boss.get_floor_y()
	var ab: Dictionary = _boss_cfg.get("arena", {})
	for list_key: String in ["low_shelves", "replica_shelves"]:
		for s: Array in ab.get(list_key, []):
			var x0: float = float(s[0]) * _tile
			var x1: float = float(int(s[0]) + int(s[2])) * _tile
			var side: int = -1 if x0 < 640.0 else 1
			var outer: float = x0 if side < 0 else x1
			var inner: float = x1 if side < 0 else x0
			if list_key == "low_shelves":
				_low[side] = Vector2(outer, inner)
				_low_y = float(s[1]) * _tile
			else:
				_high[side] = Vector2(outer, inner)
				_high_y = float(s[1]) * _tile
	_boss.window_opened.connect(_on_window_opened)
	_boss.window_closed.connect(_on_window_closed)
	_boss.phase_changed.connect(_on_phase_changed)
	_boss.phase_restarted.connect(func(p: int) -> void:
		_note("reaparece: la fase %d vuelve a empezar" % p)
		_reset_phase_state())
	_boss.hit_taken.connect(func(_r: int) -> void:
		var w: Dictionary = _windows.get(_boss.get_phase(), {})
		w["hits"] = int(w.get("hits", 0)) + 1
		_windows[_boss.get_phase()] = w)
	_boss.hint_said.connect(func(p: int, c: int) -> void:
		_hints[p] = c
		if _verbose:
			_note("pista de Eco %d en la fase %d" % [c, p]))
	_boss.copy_hit.connect(func() -> void: _copy_hits += 1)
	_boss.replica_lowered.connect(func(_i: int) -> void:
		_lowered += 1
		if _verbose:
			_note("replica del techo bajada"))
	var sess: SessionNode = _boss.get_sector_session()
	if sess != null:
		sess.closed.connect(func() -> void:
			_sessions_closed += 1
			if _verbose:
				_note("sesion del sector cerrada"))
	_boss.final_blow.connect(_on_final_blow)
	_boss.sealed_collected.connect(func() -> void:
		_sealed_seen = true
		_note("sobre sellado recogido"))


func _on_hurt() -> void:
	_hits += 1
	var cause: String = _guess_cause()
	_hit_causes[cause] = int(_hit_causes.get(cause, 0)) + 1
	_note("golpe a Isak en la fase %d (%s; x %.0f, y %.0f; Sync %.0f)" % [
		_boss.get_phase() if _boss != null else 0, cause, _isak.global_position.x, _isak.global_position.y,
		GameState.sync_rate])


func _guess_cause() -> String:
	if _boss == null:
		return "?"
	var body: Rect2 = LevelLookup.isak_body_rect(_isak).grow(8.0)
	if _boss.get_wave_rect().intersects(body):
		return "onda"
	for s: Dictionary in _boss.get_shots():
		if body.grow(10.0).has_point(s["pos"]):
			return "abanico"
	var col: Dictionary = _boss.get_column()
	if not col.is_empty() and _boss.get_column_rect(int(col["col"])).intersects(body):
		return "columna"
	if _boss.get_phase() == 1:
		return "burbuja"
	return "?"


func _on_window_opened(s: float) -> void:
	_win_index += 1
	_win_missed = 0
	_win_debug_s = 0.0
	_recharging = false
	var p: int = _boss.get_phase()
	var w: Dictionary = _windows.get(p, {})
	w["windows"] = int(w.get("windows", 0)) + 1
	_windows[p] = w
	if _verbose:
		_note("ventana %d de la fase %d (%.1f s; x %.0f; energia %.0f)" % [_win_index, p, s, _isak.global_position.x,
			GameState.debug_energy])


func _on_window_closed() -> void:
	if _verbose:
		_note("ventana cerrada (Debug %.1f s)" % _win_debug_s)


func _on_phase_changed(phase: int) -> void:
	_note("fase %d a los %.1f s (%s; energia %.0f)" % [phase, _fight_s(), _boss.get_counter_label(),
		GameState.debug_energy])
	_reset_phase_state()


func _reset_phase_state() -> void:
	_win_index = -1
	_recharging = false
	_replica_target = -1
	_air = {}
	_quake = 0


func _on_final_blow() -> void:
	_defeated = true
	_after_frames = 0
	_debug_hold = false
	_note("golpe final a los %.1f s de pelea" % _fight_s())


func _measure(delta: float) -> void:
	_last_phase = _boss.get_phase()
	_last_counter = _boss.get_counter_label()
	var e: float = GameState.debug_energy
	_min_energy = minf(_min_energy, e)
	var active: bool = DebugMode.is_active()
	if _boss.is_window_open():
		_min_energy_window = minf(_min_energy_window, e)
		if active:
			_win_debug_s += delta
		if _was_debug_active and not active and e <= GameState.DEBUG_ENERGY_MIN + 0.01:
			_debug_cut_in_window += 1
			_note("el Debug se corta sin energia en una ventana")
	_was_debug_active = active


func _fight_s() -> float:
	return float(_fight_frames) / 60.0


# --- Politica ---

func _fight() -> void:
	if _isak.is_dead() or _isak.is_warping():
		_air = {}
		_quake = 0
		return
	if _isak.is_frozen():
		return
	if _quake > 0:
		_do_quake()
		return
	if _reflex():
		return
	var window: bool = _boss.is_window_open()
	if window and _lost_window():
		return
	if window:
		_strike()
		return
	_debug_off()
	if _isak.is_compressed():
		_unpinch()
		return
	match _boss.get_phase():
		1:
			_phase1()
		2:
			_phase2()
		_:
			_phase3()
	_column_guard()


## No entra en la franja de una columna de datos que avisa o cae (fase 3): se para
## delante hasta que pase.
func _column_guard() -> void:
	var col: Dictionary = _boss.get_column()
	# Kernel: tambien en las repisas (se baja de la del interruptor Modo Avion por el borde de dentro).
	var surf: StringName = _surface()
	if col.is_empty() or _axis == 0.0 or surf == S_AIR or (surf != S_FLOOR and not _boss.kernel_variants):
		return
	var r: Rect2 = _boss.get_column_rect(int(col["col"]))
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	if r.intersects(body):
		return
	var ahead: Rect2 = body.grow_individual(90.0 if _axis < 0.0 else 0.0, 0.0, 90.0 if _axis > 0.0 else 0.0, 0.0)
	if ahead.intersects(r):
		_axis = 0.0


## Ventana que el torpe pierde (validation_model.laps.<n>.windows con 0): Debug
## early_debug_s y nada mas.
func _lost_window() -> bool:
	if _profile != "clumsy":
		return false
	var wins: Array = (_model.get("laps", {}) as Dictionary).get(str(_lap), {}).get("windows", [])
	var p: int = _boss.get_phase() - 1
	if p < 0 or p >= wins.size() or _win_index < 0 or _win_index >= (wins[p] as Array).size():
		return false
	if int((wins[p] as Array)[_win_index]) != 0:
		return false
	var early: Array = _model.get("early_debug_s", [2.0, 2.0, 2.0])
	_want_debug(_win_debug_s < float(early[clampi(p, 0, early.size() - 1)]))
	_goto(S_FLOOR, _isak.global_position.x)
	return true


func _clumsy_debug_s() -> float:
	var list: Array = (_model.get("laps", {}) as Dictionary).get(str(_lap), {}).get("debug_s", [3.0, 3.0, 3.0])
	return float(list[clampi(_boss.get_phase() - 1, 0, list.size() - 1)])


## Reflejos: saltar la onda de datos, cruzar los abanicos con el dash y salir de la
## columna de datos. Verdadero si actua.
func _reflex() -> bool:
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	var on_floor: bool = _surface() == S_FLOOR
	# Onda de datos (fase 1): salta cuando llega.
	var wave: Rect2 = _boss.get_wave_rect()
	# Con el aviso y pegado al rack por el lado de la onda (sale de su borde: no
	# daria tiempo a saltarla al verla salir): se aparta del rack y la salta al
	# llegar (2026-11-04; las Copias de Notificacion mas duras de 3846cccf le dejan
	# ahi al empezar la onda).
	if on_floor and _boss.get_wave_stage() == 1:
		var rack: Rect2 = _boss.get_base_rack_rect()
		var wside: int = _boss.get_wave_side()
		var near: float = (rack.position.x - body.end.x) if wside < 0 else (body.position.x - rack.end.x)
		if near < 140.0 and near > -body.size.x:
			_axis = float(wside)
			_run = true
			return true
	if on_floor and wave.size.x > 0.0:
		var side: int = _boss.get_wave_side()
		var front: float = wave.position.x if side < 0 else wave.end.x
		var gap: float = (body.position.x - front) if side > 0 else (front - body.end.x)
		if gap < 80.0 and gap > -wave.size.x:
			_start_jump()
			_air = {"mode": &"hold", "x": _isak.global_position.x}
			return true
	# Abanicos (fase 2): dash a traves del proyectil que llega a la altura del cuerpo.
	for shot: Dictionary in _boss.get_shots():
		var p: Vector2 = shot["pos"]
		var v: Vector2 = shot["vel"]
		if p.y < body.position.y - 12.0 or p.y > body.end.y + 12.0:
			continue
		var toward: bool = (v.x > 0.0 and p.x < body.get_center().x) or (v.x < 0.0 and p.x > body.get_center().x)
		var dist: float = absf(p.x - body.get_center().x) - body.size.x * 0.5
		if toward and dist < 70.0 and dist > -10.0:
			if _try_dash(-signf(v.x)):
				return true
			if on_floor:
				_start_jump()
				return true
	# Columna de datos (fase 3): fuera de su franja.
	var col: Dictionary = _boss.get_column()
	if not col.is_empty() and not _boss.is_window_open():
		var r: Rect2 = _boss.get_column_rect(int(col["col"]))
		if r.grow(10.0).intersects(body) and on_floor:
			var dir: float = -1.0 if body.get_center().x < r.get_center().x else 1.0
			_axis = dir
			_run = true
			return true
	return false


# --- Fase 1 ---

func _phase1() -> void:
	# Kernel: delante del rack (tras pulsar la replica del techo bajada) con la onda de datos en marcha, no sale por
	# su borde hasta que pase (la onda nace ahi).
	if _boss.kernel_variants and _boss.get_wave_stage() > 0 and _surface() == S_FLOOR:
		var rack: Rect2 = _boss.get_base_rack_rect()
		var body: Rect2 = LevelLookup.isak_body_rect(_isak)
		if body.position.x >= rack.position.x - 8.0 and body.end.x <= rack.end.x + 8.0:
			return
	if _recharge_if_needed():
		return
	var bubble: AlertBubble = _live_bubble()
	if bubble != null:
		_kill_bubble(bubble)
		return
	var ci: int = _boss.get_ceiling_index()
	if ci >= 0 and _boss.is_replica_connected(ci) and not _boss.is_ceiling_lowered():
		_lower_ceiling()
		return
	var target: int = _pick_replica()
	if target < 0:
		_goto(S_FLOOR, _service_x())
		return
	var node_rect: Rect2 = _boss.get_replica_rect(target)
	if target == ci:
		# Bajada (Kernel): desde el suelo, a un lado de la torre, mirandola.
		var fside: float = -1.0 if _isak.global_position.x < node_rect.get_center().x else 1.0
		# Delante del rack (dentro de su ancho): la onda de datos sale de sus bordes hacia fuera.
		var fx: float = node_rect.get_center().x + fside * 64.0
		if not _goto(S_FLOOR, fx):
			return
		_face_x(node_rect.get_center().x)
		if _isak.facing == signf(node_rect.get_center().x - _isak.global_position.x) and _rect_in_pulse(node_rect):
			_try_pulse()
		return
	var side: int = -1 if node_rect.get_center().x < 640.0 else 1
	# De pie en la repisa, del lado de dentro del nodo, mirando al nodo.
	var stand: float = node_rect.end.x + 36.0 if side < 0 else node_rect.position.x - 36.0
	if not _goto(S_HIGH, stand, side):
		return
	_face_x(node_rect.get_center().x)
	if _isak.facing == signf(node_rect.get_center().x - _isak.global_position.x) and _rect_in_pulse(node_rect):
		_try_pulse()


## Kernel: golpe al suelo en la repisa de la replica mas cercana para bajar la del techo.
func _lower_ceiling() -> void:
	var side: int = _side_of(_isak.global_position.x)
	var shelf: Vector2 = _high.get(side, Vector2.ZERO)
	# Por el borde de dentro de la repisa (donde se pulsa su replica): bajo la replica no se puede subir.
	var x: float = shelf.y + float(side) * 28.0
	if not _goto(S_HIGH, x, side):
		return
	_down = true
	if _frame % 30 == 0:
		_pounds += 1


func _pick_replica() -> int:
	if _replica_target >= 0 and _boss.is_replica_connected(_replica_target):
		return _replica_target
	var best: int = -1
	var best_d: float = INF
	for i: int in _boss.get_replicas().size():
		if not _boss.is_replica_connected(i):
			continue
		if i == _boss.get_ceiling_index() and not _boss.is_ceiling_lowered():
			continue
		var d: float = absf(_boss.get_replica_rect(i).get_center().x - _isak.global_position.x)
		if d < best_d:
			best_d = d
			best = i
	_replica_target = best
	return best


func _live_bubble() -> AlertBubble:
	var best: AlertBubble = null
	for node: Node in _all_nodes(_level):
		var b := node as AlertBubble
		if b == null or b.get_state() == AlertBubble.STATE_POPPED or not BossBase.is_phase_node_active(b):
			continue
		if best == null or absf(b.global_position.x - _isak.global_position.x) \
				< absf(best.global_position.x - _isak.global_position.x):
			best = b
	return best


func _kill_bubble(b: AlertBubble) -> void:
	if _surface() != S_FLOOR:
		_goto(S_FLOOR, b.global_position.x)
		return
	var bx: float = b.global_position.x
	var dir: float = signf(bx - _isak.global_position.x)
	if dir == 0.0:
		dir = _isak.facing
	var dist: float = absf(bx - _isak.global_position.x)
	if not b.is_stunned():
		if dist > 120.0:
			_walk_to(bx - dir * 110.0, 10.0)
			return
		if dist < 70.0:
			_axis = -dir
			return
		_face_x(bx)
		if _isak.facing == dir:
			_try_pulse()
		return
	if dist < 70.0:
		_axis = -dir
		return
	_face_x(bx)
	if _isak.facing == dir:
		_try_laser()


# --- Fase 2 ---

func _phase2() -> void:
	if _recharge_if_needed():
		return
	_goto(S_FLOOR, 640.0)


# --- Fase 3 ---

func _phase3() -> void:
	if _boss.is_descending():
		_goto(S_FLOOR, _service_x())
		return
	if not _boss.is_sector_session_closed():
		_close_sector_session()
		return
	if _boss.are_sectors_lit() and _boss.get_sectors_lit_left() > 0.9 and GameState.debug_energy >= 20.0:
		var home: float = _safe_home_x()
		if _goto(S_FLOOR, home):
			_quake = 1
		return
	if _recharge_if_needed():
		return
	_goto(S_FLOOR, _safe_home_x())


## Kernel: el sector del centro solo se enciende con su nodo de sesion cerrado: a la repisa del interruptor Modo
## Avion, pulso con el interruptor listo y quieto (sin pulsar ni saltar: renovaria el nodo) hasta que se cierra.
func _close_sector_session() -> void:
	var sw: AirplaneSwitch = _boss.get_sector_switch()
	var node: SessionNode = _boss.get_sector_session()
	if sw == null or node == null:
		_goto(S_FLOOR, _safe_home_x())
		return
	var col: Dictionary = _boss.get_column()
	if not col.is_empty():
		var cr: Rect2 = _boss.get_column_rect(int(col["col"]))
		var body: Rect2 = LevelLookup.isak_body_rect(_isak)
		if cr.grow(40.0).intersects(body) and _surface() != S_AIR:
			_axis = 1.0 if body.get_center().x >= cr.get_center().x else -1.0
			return
	var sx: float = sw.global_position.x + 0.5 * _tile
	var side: int = _side_of(sx)
	var stand: float = sx + float(side) * 72.0
	if not _goto(S_HIGH, stand, side):
		return
	if sw.is_active():
		if not _session_noted:
			_session_noted = true
		return
	if sw.is_ready():
		_face_x(sx)
		if _isak.facing == signf(sx - _isak.global_position.x):
			_try_pulse()


## Sitio del suelo fuera de las columnas de datos (cerca del rack, del lado del nucleo).
func _safe_home_x() -> float:
	var cols: Array = _boss_cfg.get("arena", {}).get("data_columns", [5, 14, 9])
	for c: int in [11, 7, 12, 6]:
		if not cols.has(c):
			return (float(c) + 0.5) * _tile
	return 736.0


## Sismo: comprimido, salto en el sitio y abajo mantenido al subir.
func _do_quake() -> void:
	_debug_off()
	match _quake:
		1:
			if DebugMode.is_active() or DebugMode.is_engaged():
				return
			if not _isak.is_compressed():
				_pinch()
				return
			if _isak.is_on_floor() and absf(_isak.velocity.x) < 20.0:
				_start_jump()
				_quake = 2
		2:
			if not _isak.is_on_floor() or _jump_frames < 4:
				if _isak.velocity.y > -150.0 or _jump_frames > 6:
					_down = true
				if _isak.is_comboing():
					_quake = 3
				elif _jump_frames > 40:
					_note("el Sismo no sale (%s)" % String(_isak.combo_denial(Isak.COMBO_QUAKE)))
					_quake = 0
			else:
				_quake = 0
		3:
			_down = true
			if not _isak.is_comboing() and _isak.is_on_floor():
				_quake = 0


# --- Ventana ---

## X de servicio en el suelo junto al nucleo, del lado de Isak.
func _service_x() -> float:
	var core: Vector2 = _boss.get_core_point()
	var side: float = 1.0 if _isak.global_position.x >= core.x else -1.0
	if _boss.get_phase() == 2:
		side = 1.0 if core.x < 640.0 else -1.0
	return core.x + side * SERVICE_PX


## Debug -> pulso que marca -> soltar el Debug -> laser, desde el suelo junto al nucleo.
func _strike() -> void:
	var core: WeakPoint = _boss.get_core()
	var at: Vector2 = core.global_position if core != null else _boss.get_core_point()
	var marked: bool = core != null and core.is_marked()
	if _profile == "clumsy":
		_want_debug(_win_debug_s < _clumsy_debug_s() or not marked)
	else:
		_want_debug(not marked)
	if _isak.is_compressed():
		_unpinch()
		return
	if _surface() != S_FLOOR:
		_goto(S_FLOOR, _service_x())
		return
	var sx: float = _service_x()
	if absf(_isak.global_position.x - sx) > 14.0:
		_walk_to(sx, 6.0)
		return
	var dir: float = signf(at.x - _isak.global_position.x)
	if _isak.facing != dir:
		_face_x(at.x)
		return
	if not marked:
		if _profile == "clumsy" and _win_missed < int(_model.get("misses_per_window", 1)):
			if _try_laser():
				_win_missed += 1
			return
		if DebugMode.is_active() and core != null and core.is_enabled():
			_try_pulse()
		return
	if _profile != "clumsy" and DebugMode.is_active():
		return
	_try_laser()


func _rect_in_pulse(r: Rect2) -> bool:
	var dir: float = signf(r.get_center().x - _isak.global_position.x)
	if dir == 0.0:
		dir = _isak.facing
	var o: Vector2 = _isak.global_position + Vector2(36.0 * dir, -56.0)
	var closest := Vector2(clampf(o.x, r.position.x, r.end.x), clampf(o.y, r.position.y, r.end.y))
	return o.distance_to(closest) <= PULSE_RADIUS - REACH_MARGIN


# --- Energia ---

func _recharge_if_needed() -> bool:
	if _recharging:
		if GameState.debug_energy >= GameState.get_debug_energy_max() - 8.0:
			_recharging = false
	elif GameState.debug_energy < float(RECHARGE_BELOW.get(_profile, 45.0)):
		_recharging = true
	if not _recharging:
		return false
	var best: Charger = null
	for node: Node in _all_nodes(_level):
		var c := node as Charger
		if c == null or not c.is_ready():
			continue
		if best == null or absf(c.global_position.x - _isak.global_position.x) \
				< absf(best.global_position.x - _isak.global_position.x):
			best = c
	if best == null:
		return false
	_goto(S_FLOOR, best.global_position.x + _tile * 0.5)
	return true


# --- Movimiento ---

func _surface() -> StringName:
	if _isak == null or not _isak.is_on_floor():
		return S_AIR
	var y: float = _isak.global_position.y
	if absf(y - _low_y) < 10.0:
		return S_LOW
	if absf(y - _high_y) < 10.0:
		return S_HIGH
	return S_FLOOR


func _side_of(x: float) -> int:
	return -1 if x < 640.0 else 1


## Va a la superficie `goal` (en el lado `side` para las repisas) y a `x`. Verdadero
## si ya esta (quieto).
func _goto(goal: StringName, x: float, side: int = 0) -> bool:
	var s: StringName = _surface()
	var ix: float = _isak.global_position.x
	if s == S_AIR:
		_air_control()
		return false
	if side == 0:
		side = _side_of(x)
	var level: Dictionary = {S_FLOOR: 0, S_LOW: 1, S_HIGH: 2}
	var here_side: int = _side_of(ix)
	if s == goal and (goal == S_FLOOR or here_side == side):
		return _walk_to(x, 6.0)
	if s != S_FLOOR and (here_side != side or int(level[s]) > int(level[goal])):
		# Bajar: andar por el borde de dentro de la repisa hasta caer al suelo.
		var shelf: Vector2 = (_high if s == S_HIGH else _low).get(here_side, Vector2(ix, ix))
		var off: float = shelf.y + float(here_side) * -48.0
		_axis = -float(here_side)
		_air = {"mode": &"drop", "x": x if goal == S_FLOOR else off, "from_y": _isak.global_position.y,
			"away": -float(here_side)}
		return false
	# Subir un nivel desde aqui (suelo -> repisa baja -> repisa de la replica).
	var next: StringName = S_LOW if s == S_FLOOR else S_HIGH
	var shelf2: Vector2 = (_low if next == S_LOW else _high).get(side, Vector2(x, x))
	var lo: float = minf(shelf2.x, shelf2.y) + 24.0
	var hi: float = maxf(shelf2.x, shelf2.y) - 24.0
	var jx: float = clampf(x, lo, hi)
	if next == S_LOW:
		# Desde el suelo, bajo la repisa baja (de una via): salto vertical.
		jx = clampf(x, lo, hi)
	if absf(ix - jx) > 6.0 or absf(_isak.velocity.x) > 40.0:
		_walk_to(jx, 4.0)
		return false
	_start_jump()
	_air = {"mode": &"up", "x": jx, "from_y": _isak.global_position.y}
	return false


func _air_control() -> void:
	var ix: float = _isak.global_position.x
	match StringName(_air.get("mode", &"")):
		&"up":
			_axis = _p_axis(float(_air["x"]) - ix, 40.0)
		&"drop":
			if _isak.global_position.y < float(_air["from_y"]) + 40.0:
				_axis = float(_air["away"])
			else:
				_axis = _p_axis(float(_air["x"]) - ix, 60.0)
				_run = absf(float(_air["x"]) - ix) > 80.0
		&"hold":
			_axis = 0.0
		_:
			_axis = 0.0


func _walk_to(x: float, tol: float) -> bool:
	var dx: float = x - _isak.global_position.x
	if absf(dx) <= maxf(tol, 2.0):
		_axis = 0.0
		return absf(_isak.velocity.x) < 30.0 and _isak.is_on_floor()
	_axis = _p_axis(dx, 40.0)
	_run = absf(dx) > 140.0
	return false


func _p_axis(dx: float, span: float) -> float:
	if absf(dx) < 2.0:
		return 0.0
	var a: float = clampf(dx / span, -1.0, 1.0)
	if absf(a) < 0.25:
		a = signf(a) * 0.25
	return a


func _start_jump() -> void:
	if _jumping or not _isak.is_on_floor():
		return
	_jumping = true
	_jump_frames = 0
	_jump = true


func _update_jump() -> void:
	if not _jumping:
		_jump = false
		if _isak != null and _isak.is_on_floor() and _air.get("mode", &"") != &"drop":
			_air = {}
		elif _isak != null and _isak.is_on_floor() and absf(_isak.global_position.y - float(_air.get("from_y", 0.0))) > 20.0:
			_air = {}
		return
	_jump_frames += 1
	_jump = _jump_frames < 26 and (_jump_frames < 3 or _isak.velocity.y < 0.0)
	if (_jump_frames > 4 and _isak.is_on_floor()) or _jump_frames > 120:
		_jumping = false
		_jump = false
		_air = {}


func _face_x(x: float) -> void:
	var want: float = signf(x - _isak.global_position.x)
	if want != 0.0 and want != _isak.facing and _axis == 0.0:
		_axis = want * 0.2


# --- Acciones ---

func _can_pulse_now() -> bool:
	return _pulse_cd <= 0 and _isak.can_pulse() and not _isak.is_dashing() and not _isak.is_laser_posing() \
		and _isak.get_state_name() != PlayerState.PULSE and _isak.get_state_name() != PlayerState.HURT


func _try_pulse() -> bool:
	if not _can_pulse_now():
		return false
	_tap(A_PULSE)
	_pulse_cd = 8
	return true


func _try_laser() -> bool:
	if _laser_cd > 0 or not _isak.can_start_laser() or _isak.get_laser_cooldown_left() > 0.0 \
			or _isak.is_laser_posing() or GameState.debug_energy < 10.0:
		return false
	if _isak.get_state_name() == PlayerState.PULSE:
		return false
	_tap(A_LASER)
	_laser_cd = 6
	return true


func _pinch() -> void:
	if _isak.is_compressed() or _pinch_cd > 0:
		return
	_tap(A_PINCH)
	_pinch_cd = 12


func _unpinch() -> void:
	if not _isak.is_compressed() or _pinch_cd > 0:
		return
	_tap(A_PINCH)
	_pinch_cd = 12


func _dash_ready() -> bool:
	if _isak.is_dashing() or _isak.get_dash_cooldown_left() > 0.0 or DebugMode.is_engaged() \
			or GameState.debug_energy < 10.0 or _isak.is_laser_posing() or _isak.is_dead() \
			or _isak.is_frozen() or _isak.get_state_name() == PlayerState.PULSE or _isak.is_compressed():
		return false
	return true


func _try_dash(dir: float) -> bool:
	if dir == 0.0 or not _dash_ready():
		return false
	_axis = dir
	if _dash_tap_cd > 0:
		return true
	_tap(A_DASH)
	_dash_tap_cd = 4
	return true


func _want_debug(on: bool) -> void:
	_debug_want = on


func _debug_off() -> void:
	_want_debug(false)


func _resolve_debug() -> void:
	if _debug_want:
		_debug_hold = not DebugMode.is_active() and (DebugMode.can_enter() or DebugMode.is_engaged())
		return
	_debug_hold = false
	if DebugMode.is_active() and _debug_tap_cd <= 0:
		_tap(A_DEBUG)
		_debug_tap_cd = 12


# --- Entrada ---

func _tap(action: StringName) -> void:
	if not _taps.has(action):
		_taps.append(action)


func _release_taps() -> void:
	for action: StringName in _held_taps:
		Input.action_release(action)
	_held_taps.clear()
	_laser_cd = maxi(_laser_cd - 1, 0)
	_pulse_cd = maxi(_pulse_cd - 1, 0)
	_dash_tap_cd = maxi(_dash_tap_cd - 1, 0)
	_debug_tap_cd = maxi(_debug_tap_cd - 1, 0)
	_pinch_cd = maxi(_pinch_cd - 1, 0)


func _apply_inputs() -> void:
	_resolve_debug()
	if _axis > 0.001:
		Input.action_release(A_LEFT)
		Input.action_press(A_RIGHT, minf(_axis, 1.0))
	elif _axis < -0.001:
		Input.action_release(A_RIGHT)
		Input.action_press(A_LEFT, minf(-_axis, 1.0))
	else:
		Input.action_release(A_LEFT)
		Input.action_release(A_RIGHT)
	_hold(A_WALK, not _run)
	_hold(A_JUMP, _jump)
	_hold(A_DOWN, _down)
	if not _taps.has(A_DEBUG):
		_hold(A_DEBUG, _debug_hold)
	for action: StringName in _taps:
		Input.action_press(action)
		_held_taps.append(action)
	_taps.clear()


func _hold(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for action: StringName in ALL_ACTIONS:
		Input.action_release(action)


func _confirm_line(box: EcoTextBox) -> void:
	if not box.is_showing() or not box.is_important():
		_line_key = ""
		return
	var key: String = box.get_speaker_text() + "|" + box.get_text()
	if key != _line_key:
		_line_key = key
		_line_frame = _frame
		if _defeated:
			_eco_lines += 1
		if _verbose or _defeated:
			_note("linea importante (%s): «%s» -> aceptar" % [box.get_speaker_text(), box.get_text()])
		return
	if (_frame - _line_frame) % LINE_READ_FRAMES == LINE_READ_FRAMES - 1:
		_accept()


func _accept() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = A_ACCEPT
		event.pressed = pressed
		Input.parse_input_event(event)


# --- Despues del golpe final ---

func _after_defeat() -> void:
	_after_frames += 1
	_jump = false
	_axis = 0.0
	_debug_want = false
	if _boss != null and is_instance_valid(_boss) and _isak != null and is_instance_valid(_isak) \
			and not get_tree().paused:
		if _isak.is_compressed():
			_unpinch()
		var sealed: MemoryPickup = _boss.get_sealed_pickup()
		if sealed != null and not sealed.is_taken() and not _isak.is_warping():
			var x: float = sealed.global_position.x + sealed.get_pickup_rect().get_center().x
			if _surface() == S_FLOOR or _surface() == S_AIR:
				_walk_to(x, 4.0)
			else:
				_goto(S_FLOOR, x)
	if _runner.is_in_hub():
		var hub: HubRoom = _runner.get_hub()
		if hub != null and hub.has_arrived():
			_finish(_check_victory(hub))
			return
	if _after_frames > int(MAX_AFTER_S * 60.0):
		_note("FALLO: sin volver al hub %.0f s despues del golpe final" % MAX_AFTER_S)
		_finish(false)


func _check_victory(hub: HubRoom) -> bool:
	if _kernel:
		return _check_kernel_victory(hub)
	var ok: bool = true
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	var checks: Array = [
		["6-boss completado", GameState.is_level_completed(&"6-boss")],
		["mensaje sellado %s sin guardar" % SEALED_ID, GameState.has_memory(SEALED_ID) and GameState.has_unsaved_changes()],
		["sin capa de recuerdo del Mundo 6", not GameState.has_memory(&"boss_w6_l1")],
		["sellado sin remitente ni texto", catalog.sender(SEALED_ID) == "???" and catalog.text(SEALED_ID).is_empty()],
		["dos lineas de Eco", _eco_lines >= 2],
		["llega a la pagina 3", hub.get_current_page() == 3],
	]
	var parts: PackedStringArray = []
	for c: Array in checks:
		parts.append("%s %s" % [c[0], "si" if c[1] else "NO"])
		ok = ok and bool(c[1])
	_note("hub tras la pelea: " + ", ".join(parts))
	if _deaths > 0 and _profile != "idle":
		_note("FALLO: el perfil %s muere %d veces" % [_profile, _deaths])
		ok = false
	if _profile == "clumsy" and _debug_cut_in_window > 0:
		_note("FALLO: el torpe se queda sin energia en una ventana %d veces" % _debug_cut_in_window)
		ok = false
	for p: int in [1, 2, 3]:
		if int(_hints.get(p, 0)) < 1:
			_note("FALLO: sin pista de Eco en la fase %d" % p)
			ok = false
	# Franja del ideal en Caché (§10.3): pasarse de largo es un fallo; quedarse corto
	# solo se avisa (el bot no duda; la duracion se ajusta con las palancas de §5.7
	# tras la prueba del usuario, paso 18).
	if _profile == "ideal" and _lap == 1 and _fight_s() > IDEAL_CACHE_S.y:
		_note("FALLO: el ideal en Caché tarda %.1f s (franja %.0f-%.0f s)" % [_fight_s(), IDEAL_CACHE_S.x,
			IDEAL_CACHE_S.y])
		ok = false
	elif _profile == "ideal" and _lap == 1 and _fight_s() < IDEAL_CACHE_S.x:
		_note("AVISO: el ideal en Caché tarda %.1f s, por debajo de la franja %.0f-%.0f s" % [_fight_s(),
			IDEAL_CACHE_S.x, IDEAL_CACHE_S.y])
	return ok


## Kernel: Caché completo (capas Caché de los jefes, upgrade del hub), todo el kit, la Papelera ya recuperada, los
## Mundos 1-5 de Kernel completados (boss_w1_l2 a boss_w5_l2), 6-1k, 6-2k y 6-3k, y los fragmentos 1-5 ya recogidos
## (para comprobar la reunion: 6/6 con el del jefe).
func _setup_kernel_progress() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC, GameState.ALLY_LINTERNA]:
		GameState.meet_ally(ally)
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
			GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]:
		GameState.obtain_ability(ability)
		GameState.seen_notices[ability] = true
	GameState.seen_notices[&"combo_5_2"] = true
	for id: String in ["1-1", "1-2", "1-3", "1-boss", "2-1", "2-2", "2-3", "2-boss", "3-1", "3-2", "3-3", "3-boss",
			"4-1", "4-2", "4-3", "4-boss", "5-1", "5-2", "5-3", "5-boss", "6-1", "6-2", "6-3", "6-boss",
			"1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk", "3-1k", "3-2k", "3-3k", "3-bossk",
			"4-1k", "4-2k", "4-3k", "4-bossk", "5-1k", "5-2k", "5-3k", "5-bossk", "6-1k", "6-2k", "6-3k"]:
		GameState.unlock_level(StringName(id))
		GameState.mark_level_completed(StringName(id))
	GameState.install_hub_upgrade(UPGRADE_4_6)
	for n: int in range(1, 7):
		GameState.memories[StringName("boss_w%d_l1" % n)] = true
	for n: int in range(1, 6):
		GameState.memories[StringName("boss_w%d_l2" % n)] = true
		GameState.memories[StringName("msg_6_boss_f%d" % n)] = true
	GameState.unlock_level(&"6-bossk")


## Kernel (--kernel): 6-bossk completado, el fragmento 6 sin guardar (y no el sobre sellado), sin capa de recuerdo del
## Mundo 6, la carpeta M6 completada y estable en Kernel y los 6/6 fragmentos (mensaje completo).
func _check_kernel_victory(hub: HubRoom) -> bool:
	var ok: bool = true
	var frag: StringName = &"msg_6_boss_f6"
	var m6: Dictionary = HubWorlds.world(&"m6")
	var progress: Vector2i = GameState.get_fragment_progress(SEALED_ID)
	var checks: Array = [
		["6-bossk completado", GameState.is_level_completed(&"6-bossk")],
		["fragmento %s sin guardar" % frag, GameState.has_memory(frag) and GameState.has_unsaved_changes()],
		["sin sobre sellado", not GameState.has_memory(SEALED_ID)],
		["sin capa de recuerdo del Mundo 6", not GameState.has_memory(&"boss_w6_l2")],
		["carpeta M6 completada en Kernel", HubWorlds.folder_state(m6) == HubWorlds.STATE_COMPLETED],
		["carpeta M6 estable", HubWorlds.kernel_look(m6) == HubWorlds.LOOK_STABLE],
		["fragmentos 6/6", progress.x == 6 and progress.y == 6],
		["llega a la pagina 3", hub.get_current_page() == 3],
	]
	var parts: PackedStringArray = []
	for c: Array in checks:
		parts.append("%s %s" % [c[0], "si" if c[1] else "NO"])
		ok = ok and bool(c[1])
	_note("hub tras la pelea: " + ", ".join(parts))
	_note("Kernel: golpes al suelo en la repisa %d, replica del techo bajada %d vez(es), sesiones del sector cerradas %d"
		% [_pounds, _lowered, _sessions_closed])
	if _deaths > 0 and _profile != "idle":
		_note("FALLO: el perfil %s muere %d veces" % [_profile, _deaths])
		ok = false
	for p: int in [1, 2, 3]:
		if int(_hints.get(p, 0)) < 1:
			_note("FALLO: sin pista de Eco en la fase %d" % p)
			ok = false
	return ok


func _end_game_over() -> void:
	_release_all()
	if _profile == "idle":
		_note("game over a los %.1f s de pelea (fase %d, %s; %d golpes, %d muertes): quieto pierde" % [_fight_s(),
			_last_phase, _last_counter, _hits, _deaths])
		_finish(not _defeated)
		return
	_note("FALLO: game over (fase %d, %s)" % [_last_phase, _last_counter])
	_finish(false)


# --- Informe ---

func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	_release_all()
	var label: String = "play_boss_bot master_node (%s, %s)" % [ACCESS_NAMES.get(_lap, "?"), _profile]
	print("%s: %s" % [label, "OK" if ok else "FALLO"])
	for line: String in _log:
		print("  " + line)
	if _started:
		var phases: PackedStringArray = []
		for p: int in [1, 2, 3]:
			var w: Dictionary = _windows.get(p, {})
			phases.append("F%d %.1f s, %d ventanas, %d golpes, %d pistas de Eco" % [p,
				float(_phase_frames.get(p, 0)) / 60.0, int(w.get("windows", 0)), int(w.get("hits", 0)),
				int(_hints.get(p, 0))])
		var causes: PackedStringArray = []
		for k: String in _hit_causes:
			causes.append("%s %d" % [k, int(_hit_causes[k])])
		print("  RESULTADO: pelea %.1f s (ideal en Caché %.0f-%.0f s), golpes %d%s, muertes %d, energia minima %.0f (en ventana %.0f), Debug cortado en ventana %d" % [
			_fight_s(), IDEAL_CACHE_S.x, IDEAL_CACHE_S.y, _hits,
			(" (" + ", ".join(causes) + ")") if not causes.is_empty() else "", _deaths,
			_min_energy if _min_energy != INF else -1.0, _min_energy_window if _min_energy_window != INF else -1.0,
			_debug_cut_in_window])
		print("  ACCIONES: pulsos %d, laseres %d, dashes %d, Sismos %d, cargas %d, pulsos a la copia %d" % [
			_pulses, _lasers, _dashes, _quakes, _charges, _copy_hits])
		print("  FASES: " + "; ".join(phases))
	finished.emit(0 if ok else 1)


func _note(text: String) -> void:
	_log.append(text)
	if _verbose:
		print("[master_node_bot %.1f] %s" % [_fight_s(), text])


func _trace_line() -> void:
	print("[trace %.1f] isak (%.0f,%.0f) %s %s v(%.0f,%.0f) e%.0f axis %.2f jump %s dbg %s/%s comp %s | fase %d ataque %s ventana %s %.1f real %s onda %d sectores %s col %s | air %s q %d" % [
		_fight_s(), _isak.global_position.x, _isak.global_position.y, _surface(), _isak.get_state_name(),
		_isak.velocity.x, _isak.velocity.y, GameState.debug_energy, _axis, _jump, DebugMode.is_active(),
		_debug_want, _isak.is_compressed(), _boss.get_phase(), _boss.get_attack_state(), _boss.is_window_open(),
		_boss.get_window_time_left(), _boss.get_real_slot(), _boss.get_wave_stage(), _boss.are_sectors_lit(),
		_boss.get_column().get("col", "-"), _air.get("mode", &"-"), _quake])


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	if root == null or not is_instance_valid(root):
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		out.append(node)
		for child: Node in node.get_children():
			stack.append(child)
	return out
