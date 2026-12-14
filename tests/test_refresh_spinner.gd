# Refresco (refresh_spinner, Kernel M2, 2026-11-12; data/enemies/refresh_spinner.json): rueda de carga
# que arrastra su banda (band_tiles celdas hacia direction, band_rows filas desde sus pies) cada
# interval_s con un aviso de warn_s; golpea una vez por refresco a quien este de pie en la banda; el
# pulso lo aturde sin parar su reloj; el laser lo derrota con su vida.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SCENE: PackedScene = preload("res://scenes/enemies/refresh_spinner.tscn")
const DT: float = 1.0 / 60.0
const EPS: float = 0.01
const T: float = 64.0
const COL: float = 4.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0
	DebugMode.input_enabled = false
	DebugMode.reset()
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	_isak.global_position = Vector2(-3000.0, 0.0)
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	DebugMode.reset()
	DebugMode.input_enabled = true
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.enemy_damage_scale = 1.0


func _stand_at(x: float) -> void:
	_isak.global_position = Vector2(x, 0.0)
	_isak.velocity = Vector2.ZERO
	_sim.settle()


## Refresco en el suelo con la celda E en la columna `col`.
func _spinner(col: float = COL, dir: int = 1) -> RefreshSpinner:
	var node := SCENE.instantiate() as RefreshSpinner
	node.position = Vector2(col * T + T * 0.5, 0.0)
	_world.add_child(node)
	node.set_physics_process(false)
	node.target = _isak
	node.direction = dir
	return node


## Avanza el Refresco (y a Isak si `with_isak`) `seconds`.
func _steps(node: RefreshSpinner, seconds: float, with_isak: bool = true) -> void:
	for i: int in roundi(seconds / DT):
		node.step(DT)
		if with_isak:
			_sim.step()


func test_values_band_and_clock() -> void:
	var s := _spinner()
	# Ajuste 2026-11-12 tras los bots: banda de 5 tiles y 1 fila, ciclo 3,4 s (0,8 + 0,4).
	assert_eq(s.band_tiles, 5)
	assert_eq(s.band_rows, 1)
	assert_almost_eq(s.interval_s, 3.4, EPS)
	assert_almost_eq(s.warn_s, 0.8, EPS)
	assert_almost_eq(s.push_s, 0.4, EPS)
	assert_almost_eq(s.contact_damage, 10.0, EPS)
	assert_almost_eq(s.stun_s, 3.0, EPS)
	assert_eq(s.get_health(), 3.0, "Vida 3")
	assert_false(s.is_dangerous())
	assert_not_null(s.get_node_or_null(^"Band"), "La banda se dibuja en su capa")
	var feet_x: float = COL * T + T * 0.5
	var band: Rect2 = s.get_band_rect()
	assert_almost_eq(band.position.x, feet_x + 32.0, EPS, "Empieza en la celda siguiente")
	assert_almost_eq(band.end.x, feet_x + 32.0 + 5.0 * T, EPS, "5 celdas a la derecha")
	assert_almost_eq(band.position.y, -1.0 * T, EPS, "1 fila")
	assert_almost_eq(band.end.y, 0.0, EPS, "Hasta sus pies")
	s.direction = -1
	band = s.get_band_rect()
	assert_almost_eq(band.end.x, feet_x - 32.0, EPS, "Hacia la izquierda")
	assert_almost_eq(band.position.x, feet_x - 32.0 - 5.0 * T, EPS)
	# Reloj: 0 = empieza el aviso; da la vuelta en interval_s.
	s.direction = 1
	assert_almost_eq(s.get_cycle_time(), 0.0, EPS, "Arranca en 0")
	assert_true(s.is_warning())
	_steps(s, 1.5, false)
	assert_almost_eq(s.get_cycle_time(), 1.5, EPS)
	_steps(s, 2.15, false)
	assert_almost_eq(s.get_cycle_time(), 0.25, EPS, "Da la vuelta en interval_s")
	var o := _spinner(10.0)
	o.offset_s = 1.0
	assert_almost_eq(o.get_cycle_time(), 2.4, EPS, "Con offset_s empieza desplazado")
	assert_eq(o.get_push_count(), 0)


