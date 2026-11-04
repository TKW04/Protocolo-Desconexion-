## Bot del jefe final «Isak Optimizado» en Caché (paso 24 de docs/propuesta-mundo-6.md
## §11, 2026-11-04; §10.3). Carga la escena principal (scenes/main.tscn, LevelRunner)
## en la arena 6-final real y pelea con el Isak real pulsando SOLO acciones del Input
## Map (move_left / move_right, move_down, jump, walk, pulse, laser, debug,
## gesture_swipe, gesture_pinch y ui_accept para las lineas importantes y el panel del
## recuerdo); nunca Q ni pause, nunca teletransporta ni toca la API de dano. REACTIVO:
## cada cuadro lee la API de IsakOptimized (movimiento de la copia, su aviso, sus
## formas, la fase y su modulo) y responde:
## - Reflejos: salta los ataques a ras de suelo (dash, golpe al suelo, laser, Sismo) al
##   final de su aviso, se aparta del pulso y de la Embestida y salta el Filo si esta
##   en un mueble a la altura de la cama.
## - Fase 1 «Duelo»: espera a distancia en el suelo libre; en «RECALCULANDO» corre a la
##   copia, pulso que la aturde y laser.
## - Fase 2 «Cables»: sube a la cama (Debug: encuentra el conector de la cama y el de la
##   ventana; golpe al suelo), a la estanteria (laser a la ventana), al escritorio y al
##   armario (Debug y pulso) y baja al hueco del escritorio (Debug y Comprimir).
## - Fase 3 «Detenerse»: router (estanteria), portatil (escritorio) y celular (cama):
##   pulso al aparato que parpadea y quieto dentro de su zona hasta la serie al vacio.
## - Final: cierra el panel «Sin cobertura» y las lineas; comprueba el rollback de fin
##   de vuelta (Kernel, Papelera llena, msg_6_boss perdido, boss_w6_l1 obtenido, vidas
##   conservadas) y la llegada al hub.
## Perfiles (--profile): ideal (vence sin morir), leave_zone (sale de la primera zona
## antes de la serie al vacio: la copia le ve, espera el enfriamiento y vence igual) e
## idle (quieto: debe perder EN LA FASE 1). Solo Caché (--lap 1; Kernel y Raíz sin
## diseñar). Usa user://bot_save.json. Lo lanza tools/play_boss_bot.gd -- --boss
## isak_optimized; lo ejecuta tests/test_final_bot.gd.
extends Node

signal finished(code: int)

const MAIN_SCENE: String = "res://scenes/main.tscn"
const BOT_SAVE_PATH: String = "user://bot_save.json"
const LEVEL_ID: String = "6-final"
const SEALED_ID: StringName = &"msg_6_boss"
const LAYER_ID: StringName = &"boss_w6_l1"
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
const MAX_FIGHT_S: float = 600.0
const MAX_IDLE_S: float = 600.0
const MAX_AFTER_S: float = 120.0
const LINE_READ_FRAMES: int = 10
const T: float = 64.0
## Superficies del cuarto: [y de los pies, x desde, x hasta].
const SURF: Dictionary = {
	&"floor": [640.0, 96.0, 1000.0],
	&"bed": [512.0, 128.0, 384.0],
	&"shelf": [384.0, 448.0, 576.0],
	&"desk": [512.0, 768.0, 1024.0],
	&"wardrobe": [384.0, 1024.0, 1216.0],
}

var _profile: String = "ideal"
var _verbose: bool = false
var _trace: bool = false

var _runner: LevelRunner
var _level: Node
var _isak: Isak
var _boss: IsakOptimized
var _hooked: bool = false

var _axis: float = 0.0
var _run: bool = false
var _jump: bool = false
var _down: bool = false
var _debug_want: bool = false
var _debug_hold: bool = false
var _taps: Array[StringName] = []
var _held_taps: Array[StringName] = []
var _laser_cd: int = 0
var _pulse_cd: int = 0
var _pinch_cd: int = 0
var _debug_tap_cd: int = 0
var _jump_frames: int = 0
var _jumping: bool = false
var _air_axis: float = 0.0
## Hacia donde se dirige en el aire (NAN = sin objetivo: _air_axis fijo).
var _air_target: float = NAN
var _frame: int = 0
var _line_key: String = ""
var _line_frame: int = 0
var _pound_frames: int = 0

