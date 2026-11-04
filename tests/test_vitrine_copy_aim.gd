# Mira y laser de la Copia de Vitrina (2026-11-04, pedido del usuario tras probar el 6-2;
# docs/propuesta-mundo-6.md §11.1): tras su doble flash, si alguno vio a Isak, una mira lo
# sigue copy_aim_track_s cerrandose (ambar), se fija copy_aim_lock_s (roja) y dispara un
# laser al punto fijado: dana si Isak sigue dentro; el pulso la cancela; en una zona sin
# senal se pierde; el terreno corta el laser; el dash lo atraviesa. El Influencer de
# siempre (Mundo 3) no apunta.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const INFLUENCER_SCENE: PackedScene = preload("res://scenes/enemies/influencer_bot.tscn")
const SWITCH_SCENE: PackedScene = preload("res://scenes/levels/airplane_switch.tscn")
const DT: float = 1.0 / 60.0
const EPS: float = 0.01
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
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


func _stand_at(col: float) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, 0.0)
	_isak.velocity = Vector2.ZERO
	_sim.settle()


func _bot(col: float, optimized: bool = true) -> InfluencerBot:
	var node := INFLUENCER_SCENE.instantiate() as InfluencerBot
	node.position = Vector2((col + 0.5) * T, 0.0)
	_world.add_child(node)
	node.set_physics_process(false)
	node.target = _isak
	if optimized:
		node.optimized = true
		node.apply_optimized()
	node.facing = -1
	node.reset_patrol()
	return node


func _steps(node: InfluencerBot, seconds: float, sw: AirplaneSwitch = null) -> void:
	for i: int in roundi(seconds / DT):
		if sw != null:
			sw.advance(DT)
		node.step(DT)


## Hasta que empieza la mira (dos cargas y dos flashes).
func _until_aim(copy: InfluencerBot) -> void:
	for i: int in roundi(4.0 / DT):
		copy.step(DT)
		if copy.is_aiming():
			return


func test_params_come_from_the_config_and_the_reticle_is_above_the_flash_veil() -> void:
	var copy := _bot(6.0)
	var cfg: Dictionary = (OptimizedCopy.type_config("influencer_bot")["params"] as Dictionary)
	assert_true(copy.copy_aim, "La copia apunta")
	assert_almost_eq(copy.copy_aim_track_s, float(cfg["copy_aim_track_s"]), EPS)
	assert_almost_eq(copy.copy_aim_lock_s, float(cfg["copy_aim_lock_s"]), EPS)
	var total: float = copy.copy_aim_track_s + copy.copy_aim_lock_s
	assert_between(total, 1.0, 1.5, "Mira de 1-1,5 s")
	assert_gte(copy.copy_aim_lock_s * 60.0, 6.0, "Fijada al menos 6 cuadros antes del laser")
	var reticle := copy.get_node(^"AimReticle") as Node2D
	assert_not_null(reticle, "La mira se dibuja")
	assert_gt(reticle.z_index, copy.veil_z_index, "Por encima del velo del flash")
	assert_false(reticle.z_as_relative)


func test_original_influencer_never_aims() -> void:
	var normal := _bot(6.0, false)
	_stand_at(3.0)
	assert_false(normal.copy_aim)
	assert_null(normal.get_node_or_null(^"AimReticle"))
	for i: int in roundi(3.0 / DT):
		normal.step(DT)
		assert_false(normal.is_aiming(), "El de la Vitrina no apunta")


func test_reticle_follows_then_locks_then_laser_hits_if_isak_stays() -> void:
	var copy := _bot(6.0)
	_stand_at(3.0)
	var fired: Array = []
	copy.laser_fired.connect(func(hit: bool) -> void: fired.append(hit))
	_until_aim(copy)
	assert_true(copy.is_aiming(), "Tras el doble flash, la mira")
	assert_eq(copy.get_flash_count(), 2)
	assert_false(copy.is_aim_locked(), "Primero sigue a Isak")
	var r0: float = copy.get_aim_radius()
	_stand_at(2.0)
	_steps(copy, 0.5)
	assert_almost_eq(copy.get_aim_point().x, LevelLookup.isak_body_rect(_isak).get_center().x, 1.0, "Sigue a Isak")
	assert_lt(copy.get_aim_radius(), r0, "Y se cierra")
	_steps(copy, copy.copy_aim_track_s - 0.5 + DT)
	assert_true(copy.is_aim_locked(), "Se fija")
	var locked_at: Vector2 = copy.get_aim_point()
	_steps(copy, 0.1)
	assert_eq(copy.get_aim_point(), locked_at, "Fijada no sigue a Isak")
	var sync0: float = GameState.sync_rate
	_steps(copy, copy.copy_aim_lock_s)
	assert_eq(fired, [true], "Laser que le da")
	assert_almost_eq(GameState.sync_rate, sync0 - copy.copy_laser_damage, EPS, "Dano normal")
	assert_eq(copy.get_state(), InfluencerBot.STATE_COOLDOWN, "Despues, el enfriamiento")
	assert_false(copy.get_beam().is_empty(), "El haz se ve")


