# Nodo Maestro, jefe del Mundo 6: datos, fases y LAS CUATRO REGLAS DE LEGIBILIDAD
# (pasos 13-15 de docs/propuesta-mundo-6.md §11, 2026-11-04; diseño en §5.2-§5.6):
# señal del momento de atacar (LED rojo fijo, anillo, sonido), cuenta atras (numero,
# arco y tic por segundo), pista de Eco al empezar la fase y repetida si se cierra
# una ventana sin golpe o tras 20 s sin abrir una (hasta el primer golpe) y la llave
# de la fase que brilla. Sin arena: el jefe sobre un suelo llano con el Isak real
# (IsakSim) y el tiempo a mano; la pelea entera en la arena real la hace el bot
# (tests/test_master_node_bot.gd).
extends GutTest

const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/master_node.tscn")
const IsakSim = preload("res://tests/support/isak_sim.gd")
const PATH: String = "user://test_master_node_boss.json"
const TILE: float = 64.0
const DT: float = 1.0 / 60.0
const EPS: float = 0.001
## El suelo llano del arnes esta en y = 0; la arena pone el suyo en la fila 10.
const ARENA_OFFSET: Vector2 = Vector2(0.0, -10.0 * TILE)

var _saved_path: String
var _saved_lap: int
var _saved: Dictionary = {}
var _world: Node2D
var _objects: Node2D
var _boss: MasterNode
var _isak: Isak
var _sim: IsakSim
var _config: DebugModeConfig = DebugModeConfig.shared()
var _events: Array[String] = []


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_lap = GameState.lap
	_saved = {}
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG]:
		_saved[ability] = GameState.is_ability_unlocked(ability)
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	for ability: StringName in _saved:
		GameState.set_ability_unlocked(ability, true)
	DebugMode.input_enabled = false
	DebugMode.reset()
	GameState.debug_energy = GameState.get_debug_energy_max()
	GameState.sync_rate = GameState.get_sync_rate_max()
	_events.clear()


func after_each() -> void:
	_world = null
	_objects = null
	_boss = null
	_isak = null
	_sim = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.lap = _saved_lap
	GameState.save_path = _saved_path
	for ability: StringName in _saved:
		GameState.set_ability_unlocked(ability, _saved[ability])
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


# --- Utilidades ---

func _setup(lap: int = 1, col: int = 12) -> void:
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	_isak = _sim.isak
	_objects = Node2D.new()
	_objects.name = "Objects"
	_objects.position = ARENA_OFFSET
	_world.add_child(_objects)
	_boss = BOSS_SCENE.instantiate() as MasterNode
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = lap
	_boss.position = Vector2(8, 4) * TILE
	_objects.add_child(_boss)
	add_child_autofree(_world)
	_sim.take_manual_control()
	_boss.get_core().auto_process = false
	for sig: String in ["window_opened", "window_closed", "countdown_ticked", "hint_said", "real_acted",
			"copy_acted", "swapped", "copy_hit", "sectors_lit", "sectors_broken", "rack_descended", "beat"]:
		var n: int = _arg_count(sig)
		_boss.connect(sig, _note.bind(sig).unbind(n) if n > 0 else _note.bind(sig))
	await wait_physics_frames(2)
	_place_isak(col)
	_boss.start()
	_advance(DT)


func _arg_count(sig: String) -> int:
	for s: Dictionary in _boss.get_signal_list():
		if String(s["name"]) == sig:
			return (s["args"] as Array).size()
	return 0


func _note(sig: String) -> void:
	_events.append(sig)


func _count(sig: String) -> int:
	return _events.count(sig)


func _place_isak(col: int, facing: float = 1.0) -> void:
	_isak.global_position = Vector2((col + 0.5) * TILE, 0.0)
	_isak.velocity = Vector2.ZERO
	_isak.facing = facing
	_sim.settle()


func _advance(seconds: float) -> void:
	for i: int in ceili(seconds / DT - 0.001):
		_boss.advance(DT)
		_boss.get_core().advance_mark(DT)


func _advance_until(cond: Callable, max_s: float = 30.0) -> float:
	var t: float = 0.0
	while t < max_s and not cond.call():
		_advance(DT)
		t += DT
	return t


func _debug_on() -> void:
	if not DebugMode.is_active():
		for i: int in roundi(_config.activation_hold_s / DT):
			DebugMode.step(DT, true)
		DebugMode.step(DT, false)
	assert_true(DebugMode.is_active(), "Debug activo")


func _pulse_area(pos: Vector2, radius: float = 96.0) -> Area2D:
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	area.add_child(shape)
	area.position = pos
	add_child_autofree(area)
	return area