var _started: bool = false
var _defeated: bool = false
var _done: bool = false
var _game_over: bool = false
var _rolled_back: bool = false
var _after_frames: int = 0
var _left_zone_once: bool = false
var _lives_before: int = 0

var _fight_frames: int = 0
var _phase_frames: Dictionary = {}
var _hits: int = 0
var _deaths: int = 0
var _hit_causes: Dictionary = {}
var _hints: Dictionary = {}
var _steps: int = 0
var _cuts: int = 0
var _voids: int = 0
var _blocked: int = 0
var _zone_lost: int = 0
var _min_energy: float = INF
var _lines: Array[String] = []
var _log: PackedStringArray = []
var _last_phase: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--profile")
	if at >= 0 and at + 1 < args.size():
		_profile = args[at + 1]
	at = args.find("--lap")
	if at >= 0 and at + 1 < args.size() and int(args[at + 1]) != 1:
		_note("solo Caché esta diseñada (Kernel y Raíz: ideas del usuario)")
		_finish(false)
		return
	_verbose = args.has("--verbose") or args.has("--trace")
	_trace = args.has("--trace")
	if not _profile in ["ideal", "leave_zone", "idle"]:
		_note("perfil desconocido «%s» (ideal, leave_zone, idle)" % _profile)
		_finish(false)
		return
	var env_path: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	GameState.use_save_path(BOT_SAVE_PATH if env_path.is_empty() else env_path, true)
	GameState.reset_progress()
	GameSettings.use_path("user://tool_settings.cfg")
	_setup_progress()
	_lives_before = GameState.lives
	EventBus.player_died.connect(func() -> void: _deaths += 1)
	EventBus.rollback_applied.connect(func(r: Dictionary) -> void:
		if String(r.get("reason", "")) == "final_boss":
			_rolled_back = true
		else:
			_game_over = true)
	_runner = (load(MAIN_SCENE) as PackedScene).instantiate() as LevelRunner
	_runner.start_level_id = LEVEL_ID
	add_child(_runner)
	_note("perfil %s, acceso Caché" % _profile)


## Progreso de quien acaba de vencer al Nodo Maestro (y lo guardo): Eco, Notas, Calc
## y la Linterna, las siete habilidades, la actualizacion del hub, los Mundos 1-6
## completos, las capas Caché de los jefes 1-5 y el mensaje sellado.
func _setup_progress() -> void:
	GameState.lap = 1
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
	GameState.install_hub_upgrade(&"hub_update_4_6")
	for id: StringName in [&"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
			&"6-3", &"6-boss"]:
		GameState.unlock_level(id)
		GameState.mark_level_completed(id)
	for n: int in [1, 2, 3, 4, 5]:
		GameState.obtain_memory(StringName("boss_w%d_l1" % n))
	GameState.obtain_memory(SEALED_ID)
	GameState.attention_points = 30
	GameState.save_game()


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
	_confirm_lines()
	if _rolled_back:
		_after_rollback()
		_apply_inputs()
		return
	if _game_over:
		_end_game_over()
		return
	if _defeated:
		_after_frames += 1
		if _after_frames > int(MAX_AFTER_S * 60.0):
			_note("FALLO: sin rollback %.0f s despues del golpe final" % MAX_AFTER_S)
			_finish(false)
			return
		_apply_inputs()
		return
	if get_tree().paused or _isak == null or _boss == null:
		_jump = false
		_debug_want = DebugMode.is_active()
		_apply_inputs()
		return
	if _boss.is_fighting():
		if not _started:
			_started = true
			_note("pelea: empieza")
		_fight_frames += 1
		_last_phase = _boss.get_phase()
		_phase_frames[_last_phase] = int(_phase_frames.get(_last_phase, 0)) + 1
		_min_energy = minf(_min_energy, GameState.debug_energy)
		if _profile != "idle":
			_fight()
		if _trace and _fight_frames % 15 == 0:
			_trace_line()
		if _fight_frames > int((MAX_IDLE_S if _profile == "idle" else MAX_FIGHT_S) * 60.0):
			_note("FALLO: la pelea sigue a los %.0f s (fase %d)" % [_fight_s(), _boss.get_phase()])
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
			if node is IsakOptimized:
				_boss = node as IsakOptimized
				break
		if _boss != null:
			_hook()


