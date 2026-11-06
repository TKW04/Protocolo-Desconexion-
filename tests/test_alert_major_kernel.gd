# Alerta Mayor de Kernel (2026-11-06, prueba del usuario del 1-bossk: «está muy fácil»; docs/propuesta-kernel.md
# §8.1). Variantes solo con kernel_variants en el objeto alert_major (1-bossk); la arena 1-boss de Caché, tambien
# con lap 2 sin el flag, no cambia. Comportamiento de cada ataque nuevo con el tiempo avanzado a mano y el Isak real:
# - Caché sin variantes (sin AlertMajorKernel, golpes y marca de laps, ventanas de siempre);
# - 1-bossk: cuatro fases (4/4/4/3), marca 2,5 s, ventanas mas cortas y vuelo mas rapido;
# - fase 1, mira de Aviso: sigue a Isak, se bloquea (6 cuadros), dispara (dano x1,5), los barridos esperan y un paso
#   tras el bloqueo la esquiva; la voz de Isak la explica y se repite al recibir el rayo;
# - fase 2, invocaciones: flecha de aviso, Aviso real con su vida, tope de vivos, se van solos y al bajar el jefe;
# - fase 4, Modo Kernel: senal (rotulo, attack_started, linea), turnos de la arena corrupta con cuenta atras y senal
#   de danado, dano x1,5 solo pisandola, dos miras escalonadas, ventana tras dos turnos y vuelta a los turnos.
extends GutTest

const KERNEL_SCENE: PackedScene = preload("res://scenes/levels/1-bossk.tscn")
const CACHE_SCENE: PackedScene = preload("res://scenes/levels/1-boss.tscn")
const IsakSim = preload("res://tests/support/isak_sim.gd")
const PATH: String = "user://test_alert_major_kernel.json"
const TILE: float = 64.0
const DT: float = 1.0 / 60.0

var _saved_path: String
var _saved_lap: int
var _saved_abilities: Dictionary = {}
var _level: GeneratedLevel
var _boss: AlertMajor
var _sim: IsakSim
var _attacks: Array[StringName] = []


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_lap = GameState.lap
	for ability: StringName in [GameState.ABILITY_PULSE, GameState.ABILITY_LASER, GameState.ABILITY_DEBUG,
			GameState.ABILITY_DASH]:
		_saved_abilities[ability] = GameState.is_ability_unlocked(ability)
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	DebugMode.input_enabled = false
	DebugMode.reset()
	GameState.debug_energy = GameState.get_debug_energy_max()
	GameState.sync_rate = GameState.get_sync_rate_max()
	_attacks.clear()


func after_each() -> void:
	if is_instance_valid(_level):
		_level.free()
	_level = null
	_boss = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.lap = _saved_lap
	GameState.save_path = _saved_path
	for ability: StringName in _saved_abilities:
		GameState.set_ability_unlocked(ability, _saved_abilities[ability])
	GameState.enemy_damage_scale = 1.0
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


# --- Utilidades ---

func _arena(kernel: bool = true, lap: int = 2) -> void:
	if is_instance_valid(_level):
		_level.free()
	_level = (KERNEL_SCENE if kernel else CACHE_SCENE).instantiate() as GeneratedLevel
	_boss = _level.get_node(^"Objects/alerta_mayor") as AlertMajor
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = lap
	_sim = IsakSim.new(DT)
	_sim.attach(_level.get_isak())
	add_child_autofree(_level)
	_sim.take_manual_control()
	await wait_physics_frames(2)
	_sim.settle()
	_boss.attack_started.connect(func(a: StringName) -> void: _attacks.append(a))


func _kernel() -> AlertMajorKernel:
	return _boss.get_kernel()


func _place_isak(col: int, row: int) -> void:
	var isak: Isak = _level.get_isak()
	isak.global_position = Vector2((col + 0.5) * TILE, (row + 1) * TILE)
	isak.velocity = Vector2.ZERO
	_sim.settle()


## Avanza `seconds` del mundo: jefe, marca, banners, miras e invocaciones (sin proceso propio) y el Isak manual.
func _advance(seconds: float, isak: bool = true) -> void:
	for i: int in ceili(seconds / DT - 0.001):
		_boss.advance(DT)
		_boss.get_core().advance_mark(DT)
		for banner: Variant in _boss.get_banners().values():
			if is_instance_valid(banner):
				(banner as SpamBanner).set_physics_process(false)
				(banner as SpamBanner).step(DT)
		for shot: NotificationShot in _boss.get_shots():
			shot.set_physics_process(false)
			shot.step(DT)
		if _kernel() != null:
			for a: WarningSign in _kernel().get_aims():
				a.set_physics_process(false)
				a.step(DT)
			for s: WarningSign in _kernel().get_summons():
				s.set_physics_process(false)
				s.step(DT)
		if isak:
			_sim.step()


