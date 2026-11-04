# Camara por secciones del Mundo 6 (2026-11-03, paso 5 de
# docs/propuesta-mundo-6.md §11; 6-1 §4.1): SectionCamera
# (scripts/player/section_camera.gd, data/camera_sections.json) = torre fuera de
# la banda scroll.section y scroll forzado dentro, parado al entrar y arriba (al
# salir); el borde que dana solo cuenta con el scroll en marcha; la banda hecha no
# se repite; reaparecer la deja en su parada. Con una configuracion sintetica y en
# la sala scenes/levels/secciones_test.tscn con Isak simulado.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SCENE: PackedScene = preload("res://scenes/levels/secciones_test.tscn")
const DT: float = 1.0 / 60.0
const T: float = 64.0
const VIEW: Vector2 = Vector2(1280.0, 720.0)
const EPS: float = 0.01
const LIMITS: Rect2 = Rect2(0.0, 0.0, 24.0 * T, 50.0 * T)

## La de la sala: banda 14-37, parada de entrada hasta la fila 34, parada en la 27.
const CONFIG: Dictionary = {
	"section": [14, 37],
	"start_resume_row": 34,
	"default_speed_tiles_s": 0.6,
	"stages": [{"y_from": 14, "y_to": 37, "speed_tiles_s": 0.6}],
	"stops": [{"id": "mitad", "at_row": 27, "resume_row": 24}],
	"safe_respawn": [[3, 36], [13, 34], [8, 32], [13, 30], [8, 28], [13, 26], [8, 24], [13, 22], [8, 20],
		[13, 18], [8, 16], [3, 14]],
}

var _level: GeneratedLevel
var _isak: Isak
var _sim: IsakSim


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX
	DebugMode.input_enabled = false
	DebugMode.reset()


func after_each() -> void:
	if is_instance_valid(_level):
		_level.free()
	_level = null
	DebugMode.reset()
	DebugMode.input_enabled = true
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL


func _bands() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, 256), Vector2(256, 896), Vector2(896, 2432), Vector2(2432, 3200)])


func _camera() -> SectionCamera:
	var cam := SectionCamera.load_from_file()
	cam.configure(VIEW, LIMITS, _bands(), CONFIG, T)
	return cam


func _feet(col: float, row: int) -> Vector2:
	return Vector2((col + 0.5) * T, float(row) * T)


func _run(cam: SectionCamera, feet: Vector2, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		cam.update(feet, true, DT, DT)


# --- Datos y banda ---

func test_data_and_band() -> void:
	var cam := _camera()
	assert_almost_eq(cam.blend_s, 0.35, EPS, "Fundido de data/camera_sections.json")
	assert_eq(cam.band(), Vector2(14.0 * T, 38.0 * T), "Banda en px (filas 14-37)")
	assert_true(cam.in_band(_feet(3, 37)), "De pie en el suelo de la sala de entrada: dentro")
	assert_false(cam.in_band(_feet(3, 49)), "Vestibulo: fuera")


func test_scroll_without_section_is_unchanged() -> void:
	var cam := ScrollCamera.load_from_file()
	var config: Dictionary = CONFIG.duplicate(true)
	config.erase("section")
	cam.configure(VIEW, LIMITS, config, T)
	assert_false(cam.has_band(), "Sin section, sin banda (Mundo 2)")
	assert_almost_eq(cam.get_bottom(), 50.0 * T, EPS, "Arranca abajo del nivel")


# --- Torre fuera, scroll dentro ---

func test_tower_below_the_band() -> void:
	var cam := _camera()
	cam.snap(_feet(3, 49))
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER)
	_run(cam, _feet(3, 49), 1.0)
	assert_almost_eq(cam.get_center(), cam.tower.get_center(), Vector2(EPS, EPS), "La torre manda")
	assert_false(cam.edge_active(), "Sin borde en la torre")


func test_entering_the_band_parks_the_scroll_until_isak_climbs() -> void:
	var cam := _camera()
	cam.snap(_feet(3, 49))
	_run(cam, _feet(19, 37), 0.1)
	assert_true(cam.is_scrolling(), "Al entrar se enciende el scroll")
	assert_true(cam.is_entry_parked(), "Parado al entrar")
	assert_false(cam.edge_active(), "En la parada de entrada el borde no cuenta")
	assert_almost_eq(cam.scroll.get_bottom(), 38.0 * T, EPS, "Borde de abajo en el de la banda")
	_run(cam, _feet(19, 37), 3.0)
	assert_almost_eq(cam.scroll.get_bottom(), 38.0 * T, EPS, "Sigue parado mientras no sube")
	assert_false(cam.is_blending(), "El fundido termina")
	assert_almost_eq(cam.get_center().y, 38.0 * T - VIEW.y * 0.5, EPS, "Vista del scroll")
	_run(cam, _feet(13, 33), 2.0)
	assert_false(cam.is_entry_parked(), "Arranca al subir por encima de la fila 34")
	assert_true(cam.edge_active())
	assert_lt(cam.scroll.get_bottom(), 38.0 * T, "Sube")