func _hook() -> void:
	_hooked = true
	_boss.phase_changed.connect(func(p: int) -> void:
		_note("fase %d a los %.1f s (energia %.0f, Sync %.0f)" % [p, _fight_s(), GameState.debug_energy,
			GameState.sync_rate]))
	_boss.phase_restarted.connect(func(p: int) -> void: _note("reaparece: la fase %d vuelve a empezar" % p))
	_boss.hint_said.connect(func(p: int, c: int) -> void: _hints[p] = c)
	_boss.step_hit.connect(func(n: int) -> void:
		_steps += 1
		_note("paso %d de la fase 1 (%.1f s)" % [n, _fight_s()]))
	_boss.cable_found.connect(func(i: int) -> void: _note("conector %d encontrado con el Debug" % i))
	_boss.cable_cut.connect(func(i: int) -> void:
		_cuts += 1
		_note("cable %d cortado (%.1f s)" % [i, _fight_s()]))
	_boss.void_miss.connect(func(i: int) -> void:
		_voids += 1
		_note("serie al vacio: aparato %d desconectado (%.1f s)" % [i, _fight_s()]))
	_boss.blocked.connect(func() -> void: _blocked += 1)
	_boss.zone_lost.connect(func() -> void:
		_zone_lost += 1
		_note("sale de la zona antes de la serie al vacio: la copia le ve"))
	_boss.final_blow.connect(func() -> void:
		_defeated = true
		_debug_hold = false
		_note("golpe final a los %.1f s de pelea" % _fight_s()))


func _on_hurt() -> void:
	_hits += 1
	var cause: String = String(_boss.get_move_id()) if _boss != null else "?"
	_hit_causes[cause] = int(_hit_causes.get(cause, 0)) + 1
	_note("golpe a Isak en la fase %d (%s; x %.0f, y %.0f; Sync %.0f)" % [_boss.get_phase() if _boss != null else 0,
		cause, _isak.global_position.x, _isak.global_position.y, GameState.sync_rate])


func _fight_s() -> float:
	return float(_fight_frames) / 60.0


# --- Politica ---

func _fight() -> void:
	if _isak.is_dead() or _isak.is_warping():
		return
	if _pound_frames > 0:
		_pound_frames -= 1
		_down = true
		return
	if _reflex():
		return
	match _boss.get_phase():
		1:
			_phase1()
		2:
			_phase2()
		_:
			_phase3()


