# Autoplay de Kernel (Kernel M2 jefe, 2026-11-10; rehecho como Alerta Mayor de Kernel; docs/propuesta-kernel.md
# §8.1). Variantes solo con kernel_variants en el objeto autoplay (2-bossk); la arena 2-boss de Caché, tambien con
# lap 2 sin el flag, no cambia. Comportamiento de cada ataque nuevo con el tiempo avanzado a mano y el Isak real:
# - Caché sin variantes (sin AutoplayKernel, golpes, pausa y huecos de siempre);
# - 2-bossk: cuatro fases (4/4/4/3), pausa de 2,5 s y SIN PAUSA entre clips (huecos de 0,2 s);
# - fase 1, mira de la pantalla (clip «aim»): sigue a Isak, se bloquea (6 cuadros), dispara (dano x1,5), la barra no
#   la tapa, un paso tras el bloqueo la esquiva; la voz de Isak la explica y se repite al recibir el rayo;
# - fase 2, invocaciones: flecha de aviso, clones que persiguen por la barra (dano x1,5), tope de vivos, ninguno con
#   la ventana, un golpe al suelo en la barra los borra;
# - fase 4, Modo Kernel: senal (rotulo, attack_started, linea, intro sin ataques), turnos de la arena corrupta con
#   cuenta atras y senal de danado, dano x1,5 solo pisandola, dos miras escalonadas, ventana «Siguiente en 3-2-1»
#   tras dos turnos que, a 0 sin pausa, suelta otro video y, pausada, deja seguir los turnos.
extends GutTest

const KERNEL_SCENE: PackedScene = preload("res://scenes/levels/2-bossk.tscn")
const CACHE_SCENE: PackedScene = preload("res://scenes/levels/2-boss.tscn")
const IsakSim = preload("res://tests/support/isak_sim.gd")
const PATH: String = "user://test_autoplay_kernel.json"
const TILE: float = 64.0
const DT: float = 1.0 / 60.0

var _saved_path: String
var _saved_lap: int
var _level: GeneratedLevel
var _boss: Autoplay
var _sim: IsakSim
var _attacks: Array[StringName] = []
var _config: DebugModeConfig = DebugModeConfig.shared()


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_lap = GameState.lap
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	DebugMode.input_enabled = false
	DebugMode.reset()
	GameState.debug_energy = GameState.get_debug_energy_max()
	GameState.sync_rate = GameState.get_sync_rate_max()
	_attacks.clear()
	_no_aims = false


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
	GameState.enemy_damage_scale = 1.0
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


# --- Utilidades ---

func _arena(kernel: bool = true, lap: int = 2) -> void:
	if is_instance_valid(_level):
		_level.free()
	_level = (KERNEL_SCENE if kernel else CACHE_SCENE).instantiate() as GeneratedLevel
	_boss = _level.get_node(^"Objects/autoplay") as Autoplay
	_boss.intro_on_arrival = false
	_boss.defeat_sequence = false
	_boss.auto_process = false
	_boss.lap_override = lap
	_sim = IsakSim.new(DT)
	_sim.attach(_level.get_isak())
	add_child_autofree(_level)
	_boss.get_core().auto_process = false
	_sim.take_manual_control()
	await wait_physics_frames(2)
	_sim.settle()
	_boss.attack_started.connect(func(a: StringName) -> void: _attacks.append(a))


func _kernel() -> AutoplayKernel:
	return _boss.get_kernel()


## Pies de Isak en la celda (col, fila) (fila 5: de pie en la barra; fila 9: en el suelo).
func _place_isak(col: int, row: int) -> void:
	var isak: Isak = _level.get_isak()
	isak.global_position = Vector2((col + 0.5) * TILE, (row + 1) * TILE)
	isak.velocity = Vector2.ZERO
	_sim.settle()


## Sin miras (pruebas de la arena corrupta: el rayo daria antes y sus cuadros invulnerables taparian la zona).
var _no_aims: bool = false


func _advance(seconds: float) -> void:
	for i: int in ceili(seconds / DT - 0.001):
		if _no_aims and _kernel() != null:
			for a: WarningSign in _kernel().get_aims():
				a.cancel_aim()
		_boss.advance(DT)
		_boss.get_core().advance_mark(DT)
		_sim.step()