func _advance_until(cond: Callable, max_s: float, isak: bool = true) -> bool:
	for i: int in ceili(max_s / DT):
		if cond.call():
			return true
		_advance(DT, isak)
	return cond.call()


## Lleva la pelea a la fase `phase` con golpes al nucleo (take_core_hit).
func _to_phase(phase: int) -> void:
	_boss.start()
	while _boss.get_phase() < phase:
		_boss.take_core_hit(1)
	assert_eq(_boss.get_phase(), phase)


# --- Caché intacto ---

func test_cache_arena_has_no_kernel_variants() -> void:
	await _arena(false, 2)
	assert_false(_boss.kernel_variants, "1-boss: sin el flag")
	assert_null(_boss.get_kernel(), "Sin AlertMajorKernel en Caché (ni con lap 2)")
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4] as Array[int], "laps.2 tal cual")
	assert_almost_eq(_boss.get_mark_duration(), 3.0, 0.001)
	assert_almost_eq(_boss.window_s_for(1), 5.0, 0.001)
	assert_almost_eq(_boss.window_s_for(2), 4.0, 0.001)
	assert_almost_eq(_boss.window_s_for(3), 5.0, 0.001)
	assert_null(_boss.get_node_or_null(^"Kernel"))


func test_cache_lap1_unchanged() -> void:
	await _arena(false, 1)
	assert_eq(_boss.get_hits_per_phase(), [3, 3, 3] as Array[int])
	assert_null(_boss.get_kernel())


# --- 1-bossk: numeros y fase nueva ---

func test_kernel_arena_numbers() -> void:
	await _arena(true, 2)
	assert_true(_boss.kernel_variants, "1-bossk lleva el flag")
	assert_not_null(_kernel())
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4, 3] as Array[int], "Cuatro fases: la cuarta es el Modo Kernel")
	assert_eq(_boss.get_phase_count(), 4)
	assert_almost_eq(_boss.get_mark_duration(), 2.5, 0.001, "Marca mas corta")
	assert_almost_eq(_boss.get_core().get_mark_duration(), 2.5, 0.001)
	assert_lt(_boss.window_s_for(1), 5.0, "Ventana de la fase 1 mas corta")
	assert_lt(_boss.window_s_for(2), 4.0)
	assert_lt(_boss.window_s_for(3), 5.0)
	assert_eq(_boss.get_counter_label(), "99+")


func test_kernel_hover_is_faster() -> void:
	await _arena(true, 2)
	_to_phase(1)
	var x0: float = _boss.get_body_center().x
	_boss.advance(0.5)
	var moved: float = absf(_boss.get_body_center().x - x0)
	assert_almost_eq(moved, 3.5 * TILE * 0.5, 2.0, "Vuela a 3,5 tiles/s (Caché 2,5)")


# --- Fase 1: mira de Aviso ---

func test_phase1_aim_tracks_locks_and_hits_standing_isak() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(12, 9)
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.is_aiming(), 8.0), "La mira empieza mientras flota")
	assert_false(aim.is_locked(), "Primero sigue a Isak")
	assert_true(_kernel().get_banner_time() < 0.0, "Sin rotulo en la fase 1")
	# Mientras apunta no empiezan barridos.
	var sweeping: bool = false
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool:
		for b: Variant in _boss.get_banners().values():
			if (b as SpamBanner).is_sweeping():
				sweeping = true
		return aim.is_locked(), 1.5))
	assert_almost_eq(aim.lock_s, 0.5, 0.001, "Bloqueo de 6 cuadros")
	assert_true(await _advance_until(func() -> bool:
		for b: Variant in _boss.get_banners().values():
			if (b as SpamBanner).is_sweeping():
				sweeping = true
		return aim.get_shot_count() > 0, 1.0))
	assert_false(sweeping, "Los barridos esperan a la mira")
	assert_eq(aim.get_hit_count(), 1, "Quieto, el rayo le da")
	assert_almost_eq(sync0 - GameState.sync_rate, 15.0, 0.01, "Dano x1,5 de Kernel")
	_advance(DT)
	assert_eq(_kernel().get_aim_hits(), 1, "El jefe cuenta el rayo que da")