func test_blend_between_modes_is_smooth() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 39))
	var before: Vector2 = cam.get_center()
	cam.update(_feet(19, 37), true, DT, DT)
	assert_true(cam.is_blending(), "Cambio de modo con fundido")
	var target_y: float = 38.0 * T - VIEW.y * 0.5
	var jump: float = absf(cam.get_center().y - before.y)
	assert_lt(jump, absf(target_y - before.y) * 0.5 + 1.0, "El primer paso no salta de golpe")
	_run(cam, _feet(19, 37), 0.5)
	assert_almost_eq(cam.get_center().y, target_y, EPS, "Tras blend_s, la vista del scroll")


func test_horizontal_follows_isak_while_scrolling() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(21, 37), 2.0)
	var right: float = cam.get_center().x
	_run(cam, _feet(2, 37), 2.0)
	assert_lt(cam.get_center().x, right - 64.0, "La x sigue a Isak (nivel mas ancho que la vista)")
	assert_almost_eq(cam.get_center().x, VIEW.x * 0.5, 1.0, "Sin salirse del grid")


func test_mid_stop_and_exit_stop_at_the_top() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(13, 33), 30.0)
	assert_eq(cam.scroll.get_parked_id(), &"mitad", "Parada de la fila 27")
	assert_almost_eq(cam.scroll.get_bottom(), 28.0 * T, EPS)
	_run(cam, _feet(8, 20), 30.0)
	assert_almost_eq(cam.scroll.get_top(), 14.0 * T - cam.scroll.band_top_reveal_px, EPS,
		"Parada de salida: la vista solo pasa de la banda lo que deja ver su techo")
	assert_true(cam.is_scrolling())


# --- Techo visible al subir (2026-11-04, ajustes del 6-1: el techo de arriba no se veia y se chocaba con el) ---

func test_exit_stop_shows_the_ceiling_above_the_band() -> void:
	var cam := _camera()
	assert_almost_eq(cam.scroll.band_top_reveal_px, 128.0, EPS, "band_top_reveal_px de data/camera_sections.json")
	cam.snap(_feet(19, 37))
	_run(cam, _feet(13, 33), 30.0)
	_run(cam, _feet(8, 20), 30.0)
	_run(cam, _feet(8, 15), 30.0)
	assert_lt(cam.scroll.get_top(), 13.0 * T - 32.0, "Arriba del scroll se ve la fila de techo (13) entera y algo mas")


func test_tower_band_shows_its_ceiling_from_its_top_floor() -> void:
	var cam := _camera()
	# Banda de la torre 896-2432 (filas 14-37 en px de _bands): de pie en su suelo mas alto (pies en la fila 19, como el piso alto del Tramo 3 del 6-1), el
	# borde de arriba de la vista deja ver el techo de la fila 13, por encima de la banda.
	cam.tower.configure(VIEW, LIMITS, PackedVector2Array([Vector2(0, 896), Vector2(896, 3200)]))
	cam.tower.snap(_feet(5, 19))
	var top: float = cam.tower.get_center().y - VIEW.y * 0.5
	assert_lt(top, 14.0 * T - 64.0, "Se ve la fila de techo de encima de la banda")
	var plain := TowerCamera.load_from_file()
	plain.configure(VIEW, LIMITS, PackedVector2Array([Vector2(0, 896), Vector2(896, 3200)]))
	plain.snap(_feet(5, 19))
	assert_almost_eq(plain.get_center().y - VIEW.y * 0.5, 14.0 * T, EPS,
		"La torre de siempre (1-2, 4-1) no cambia: sin reveal se encaja en su banda")


func test_leaving_above_returns_the_tower_and_the_band_is_done() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(13, 33), 1.0)
	_run(cam, _feet(3, 13), 0.1)
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Salir por arriba vuelve a la torre")
	assert_true(cam.is_done())
	assert_false(cam.edge_active())
	_run(cam, _feet(3, 13), 1.0)
	assert_almost_eq(cam.get_center(), cam.tower.get_center(), Vector2(EPS, EPS))
	_run(cam, _feet(3, 15), 0.5)
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Volver a bajar no repite el scroll")


func test_stepping_back_down_from_the_entry_stop_returns_the_tower() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(19, 39), 0.1)
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Bajar desde la parada de entrada: torre, sin dano")
	assert_false(cam.is_done(), "La banda sigue pendiente")
	_run(cam, _feet(19, 37), 0.1)
	assert_true(cam.is_entry_parked(), "Al volver a entrar, otra vez parado")