func _advance_until(cond: Callable, max_s: float) -> bool:
	for i: int in ceili(max_s / DT):
		if cond.call():
			return true
		_advance(DT)
	return cond.call()


func _to_phase(phase: int) -> void:
	_boss.start()
	while _boss.get_phase() < phase:
		_boss.take_core_hit(1)
	assert_eq(_boss.get_phase(), phase)


func _debug_on() -> void:
	if not DebugMode.is_active():
		for i: int in roundi(_config.activation_hold_s / DT):
			DebugMode.step(DT, true)
		DebugMode.step(DT, false)


## Pausa con el Debug + golpe al suelo en el cabezal.
func _pause() -> void:
	_debug_on()
	assert_true(_boss.get_core().receive_ground_pound(Vector2(_boss.get_playhead_x(), _boss.get_bar_surface_y())))
	assert_true(_boss.is_paused())
	DebugMode.reset()


## Golpe al suelo de Isak en la barra (la onda: la caja de 1,5 tiles a sus pies).
func _pound_on_bar(x: float) -> void:
	var y: float = _boss.get_bar_surface_y()
	EventBus.ground_pound_landed.emit(Rect2(x - 96.0, y - 64.0, 192.0, 64.0), _level.get_isak())


# --- Caché intacto ---

func test_cache_arena_has_no_kernel_variants() -> void:
	await _arena(false, 2)
	assert_false(_boss.kernel_variants, "2-boss: sin el flag")
	assert_null(_boss.get_kernel(), "Sin AutoplayKernel en Caché (ni con lap 2)")
	assert_eq(_boss.get_hits_per_phase(), [5, 5, 5] as Array[int], "laps.2 tal cual")
	assert_almost_eq(_boss.get_mark_duration(), 3.0, 0.001)
	assert_almost_eq(float(_boss.phase_data(1).get("clip_gap_s")), 0.5, 0.001)
	assert_almost_eq(float(_boss.phase_data(1).get("window_s")), 5.0, 0.001)
	assert_false(_boss.phase_data(1).get("clips", []).has("aim"))
	assert_true(_boss.phase_data(4).is_empty(), "Sin cuarta fase")
	assert_null(_boss.get_node_or_null(^"Kernel"))


func test_cache_lap1_unchanged() -> void:
	await _arena(false, 1)
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4] as Array[int])
	assert_null(_boss.get_kernel())


# --- 2-bossk: numeros y «sin pausa» ---

func test_kernel_arena_numbers() -> void:
	await _arena(true, 2)
	assert_true(_boss.kernel_variants, "2-bossk lleva el flag")
	assert_not_null(_kernel())
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4, 3] as Array[int], "Cuatro fases: la cuarta es el Modo Kernel")
	assert_eq(_boss.get_phase_count(), 4)
	assert_almost_eq(_boss.get_mark_duration(), 2.5, 0.001, "La pausa dura menos")
	assert_almost_eq(_boss.get_core().get_mark_duration(), 2.5, 0.001)
	assert_eq(_boss.get_counter_label(), "99+")


func test_no_pause_between_clips() -> void:
	await _arena(true, 2)
	_place_isak(9, 5)
	_to_phase(1)
	var gaps: Array[float] = []
	var t: float = 0.0
	var last_end: float = -1.0
	# El arranque de la fase (first_delay_s) no cuenta: solo los huecos entre dos clips.
	var was_gap: bool = true
	for i: int in ceili(14.0 / DT):
		var gap: bool = _boss.get_attack_state() == Autoplay.ATTACK_GAP
		if gap and not was_gap:
			last_end = t
		elif not gap and was_gap and last_end >= 0.0 and _boss.get_attack_state() != Autoplay.ATTACK_WINDOW:
			gaps.append(t - last_end)
		was_gap = gap
		_advance(DT)
		t += DT
		if _boss.is_window_open():
			break
	assert_gt(gaps.size(), 0, "Hubo huecos entre clips")
	for g: float in gaps:
		assert_lt(g, 0.3, "Sin pausa: los clips se encadenan (hueco %.2f s; Caché 0,5)" % g)


