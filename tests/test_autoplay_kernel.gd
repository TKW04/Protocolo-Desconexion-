# Autoplay de Kernel «El feed manda» (Kernel M2 jefe, rehecho el 2026-11-12: el Modo Kernel anterior copiaba al
# jefe del M1; docs/propuesta-kernel.md §8.1). Variantes solo con kernel_variants en el objeto autoplay (2-bossk);
# la arena 2-boss de Caché, tambien con lap 2 sin el flag, no cambia. Comportamiento de cada ataque nuevo con el
# tiempo avanzado a mano y el Isak real:
# - Caché sin variantes (sin AutoplayKernel, golpes, pausa y huecos de siempre);
# - 2-bossk: cuatro fases (4/4/4/3), pausa de 2,5 s y SIN PAUSA entre clips (huecos de 0,2 s);
# - Historias (clip «expire»): la de Isak caduca (anillo, sigue solida en el aviso), sus tiles se borran e Isak cae,
#   vuelve a publicarse; nunca con la ventana; la voz de Isak la explica y se repite al caer;
# - REC (clip «rec»): graba a Isak, el «▶» y la Repeticion nacen donde estaba y le dan quieto (dano x1,5); un paso
#   la esquiva y el clip acaba tras sus vueltas;
# - Subida (clip «upload»): aviso con dos huecos (barra y suelo, mitades contrarias), publicaciones que caen en las
#   demas columnas (dano x1,5), en el hueco no dan y se rompen en el suelo;
# - fase 4, Modo Kernel: senal (rotulo, attack_started, linea, intro sin ataques), Historias en directo (una tras
#   otra, ida y vuelta, como mucho un hueco), clips de la fase y la ventana «Siguiente en 3-2-1» con todo
#   restaurado que, a 0 sin pausa, suelta los videos de castigo y, pausada, no.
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


func _isak() -> Isak:
	return _level.get_isak()


## Pies de Isak en la celda (col, fila) (fila 5: de pie en la barra; fila 9: en el suelo).
func _place_isak(col: int, row: int) -> void:
	var isak: Isak = _isak()
	isak.global_position = Vector2((col + 0.5) * TILE, (row + 1) * TILE)
	isak.velocity = Vector2.ZERO
	_sim.settle()


func _advance(seconds: float) -> void:
	for i: int in ceili(seconds / DT - 0.001):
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


func _off_count() -> int:
	var n: int = 0
	for s: Dictionary in _kernel().get_segments():
		if s["state"] == AutoplayKernel.SEG_OFF:
			n += 1
	return n


## Empieza el clip `kind` ya y lo sigue hasta que arranca.
func _start(kind: StringName) -> void:
	_boss.start_clip(kind)
	_advance(DT)


# --- Caché intacto ---

func test_cache_arena_has_no_kernel_variants() -> void:
	await _arena(false, 2)
	assert_false(_boss.kernel_variants, "2-boss: sin el flag")
	assert_null(_boss.get_kernel(), "Sin AutoplayKernel en Caché (ni con lap 2)")
	assert_eq(_boss.get_hits_per_phase(), [5, 5, 5] as Array[int], "laps.2 tal cual")
	assert_almost_eq(_boss.get_mark_duration(), 3.0, 0.001)
	assert_almost_eq(float(_boss.phase_data(1).get("clip_gap_s")), 0.5, 0.001)
	assert_almost_eq(float(_boss.phase_data(1).get("window_s")), 5.0, 0.001)
	for kind: String in ["expire", "rec", "upload"]:
		assert_false(_boss.phase_data(1).get("clips", []).has(kind), "Sin clips de Kernel en Caché")
	assert_true(_boss.phase_data(4).is_empty(), "Sin cuarta fase")
	assert_null(_boss.get_node_or_null(^"Kernel"))


func test_cache_lap1_unchanged() -> void:
	await _arena(false, 1)
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4] as Array[int])
	assert_null(_boss.get_kernel())


# --- 2-bossk: numeros, «sin pausa» y la barra en Historias ---

