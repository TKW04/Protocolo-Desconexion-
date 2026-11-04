# Jefe final «Isak Optimizado» en Caché (paso 21 de docs/propuesta-mundo-6.md §7.4-§7.6,
# 2026-11-04) en la arena 6-final real, con el tiempo del jefe a mano: series FIJAS
# (A, B, C) con avisos de 6-12 cuadros; «RECALCULANDO» (señal y cuenta) en el que un
# pulso aturde y un laser es un paso; la pista de la voz de Isak al empezar y repetida
# al fallar; cuatro cables que solo se encuentran con el Debug, cada uno con su gesto;
# tres aparatos en Modo Avion en orden, inertes antes de la fase 3, con la zona que
# BLOQUEA los ataques (solo aqui), la serie al vacio fuera de la zona, el aparato
# desconectado y el siguiente armado, y la zona perdida si Isak sale antes (4 s). La
# pelea entera la hace el bot (tests/test_final_bot.gd).
extends GutTest

const ARENA: PackedScene = preload("res://scenes/levels/6-final.tscn")
const PATH: String = "user://test_isak_optimized.json"
const DT: float = 1.0 / 60.0
const TILE: float = 64.0

var _saved_path: String
var _level: Node
var _boss: IsakOptimized
var _isak: Isak
var _lines: Array[String] = []


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG]:
		GameState.set_ability_unlocked(ability, true)
	DebugMode.input_enabled = false
	DebugMode.reset()
	GameState.debug_energy = GameState.get_debug_energy_max()
	GameState.sync_rate = GameState.get_sync_rate_max()
	_lines.clear()


func after_each() -> void:
	_level = null
	_boss = null
	_isak = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _setup() -> void:
	_level = ARENA.instantiate()
	for node: Node in _all(_level):
		if node is IsakOptimized:
			_boss = node as IsakOptimized
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = 1
	add_child_autofree(_level)
	_isak = _level.get_node(^"Isak") as Isak
	var box: EcoTextBox = _level.get_node_or_null(^"EcoTextBox") as EcoTextBox
	if box != null:
		box.line_started.connect(func(text: String, speaker: StringName) -> void: _lines.append("%s|%s" % [speaker, text]))
	await wait_physics_frames(2)
	_place(Vector2(4.5, 10.0))