func _mark_and_shoot() -> void:
	var core: WeakPoint = _boss.get_core()
	_debug_on()
	assert_true(core.receive_pulse(_pulse_area(core.global_position)), "El pulso alcanza el nucleo")
	DebugMode.reset()
	assert_true(core.is_marked(), "Marcado")
	core.on_laser_hit(1.0, null)


func _drop_replicas() -> void:
	for node: ServerNode in _boss.get_replicas():
		while not node.is_disconnected():
			node.register_hit(ServerNode.BY_PULSE)
	_advance(DT)


## Abre la ventana de la fase actual por su llave (sin el Isak real).
func _open_window() -> void:
	match _boss.get_phase():
		1:
			_drop_replicas()
		2:
			_advance_until(func() -> bool: return _boss.is_window_open(), 12.0)
		3:
			_advance_until(func() -> bool: return _boss.are_sectors_lit(), 15.0)
			_boss.break_sectors()
			_advance_until(func() -> bool: return _boss.is_window_open(), 2.0)
	assert_true(_boss.is_window_open(), "Ventana abierta en la fase %d" % _boss.get_phase())


func _win_phase() -> void:
	var p: int = _boss.get_phase()
	while _boss.get_phase() == p and _boss.is_fighting():
		_open_window()
		_mark_and_shoot()
		_advance(DT)


# --- Datos y legibilidad declarada ---

func test_data_laps_and_four_rules_per_phase() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/master_node.json"))
	assert_eq(data["id"], "master_node")
	assert_eq(int(data["world"]), 6)
	var windows: Dictionary = {"1": [6.0, 5.0, 6.0], "2": [5.0, 4.0, 5.0], "3": [4.0, 3.5, 4.0]}
	for lap: String in windows:
		var entry: Dictionary = data["laps"][lap]
		assert_eq(int(entry["mark_hits"]), 1, "Un golpe por marca, acceso %s" % lap)
		assert_eq(str((entry["window_s"] as Array).map(func(v: Variant) -> float: return float(v))),
			str(windows[lap]), "Ventanas, acceso %s" % lap)
	assert_eq(str((data["laps"]["1"]["hits_per_phase"] as Array).map(func(v: Variant) -> int: return int(v))),
		"[3, 3, 3]", "Caché: 9 golpes, 3 por fase")
	for p: String in ["1", "2", "3"]:
		var leg: Dictionary = data["legibility"][p]
		assert_true(bool(leg["signal"]["led_red"]) and bool(leg["signal"]["ring"]), "Regla 1, fase %s" % p)
		assert_false(String(leg["signal"]["sound"]).is_empty(), "Regla 1 sonora, fase %s" % p)
		assert_true(bool(leg["countdown"]["number"]) and bool(leg["countdown"]["arc"]), "Regla 2, fase %s" % p)
		assert_false(String(leg["countdown"]["tick_sound"]).is_empty(), "Regla 2 sonora, fase %s" % p)
		assert_false(String(leg["hint"]["text"]).is_empty(), "Regla 3, fase %s" % p)
		assert_true(bool(leg["hint"]["repeat_on_miss"]) and bool(leg["hint"]["until_first_hit"]), "Regla 3, fase %s" % p)
		assert_almost_eq(float(leg["hint"]["repeat_s"]), 20.0, EPS, "Regla 3: cada 20 s, fase %s" % p)
		assert_false(String(leg["key"]).is_empty(), "Regla 4, fase %s" % p)


func test_starts_in_phase_1_with_two_replicas_and_the_hint() -> void:
	await _setup()
	assert_eq(_boss.get_remaining_hits(), 9)
	assert_eq(_boss.get_phase(), 1)
	assert_eq(_boss.get_replicas().size(), 2, "Dos replicas")
	assert_true(_boss.is_replica_connected(0) and _boss.is_replica_connected(1))
	assert_false(_boss.get_core().is_enabled(), "Con replicas, el nucleo cerrado")
	assert_false(_boss.is_window_open())
	assert_false(_boss.is_led_red(), "LED azul sin ventana")
	assert_eq(_count("hint_said"), 1, "Eco dice la pista al empezar la fase")
	assert_true(_boss.is_key_glowing(), "Regla 4: las replicas brillan")
	var r: Rect2 = _boss.get_base_rack_rect()
	assert_eq(r, Rect2(Vector2(8 * TILE, 4 * TILE) + ARENA_OFFSET, Vector2(3, 6) * TILE), "Rack de 3 x 6")
	assert_almost_eq(_boss.get_core_point().y, -58.0, 0.5, "Nucleo a la altura del celular")