func test_kernel_arena_numbers_and_stories() -> void:
	await _arena(true, 2)
	assert_true(_boss.kernel_variants, "2-bossk lleva el flag")
	assert_not_null(_kernel())
	assert_eq(_boss.get_hits_per_phase(), [4, 4, 4, 3] as Array[int], "Cuatro fases: la cuarta es el Modo Kernel")
	assert_eq(_boss.get_phase_count(), 4)
	assert_almost_eq(_boss.get_mark_duration(), 2.5, 0.001, "La pausa dura menos")
	assert_eq(_boss.get_counter_label(), "99+")
	assert_eq(_kernel().get_segments().size(), 5, "La barra de 10 tiles son 5 Historias de 2")
	assert_eq(_kernel().segment_at(_boss.get_slot_x("center")), 2, "El slot central cae en la Historia del medio")
	assert_eq(_kernel().segment_at(_boss.get_slot_x("left")), 0)
	assert_eq(_kernel().segment_at(_boss.get_slot_x("right")), 3)
	for i: int in 5:
		assert_eq(_kernel().segment_state(i), AutoplayKernel.SEG_LIVE)
		assert_true(_kernel().segment_tiles_present(i), "Las Historias empiezan publicadas (tiles en el nivel)")
	assert_true(_boss.phase_data(1).get("clips", []).has("expire"))
	assert_true(_boss.phase_data(2).get("clips", []).has("rec"))
	assert_true(_boss.phase_data(3).get("clips", []).has("upload"))


func test_no_pause_between_clips() -> void:
	await _arena(true, 2)
	_place_isak(9, 5)
	_to_phase(1)
	var gaps: Array[float] = []
	var t: float = 0.0
	var last_end: float = -1.0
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


# --- Historias que caducan (clip «expire») ---

func test_expire_takes_isaks_story_and_drops_him() -> void:
	await _arena(true, 2)
	_place_isak(9, 5)
	_to_phase(1)
	var k: AutoplayKernel = _kernel()
	var expiring: Array[int] = []
	var expired: Array[int] = []
	var restored: Array[int] = []
	k.story_expiring.connect(func(i: int) -> void: expiring.append(i))
	k.story_expired.connect(func(i: int) -> void: expired.append(i))
	k.story_restored.connect(func(i: int) -> void: restored.append(i))
	_start(Autoplay.CLIP_EXPIRE)
	assert_eq(_boss.get_clip(), Autoplay.CLIP_EXPIRE)
	assert_true(_attacks.has(&"expire_warn"), "Aviso (sonido)")
	assert_true(expiring.has(2), "La Historia de Isak (cols 9-10) caduca")
	assert_eq(expiring.size(), 2, "Dos a la vez en la fase 1")
	assert_eq(k.segment_state(2), AutoplayKernel.SEG_WARN)
	assert_almost_eq(k.segment_solid_left(2), 1.5, 0.02, "Aviso de 1,5 s")
	_advance(0.75)
	assert_true(k.segment_tiles_present(2), "En el aviso sigue solida")
	assert_true(_isak().is_on_floor())
	assert_between(k.segment_ring(2), 0.4, 0.6, "El anillo se vacia")
	assert_true(k.is_expire_busy())
	assert_true(await _advance_until(func() -> bool: return not expired.is_empty(), 1.0), "Caduca al llegar a 0")
	assert_true(expired.has(2))
	assert_false(k.segment_tiles_present(2), "Sus tiles se borran")
	assert_true(_attacks.has(&"expire"))
	assert_eq(k.get_story_falls(), 1, "Isak estaba encima: cae")
	# El espacio de fisica registra el hueco en el cuadro de fisica del motor (las pruebas avanzan a mano).
	await wait_physics_frames(2)
	assert_true(await _advance_until(func() -> bool: return _isak().global_position.y > _boss.get_bar_surface_y() + 40.0, 1.0),
		"Isak cae por el hueco")
	assert_false(k.is_expire_busy(), "El clip acaba al caducar (el hueco sigue mientras tanto)")
	assert_true(await _advance_until(func() -> bool: return restored.has(2), 2.5), "Se vuelve a publicar a los 2 s")
	assert_true(k.segment_tiles_present(2), "Sus tiles vuelven")
	assert_eq(k.segment_state(2), AutoplayKernel.SEG_LIVE)


func test_expire_on_floor_picks_random_stories_and_window_restores_all() -> void:
	await _arena(true, 2)
	_place_isak(9, 9)
	_to_phase(1)
	var k: AutoplayKernel = _kernel()
	_start(Autoplay.CLIP_EXPIRE)
	assert_eq(k.get_expiring_count(), 2, "En el suelo, dos al azar")
	assert_true(await _advance_until(func() -> bool: return _off_count() > 0, 2.0), "Caducan de verdad")
	_boss.open_window(4.0)
	_advance(DT)
	assert_eq(k.get_expiring_count(), 0, "Al abrirse la ventana todas vuelven")
	for i: int in 5:
		assert_true(k.segment_tiles_present(i))
	_advance(3.0)
	assert_eq(k.get_expiring_count(), 0, "Ninguna caduca con la ventana")