## Reflejos ante el aviso de la copia. Verdadero si actua.
func _reflex() -> bool:
	if _boss.is_isak_shielded():
		return false
	var id: StringName = _boss.get_move_id()
	if id.is_empty():
		return false
	var stage: StringName = _boss.get_move_stage()
	var move: Dictionary = _boss.get_move()
	var body: Rect2 = LevelLookup.isak_body_rect(_isak)
	var s: StringName = _surface()
	var left: float = 9.0
	if stage == IsakOptimized.STAGE_WARN:
		left = float(move.get("warn_s", 0.75)) - float(move.get("t", 0.0))
	elif stage == IsakOptimized.STAGE_PREP:
		left = float(move.get("prep_s", 0.0)) - float(move.get("t", 0.0)) + float(move.get("warn_s", 0.75))
	var copy: Vector2 = _boss.get_copy_position()
	var ix: float = _isak.global_position.x
	match id:
		&"dash", &"pound", &"laser", &"quake":
			if s != &"floor" or stage == IsakOptimized.STAGE_ACT:
				return false
			if not _floor_threat(id, move, copy, body):
				return false
			if _isak.is_compressed():
				if _isak.global_position.x > 750.0 and _isak.global_position.x < 1030.0:
					_axis = -1.0
					return true
				_unpinch()
			if left <= 0.2:
				_start_jump(0.0)
			else:
				_debug_want = DebugMode.is_active()
			return true
		&"pulse":
			var c: Vector2 = copy + Vector2(0.0, -48.0)
			var closest := Vector2(clampf(c.x, body.position.x, body.end.x), clampf(c.y, body.position.y, body.end.y))
			if c.distance_to(closest) > 130.0:
				return false
			_axis = signf(ix - copy.x) if ix != copy.x else 1.0
			_run = true
			return true
		&"ram":
			var tx: float = float(move.get("to_x", ix))
			if stage == IsakOptimized.STAGE_ACT or absf(ix - tx) > 110.0 or s != &"floor":
				return false
			_axis = -signf(tx - ix) if tx != ix else 1.0
			_run = true
			return true
		&"edge":
			if stage == IsakOptimized.STAGE_ACT:
				return false
			var band: float = float(move.get("band_y", 488.0))
			if body.end.y < band - 20.0 or body.position.y > band + 20.0:
				return false
			if left <= 0.25:
				_start_jump(0.0)
			return true
	return false


func _floor_threat(id: StringName, move: Dictionary, copy: Vector2, body: Rect2) -> bool:
	match id:
		&"dash":
			var x0: float = minf(copy.x, float(move.get("to_x", copy.x))) - 40.0
			var x1: float = maxf(copy.x, float(move.get("to_x", copy.x))) + 40.0
			return body.end.x > x0 and body.position.x < x1
		&"pound":
			return absf(body.get_center().x - copy.x) < 1.5 * T + 30.0
		&"laser":
			var dir: float = _boss.get_copy_facing()
			return (body.get_center().x - copy.x) * dir > -20.0
		&"quake":
			return true
	return false


# --- Fase 1 ---

func _phase1() -> void:
	var phase := _boss.get_phase_module() as FinalPhaseDuel
	if phase == null:
		return
	var copy: Vector2 = _boss.get_copy_position()
	if phase.is_stunned():
		if _goto(&"floor", copy.x + _side_away(copy.x) * 120.0):
			_face_x(copy.x)
			if _isak.facing == signf(copy.x - _isak.global_position.x):
				_try_laser()
		return
	if phase.is_recalculating():
		var stand: float = copy.x + _side_away(copy.x) * 70.0
		if _surface() != &"floor":
			_goto(&"floor", stand)
			return
		if absf(_isak.global_position.x - stand) > 18.0:
			_walk_to(stand, 10.0)
			_run = true
			return
		_face_x(copy.x)
		if _isak.facing == signf(copy.x - _isak.global_position.x):
			_try_pulse()
		return
	if _recharge_if_needed():
		return
	_goto(&"floor", _standoff_x(copy.x))


## Lado de Isak respecto a la copia (-1 a la izquierda, 1 a la derecha).
func _side_away(copy_x: float) -> float:
	var d: float = _isak.global_position.x - copy_x
	if absf(d) < 4.0:
		return 1.0 if copy_x < 600.0 else -1.0
	return signf(d)


## Donde esperar en el suelo libre (entre la cama y el escritorio): a ~3 tiles de la copia.
func _standoff_x(copy_x: float) -> float:
	var a: float = copy_x + 190.0
	var b: float = copy_x - 190.0
	var lo: float = 430.0
	var hi: float = 720.0
	var ca: float = clampf(a, lo, hi)
	var cb: float = clampf(b, lo, hi)
	return ca if absf(ca - copy_x) >= absf(cb - copy_x) else cb


# --- Fase 2 ---