func test_phase1_aim_dodged_by_stepping_after_lock() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.is_locked(), 9.0))
	# Bloqueada: se aparta un tile.
	var isak: Isak = _level.get_isak()
	isak.global_position.x += TILE * 1.5
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return aim.get_shot_count() > 0, 1.0))
	assert_eq(aim.get_hit_count(), 0, "Un paso tras el bloqueo la esquiva")
	assert_eq(GameState.sync_rate, sync0)


func test_phase1_aim_hint_first_time_and_after_hit() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	var said: Array[StringName] = []
	_kernel().hint_said.connect(func(k: StringName) -> void: said.append(k))
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.get_shot_count() > 0, 10.0))
	assert_eq(said.count(AlertMajorKernel.HINT_AIM), 1, "La voz de Isak la explica al empezar")
	assert_false(_kernel().hint_text(AlertMajorKernel.HINT_AIM).is_empty())
	# La siguiente mira que le da (pasado hint_repeat_s), la repite.
	assert_true(await _advance_until(func() -> bool: return said.count(AlertMajorKernel.HINT_AIM) >= 2, 25.0),
		"Se repite al recibir el rayo (sin haber esquivado), como mucho cada hint_repeat_s")


func test_no_aim_while_window_open() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(1)
	_boss.open_window(4.0)
	_advance(3.5)
	for a: WarningSign in _kernel().get_aims():
		assert_eq(a.get_shot_count(), 0, "Ni mira ni rayo con la ventana abierta (el jefe no flota)")


# --- Fase 2: invocaciones ---

func test_phase2_summons_warn_spawn_cap_and_leave() -> void:
	await _arena(true, 2)
	_place_isak(1, 9)
	_to_phase(2)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return not k.get_pending_summons().is_empty(), 4.0), "Avisa antes")
	assert_true(_attacks.has(&"summon"))
	var warned: bool = false
	for w: Dictionary in _boss.get_warnings():
		if String(w.get("id", "")).begins_with("summon_"):
			warned = true
	assert_true(warned, "Flecha de aviso donde saldra")
	assert_true(await _advance_until(func() -> bool: return k.get_summons().size() == 1, 1.0), "Sale un Aviso")
	var sign: WarningSign = k.get_summons()[0]
	assert_almost_eq(sign.get_health(), 2.0, 0.001, "Vida de invocacion")
	assert_true(sign.is_in_group(WarningSign.GROUP), "Es un Aviso de verdad")
	# Tope de vivos: con dos no salen mas (sin bajar a su plataforma en esta prueba).
	(_boss.get_config()["phase2"] as Dictionary)["window_every_s"] = 999.0
	assert_true(await _advance_until(func() -> bool: return k.get_summons().size() == 2, 9.0))
	_advance(7.5)
	assert_true(k.get_summons().size() + k.get_pending_summons().size() <= 2, "Como mucho dos")


func test_phase2_summons_leave_when_boss_perches() -> void:
	await _arena(true, 2)
	_place_isak(1, 9)
	_to_phase(2)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return k.get_summons().size() >= 1, 5.0))
	assert_true(await _advance_until(func() -> bool: return _boss.get_move() == AlertMajor.MOVE_DESCEND, 30.0),
		"Baja a su plataforma")
	await wait_physics_frames(1)
	assert_eq(k.get_summons().size(), 0, "Los Avisos se van al bajar el jefe")


# --- Fase 4: Modo Kernel y arena corrupta ---

func test_phase4_kernel_mode_signal() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	var started: Array = [0]
	_kernel().kernel_mode_started.connect(func() -> void: started[0] += 1)
	_to_phase(4)
	assert_eq(started[0], 1, "Empieza el Modo Kernel")
	assert_true(_attacks.has(&"kernel_mode"), "Sonido por attack_started")
	assert_true(_kernel().is_banner_visible(), "Rotulo MODO KERNEL")
	assert_eq(_kernel().get_phase4_state(), AlertMajorKernel.P4_INTRO)
	_advance(1.0)
	assert_true(_kernel().get_zones().is_empty(), "La intro no ataca")
	_advance(1.6)
	assert_false(_kernel().is_banner_visible(), "El rotulo se va")
	assert_eq(_kernel().get_phase4_state(), AlertMajorKernel.P4_TURN)
	for node: Node in BossBase.phase_nodes(_level):
		assert_false(BossBase.is_phase_node_active(node), "Sin metronomo, campanas ni parpadeos en la fase 4")