func _all(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out


## Isak con los pies en (col, fila) (centro de la columna), quieto.
func _place(cell: Vector2) -> void:
	_isak.global_position = Vector2(cell.x * TILE, cell.y * TILE)
	_isak.velocity = Vector2.ZERO


func _run(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		_boss.advance(DT)
		for sw: AirplaneSwitch in _boss.get_devices():
			sw.advance(DT)
		t += DT


## Pulso falso: un Area2D con un circulo de radio 96 en `at` (global).
func _pulse_at(at: Vector2) -> Area2D:
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 96.0
	shape.shape = circle
	area.add_child(shape)
	add_child_autofree(area)
	area.global_position = at
	return area


func _skip_phase() -> void:
	var left: int = _boss.get_phase_hits_left()
	for i: int in left:
		_boss.take_core_hit(1)


# --- Datos y reglas fijas ---

func test_warnings_are_6_to_12_frames_and_series_are_fixed() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bosses/isak_optimized.json"))
	for id: String in data["moves"]:
		var f: int = int(data["moves"][id]["warn_frames"])
		assert_between(f, 6, 12, "Aviso de %s: %d cuadros" % [id, f])
	assert_eq(data["series"]["A"], ["dash", "pound", "pulse"])
	assert_eq(data["series"]["B"], ["edge", "laser"])
	assert_eq(data["series"]["C"], ["ram", "quake"])
	assert_false((data["phase_series"]["3"] as Array).has("C"), "Fase 3: nunca el Sismo")


func test_devices_block_attacks_only_in_the_final_arena() -> void:
	await _setup()
	var devices: Array[AirplaneSwitch] = _boss.get_devices()
	assert_eq(devices.size(), 3, "Router, portatil y celular")
	assert_eq([devices[0].device, devices[1].device, devices[2].device], [&"router", &"laptop", &"phone"])
	for sw: AirplaneSwitch in devices:
		assert_true(sw.blocks_attacks, "La señal no entra (solo aqui)")
		assert_false(sw.is_armed(), "Inertes antes de la fase 3")
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/6-1.json"))
	for obj: Dictionary in level["objects"]:
		if String(obj["type"]) == "airplane_switch":
			assert_false(bool((obj.get("params", {}) as Dictionary).get("blocks_attacks", false)), "En los niveles, no")


# --- Fase 1 «Duelo» ---

func test_phase_1_series_order_recalc_stun_and_step() -> void:
	await _setup()
	var series: Array[String] = []
	_boss.series_started.connect(func(id: String, _v: bool) -> void: series.append(id))
	var recalcs: Array[int] = [0]
	_boss.recalc_started.connect(func() -> void: recalcs[0] += 1)
	_boss.start()
	assert_eq(_boss.get_hint_count(), 1, "Pista de la voz de Isak al empezar")
	assert_true(_lines.any(func(l: String) -> bool: return l.begins_with("isak|Después de cada serie")),
		"Interlocutor isak")
	_place(Vector2(2.5, 10.0))
	var phase := _boss.get_phase_module() as FinalPhaseDuel
	var waited: float = 0.0
	while not phase.is_recalculating() and waited < 12.0:
		_run(0.1)
		waited += 0.1
	assert_eq(series, ["A"], "Primero la serie A")
	assert_true(phase.is_recalculating(), "Tras la serie, RECALCULANDO")
	assert_eq(recalcs[0], 1)
	assert_true(_boss.is_window_open(), "Cuenta: la ventana de recalc_s")
	assert_almost_eq(_boss.get_window_time_left(), 1.5, 0.05)
	assert_eq(_boss.get_label(), "RECALCULANDO", "Señal: el rotulo")
	assert_false(_boss.is_series_running(), "Se para en seco")
	var copy: Vector2 = _boss.get_copy_position()
	assert_true(_boss.get_phase_module().on_pulse(_pulse_at(copy + Vector2(-50.0, -56.0))), "Un pulso la aturde")
	assert_true(phase.is_stunned())
	assert_almost_eq(_boss.get_window_time_left(), 2.0, 0.05, "Aturdida 2 s")
	var before: int = _boss.get_remaining_hits()
	_boss._on_copy_laser(1.0, null)
	assert_eq(_boss.get_remaining_hits(), before - 1, "Aturdida, un laser es un paso")
	assert_false(_boss.is_window_open())
	waited = 0.0
	while series.size() < 2 and waited < 6.0:
		_run(0.1)
		waited += 0.1
	assert_eq(series, ["A", "B"], "Despues la B")


func test_laser_without_stun_is_deflected_and_a_missed_window_repeats_the_hint() -> void:
	await _setup()
	var deflected: Array[int] = [0]
	_boss.copy_deflected.connect(func() -> void: deflected[0] += 1)
	_boss.start()
	_place(Vector2(2.5, 10.0))
	_boss._on_copy_laser(1.0, null)
	assert_eq(deflected[0], 1, "Sin aturdir: chispa, nada")
	var phase := _boss.get_phase_module() as FinalPhaseDuel
	var waited: float = 0.0
	while not phase.is_recalculating() and waited < 12.0:
		_run(0.1)
		waited += 0.1
	var hints: int = _boss.get_hint_count()
	_run(1.7)
	assert_false(phase.is_recalculating(), "La ventana se cierra sola")
	assert_eq(_boss.get_hint_count(), hints + 1, "Pista repetida al fallar")


func test_copy_attacks_hurt_isak_on_the_floor() -> void:
	await _setup()
	_boss.start()
	_place(Vector2(8.5, 10.0))
	var sync0: float = GameState.sync_rate
	_run(3.0)
	assert_lt(GameState.sync_rate, sync0, "La serie A le alcanza en el suelo")


# --- Fase 2 «Cables» ---

func test_phase_2_cables_need_the_debug_and_their_gesture() -> void:
	await _setup()
	_boss.start()
	_skip_phase()
	assert_eq(_boss.get_phase(), 2)
	var phase := _boss.get_phase_module() as FinalPhaseCables
	assert_eq(phase.get_cable_count(), 4)
	assert_eq([phase.get_gesture(0), phase.get_gesture(1), phase.get_gesture(2), phase.get_gesture(3)],
		["compress_touch", "pulse", "ground_pound", "laser_window"], "Un gesto distinto por cable")
	# Sin Debug no se encuentra: el pulso al conector del armario no corta.
	var ward: Rect2 = phase.get_rect(1)
	_place(Vector2(16.5, 6.0))
	_run(0.5)
	assert_false(phase.is_found(1), "Sin Debug, no se ve")
	assert_false(phase.on_pulse(_pulse_at(ward.get_center() + Vector2(0.0, 30.0))), "Sin encontrarlo, no corta")
	# Con el Debug activo cerca, se encuentra y brilla.
	var found: Array[int] = []
	_boss.cable_found.connect(func(i: int) -> void: found.append(i))
	for i: int in 80:
		DebugMode.step(DT, true)
	assert_true(DebugMode.is_active(), "Debug activo")
	_run(0.1)
	assert_true(phase.is_found(1), "Con el Debug cerca, el conector brilla")
	assert_true(found.has(1))
	assert_true(phase.on_pulse(_pulse_at(ward.get_center() + Vector2(0.0, 30.0))), "Pulso de pie en el armario: corta")
	assert_eq(phase.get_cuts(), 1)
	assert_eq(_boss.get_humanity(), 1, "Se humaniza")
	# Golpe al suelo en la cama.
	_place(Vector2(3.5, 8.0))
	_run(0.1)
	assert_true(phase.is_found(2))
	phase.on_ground_pound(Rect2(phase.get_rect(2).position + Vector2(-40.0, 10.0), Vector2(128.0, 40.0)))
	assert_eq(phase.get_cuts(), 2, "Golpe al suelo sobre la cama: corta")
	# Laser a la ventana (rebote).
	_place(Vector2(7.5, 6.0))
	_run(0.1)
	_place(Vector2(1.5, 6.0))
	_run(0.1)
	assert_true(phase.is_found(3))
	_boss._on_window_laser(1.0, null)
	assert_eq(phase.get_cuts(), 3, "Laser a la ventana: corta")
	# Bajo el escritorio: tocarlo SIN comprimir no corta.
	_place(Vector2(13.0, 10.0))
	_run(0.2)
	assert_true(phase.is_found(0))
	assert_false(phase.is_cut(0), "Sin comprimir, no")
	assert_gt(_boss.get_series_gap(), 2.5 + 1.4, "Pausas mas largas por corte")


# --- Fase 3 «Detenerse» ---

func test_phase_3_devices_in_order_zone_blocks_and_void_series() -> void:
	await _setup()
	_boss.start()
	_skip_phase()
	_skip_phase()
	assert_eq(_boss.get_phase(), 3)
	var devices: Array[AirplaneSwitch] = _boss.get_devices()
	assert_true(devices[0].is_armed() and devices[0].is_highlighted(), "Parpadea el router")
	assert_false(devices[1].is_armed() or devices[2].is_armed(), "Los demas, apagados")
	# Isak en la estanteria, junto al router: lo enciende.
	_place(Vector2(7.5, 6.0))
	_run(0.05)
	devices[0].activate()
	_run(0.05)
	assert_true(devices[0].is_isak_inside(), "Dentro de la zona")
	assert_true(_boss.is_isak_shielded(), "La señal no entra")
	var voids: Array[int] = []
	_boss.void_miss.connect(func(i: int) -> void: voids.append(i))
	var blocked: Array[int] = [0]
	_boss.blocked.connect(func() -> void: blocked[0] += 1)
	var sync0: float = GameState.sync_rate
	_run(3.0)
	assert_eq(voids, [0], "La serie al vacio desconecta el router")
	var vx: float = _boss.get_void_x()
	assert_gt(absf(vx - devices[0].get_zone_center().x), devices[0].get_radius_px(), "Fuera de la zona")
	assert_true(devices[0].is_disconnected())
	assert_true(devices[1].is_armed(), "Parpadea el portatil")
	assert_eq(GameState.sync_rate, sync0, "Dentro de la zona no le dana")
	assert_eq(_boss.get_phase_hits_left(), 2, "Un tercio del agotamiento")


func test_phase_3_leaving_the_zone_early_closes_it() -> void:
	await _setup()
	_boss.start()
	_skip_phase()
	_skip_phase()
	var router: AirplaneSwitch = _boss.get_devices()[0]
	_place(Vector2(7.5, 6.0))
	_run(0.05)
	router.activate()
	_run(0.1)
	var lost: Array[int] = [0]
	_boss.zone_lost.connect(func() -> void: lost[0] += 1)
	_place(Vector2(14.5, 10.0))
	_run(0.1)
	assert_eq(lost[0], 1, "Sale antes: la copia lo ve")
	assert_true(router.is_cooling(), "La zona se cierra")
	assert_almost_eq(router.get_cooldown_left(), 4.0, 0.2, "Enfriamiento de 4 s")
	assert_eq(_boss.get_phase_hits_left(), 3, "El agotamiento no baja")
	assert_false(router.is_disconnected())