func _phase2() -> void:
	var phase := _boss.get_phase_module() as FinalPhaseCables
	if phase == null:
		return
	if _recharge_if_needed():
		return
	var order: Array[String] = ["bed", "window", "wardrobe", "desk"]
	var target: int = -1
	for id: String in order:
		for i: int in phase.get_cable_count():
			if phase.get_cable_id(i) == id and not phase.is_cut(i):
				target = i
				break
		if target >= 0:
			break
	if target < 0:
		return
	var rect: Rect2 = phase.get_rect(target)
	match phase.get_cable_id(target):
		"bed":
			if not _goto(&"bed", 200.0):
				return
			if not phase.is_found(target) or not phase.is_found(_cable_index(phase, "window")):
				_want_debug(true)
				return
			_debug_off()
			if DebugMode.is_active():
				return
			if _isak.is_on_floor() and _boss.get_move_id() != &"edge":
				_pound_frames = 40
				_down = true
		"window":
			if not _goto(&"shelf", 470.0):
				return
			_face_x(0.0)
			if _isak.facing < 0.0:
				_try_laser()
		"wardrobe":
			if not phase.is_found(target):
				if _goto(&"desk", 990.0):
					_want_debug(true)
				return
			_debug_off()
			if DebugMode.is_active():
				return
			if not _goto(&"wardrobe", 1130.0):
				return
			_face_x(rect.get_center().x)
			if _isak.facing == signf(rect.get_center().x - _isak.global_position.x):
				_try_pulse()
		"desk":
			if not phase.is_found(target):
				if _goto(&"floor", 730.0):
					_want_debug(true)
				return
			_debug_off()
			if DebugMode.is_active():
				return
			if _surface() != &"floor" and not _isak.is_compressed():
				_goto(&"floor", 730.0)
				return
			if not _isak.is_compressed():
				if absf(_isak.global_position.x - 730.0) > 12.0:
					_walk_to(730.0, 8.0)
					return
				_pinch()
				return
			_axis = 1.0


func _cable_index(phase: FinalPhaseCables, id: String) -> int:
	for i: int in phase.get_cable_count():
		if phase.get_cable_id(i) == id:
			return i
	return -1


# --- Fase 3 ---

func _phase3() -> void:
	var phase := _boss.get_phase_module() as FinalPhaseAirplane
	if phase == null:
		return
	var sw: AirplaneSwitch = phase.get_current_device()
	if sw == null:
		return
	var spots: Dictionary = {&"router": [&"shelf", 545.0], &"laptop": [&"desk", 920.0], &"phone": [&"bed", 300.0]}
	var spot: Array = spots.get(sw.device, [&"floor", 600.0])
	if sw.is_active():
		if _profile == "leave_zone" and not _left_zone_once and phase.get_device_index() == 0:
			# Sale antes de la serie al vacio: al suelo y lejos.
			if sw.is_isak_inside():
				_goto(&"floor", 700.0)
				return
			_left_zone_once = true
		if sw.is_isak_inside():
			_axis = 0.0
			return
		_goto(StringName(spot[0]), float(spot[1]))
		return
	if _recharge_if_needed():
		return
	if not _goto(StringName(spot[0]), float(spot[1])):
		return
	if not sw.is_ready() or not sw.is_armed():
		return
	var hit: Rect2 = sw.get_hit_rect()
	_face_x(hit.get_center().x)
	if _isak.facing == signf(hit.get_center().x - _isak.global_position.x):
		_try_pulse()


# --- Energia ---

var _recharging: bool = false


func _recharge_if_needed() -> bool:
	if _recharging:
		if GameState.debug_energy >= GameState.get_debug_energy_max() - 8.0:
			_recharging = false
	elif GameState.debug_energy < 40.0:
		_recharging = true
	if not _recharging:
		return false
	var best: Charger = null
	for node: Node in _all_nodes(_level):
		var c := node as Charger
		if c == null or not c.is_ready() or c.global_position.x > 1000.0:
			continue
		if best == null or absf(c.global_position.x - _isak.global_position.x) \
				< absf(best.global_position.x - _isak.global_position.x):
			best = c
	if best == null:
		return false
	_goto(&"floor", best.global_position.x + T * 0.5)
	return true