func test_expire_hint_first_time_and_after_fall() -> void:
	await _arena(true, 2)
	_place_isak(9, 5)
	var said: Array[StringName] = []
	_kernel().hint_said.connect(func(h: StringName) -> void: said.append(h))
	_to_phase(1)
	_start(Autoplay.CLIP_EXPIRE)
	assert_eq(said.count(AutoplayKernel.HINT_STORY), 1, "La voz de Isak la explica al empezar")
	assert_false(_kernel().hint_text(AutoplayKernel.HINT_STORY).is_empty())
	_advance(9.0)
	_place_isak(9, 5)
	_start(Autoplay.CLIP_EXPIRE)
	assert_true(await _advance_until(func() -> bool: return said.count(AutoplayKernel.HINT_STORY) >= 2, 2.0),
		"Se repite al caer otra vez (pasado hint_repeat_s)")


# --- REC y la Repeticion (clip «rec») ---

func test_rec_records_and_replay_hits_standing_isak() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(12, 5)
	_to_phase(2)
	var k: AutoplayKernel = _kernel()
	var loops: Array[int] = []
	k.replay_started.connect(func(l: int) -> void: loops.append(l))
	_start(Autoplay.CLIP_REC)
	assert_true(k.is_recording(), "Graba")
	assert_eq(_boss.get_screen_text(), "REC")
	assert_eq(k.get_rec_count(), 1)
	_advance(1.0)
	assert_gt(k.get_record_points().size(), 50, "Un punto por cuadro")
	assert_true(await _advance_until(func() -> bool: return k.is_replaying(), 1.0), "A los 1,5 s reproduce")
	assert_false(k.is_ghost_active(), "Primero el «▶» (play_delay_s)")
	assert_almost_eq(k.get_play_start().x, LevelLookup.isak_body_rect(_isak()).get_center().x, 2.0, "Nace donde estaba Isak")
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return k.get_replay_hits() > 0, 1.0), "Quieto, la Repeticion le da")
	assert_eq(loops, [0] as Array[int])
	assert_almost_eq(sync0 - GameState.sync_rate, 15.0, 0.01, "Dano x1,5 de Kernel")
	assert_false(k.is_rec_busy(), "Al dar, se disuelve y el clip acaba")
	assert_true(k.get_fade_rect().has_area())


func test_rec_dodged_by_stepping_aside_and_ends_after_loops() -> void:
	await _arena(true, 2)
	_place_isak(12, 5)
	_to_phase(2)
	var k: AutoplayKernel = _kernel()
	var loops: Array[int] = []
	k.replay_started.connect(func(l: int) -> void: loops.append(l))
	_start(Autoplay.CLIP_REC)
	assert_true(await _advance_until(func() -> bool: return k.is_replaying(), 2.0))
	# Un paso y medio a la izquierda antes de que la Repeticion se mueva.
	_isak().global_position.x -= TILE * 1.5
	_sim.settle()
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return not k.is_rec_busy(), 6.0), "Acaba tras sus vueltas")
	assert_eq(loops.size(), 2, "Dos vueltas en la fase 2")
	assert_eq(k.get_replay_hits(), 0, "No le da")
	assert_eq(GameState.sync_rate, sync0)


func test_rec_ghost_follows_the_recorded_path() -> void:
	await _arena(true, 2)
	_place_isak(6, 9)
	_to_phase(2)
	var k: AutoplayKernel = _kernel()
	_start(Autoplay.CLIP_REC)
	# Isak anda hacia la derecha mientras graba.
	var x0: float = _isak().global_position.x
	for i: int in ceili(1.4 / DT):
		_isak().global_position.x += 3.0
		_advance(DT)
	assert_true(await _advance_until(func() -> bool: return k.is_ghost_active(), 1.5))
	var g0: float = k.get_ghost_rect().get_center().x
	assert_almost_eq(g0, x0, 12.0, "Empieza donde empezo Isak")
	_advance(0.5)
	var g1: float = k.get_ghost_rect().get_center().x
	assert_gt(g1, g0 + 100.0, "Recorre el camino a x1,6 (hacia la derecha)")
	assert_gt(k.get_ghost_velocity().x, 200.0)
	var ahead: Vector2 = k.ghost_center_in(0.3)
	assert_gt(ahead.x, g1, "Su recorrido se conoce de antemano (el bot lo usa)")


# --- Subida (clip «upload») ---