func test_stepping_out_of_the_locked_reticle_dodges_the_laser() -> void:
	var copy := _bot(6.0)
	_stand_at(3.0)
	var fired: Array = []
	copy.laser_fired.connect(func(hit: bool) -> void: fired.append(hit))
	_until_aim(copy)
	_steps(copy, copy.copy_aim_track_s + DT)
	assert_true(copy.is_aim_locked())
	# Salir de la mira: radio + media caja (40 + 16 px); 64 px = 0,29 s andando (220 px/s), menos que la fijacion.
	var walk: float = 64.0
	assert_lt(walk / 220.0, copy.copy_aim_lock_s, "Da tiempo andando")
	_isak.global_position.x -= walk
	_sim.settle()
	var sync0: float = GameState.sync_rate
	_steps(copy, copy.copy_aim_lock_s)
	assert_eq(fired, [false], "Fuera de la mira: no le da")
	assert_almost_eq(GameState.sync_rate, sync0, EPS)


func test_pulse_cancels_the_reticle() -> void:
	var copy := _bot(6.0)
	_stand_at(3.0)
	var fired: Array = []
	copy.laser_fired.connect(func(hit: bool) -> void: fired.append(hit))
	_until_aim(copy)
	_steps(copy, 0.3)
	copy.stun()
	assert_false(copy.is_aiming(), "El pulso cancela la mira")
	assert_true(copy.is_stunned())
	_steps(copy, 2.0)
	assert_eq(fired, [], "Sin laser")


func test_no_signal_zone_loses_the_reticle() -> void:
	var copy := _bot(13.0)
	_stand_at(9.0)
	var fired: Array = []
	var lost: Array[int] = [0]
	copy.laser_fired.connect(func(hit: bool) -> void: fired.append(hit))
	copy.aim_lost.connect(func() -> void: lost[0] += 1)
	_until_aim(copy)
	assert_true(copy.is_aiming())
	var sw := SWITCH_SCENE.instantiate() as AirplaneSwitch
	sw.position = Vector2(9.0 * T, -T)
	sw.target = _isak
	_world.add_child(sw)
	sw.set_physics_process(false)
	sw.activate()
	_steps(copy, DT, sw)
	assert_false(copy.is_aiming(), "Sin senal: la mira se pierde")
	assert_eq(lost[0], 1)
	assert_true(copy.get_optimized_copy().is_confused(), "Con el «?»")
	_steps(copy, 1.5, sw)
	assert_eq(fired, [], "Sin laser")


func test_terrain_cuts_the_laser() -> void:
	var copy := _bot(6.0)
	_stand_at(3.0)
	var fired: Array = []
	copy.laser_fired.connect(func(hit: bool) -> void: fired.append(hit))
	_until_aim(copy)
	_steps(copy, copy.copy_aim_track_s + DT)
	# Una columna entre la lente y la mira fijada (Isak se queda dentro de la mira).
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32.0, 256.0)
	shape.shape = rect
	wall.add_child(shape)
	wall.global_position = Vector2(5.0 * T, -128.0)
	_world.add_child(wall)
	await wait_physics_frames(2)
	var sync0: float = GameState.sync_rate
	_steps(copy, copy.copy_aim_lock_s)
	assert_eq(fired, [false], "El terreno corta el laser")
	assert_almost_eq(GameState.sync_rate, sync0, EPS)
	var beam: Array = copy.get_beam()
	assert_lt(absf((beam[1] as Vector2).x - copy.get_lens_point().x), absf(copy.get_aim_point().x - copy.get_lens_point().x),
		"El haz acaba en la columna")


func test_hidden_on_both_flashes_means_no_reticle() -> void:
	var copy := _bot(6.0)
	_stand_at(-20.0)
	# Fuera de vista: ni carga.
	_steps(copy, 3.0)
	assert_false(copy.is_aiming())
	assert_eq(copy.get_flash_count(), 0)