# --- Movimiento ---

func _surface() -> StringName:
	if _isak == null or not _isak.is_on_floor():
		return &"air"
	var y: float = _isak.global_position.y
	var x: float = _isak.global_position.x
	if absf(y - 640.0) < 10.0:
		return &"floor"
	for key: StringName in [&"bed", &"desk", &"shelf", &"wardrobe"]:
		var s: Array = SURF[key]
		if absf(y - float(s[0])) < 10.0 and x >= float(s[1]) - 20.0 and x <= float(s[2]) + 20.0:
			return key
	return &"floor"


## Va a la superficie `goal` y a `x`. Verdadero si ya esta (quieto).
func _goto(goal: StringName, x: float) -> bool:
	var s: StringName = _surface()
	var ix: float = _isak.global_position.x
	if s == &"air":
		_air_steer()
		return false
	if _isak.is_compressed():
		# Bajo el escritorio no se puede estirar: sale por la izquierda y despues se estira.
		if ix > 750.0 and ix < 1030.0:
			_axis = -1.0
			return false
		_unpinch()
		if goal != &"floor" or _isak.is_compressed():
			return false
	if s == goal:
		return _walk_to(clampf(x, float(SURF[goal][1]) + 16.0, float(SURF[goal][2]) - 16.0), 6.0)
	# Un paso del grafo de muebles (suelo, cama, estanteria, escritorio, armario).
	var step: Array = _next_step(s, goal)
	var kind: String = String(step[0])
	var at: float = float(step[1])
	var dir: float = float(step[2])
	if kind == "walk_off":
		_axis = dir
		_air_axis = dir
		_air_target = NAN
		return false
	if absf(ix - at) > 8.0 or absf(_isak.velocity.x) > 60.0:
		_walk_to(at, 6.0)
		return false
	_start_jump(dir, clampf(x, float(SURF[goal][1]) + 24.0, float(SURF[goal][2]) - 24.0) if dir != 0.0 else NAN)
	return false


## En el aire: hacia _air_target si lo hay (frena al llegar); si no, _air_axis.
func _air_steer() -> void:
	if is_nan(_air_target):
		_axis = _air_axis
		_run = _air_axis != 0.0
		return
	var dx: float = _air_target - _isak.global_position.x
	_axis = clampf(dx / 50.0, -1.0, 1.0)
	_run = absf(dx) > 60.0


## [tipo (jump / walk_off), x desde donde, direccion] del siguiente paso de `from` hacia `to`.
func _next_step(from: StringName, to: StringName) -> Array:
	match from:
		&"floor":
			match to:
				&"bed", &"shelf":
					return ["jump", 300.0, 0.0]
				&"desk", &"wardrobe":
					return ["jump", 715.0, 1.0]
		&"bed":
			match to:
				&"shelf":
					return ["jump", 350.0, 1.0]
				_:
					return ["walk_off", 0.0, 1.0]
		&"shelf":
			match to:
				&"desk", &"wardrobe":
					return ["jump", 555.0, 1.0]
				_:
					return ["walk_off", 0.0, -1.0]
		&"desk":
			match to:
				&"wardrobe":
					return ["jump", 985.0, 1.0]
				&"shelf":
					return ["jump", 790.0, -1.0]
				_:
					return ["walk_off", 0.0, -1.0]
		&"wardrobe":
			return ["walk_off", 0.0, -1.0]
	return ["walk_off", 0.0, 1.0]


func _walk_to(x: float, tol: float) -> bool:
	var dx: float = x - _isak.global_position.x
	if absf(dx) <= maxf(tol, 2.0):
		_axis = 0.0
		return absf(_isak.velocity.x) < 30.0 and _isak.is_on_floor()
	_axis = clampf(dx / 40.0, -1.0, 1.0)
	if absf(_axis) < 0.25:
		_axis = signf(_axis) * 0.25
	_run = absf(dx) > 140.0
	return false