func test_debug_slows_the_band_scroll() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(13, 33), 0.5)
	var b0: float = cam.scroll.get_bottom()
	for i: int in 60:
		cam.update(_feet(13, 33), true, DT, DT)
	var normal: float = b0 - cam.scroll.get_bottom()
	b0 = cam.scroll.get_bottom()
	for i: int in 60:
		cam.update(_feet(13, 33), true, DT, DT * 0.5)
	assert_almost_eq(b0 - cam.scroll.get_bottom(), normal * 0.5, 0.5, "Tiempo del mundo a la mitad")


func test_reset_for_respawn() -> void:
	var cam := _camera()
	cam.snap(_feet(19, 37))
	_run(cam, _feet(13, 33), 30.0)
	_run(cam, _feet(8, 20), 3.0)
	cam.reset_for(_feet(8, 24))
	assert_true(cam.is_scrolling(), "Reaparece dentro: scroll")
	assert_eq(cam.scroll.get_parked_id(), &"mitad", "En la parada de su seccion")
	cam.reset_for(_feet(3, 48))
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Reaparece abajo: torre")
	assert_false(cam.is_done(), "Pendiente")
	cam.reset_for(_feet(3, 12))
	assert_true(cam.is_done(), "Reaparece arriba: hecha")
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER)


# --- En la sala, con Isak ---

func _load() -> void:
	_level = SCENE.instantiate() as GeneratedLevel
	_isak = _level.get_node(^"Isak") as Isak
	_sim = IsakSim.new(DT)
	_sim.attach(_isak)
	add_child(_level)
	_sim.take_manual_control()
	await wait_physics_frames(2)
	_sim.settle()


func test_scene_uses_the_section_camera() -> void:
	await _load()
	var cam: SectionCamera = _isak.get_section_camera()
	assert_not_null(cam, "camera_mode sections")
	assert_null(_isak.get_scroll_camera(), "No es el scroll del Mundo 2")
	assert_null(_isak.get_tower_camera(), "Ni la torre sola")
	assert_true(_isak.get_camera().top_level)
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Empieza en el vestibulo")
	assert_false(_isak.get_scroll_overlay().visible, "Sin aviso del borde en la torre")
	assert_almost_eq(_isak.get_camera().global_position, cam.get_center(), Vector2(EPS, EPS))


func test_edge_only_damages_while_scrolling() -> void:
	await _load()
	var cam: SectionCamera = _isak.get_section_camera()
	var hits: Array = []
	_isak.scroll_edge_hit.connect(func(damaged: bool) -> void: hits.append(damaged))
	# En la parada de entrada, ni dano ni aviso.
	_isak.global_position = _feet(3, 37)
	_isak.velocity = Vector2.ZERO
	_sim.step(_sim.frames(1.0))
	assert_true(cam.is_entry_parked())
	assert_eq(hits, [], "Parado al entrar: el borde no dana")
	# Sube y arranca; luego cae por debajo del borde.
	_isak.global_position = _feet(8, 33)
	_isak.velocity = Vector2.ZERO
	_sim.step(_sim.frames(4.0))
	assert_true(cam.edge_active())
	assert_true(_isak.get_scroll_overlay().visible, "Aviso del borde con el scroll en marcha")
	_isak.global_position = Vector2(8.5 * T, cam.scroll.get_bottom() + 40.0)
	_isak.velocity = Vector2.ZERO
	_sim.step()
	assert_eq(hits, [true], "Toca el borde")
	assert_almost_eq(GameState.sync_rate, GameState.SYNC_RATE_MAX - 10.0, EPS, "-10 de Sync")
	assert_lt(_isak.global_position.y, cam.scroll.get_bottom() - 64.0, "Vuelve a una tarjeta segura")


func test_isak_climbs_out_and_the_tower_returns() -> void:
	await _load()
	var cam: SectionCamera = _isak.get_section_camera()
	_isak.global_position = _feet(8, 33)
	_isak.velocity = Vector2.ZERO
	_sim.step(_sim.frames(1.0))
	assert_true(cam.is_scrolling())
	_isak.global_position = _feet(3, 13)
	_isak.velocity = Vector2.ZERO
	_sim.step(_sim.frames(1.0))
	assert_eq(cam.get_mode(), SectionCamera.MODE_TOWER, "Sale por arriba: torre")
	assert_false(_isak.get_scroll_overlay().visible)
	var hits: Array = []
	_isak.scroll_edge_hit.connect(func(damaged: bool) -> void: hits.append(damaged))
	_sim.step(_sim.frames(1.0))
	assert_eq(hits, [], "En la torre, sin borde")


func test_respawn_in_the_band_returns_to_its_stop() -> void:
	await _load()
	var cam: SectionCamera = _isak.get_section_camera()
	_isak.global_position = _feet(8, 33)
	_isak.velocity = Vector2.ZERO
	_sim.step(_sim.frames(3.0))
	_isak.respawn(_feet(3, 37), 1.0)
	assert_true(cam.is_entry_parked(), "Vuelve a la parada de entrada")
	assert_almost_eq(_isak.get_camera().global_position, cam.get_center(), Vector2(EPS, EPS))