func test_pushes_once_per_refresh_and_again_next_cycle() -> void:
	GameState.enemy_damage_scale = 1.5
	var s := _spinner()
	var inside_x: float = COL * T + T * 0.5 + 2.0 * T
	_stand_at(inside_x)
	var sync0: float = GameState.sync_rate
	_steps(s, s.warn_s - 2.0 * DT)
	assert_true(s.is_warning())
	assert_eq(s.get_hit_count(), 0, "El aviso no dana")
	assert_almost_eq(GameState.sync_rate, sync0, EPS)
	_steps(s, s.push_s + 4.0 * DT)
	assert_eq(s.get_push_count(), 1)
	assert_eq(s.get_hit_count(), 1, "Le da al refrescar")
	assert_almost_eq(GameState.sync_rate, sync0 - 15.0, EPS, "10 x 1,5 de Kernel")
	# Siguiente ciclo: de vuelta dentro de la banda.
	_steps(s, s.get_interval_s() - s.warn_s - s.push_s - 4.0 * DT)
	_stand_at(inside_x)
	_steps(s, 0.2)
	assert_true(s.is_warning())
	_steps(s, s.warn_s + s.push_s)
	assert_eq(s.get_push_count(), 2)
	assert_eq(s.get_hit_count(), 2, "Vuelve a dar en el ciclo siguiente")


func test_once_even_staying_inside() -> void:
	var s := _spinner()
	var inside_x: float = COL * T + T * 0.5 + 2.0 * T
	_stand_at(inside_x)
	_steps(s, s.warn_s + DT)
	assert_true(s.is_pushing())
	assert_eq(s.get_hit_count(), 1)
	for i: int in roundi(s.push_s / DT):
		_isak.global_position = Vector2(inside_x, 0.0)
		s.step(DT)
		_sim.step()
	assert_eq(s.get_hit_count(), 1, "Una sola vez por refresco")


func test_outside_the_band_is_safe() -> void:
	var s := _spinner()
	_stand_at(COL * T + T * 0.5 - 2.0 * T)
	_steps(s, s.get_interval_s())
	assert_eq(s.get_push_count(), 1)
	assert_eq(s.get_hit_count(), 0, "Al otro lado del Refresco")
	var end_x: float = s.get_band_rect().end.x
	_stand_at(end_x + T)
	_steps(s, s.get_interval_s())
	assert_eq(s.get_push_count(), 2)
	assert_eq(s.get_hit_count(), 0, "Un tile mas alla del final")


func test_in_the_air_above_the_band_is_safe() -> void:
	var s := _spinner()
	_isak.global_position = Vector2(COL * T + T * 0.5 + 2.0 * T, -3.0 * T)
	_isak.velocity = Vector2.ZERO
	_steps(s, s.warn_s + s.push_s + DT, false)
	assert_eq(s.get_push_count(), 1)
	assert_eq(s.get_hit_count(), 0, "Saltando por encima no le da")


func test_stun_skips_the_refresh_and_keeps_the_clock() -> void:
	var s := _spinner()
	_stand_at(COL * T + T * 0.5 + 2.0 * T)
	_steps(s, 0.4)
	assert_true(s.is_warning())
	s.stun()
	assert_true(s.is_stunned())
	_steps(s, 2.0)
	assert_eq(s.get_push_count(), 0, "Aturdido no refresca")
	assert_eq(s.get_hit_count(), 0)
	assert_true(s.is_stunned())
	_steps(s, 1.1)
	assert_false(s.is_stunned(), "Se recupera")
	var t: float = float(roundi(0.4 / DT) + roundi(2.0 / DT) + roundi(1.1 / DT)) * DT
	assert_almost_eq(s.get_cycle_time(), fposmod(t - s.offset_s, s.get_interval_s()), EPS, "El reloj siguio")
	assert_true(s.is_warning(), "En la fase que toca")
	assert_eq(s.get_hit_count(), 0)


func test_laser_defeats_it() -> void:
	var s := _spinner()
	var band: Rect2 = s.get_band_rect()
	s.on_laser_hit(1.0, null)
	s.on_laser_hit(1.0, null)
	assert_false(s.is_defeated())
	s.on_laser_hit(1.0, null)
	assert_true(s.is_defeated(), "Vida 3")
	assert_eq(s.get_cycle_time(), -1.0)
	assert_eq(s.get_band_rect(), band, "La banda sigue siendo la misma caja")
	assert_false(s.is_help_available())
	_stand_at(COL * T + T * 0.5 + 2.0 * T)
	_steps(s, s.get_interval_s() * 2.0)
	assert_eq(s.get_push_count(), 0)
	assert_eq(s.get_hit_count(), 0, "Derrotado no dana")