func test_rack_is_not_solid() -> void:
	await _setup(1, 6)
	_sim.input.move_axis = 1.0
	_sim.step(_sim.frames(1.2))
	_sim.input.move_axis = 0.0
	assert_gt(_isak.global_position.x, _boss.get_base_rack_rect().get_center().x, "Se pasa por delante del rack")


func test_replica_reconnects_after_10_s_with_warning() -> void:
	await _setup()
	var node: ServerNode = _boss.get_replicas()[0]
	node.register_hit(ServerNode.BY_PULSE)
	assert_false(node.is_disconnected(), "Vida 2")
	node.register_hit(ServerNode.BY_PULSE)
	assert_true(node.is_disconnected())
	_advance(DT)
	assert_almost_eq(_boss.get_reconnect_left(0), 10.0, 0.05, "Reconexion a los 10 s")
	_advance(7.05)
	assert_true(_boss.is_reconnect_warning(0), "Avisa 3 s antes")
	assert_string_contains(_boss.get_label(), "Reconectando")
	_advance(3.0)
	assert_true(_boss.is_replica_connected(0), "Vuelve conectada")
	assert_false(node.is_disconnected())


func test_signal_countdown_and_ticks_when_both_replicas_fall() -> void:
	await _setup()
	_drop_replicas()
	assert_true(_boss.is_window_open(), "Las dos caidas: ventana")
	assert_almost_eq(_boss.get_window_time_left(), 6.0, 0.05, "Caché: 6 s")
	assert_true(_boss.is_led_red(), "Regla 1: LED en rojo fijo")
	assert_eq(_boss.get_label(), "SIN RÉPLICA")
	assert_true(_boss.get_core().is_enabled(), "Nucleo abierto")
	assert_eq(_boss.get_countdown(), 6, "Regla 2: cuenta 6")
	assert_almost_eq(_boss.get_countdown_fraction(), 1.0, 0.02, "Arco lleno")
	assert_eq(_count("window_opened"), 1, "Sonido de apertura (window_opened)")
	_advance(2.0)
	assert_eq(_boss.get_countdown(), 4)
	assert_lt(_boss.get_countdown_fraction(), 0.7, "El arco se vacia")
	assert_eq(_count("countdown_ticked"), 2, "Un tic por segundo")
	_advance(4.1)
	assert_false(_boss.is_window_open(), "Se cierra a los 6 s")
	assert_eq(_count("countdown_ticked"), 5, "Ticks 5..1")
	assert_eq(_count("window_closed"), 1, "Sonido de cierre")
	assert_false(_boss.is_led_red())
	assert_true(_boss.is_replica_connected(0) and _boss.is_replica_connected(1), "Al cerrarse, vuelven las dos")
	assert_eq(_count("hint_said"), 2, "Regla 3: ventana sin golpe, pista otra vez")


func test_hint_repeats_after_20_s_without_a_window_until_the_first_hit() -> void:
	await _setup(1, 1)
	_advance(20.1)
	assert_eq(_count("hint_said"), 2, "20 s sin abrir una ventana: pista otra vez")
	_drop_replicas()
	_mark_and_shoot()
	assert_eq(_boss.get_remaining_hits(), 8, "Un golpe")
	assert_false(_boss.is_window_open(), "El golpe cierra la ventana")
	assert_false(_boss.is_hint_active(), "Tras el primer golpe, sin pista")
	var before: int = _count("hint_said")
	_advance(25.0)
	_drop_replicas()
	_advance(6.2)
	assert_eq(_count("hint_said"), before, "Ni a los 20 s ni con una ventana perdida")


func test_one_hit_per_window() -> void:
	await _setup()
	_drop_replicas()
	var core: WeakPoint = _boss.get_core()
	_mark_and_shoot()
	assert_eq(_boss.get_remaining_hits(), 8)
	assert_false(core.is_enabled(), "Ventana cerrada tras el golpe")
	core.on_laser_hit(1.0, null)
	assert_eq(_boss.get_remaining_hits(), 8, "Un golpe por ventana")


func test_data_wave_warns_and_hurts_on_the_floor() -> void:
	await _setup(1, 13)
	var cfg: Dictionary = _boss.section("data_wave")
	_advance_until(func() -> bool: return _boss.get_wave_stage() == 1, 5.0)
	assert_eq(_boss.get_wave_stage(), 1, "Aviso: linea blanca")
	assert_gt(_boss.get_wave_warn_rect().size.x, 0.0)
	assert_eq(_boss.get_wave_side(), 1, "Primero hacia el lado de Isak")
	var warn: float = _advance_until(func() -> bool: return _boss.get_wave_stage() == 2, 2.0)
	assert_almost_eq(warn, float(cfg["warn_frames"]) / 12.0, 0.05, "9 cuadros de aviso")
	var sync0: float = GameState.sync_rate
	_advance_until(func() -> bool: return GameState.sync_rate < sync0, 2.0)
	assert_lt(GameState.sync_rate, sync0, "La onda dana en el suelo")


