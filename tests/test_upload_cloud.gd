# Subida (upload_cloud, M2 Kernel, 2026-11-12; data/enemies/upload_cloud.json): reloj libre desde el
# inicio del nivel (ciclo = (t - offset_s) mod interval_s); aviso warn_s y suelta una publicacion que
# cae en su columna hasta el terreno o fall_range_tiles y se rompe; dana una vez (escala de Kernel);
# el pulso la aturde y disuelve la publicacion sin cambiar la fase; el laser la derrota con su vida.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SCENE: PackedScene = preload("res://scenes/enemies/upload_cloud.tscn")
const DT: float = 1.0 / 60.0
const EPS: float = 0.01
const T: float = 64.0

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


## Nube con la celda E en la columna `col`, `rows_up` filas por encima del suelo.
func _cloud(col: float, rows_up: float = 5.0) -> UploadCloud:
	var node := SCENE.instantiate() as UploadCloud
	node.position = Vector2((col + 0.5) * T, -rows_up * T)
	_world.add_child(node)
	node.set_physics_process(false)
	node.target = _isak
	return node


func _steps(node: UploadCloud, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		node.step(DT)


## Techo bajo (terreno, capa 1) con su cara de abajo en `bottom_y`, centrado en `x`.
func _ceiling(x: float, bottom_y: float) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(256.0, 32.0)
	shape.shape = rect
	body.add_child(shape)
	body.global_position = Vector2(x, bottom_y - 16.0)
	_world.add_child(body)


func test_values_and_free_clock() -> void:
	var c := _cloud(6.0)
	assert_almost_eq(c.interval_s, 3.2, EPS)
	assert_almost_eq(c.warn_s, 1.0, EPS)
	assert_almost_eq(c.fall_speed_px_s, 480.0, EPS)
	assert_eq(c.fall_range_tiles, 10)
	assert_almost_eq(c.contact_damage, 10.0, EPS)
	assert_almost_eq(c.stun_s, 3.0, EPS)
	assert_eq(c.get_health(), 3.0, "Vida 3")
	assert_false(c.is_dangerous(), "El cuerpo no dana")
	assert_not_null(c.get_node_or_null(^"PostLayer"), "La publicacion se dibuja aparte")
	assert_almost_eq(c.get_cycle_time(), 0.0, EPS, "El ciclo arranca en 0 (aviso)")
	assert_true(c.is_warning())
	_steps(c, 1.6)
	assert_almost_eq(c.get_cycle_time(), 1.6, EPS)
	_steps(c, 1.6 + DT)
	assert_almost_eq(c.get_cycle_time(), DT, 0.03, "Da la vuelta en interval_s")
	assert_true(c.is_warning(), "Vuelve a avisar")


func test_offset_shifts_the_cycle() -> void:
	var c := _cloud(6.0)
	c.offset_s = 1.0
	assert_almost_eq(c.get_cycle_time(), c.get_interval_s() - 1.0, EPS, "Desplazado offset_s")
	_steps(c, 0.5)
	assert_eq(c.get_drop_count(), 0, "El ciclo a medias no suelta")
	_steps(c, 0.5)
	assert_almost_eq(c.get_cycle_time(), 0.0, 0.03, "Empieza el aviso a los offset_s")
	_steps(c, c.warn_s + DT)
	assert_eq(c.get_drop_count(), 1, "Suelta tras el aviso")


func test_drop_hits_isak_under_the_column() -> void:
	GameState.enemy_damage_scale = 1.5
	var c := _cloud(6.0)
	_stand_at(c.global_position.x)
	var drops: Array = []
	c.dropped.connect(func() -> void: drops.append(1))
	_steps(c, c.warn_s - 0.1)
	assert_true(c.is_warning())
	assert_gt(c.get_warn_left(), 0.0)
	assert_eq(drops.size(), 0, "Aun avisa")
	_steps(c, 0.1 + DT)
	assert_eq(drops.size(), 1, "Al llenarse la barra suelta")
	assert_true(c.is_post_falling())
	assert_eq(c.get_post_velocity(), Vector2(0.0, c.fall_speed_px_s))
	assert_almost_eq(c.get_post_rect().get_center().x, c.global_position.x, EPS, "En su columna")
	var sync0: float = GameState.sync_rate
	_steps(c, 1.0)
	assert_eq(c.get_hit_count(), 1, "Le da")
	assert_almost_eq(GameState.sync_rate, sync0 - 15.0, EPS, "-15 de Sync en Kernel")
	assert_false(c.is_post_falling(), "Al dar se rompe")
	_steps(c, c.get_interval_s() - c.warn_s - 1.0 - 0.1)
	assert_eq(c.get_hit_count(), 1, "Una sola vez por publicacion")
	assert_eq(c.get_drop_count(), 1)


func test_drop_misses_and_shatters_on_the_ground() -> void:
	var c := _cloud(6.0)
	_stand_at(c.global_position.x + 2.0 * T)
	_steps(c, c.warn_s + DT)
	assert_true(c.is_post_falling())
	var lowest: float = -INF
	for i: int in roundi(1.5 / DT):
		c.step(DT)
		if c.is_post_falling():
			lowest = maxf(lowest, c.get_post_rect().end.y)
	assert_almost_eq(lowest, 0.0, 8.0, "Cae hasta el suelo")
	assert_false(c.is_post_falling())
	assert_eq(c.get_hit_count(), 0, "Sin golpes")
	assert_true(c.get_shatter().is_empty(), "Los pedazos desaparecen tras shatter_s")
	assert_eq(c.get_post_rect(), Rect2())
	_steps(c, c.get_interval_s() - c.warn_s - 1.5 + c.warn_s + 2.0 * DT)
	assert_eq(c.get_drop_count(), 2, "El ciclo siguiente vuelve a soltar")


func test_stun_dissolves_the_post_and_keeps_the_phase() -> void:
	var c := _cloud(6.0)
	_stand_at(c.global_position.x)
	var t: float = 0.0
	for i: int in roundi((c.warn_s + 0.1) / DT):
		c.step(DT)
		t += DT
	assert_true(c.is_post_falling())
	c.stun()
	assert_true(c.is_stunned())
	assert_false(c.is_post_falling(), "La publicacion se disuelve")
	assert_eq(c.get_post_rect(), Rect2())
	var stun_steps: int = roundi(c.stun_s / DT) - 2
	for i: int in stun_steps:
		c.step(DT)
		t += DT
	assert_true(c.is_stunned())
	assert_eq(c.get_drop_count(), 1, "Aturdida no suelta")
	assert_eq(c.get_hit_count(), 0, "Sin golpes")
	assert_almost_eq(c.get_cycle_time(), fposmod(t - c.offset_s, c.get_interval_s()), 0.02, "El reloj sigue")
	for i: int in 4:
		c.step(DT)
		t += DT
	assert_false(c.is_stunned(), "Despierta")
	assert_almost_eq(c.get_cycle_time(), fposmod(t - c.offset_s, c.get_interval_s()), 0.02, "Misma fase")
	# Despierta en el aviso del ciclo siguiente (4,1 s; suelta a los 4,2 s).
	assert_true(c.is_warning())
	_steps(c, c.get_warn_left() + 2.0 * DT)
	assert_eq(c.get_drop_count(), 2, "Tras despertar suelta a su hora")


func test_laser_defeats_it() -> void:
	var c := _cloud(6.0)
	var defeats: Array = []
	c.defeated.connect(func() -> void: defeats.append(1))
	c.on_laser_hit(1.0, null)
	c.on_laser_hit(1.0, null)
	assert_false(c.is_defeated())
	c.on_laser_hit(1.0, null)
	assert_true(c.is_defeated(), "Vida 3")
	assert_eq(defeats.size(), 1)
	assert_almost_eq(c.get_cycle_time(), -1.0, EPS, "Derrotada: -1")
	assert_false(c.is_help_available())
	_stand_at(c.global_position.x)
	_steps(c, 2.0)
	assert_eq(c.get_drop_count(), 0, "Derrotada no suelta")


func test_low_ceiling_breaks_the_post() -> void:
	var c := _cloud(6.0)
	_ceiling(c.global_position.x, -160.0)
	_steps(c, c.warn_s - 0.2)
	assert_almost_eq(c.get_column_segment()[1].y, -192.0, 1.0, "La columna acaba en el techo")
	_steps(c, 0.2 + DT)
	assert_true(c.is_post_falling())
	var lowest: float = -INF
	for i: int in roundi(1.0 / DT):
		c.step(DT)
		if c.is_post_falling():
			lowest = maxf(lowest, c.get_post_rect().end.y)
	assert_false(c.is_post_falling(), "Se rompe")
	assert_almost_eq(lowest, -192.0, 8.0, "En el techo, no en el suelo")
	assert_eq(c.get_hit_count(), 0)