func test_upload_warns_with_two_gaps_and_drops_posts() -> void:
	await _arena(true, 2)
	_place_isak(9, 9)
	_to_phase(3)
	var k: AutoplayKernel = _kernel()
	var dropped: Array[int] = []
	k.upload_dropped.connect(func(n: int) -> void: dropped.append(n))
	_start(Autoplay.CLIP_UPLOAD)
	assert_true(k.is_upload_warning(), "Aviso «Subiendo…»")
	assert_eq(_boss.get_screen_text(), "Subiendo…")
	assert_true(_attacks.has(&"upload_warn"))
	assert_eq(k.get_upload_gaps().size(), 2, "Dos huecos")
	assert_eq(k.get_upload_columns().size(), 7, "Publicaciones en las otras 7 parejas de columnas")
	var bar: Vector2 = Vector2(5.0 * TILE, 15.0 * TILE)
	var mid: float = _boss.get_screen_rect().get_center().x
	var on_bar: int = 0
	var on_floor: int = 0
	var bar_x: float = 0.0
	var floor_x: float = 0.0
	for g: Array in k.get_upload_gaps():
		var cx: float = (float(g[0]) + float(g[1])) * 0.5
		if float(g[0]) >= bar.x and float(g[1]) <= bar.y:
			on_bar += 1
			bar_x = cx
		else:
			on_floor += 1
			floor_x = cx
	assert_eq(on_bar, 1, "Un hueco sobre la barra")
	assert_eq(on_floor, 1, "Otro en el suelo fuera de la barra")
	assert_true((bar_x < mid) != (floor_x < mid), "En mitades contrarias")
	assert_true(await _advance_until(func() -> bool: return not dropped.is_empty(), 1.5), "Al llenarse caen")
	assert_eq(dropped[0], 7)
	assert_eq(k.get_posts().size(), 7)
	assert_true(_attacks.has(&"upload"))
	assert_true(await _advance_until(func() -> bool: return k.get_posts().size() < 7, 1.5), "Se rompen en el suelo")
	assert_true(await _advance_until(func() -> bool: return not k.is_upload_busy(), 1.0), "El clip acaba sin publicaciones")


func test_upload_post_hits_isak_under_a_column_and_not_in_the_gap() -> void:
	await _arena(true, 2)
	GameState.enemy_damage_scale = 1.5
	_place_isak(9, 5)
	_to_phase(3)
	var k: AutoplayKernel = _kernel()
	_start(Autoplay.CLIP_UPLOAD)
	# Isak bajo una columna con publicacion de la barra.
	var col: Array = []
	for c: Array in k.get_upload_columns():
		if float(c[0]) >= 5.0 * TILE and float(c[1]) <= 15.0 * TILE:
			col = c
			break
	assert_false(col.is_empty())
	_isak().global_position.x = (float(col[0]) + float(col[1])) * 0.5
	_sim.settle()
	var sync0: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return k.get_post_hits() > 0, 3.0), "La publicacion le da")
	assert_almost_eq(sync0 - GameState.sync_rate, 15.0, 0.01, "Dano x1,5")
	# Otra Subida: en el hueco de la barra no le da nada.
	assert_true(await _advance_until(func() -> bool: return not k.is_upload_busy(), 3.0))
	_place_isak(9, 5)
	_start(Autoplay.CLIP_UPLOAD)
	var gap: Array = []
	for g: Array in k.get_upload_gaps():
		if float(g[0]) >= 5.0 * TILE and float(g[1]) <= 15.0 * TILE:
			gap = g
	_isak().global_position.x = (float(gap[0]) + float(gap[1])) * 0.5
	_sim.settle()
	var sync1: float = GameState.sync_rate
	assert_true(await _advance_until(func() -> bool: return not k.is_upload_busy(), 4.0))
	assert_eq(GameState.sync_rate, sync1, "En el hueco no le da")
	assert_eq(k.get_post_hits(), 1)


# --- Fase 4: Modo Kernel, Historias en directo y «Siguiente en 3-2-1» ---