func test_phase_2_mirror_real_first_copy_late_and_silent() -> void:
	await _setup()
	_win_phase()
	assert_eq(_boss.get_phase(), 2)
	assert_eq(_boss.get_replicas().size(), 0, "Sin replicas en la fase 2")
	assert_true(_boss.is_mirror_active())
	assert_eq(_count("hint_said"), 2, "Pista de la fase 2 al empezarla")
	assert_false(_boss.is_window_open())
	_advance_until(func() -> bool: return _boss.is_window_open(), 5.0)
	assert_eq(_count("swapped"), 1, "Intercambio")
	assert_almost_eq(_boss.get_window_time_left(), 5.0, 0.05, "Caché: 5 s tras el intercambio")
	var real: Rect2 = _boss.get_slot_rect(_boss.get_real_slot())
	assert_almost_eq(_boss.get_core_point().x, real.get_center().x, 0.5, "Nucleo en el real")
	assert_true(_boss.is_led_red(), "LED rojo en el real")
	assert_false(_boss.is_copy_led_red(), "La copia aun no")
	assert_eq(_count("real_acted"), 1, "El real actua (suena)")
	assert_eq(_count("copy_acted"), 0)
	_advance(1.05)
	assert_true(_boss.is_copy_led_red(), "La copia repite 1 s tarde")
	assert_eq(_count("copy_acted"), 1)
	var copy: Rect2 = _boss.get_copy_rect()
	EventBus.pulse_fired.emit(_pulse_area(Vector2(copy.get_center().x, -58.0)))
	assert_eq(_count("copy_hit"), 1, "Pulso a la copia: chispa gris")
	assert_eq(_boss.get_remaining_hits(), 6, "La copia no tiene nucleo")
	_advance_until(func() -> bool: return not _boss.is_window_open(), 6.0)
	_advance_until(func() -> bool: return not _boss.get_shots().is_empty(), 1.5)
	assert_eq(_boss.get_shots().size(), 3, "Abanico de 3 del real")
	_advance(1.2)
	assert_gte(_count("copy_acted"), 2, "La copia lanza el suyo despues")


func test_phase_3_sectors_need_one_quake_with_all_three() -> void:
	await _setup()
	_win_phase()
	_win_phase()
	assert_eq(_boss.get_phase(), 3)
	assert_true(_boss.is_rack_up(), "El rack sube")
	assert_false(_boss.is_key_glowing())
	_advance_until(func() -> bool: return _count("beat") >= 1, 3.0)
	assert_false(_boss.get_column().is_empty(), "Compas: cae una columna de datos")
	_advance_until(func() -> bool: return _boss.are_sectors_lit(), 5.0)
	assert_true(_boss.is_key_glowing(), "Regla 4: los sectores brillan")
	var s0: Rect2 = _boss.get_sector_rect(0)
	EventBus.ground_pound_landed.emit(Rect2(s0.position.x, s0.position.y - 40.0, 64.0, 48.0), _isak)
	assert_false(_boss.is_sector_lit(0), "Un golpe suelto lo repone")
	var wide := Rect2(-10000.0, -60.0, 20000.0, 80.0)
	EventBus.combo_landed.emit(Isak.COMBO_QUAKE, wide, _isak)
	assert_eq(_count("sectors_broken"), 0, "Sin los tres encendidos no vale")
	_advance(0.6)
	assert_true(_boss.is_sector_lit(0), "Vuelve a 0,5 s")
	EventBus.combo_landed.emit(Isak.COMBO_QUAKE, wide, _isak)
	assert_eq(_count("sectors_broken"), 1, "Un Sismo con los tres los rompe a la vez")
	_advance_until(func() -> bool: return _boss.is_window_open(), 2.0)
	assert_eq(_count("rack_descended"), 1, "El rack baja")
	assert_almost_eq(_boss.get_window_time_left(), 6.0, 0.05, "Caché: 6 s")
	assert_eq(_boss.get_label(), "Desfragmentando…")
	assert_true(_boss.get_column().is_empty(), "Con la ventana no cae nada")