# --- Fase 1: mira de la pantalla ---

func test_phase1_aim_clip_tracks_locks_and_hits_standing_isak() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(12, 5)
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.is_aiming(), 10.0), "La mira llega en su turno de clip")
	assert_eq(_boss.get_clip(), Autoplay.CLIP_AIM, "Es un clip de la pantalla")
	assert_true(_attacks.has(Autoplay.CLIP_AIM))
	assert_false(aim.is_locked(), "Primero sigue a Isak")
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return aim.is_locked(), 1.5))
	assert_almost_eq(aim.lock_s, 0.5, 0.001, "Bloqueo de 6 cuadros")
	assert_true(await _advance_until(func() -> bool: return aim.get_shot_count() > 0, 1.0))
	assert_eq(aim.get_hit_count(), 1, "Quieto en la barra, el rayo le da (la barra no la tapa)")
	assert_almost_eq(sync0 - GameState.sync_rate, 15.0, 0.01, "Dano x1,5 de Kernel")
	_advance(DT)
	assert_eq(_kernel().get_aim_hits(), 1)
	# Tras el rayo el clip acaba y sigue el siguiente.
	assert_true(await _advance_until(func() -> bool: return _boss.get_clip() != Autoplay.CLIP_AIM, 1.0))


func test_phase1_aim_dodged_by_stepping_after_lock() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.is_locked(), 12.0))
	var isak: Isak = _level.get_isak()
	isak.global_position.x += TILE * 1.5
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return aim.get_shot_count() > 0, 1.0))
	assert_eq(aim.get_hit_count(), 0, "Un paso tras el bloqueo la esquiva")
	assert_eq(GameState.sync_rate, sync0)


func test_phase1_aim_hint_first_time_and_after_hit() -> void:
	await _arena(true, 2)
	_place_isak(12, 5)
	var said: Array[StringName] = []
	_kernel().hint_said.connect(func(k: StringName) -> void: said.append(k))
	_to_phase(1)
	var aim: WarningSign = _kernel().get_aims()[0]
	assert_true(await _advance_until(func() -> bool: return aim.get_shot_count() > 0, 12.0))
	assert_eq(said.count(AutoplayKernel.HINT_AIM), 1, "La voz de Isak la explica al empezar")
	assert_false(_kernel().hint_text(AutoplayKernel.HINT_AIM).is_empty())
	# Tras un golpe recibido, la siguiente mira que le da (pasado hint_repeat_s) la repite.
	assert_true(await _advance_until(func() -> bool: return said.count(AutoplayKernel.HINT_AIM) >= 2, 40.0),
		"Se repite al recibir el rayo (sin haber esquivado), como mucho cada hint_repeat_s")


func test_no_aim_while_window_open() -> void:
	await _arena(true, 2)
	_place_isak(12, 5)
	_to_phase(1)
	_boss.open_window(3.5)
	_advance(3.0)
	for a: WarningSign in _kernel().get_aims():
		assert_eq(a.get_shot_count(), 0, "Ni mira ni rayo con la ventana abierta")


# --- Fase 2: clones que persiguen por la barra ---

func test_phase2_summons_warn_spawn_and_chase_on_bar() -> void:
	await _arena(true, 2)
	_place_isak(9, 5)
	_to_phase(2)
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_pending_summons().is_empty(), 4.0),
		"La invocacion avisa (flecha)")
	assert_true(_attacks.has(&"summon"))
	var at: Vector2 = _kernel().get_pending_summons()[0]["at"]
	assert_almost_eq(at.y, _boss.get_bar_surface_y(), 0.5, "En la barra")
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_clones().is_empty(), 1.0))
	var clone: VideoClone = _kernel().get_clones()[0]
	assert_gt(clone.chase_speed_px_s, 0.0, "Persigue")
	var d0: float = absf(clone.global_position.x - _level.get_isak().global_position.x)
	_advance(0.6)
	assert_true(is_instance_valid(clone))
	assert_almost_eq(clone.global_position.y, _boss.get_bar_surface_y(), 4.0, "Sigue en la barra")
	assert_lt(absf(clone.global_position.x - _level.get_isak().global_position.x), d0 - 40.0, "Va hacia Isak")