func test_phase4_kernel_mode_signal_calm_intro_then_live_stories() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	var started: Array[bool] = []
	_kernel().kernel_mode_started.connect(func() -> void: started.append(true))
	var expiring: Array[int] = []
	_kernel().story_expiring.connect(func(i: int) -> void: expiring.append(i))
	_to_phase(4)
	assert_eq(started.size(), 1, "Senal de Modo Kernel")
	assert_true(_attacks.has(&"kernel_mode"), "attack_started kernel_mode (sonido)")
	assert_true(_kernel().is_banner_visible(), "Rotulo «MODO KERNEL»")
	assert_eq(_boss.get_attack_state(), Autoplay.ATTACK_KERNEL)
	assert_true(_kernel().is_intro())
	_attacks.clear()
	_advance(2.3)
	assert_eq(_attacks.size(), 0, "2,5 s de calma al empezar")
	assert_false(_kernel().is_live())
	_advance(0.4)
	assert_false(_kernel().is_intro())
	assert_true(_kernel().is_live(), "Despues, las Historias en directo")
	assert_true(await _advance_until(func() -> bool: return expiring.size() >= 3, 6.0), "Caducan una tras otra")
	assert_eq(expiring.slice(0, 3), [0, 1, 2] as Array[int], "De izquierda a derecha")
	assert_true(await _advance_until(func() -> bool: return expiring.size() >= 7, 30.0), "Sigue (con ventanas en medio)")
	assert_eq(expiring.slice(3, 7), [3, 4, 3, 2] as Array[int], "Ida y vuelta por la barra")
	assert_true(_attacks.size() > 0, "Y mientras, los clips de la fase")


func test_phase4_live_leaves_at_most_one_hole() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var most: int = 0
	for i: int in ceili(12.0 / DT):
		_advance(DT)
		var off: int = 0
		for s: Dictionary in _kernel().get_segments():
			if s["state"] == AutoplayKernel.SEG_OFF:
				off += 1
		most = maxi(most, off)
		if _boss.is_window_open():
			break
	assert_eq(most, 1, "Un hueco que se desliza (off_s <= step_s)")


func test_phase4_next_window_restores_stories_and_punishes_when_it_expires() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var expired: Array[bool] = []
	_kernel().next_expired.connect(func() -> void: expired.append(true))
	assert_true(await _advance_until(func() -> bool: return _boss.is_window_open(), 25.0), "Ventana tras los clips")
	assert_true(_boss.is_next_window())
	assert_lte(_boss.get_countdown(), 3, "«Siguiente en 3-2-1»")
	assert_string_contains(_boss.get_screen_text(), "Siguiente en 3")
	assert_true(_boss.is_countdown_showing())
	assert_eq(_kernel().get_expiring_count(), 0, "Todas las Historias vuelven con la ventana")
	assert_false(_kernel().is_live(), "El directo se para")
	assert_true(await _advance_until(func() -> bool: return not _boss.is_window_open(), 4.0))
	assert_eq(expired.size(), 1, "A 0 sin pausa: avisa")
	assert_true(await _advance_until(func() -> bool: return _boss.get_clip() == Autoplay.CLIP_UPLOAD, 0.5),
		"Suelta otro video (Subida)")
	assert_eq(_boss.get_remaining_hits(), 3, "No cura")
	assert_true(_kernel().is_live(), "Y el directo sigue")


func test_phase4_pause_cancels_next_and_hits() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	var expired: Array[bool] = []
	_kernel().next_expired.connect(func() -> void: expired.append(true))
	assert_true(await _advance_until(func() -> bool: return _boss.is_window_open(), 25.0))
	_pause()
	assert_true(_boss.is_countdown_stopped(), "La pausa para la cuenta")
	_boss.take_core_hit(1)
	_boss.get_core().clear_mark()
	_boss._on_pause_expired()
	_advance(DT * 2)
	assert_eq(expired.size(), 0, "Pausada a tiempo: sin video de castigo")
	assert_ne(_boss.get_clip(), Autoplay.CLIP_UPLOAD)
	assert_true(_kernel().is_live(), "Siguen el directo y los clips")


func test_last_hit_of_phase4_defeats() -> void:
	await _arena(true, 2)
	_to_phase(4)
	assert_eq(_boss.get_remaining_hits(), 3)
	_advance(5.0)
	for i: int in 3:
		_boss.take_core_hit(1)
	assert_true(_boss.is_defeated())
	assert_eq(_kernel().get_expiring_count(), 0, "Todo fuera")
	assert_false(_kernel().is_live())


func test_phase4_restart_after_death_shorter_intro() -> void:
	await _arena(true, 2)
	_place_isak(12, 9)
	_to_phase(4)
	_advance(4.0)
	_boss.restart_phase()
	assert_eq(_kernel().get_expiring_count(), 0)
	assert_true(_kernel().is_intro())
	_advance(1.1)
	assert_false(_kernel().is_intro(), "Al reaparecer, 1 s de calma")
	assert_true(_kernel().is_live())