func _start_jump(dir: float, target: float = NAN) -> void:
	if _jumping or not _isak.is_on_floor() or not _isak.can_jump():
		return
	if _isak.is_compressed():
		_unpinch()
		return
	_jumping = true
	_jump_frames = 0
	_jump = true
	_air_axis = dir
	_air_target = target
	_axis = dir
	_run = dir != 0.0


func _update_jump() -> void:
	if not _jumping:
		_jump = false
		if _isak != null and _isak.is_on_floor():
			_air_axis = 0.0
			_air_target = NAN
		return
	_jump_frames += 1
	_jump = _jump_frames < 26 and (_jump_frames < 3 or _isak.velocity.y < 0.0)
	if _surface() == &"air" or _jump_frames < 4:
		_air_steer()
	if (_jump_frames > 4 and _isak.is_on_floor()) or _jump_frames > 120:
		_jumping = false
		_jump = false


func _face_x(x: float) -> void:
	var want: float = signf(x - _isak.global_position.x)
	if want != 0.0 and want != _isak.facing and _axis == 0.0:
		_axis = want * 0.2


# --- Acciones ---

func _try_pulse() -> bool:
	if _pulse_cd > 0 or not _isak.can_pulse() or _isak.is_laser_posing() or _isak.get_state_name() == PlayerState.PULSE \
			or _isak.get_state_name() == PlayerState.HURT or DebugMode.is_engaged() and not DebugMode.is_active():
		return false
	_tap(A_PULSE)
	_pulse_cd = 8
	return true


func _try_laser() -> bool:
	if _laser_cd > 0 or not _isak.can_start_laser() or _isak.get_laser_cooldown_left() > 0.0 \
			or _isak.is_laser_posing() or GameState.debug_energy < 10.0 or _isak.get_state_name() == PlayerState.PULSE:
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


func _want_debug(on: bool) -> void:
	_debug_want = on


func _debug_off() -> void:
	_debug_want = false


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
	_pinch_cd = maxi(_pinch_cd - 1, 0)
	_debug_tap_cd = maxi(_debug_tap_cd - 1, 0)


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


## Cierra las lineas importantes (del nivel o del hub) y el panel del recuerdo.
func _confirm_lines() -> void:
	var box: EcoTextBox = null
	if _runner.is_in_hub():
		var hub: HubRoom = _runner.get_hub()
		box = hub.get_text_box() if hub != null else null
	elif _level != null and is_instance_valid(_level):
		box = _level.get_node_or_null(^"EcoTextBox") as EcoTextBox
		for node: Node in _level.get_children():
			if node is BossReward and (node as BossReward).can_close() and _frame % LINE_READ_FRAMES == 0:
				_note("panel del recuerdo: «%s» -> aceptar" % (node as BossReward).get_text(&"title"))
				_lines.append("panel|" + (node as BossReward).get_text(&"title"))
				_accept()
				return
	if box == null or not box.is_showing() or not box.is_important():
		_line_key = ""
		return
	var key: String = box.get_speaker_text() + "|" + box.get_text()
	if key != _line_key:
		_line_key = key
		_line_frame = _frame
		_lines.append(key)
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


# --- Despues ---

func _after_rollback() -> void:
	_after_frames += 1
	if not _runner.is_in_hub():
		return
	var hub: HubRoom = _runner.get_hub()
	if hub == null or not hub.has_arrived():
		return
	var intro: GameOverIntro = hub.get_game_over_intro()
	if intro != null and not intro.is_done():
		if _after_frames > int(MAX_AFTER_S * 60.0):
			_note("FALLO: la linea de Eco del hub no se cierra")
			_finish(false)
		return
	_finish(_check_end(hub))