func test_phase2_clone_hits_with_kernel_damage_and_cap() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(9, 5)
	_to_phase(2)
	var amounts: Array[float] = []
	_kernel().summon_spawned.connect(func(c: VideoClone) -> void:
		c.hit_player.connect(func(a: float) -> void: amounts.append(a)))
	var hit: bool = await _advance_until(func() -> bool: return _kernel().get_clone_hits() > 0, 12.0)
	assert_true(hit, "El clon alcanza a Isak quieto")
	assert_almost_eq(amounts[0] if not amounts.is_empty() else 0.0, 15.0, 0.01, "Dano x1,5")
	var most: int = 0
	for i: int in ceili(20.0 / DT):
		_advance(DT)
		most = maxi(most, _kernel().get_clones().size() + _kernel().get_pending_summons().size())
		if _boss.is_window_open():
			break
	assert_lte(most, 2, "Como mucho 2 vivos")


func test_phase2_ground_pound_on_bar_clears_clones() -> void:
	await _arena(true, 2)
	_place_isak(9, 9)
	_to_phase(2)
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_clones().is_empty(), 5.0))
	_pound_on_bar(_boss.get_slot_x("center"))
	_advance(DT)
	assert_eq(_kernel().get_clones().size(), 0, "Un golpe al suelo en la barra los borra a todos")
	assert_eq(_kernel().get_summons_cleared(), 1)
	# Un golpe en el suelo (lejos de la barra) no los toca.
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_clones().is_empty(), 20.0))
	EventBus.ground_pound_landed.emit(Rect2(500.0, 576.0, 192.0, 64.0), _level.get_isak())
	_advance(DT)
	assert_gt(_kernel().get_clones().size(), 0, "El golpe en el suelo no borra los de la barra")


func test_phase2_no_summons_with_window_open() -> void:
	await _arena(true, 2)
	_place_isak(9, 9)
	_to_phase(2)
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_clones().is_empty(), 5.0))
	_boss.open_window(4.0)
	_advance(DT * 2)
	assert_eq(_kernel().get_clones().size(), 0, "Al abrirse la ventana los clones se van (queda limpia)")
	_advance(3.9)
	assert_eq(_kernel().get_pending_summons().size() + _kernel().get_clones().size(), 0, "Nada con la ventana")


# --- Fase 4: Modo Kernel ---

func test_phase4_kernel_mode_signal_and_calm_intro() -> void:
	await _arena(true, 2)
	_place_isak(12, 5)
	var started: Array[bool] = []
	_kernel().kernel_mode_started.connect(func() -> void: started.append(true))
	_to_phase(4)
	assert_eq(started.size(), 1, "Senal de Modo Kernel")
	assert_true(_attacks.has(&"kernel_mode"), "attack_started kernel_mode (sonido)")
	assert_true(_kernel().is_banner_visible(), "Rotulo «MODO KERNEL»")
	assert_eq(_boss.get_attack_state(), Autoplay.ATTACK_KERNEL)
	_attacks.clear()
	_no_aims = false
	_advance(2.3)
	assert_eq(_attacks.size(), 0, "2,5 s de calma al empezar")
	assert_eq(_kernel().get_zones().size(), 0)
	_advance(0.4)
	assert_gt(_kernel().get_zones().size(), 0, "Despues, la arena corrupta")


func test_phase4_corrupt_zone_countdown_and_damage() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	# Turno 0: barra izquierda + suelo derecho. Isak en la barra izquierda.
	_no_aims = true
	_place_isak(6, 5)
	_to_phase(4)
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_zones().is_empty(), 3.0))
	var z: Dictionary = _kernel().get_zones()[0]
	assert_eq(z["id"], &"bar_left")
	assert_eq(_kernel().zone_countdown(z), 3, "Cuenta atras 3")
	_advance(1.1)
	assert_eq(_kernel().zone_countdown(_kernel().get_zones()[0]), 2)
	var sync0: float = GameState.sync_rate
	assert_eq(sync0, GameState.get_sync_rate_max(), "En el aviso no dana")
	assert_true(await _advance_until(func() -> bool: return _kernel().get_corrupt_hits() > 0, 2.5),
		"Al llegar a 0, pisarla dana")
	assert_almost_eq(GameState.sync_rate, sync0 - 15.0, 0.5, "Dano x1,5")


