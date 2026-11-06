# Aviso (warning_sign, Kernel M1, 2026-11-05; data/enemies/warning_sign.json): al ver a Isak se para y
# apunta (la mira lo sigue track_s), se bloquea lock_s (ya no lo sigue) y dispara un rayo en la
# direccion bloqueada; quedarse quieto recibe el golpe (con la escala de dano de Kernel), moverse
# despues del bloqueo lo esquiva, moverse antes no (la mira lo sigue); el pulso lo aturde y cancela
# el disparo; el terreno le tapa la vista; el laser lo derrota con su vida; Caché no lo tiene.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SCENE: PackedScene = preload("res://scenes/enemies/warning_sign.tscn")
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


## Aviso con la celda E en la columna `col`, `rows_up` filas por encima del suelo.
func _sign(col: float, rows_up: float = 3.0) -> WarningSign:
	var node := SCENE.instantiate() as WarningSign
	node.position = Vector2((col + 0.5) * T, -rows_up * T)
	_world.add_child(node)
	node.set_physics_process(false)
	node.target = _isak
	node.patrol_range_px = 0.0
	node.reset_patrol()
	return node


func _steps(node: WarningSign, seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		node.step(DT)


func _wall(x: float) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32.0, 512.0)
	shape.shape = rect
	wall.add_child(shape)
	wall.global_position = Vector2(x, -256.0)
	_world.add_child(wall)


func test_values_and_warning_times() -> void:
	var s := _sign(6.0)
	assert_almost_eq(s.track_s, 0.8, EPS, "Mira 0,8 s")
	assert_almost_eq(s.lock_s, 0.35, EPS, "Bloqueo 0,35 s")
	assert_almost_eq(s.cooldown_s, 1.5, EPS, "Enfriamiento 1,5 s")
	assert_eq(s.get_health(), 3.0, "Vida 3")
	assert_gte(s.lock_s * 60.0, 6.0, "Bloqueado al menos 6 cuadros antes del rayo")
	assert_not_null(s.get_node_or_null(^"AimLine"), "La mira se dibuja")


func test_tracks_then_locks_then_hits_if_isak_stays() -> void:
	GameState.enemy_damage_scale = 1.5
	var s := _sign(6.0)
	var fired: Array = []
	s.fired.connect(func(hit: bool) -> void: fired.append(hit))
	_stand_at(3.5 * T)
	_steps(s, DT)
	assert_true(s.is_aiming(), "Ve a Isak y apunta enseguida")
	assert_false(s.is_locked())
	# Moverse ANTES del bloqueo no sirve: la mira lo sigue.
	_stand_at(2.5 * T)
	_steps(s, 0.3)
	assert_almost_eq(s.get_aim_point().x, LevelLookup.isak_body_rect(_isak).get_center().x, 1.0, "La mira sigue a Isak")
	_steps(s, s.track_s - 0.3)
	assert_true(s.is_locked(), "Se bloquea")
	var locked: Vector2 = s.get_aim_point()
	_steps(s, 0.1)
	assert_eq(s.get_aim_point(), locked, "Bloqueada no lo sigue")
	var sync0: float = GameState.sync_rate
	_steps(s, s.lock_s)
	assert_eq(fired, [true], "Quieto: el rayo le da")
	assert_almost_eq(GameState.sync_rate, sync0 - s.beam_damage * 1.5, EPS, "Dano x1,5 de Kernel")
	assert_eq(s.get_state(), WarningSign.STATE_COOLDOWN)
	assert_false(s.get_beam().is_empty(), "El rayo se ve")


func test_moving_after_the_lock_dodges() -> void:
	var s := _sign(6.0)
	var fired: Array = []
	s.fired.connect(func(hit: bool) -> void: fired.append(hit))
	_stand_at(3.5 * T)
	_steps(s, s.track_s + DT)
	assert_true(s.is_locked())
	# Hacia el Aviso (perpendicular al rayo que baja): 96 px = 0,27 s corriendo, menos que el bloqueo.
	assert_lt(96.0 / 360.0, s.lock_s, "Da tiempo corriendo")
	_stand_at(3.5 * T + 96.0)
	var sync0: float = GameState.sync_rate
	_steps(s, s.lock_s)
	assert_eq(fired, [false], "Esquivado")
	assert_almost_eq(GameState.sync_rate, sync0, EPS)


func test_pulse_stuns_and_cancels_the_shot() -> void:
	var s := _sign(6.0)
	var fired: Array = []
	s.fired.connect(func(hit: bool) -> void: fired.append(hit))
	_stand_at(3.5 * T)
	_steps(s, s.track_s + 0.1)
	assert_true(s.is_locked())
	s.stun()
	assert_true(s.is_stunned())
	assert_false(s.is_aiming(), "El pulso cancela el disparo")
	_steps(s, 1.0)
	assert_eq(fired, [], "Sin rayo")


func test_pulse_area_reaches_its_body() -> void:
	var s := _sign(6.0, 1.5)
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 96.0
	shape.shape = circle
	area.add_child(shape)
	add_child_autofree(area)
	area.global_position = s.get_center() + Vector2(0.0, 80.0)
	assert_true(s.receive_pulse(area), "El pulso desde debajo lo alcanza")
	assert_true(s.is_stunned())


func test_terrain_blocks_its_sight() -> void:
	var s := _sign(6.0)
	_wall(5.0 * T)
	_stand_at(3.5 * T)
	_steps(s, 1.0)
	assert_false(s.is_aiming(), "Tras una pared no lo ve")


func test_out_of_range_does_nothing() -> void:
	var s := _sign(6.0)
	_stand_at((6.5 - 10.0) * T)
	_steps(s, 1.0)
	assert_false(s.is_aiming(), "A 10 tiles no lo ve")


func test_laser_defeats_it_with_three_hits() -> void:
	var s := _sign(6.0)
	s.on_laser_hit(1.0, null)
	s.on_laser_hit(1.0, null)
	assert_false(s.is_defeated())
	s.on_laser_hit(1.0, null)
	assert_true(s.is_defeated(), "Vida 3")
	_stand_at(3.5 * T)
	_steps(s, 2.0)
	assert_false(s.is_aiming(), "Derrotado no apunta")


func test_cooldown_then_aims_again() -> void:
	var s := _sign(6.0)
	var fired: Array = []
	s.fired.connect(func(hit: bool) -> void: fired.append(hit))
	_stand_at(3.5 * T)
	_steps(s, s.track_s + s.lock_s + DT)
	assert_eq(fired.size(), 1)
	_steps(s, s.cooldown_s + 3.0 * DT)
	assert_true(s.is_aiming(), "Tras el enfriamiento vuelve a apuntar")