func test_defeat_after_nine_hits() -> void:
	await _setup()
	var blows: Array[int] = [0]
	_boss.final_blow.connect(func() -> void: blows[0] += 1)
	_win_phase()
	_win_phase()
	_win_phase()
	assert_true(_boss.is_defeated(), "Vencido")
	assert_eq(blows[0], 1, "Golpe final")
	assert_false(_boss.get_core().is_enabled())


func test_respawn_restarts_the_phase_with_its_replicas() -> void:
	await _setup()
	_boss.get_replicas()[0].register_hit(ServerNode.BY_PULSE)
	_boss.get_replicas()[0].register_hit(ServerNode.BY_PULSE)
	_advance(DT)
	_boss.restart_phase()
	_advance(DT)
	assert_eq(_boss.get_replicas().size(), 2)
	assert_true(_boss.is_replica_connected(0) and _boss.is_replica_connected(1), "Fase 1 desde el principio")


# --- Arte final (AutoSprite, 2026-11-04; docs/plan-arte-mundo-6.md) ---

func test_final_art_follows_its_state() -> void:
	await _setup()
	assert_true(_boss.has_final_art(), "Cuadros de tools/import_boss_master_node.py")
	assert_eq(String(_boss.get_art_frame()[0]), "idle", "Reposo")
	assert_not_null(_boss.get_art_texture(), "Textura del cuadro")
	_open_window()
	assert_eq(String(_boss.get_art_frame()[0]), "window_open", "Ventana: la escotilla se abre")
	_advance(2.0)
	assert_eq(int(_boss.get_art_frame()[1]), int(MasterNode.ART_ANIMS["window_open"][0]) - 1,
		"Y se queda abierta")
	_mark_and_shoot()
	_advance(DT)
	_win_phase()
	assert_eq(_boss.get_phase(), 2)
	_advance_until(func() -> bool: return _boss.is_window_open(), 12.0)
	assert_eq(String(_boss.get_art_frame()[0]), "swap", "Fase 2: tras el intercambio, el destello")
	assert_eq(String(_boss.get_art_frame(true)[0]), "idle", "La copia lo repite 1 s tarde")
	_advance(1.05)
	assert_eq(String(_boss.get_art_frame()[0]), "window_open", "Y despues la escotilla")
	assert_eq(String(_boss.get_art_frame(true)[0]), "swap", "La copia, su destello")
	_win_phase()
	assert_eq(_boss.get_phase(), 3)
	_advance(DT)
	assert_eq(String(_boss.get_art_frame()[0]), "rise", "Fase 3: arriba reordena sus bahias")
	_open_window()
	assert_eq(String(_boss.get_art_frame()[0]), "window_open", "Abajo, la ventana")
	_win_phase()
	assert_true(_boss.is_defeated())
	assert_eq(String(_boss.get_art_frame()[0]), "defeat", "Golpe final: se apaga")
	# El golpe final no vuelve a subir el rack: defeat se ve en su sitio de abajo.
	assert_eq(_boss.get_lift(), 0.0, "Tras el golpe final el rack se queda abajo")
	assert_eq(_boss.get_rack_rect(), _boss.get_base_rack_rect(), "En su sitio visible")
	_advance(1.0)
	assert_eq(_boss.get_rack_rect(), _boss.get_base_rack_rect(), "Y no sube despues")


## Arte de los cuadros (2026-11-04): defeat cabe en el lienzo (no se recorta por
## los lados) y la escotilla abierta no queda al lado de su hueco.
func test_final_art_fits_and_the_open_hatch_is_not_doubled() -> void:
	var n: int = int(MasterNode.ART_ANIMS["defeat"][0])
	for i: int in n:
		var img: Image = (load(MasterNode.ART_DIR + "master_node_defeat_%02d.png" % i) as Texture2D).get_image()
		var used: Rect2i = img.get_used_rect()
		assert_true(used.position.x > 0 and used.end.x < img.get_width(), "defeat %d sin recorte: %s" % [i, used])
	var first: Image = (load(MasterNode.ART_DIR + "master_node_window_open_00.png") as Texture2D).get_image()
	var last: Image = (load(MasterNode.ART_DIR + "master_node_window_open_%02d.png"
		% (int(MasterNode.ART_ANIMS["window_open"][0]) - 1)) as Texture2D).get_image()
	# Rejilla de la izquierda (entre el borde del cuerpo y la escotilla, a la altura del nucleo).
	var y: int = 336
	var same: int = 0
	for x: int in range(48, 88):
		if first.get_pixel(x, y) == last.get_pixel(x, y):
			same += 1
	assert_eq(same, 40, "Con la ventana abierta la rejilla de la izquierda se ve igual (sin la puerta encima)")