func test_phase4_safe_spot_takes_no_corrupt_damage() -> void:
	await _arena(true, 2)
	_no_aims = true
	_place_isak(12, 5)
	_to_phase(4)
	assert_true(await _advance_until(func() -> bool:
		return not _kernel().get_zones().is_empty() and _kernel().get_zones()[0]["state"] == AutoplayKernel.ZONE_ACTIVE, 6.5))
	_advance(1.0)
	assert_eq(_kernel().get_corrupt_hits(), 0, "La barra derecha es segura en el turno 0")


func test_phase4_two_staggered_aims_per_turn() -> void:
	await _arena(true, 2)
	_place_isak(12, 5)
	_to_phase(4)
	assert_true(await _advance_until(func() -> bool: return _kernel().get_aims()[0].is_aiming(), 5.0))
	assert_false(_kernel().get_aims()[1].is_aiming(), "La segunda, escalonada")
	assert_true(await _advance_until(func() -> bool: return _kernel().get_aims()[1].is_aiming(), 1.0))


func test_phase4_next_window_after_two_turns_and_punish() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var expired: Array[bool] = []
	_kernel().next_expired.connect(func() -> void: expired.append(true))
	assert_true(await _advance_until(func() -> bool: return _boss.is_window_open(), 20.0), "Ventana tras dos turnos")
	assert_eq(_kernel().get_turns_done(), 2)
	assert_true(_boss.is_next_window())
	assert_lte(_boss.get_countdown(), 3, "«Siguiente en 3-2-1»")
	assert_string_contains(_boss.get_screen_text(), "Siguiente en 3")
	assert_true(_boss.is_countdown_showing())
	assert_true(await _advance_until(func() -> bool: return not _boss.is_window_open(), 4.0))
	assert_eq(expired.size(), 1, "A 0 sin pausa: avisa")
	assert_true(await _advance_until(func() -> bool: return _boss.get_clip() == Autoplay.CLIP_RAYS, 0.5),
		"Suelta otro video (rayos)")
	assert_eq(_boss.get_remaining_hits(), 3, "No cura")
	# Tras los videos de castigo siguen los turnos.
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_zones().is_empty(), 12.0))
	assert_eq(_boss.get_attack_state(), Autoplay.ATTACK_KERNEL)


func test_phase4_pause_cancels_next_and_hits() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var expired: Array[bool] = []
	_kernel().next_expired.connect(func() -> void: expired.append(true))
	assert_true(await _advance_until(func() -> bool: return _boss.is_window_open(), 20.0))
	_pause()
	assert_true(_boss.is_countdown_stopped(), "La pausa para la cuenta")
	_boss.take_core_hit(1)
	_boss.get_core().clear_mark()
	_boss._on_pause_expired()
	_advance(DT * 2)
	assert_eq(expired.size(), 0, "Pausada a tiempo: sin video de castigo")
	assert_ne(_boss.get_clip(), Autoplay.CLIP_RAYS)
	assert_true(await _advance_until(func() -> bool: return not _kernel().get_zones().is_empty(), 1.0),
		"Siguen los turnos")


func test_phase4_countdown_ticks_for_sound() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var ticks: Array[int] = []
	_kernel().countdown_tick.connect(func(v: int) -> void: ticks.append(v))
	_advance(2.5 + 3.1)
	assert_eq(ticks, [3, 2, 1] as Array[int], "Un tic por numero")


func test_last_hit_of_phase4_defeats() -> void:
	await _arena(true, 2)
	_to_phase(4)
	assert_eq(_boss.get_remaining_hits(), 3)
	for i: int in 3:
		_boss.take_core_hit(1)
	assert_true(_boss.is_defeated())
	assert_eq(_kernel().get_zones().size(), 0, "Todo fuera")


func test_phase4_restart_after_death_shorter_intro() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	_advance(4.0)
	_boss.restart_phase()
	assert_eq(_kernel().get_zones().size(), 0)
	_advance(1.1)
	assert_gt(_kernel().get_zones().size(), 0, "Al reaparecer, 1 s de calma")