func _check_end(hub: HubRoom) -> bool:
	var joined: String = "\n".join(_lines)
	var checks: Array = [
		["Kernel (lap 2)", GameState.lap == GameState.LAP_NORMAL],
		["«Sin cobertura» obtenido sin guardar", GameState.has_memory(LAYER_ID) and joined.contains("Sin cobertura")],
		["mensaje sellado perdido", not GameState.has_memory(SEALED_ID)],
		["Papelera llena", GameState.has_trash_pending()],
		["vidas conservadas", GameState.lives == _lives_before - _deaths],
		["escape: «Todavía no. Te restauro.»", joined.contains("Todavía no. Te restauro.")],
		["Eco: «Restaurando copia de seguridad…»", joined.contains("Restaurando copia de seguridad")],
		["hub: «Acceso: Kernel»", joined.contains("Acceso: Kernel")],
		["sin espejo en Kernel", hub.get_final_mirror() == null],
	]
	var ok: bool = true
	var parts: PackedStringArray = []
	for c: Array in checks:
		parts.append("%s %s" % [c[0], "si" if c[1] else "NO"])
		ok = ok and bool(c[1])
	_note("tras el escape: " + ", ".join(parts))
	if _deaths > 0 and _profile != "idle":
		_note("FALLO: el perfil %s muere %d veces" % [_profile, _deaths])
		ok = false
	for p: int in [1, 2, 3]:
		if int(_hints.get(p, 0)) < 1:
			_note("FALLO: sin pista de la voz de Isak en la fase %d" % p)
			ok = false
	if _profile == "leave_zone" and _zone_lost < 1:
		_note("FALLO: leave_zone no salio de la zona antes de la serie al vacio")
		ok = false
	return ok


func _end_game_over() -> void:
	_release_all()
	if _profile == "idle":
		var in_phase_1: bool = _last_phase == 1
		_note("game over a los %.1f s de pelea (fase %d; %d golpes, %d muertes): quieto pierde%s" % [_fight_s(),
			_last_phase, _hits, _deaths, " en la fase 1" if in_phase_1 else " FUERA de la fase 1"])
		_finish(in_phase_1 and not _defeated)
		return
	_note("FALLO: game over (fase %d)" % _last_phase)
	_finish(false)


# --- Informe ---

func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	_release_all()
	print("play_boss_bot isak_optimized (Caché, %s): %s" % [_profile, "OK" if ok else "FALLO"])
	for line: String in _log:
		print("  " + line)
	if _started:
		var causes: PackedStringArray = []
		for k: String in _hit_causes:
			causes.append("%s %d" % [k, int(_hit_causes[k])])
		print("  RESULTADO: pelea %.1f s (F1 %.1f s, F2 %.1f s, F3 %.1f s), golpes %d%s, muertes %d, energia minima %.0f, pasos %d, cables %d, series al vacio %d, ataques bloqueados por la zona %d, zonas perdidas %d, pistas %s" % [
			_fight_s(), float(_phase_frames.get(1, 0)) / 60.0, float(_phase_frames.get(2, 0)) / 60.0,
			float(_phase_frames.get(3, 0)) / 60.0, _hits, (" (" + ", ".join(causes) + ")") if not causes.is_empty() else "",
			_deaths, _min_energy if _min_energy != INF else -1.0, _steps, _cuts, _voids, _blocked, _zone_lost, _hints])
	finished.emit(0 if ok else 1)


func _note(text: String) -> void:
	_log.append(text)
	if _verbose:
		print("[final_bot %.1f] %s" % [_fight_s(), text])


func _trace_line() -> void:
	print("[trace %.1f] isak (%.0f,%.0f) %s %s v(%.0f,%.0f) e%.0f axis %.2f jump %s dbg %s comp %s | fase %d copia (%.0f,%.0f) %s/%s serie %s" % [
		_fight_s(), _isak.global_position.x, _isak.global_position.y, _surface(), _isak.get_state_name(),
		_isak.velocity.x, _isak.velocity.y, GameState.debug_energy, _axis, _jump, DebugMode.is_active(),
		_isak.is_compressed(), _boss.get_phase(), _boss.get_copy_position().x, _boss.get_copy_position().y,
		_boss.get_move_id(), _boss.get_move_stage(), _boss.get_series_id()])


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