func test_phase4_corrupt_zone_countdown_and_damage() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(3, 9)
	_to_phase(4)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return not k.get_zones().is_empty(), 3.0))
	var z: Dictionary = k.get_zones()[0]
	assert_eq(z["id"], &"floor_left")
	assert_eq(z["state"], AlertMajorKernel.ZONE_WARN)
	assert_eq(k.zone_countdown(z), 3, "Cuenta atras 3-2-1")
	assert_not_null(k.get_node_or_null(^"BrokenMark"), "Senal de danado")
	var sync0: float = GameState.sync_rate
	_advance(1.0)
	assert_eq(k.zone_countdown(k.get_zones()[0]), 2)
	assert_eq(GameState.sync_rate, sync0, "Avisando no dana")
	assert_true(await _advance_until(func() -> bool: return k.get_zones()[0]["state"] == AlertMajorKernel.ZONE_ACTIVE, 2.5))
	assert_true(await _advance_until(func() -> bool: return k.get_corrupt_hits() > 0, 0.5), "Pisarla dana")
	assert_lte(GameState.sync_rate, sync0 - 15.0 + 0.01, "x1,5 de Kernel")


func test_phase4_safe_floor_takes_no_corrupt_damage() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return not k.get_zones().is_empty() \
		and k.get_zones()[0]["state"] == AlertMajorKernel.ZONE_ACTIVE, 6.0))
	_advance(2.0)
	assert_eq(k.get_corrupt_hits(), 0, "Fuera de las zonas no dana")


func test_phase4_two_staggered_aims_per_turn() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return k.get_aims()[0].is_aiming(), 5.0), "Primera mira")
	assert_false(k.get_aims()[1].is_aiming(), "La segunda, escalonada")
	assert_true(await _advance_until(func() -> bool: return k.get_aims()[1].is_aiming(), 1.0), "Segunda mira")


func test_phase4_window_after_two_turns_and_turns_resume() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var k: AlertMajorKernel = _kernel()
	assert_true(await _advance_until(func() -> bool: return _boss.is_window_open(), 20.0), "Ventana tras dos turnos")
	assert_eq(k.get_turn_index(), 2)
	assert_almost_eq(_boss.get_window_time_left(), _boss.window_s_for(4), 0.1)
	assert_true(k.get_zones().is_empty(), "Sin corrupcion con la ventana")
	assert_true(_boss.get_core_target() != Vector2.INF, "Nucleo activo")
	assert_true(await _advance_until(func() -> bool: return not k.get_zones().is_empty(), 8.0), "Vuelven los turnos")
	assert_eq(k.get_zones()[0]["id"], &"floor_right", "Tercer turno de la lista")


func test_phase4_corrupt_hint_said_in_intro() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	var said: Array[StringName] = []
	_kernel().hint_said.connect(func(kk: StringName) -> void: said.append(kk))
	_to_phase(4)
	_advance(2.0)
	assert_true(said.has(AlertMajorKernel.HINT_CORRUPT), "La voz de Isak explica la arena corrupta")


func test_last_hit_of_phase4_defeats() -> void:
	await _arena(true, 2)
	_to_phase(4)
	for i: int in 3:
		_boss.take_core_hit(1)
	assert_true(_boss.is_defeated(), "Tres golpes en el Modo Kernel")
	assert_true(_kernel().get_zones().is_empty())


func test_phase4_countdown_ticks_for_sound() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	var ticks: Array[int] = []
	_kernel().countdown_tick.connect(func(n: int) -> void: ticks.append(n))
	_to_phase(4)
	assert_true(await _advance_until(func() -> bool: return _attacks.has(&"corrupt"), 8.0), "Sonido al corromperse")
	assert_eq(ticks, [3, 2, 1] as Array[int], "Tic de la cuenta atras")


func test_phase4_restart_after_death_shorter_intro() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	_advance(5.0)
	_boss.restart_phase()
	assert_eq(_boss.get_phase(), 4, "Reaparece en el Modo Kernel")
	assert_true(_kernel().is_banner_visible(), "Vuelve la senal del Modo Kernel")
	assert_true(_kernel().get_zones().is_empty(), "Sin zonas al reaparecer")
	_advance(1.1)
	assert_eq(_kernel().get_phase4_state(), AlertMajorKernel.P4_TURN, "Intro corta al reaparecer (restart_intro_s)")
