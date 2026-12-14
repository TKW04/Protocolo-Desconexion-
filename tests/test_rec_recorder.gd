# Grabadora REC (rec_recorder, Kernel M2, 2026-11-12; data/enemies/rec_recorder.json): al ver a Isak
# graba record_s su recorrido y despues lo reproduce con una Repeticion mas rapida (play_speed) loops
# veces; la Repeticion dana si corta a Isak (con la escala de Kernel) y se disuelve; moverse la esquiva;
# el pulso la aturde y borra la grabacion; el terreno le tapa la vista; el laser la derrota con su vida.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SCENE: PackedScene = preload("res://scenes/enemies/rec_recorder.tscn")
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


## Grabadora con la celda E en la columna `col`, `rows_up` filas por encima del suelo.
func _rec(col: float, rows_up: float = 1.0) -> RecRecorder:
	var node := SCENE.instantiate() as RecRecorder
	node.position = Vector2((col + 0.5) * T, -rows_up * T)
	_world.add_child(node)
	node.set_physics_process(false)
	node.target = _isak
	node.reset_patrol()
	return node


func _steps(node: RecRecorder, seconds: float) -> void:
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


func test_values_from_json() -> void:
	var r := _rec(6.0)
	assert_almost_eq(r.sight_tiles, 6.0, EPS)
	assert_almost_eq(r.record_s, 1.5, EPS)
	assert_almost_eq(r.play_delay_s, 0.4, EPS)
	assert_almost_eq(r.play_speed, 1.6, EPS)
	assert_eq(r.loops, 2)
	assert_almost_eq(r.loop_gap_s, 0.3, EPS)
	assert_almost_eq(r.contact_damage, 10.0, EPS)
	assert_almost_eq(r.cooldown_s, 2.0, EPS)
	assert_almost_eq(r.stun_s, 2.5, EPS)
	assert_eq(r.get_health(), 3.0, "Vida 3")
	assert_eq(r.ghost_size_px, Vector2(40.0, 72.0))
	assert_false(r.is_dangerous(), "El cuerpo no dana")
	assert_eq(r.get_state(), RecRecorder.STATE_IDLE)
	assert_not_null(r.get_node_or_null(^"GhostLayer"), "La Repeticion se dibuja en su capa")
	assert_gte(r.play_delay_s * 60.0, 6.0, "El «▶» avisa al menos 6 cuadros")


func test_records_then_ghost_hits_isak_standing_still() -> void:
	GameState.enemy_damage_scale = 1.5
	var r := _rec(6.0)
	var hits: Array = []
	r.hit_player.connect(func(amount: float) -> void: hits.append(amount))
	_stand_at(3.5 * T)
	_steps(r, DT)
	assert_true(r.is_recording(), "Lo ve a 3 tiles y graba")
	_steps(r, r.record_s * 0.5)
	assert_true(r.is_recording(), "Sigue grabando")
	_steps(r, r.record_s * 0.5 + DT)
	assert_true(r.is_playing(), "Tras record_s reproduce")
	assert_false(r.get_ghost_rect().has_area(), "Durante la espera no hay Repeticion")
	assert_gt(r.get_play_left(), 0.0, "Espera del «▶»")
	var sync0: float = GameState.sync_rate
	_steps(r, r.play_delay_s + 2.0 * DT)
	assert_eq(r.get_hit_count(), 1, "Quieto en el inicio: la Repeticion le da")
	assert_eq(hits.size(), 1)
	assert_almost_eq(GameState.sync_rate, sync0 - r.contact_damage * 1.5, EPS, "Sync -15 en Kernel")
	assert_eq(r.get_state(), RecRecorder.STATE_COOLDOWN, "Se disuelve y enfria")
	assert_false(r.get_ghost_rect().has_area(), "Sin Repeticion")


func test_moving_away_dodges_all_loops_then_idle() -> void:
	var r := _rec(6.0)
	var states: Array = []
	r.state_changed.connect(func(_p: StringName, c: StringName) -> void: states.append(c))
	_stand_at(3.5 * T)
	_steps(r, DT)
	assert_true(r.is_recording())
	_steps(r, r.record_s + DT)
	assert_true(r.is_playing())
	_stand_at(3.5 * T + 4.0 * T)
	var dur: float = r.record_s / r.play_speed
	_steps(r, r.play_delay_s + dur + r.loop_gap_s + dur + 0.2)
	assert_eq(r.get_hit_count(), 0, "Moviendose no le da")
	assert_eq(r.get_play_count(), r.loops, "Reproduce loops vueltas")
	assert_eq(r.get_state(), RecRecorder.STATE_COOLDOWN)
	_steps(r, r.cooldown_s)
	assert_true(states.has(RecRecorder.STATE_IDLE), "Vuelve a idle tras el enfriamiento")
	var after_cool: Array = states.slice(states.find(RecRecorder.STATE_COOLDOWN))
	assert_eq(after_cool[1], RecRecorder.STATE_IDLE, "cooldown -> idle")


func test_ghost_replays_path_at_play_speed() -> void:
	var r := _rec(6.0)
	_stand_at(1.0 * T)
	_steps(r, DT)
	assert_true(r.is_recording())
	while r.is_recording():
		_isak.global_position.x += 2.0
		r.step(DT)
	var pts: PackedVector2Array = r.get_record_points()
	var total: float = pts[pts.size() - 1].x - pts[0].x
	assert_gt(total, 150.0, "Grabo el recorrido")
	_stand_at(-3000.0)
	while not r.get_ghost_rect().has_area():
		r.step(DT)
	var x0: float = r.get_ghost_rect().get_center().x
	assert_almost_eq(x0, pts[0].x, 4.0, "Empieza en el primer punto")
	var expected_v: float = 120.0 * r.play_speed
	assert_almost_eq(r.get_ghost_velocity().x, expected_v, expected_v * 0.1, "Velocidad x play_speed")
	var dur: float = r.record_s / r.play_speed
	var frames: int = 0
	var last_x: float = x0
	while r.get_ghost_rect().has_area() and frames < 600:
		last_x = r.get_ghost_rect().get_center().x
		r.step(DT)
		frames += 1
	assert_almost_eq(frames * DT, dur, dur * 0.1, "Recorre lo grabado en record_s / play_speed")
	assert_almost_eq(last_x - x0, total, total * 0.1, "Recorre la misma distancia")


func test_stun_cancels_recording() -> void:
	var r := _rec(6.0)
	_stand_at(3.5 * T)
	_steps(r, 0.5)
	assert_true(r.is_recording())
	r.stun()
	assert_true(r.is_stunned())
	assert_eq(r.get_record_points().size(), 0, "Borra la grabacion")
	_steps(r, 1.0)
	assert_false(r.get_ghost_rect().has_area(), "Sin Repeticion")
	assert_eq(r.get_hit_count(), 0)
	_steps(r, r.stun_s)
	assert_eq(r.get_state(), RecRecorder.STATE_COOLDOWN, "Tras el aturdimiento, enfriamiento")


func test_pulse_area_reaches_its_body() -> void:
	var r := _rec(6.0, 1.5)
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 96.0
	shape.shape = circle
	area.add_child(shape)
	add_child_autofree(area)
	area.global_position = r.get_center() + Vector2(0.0, 80.0)
	assert_true(r.receive_pulse(area), "El pulso desde debajo la alcanza")
	assert_true(r.is_stunned())


func test_laser_defeats_it_with_three_hits() -> void:
	var r := _rec(6.0)
	r.on_laser_hit(1.0, null)
	r.on_laser_hit(1.0, null)
	assert_false(r.is_defeated())
	r.on_laser_hit(1.0, null)
	assert_true(r.is_defeated(), "Vida 3")
	assert_false(r.is_help_available())
	_stand_at(3.5 * T)
	_steps(r, 1.0)
	assert_false(r.is_recording(), "Derrotada no graba")


func test_terrain_blocks_its_sight() -> void:
	var r := _rec(6.0)
	_wall(5.0 * T)
	_stand_at(3.5 * T)
	_steps(r, 1.0)
	assert_false(r.can_see_isak())
	assert_false(r.is_recording(), "Tras una pared no lo ve")


func test_start_delay_waits() -> void:
	var r := _rec(6.0)
	r.start_delay_s = 1.0
	_stand_at(3.5 * T)
	_steps(r, 0.5)
	assert_false(r.is_recording(), "Antes de start_delay_s no busca")
	_steps(r, 0.6)
	assert_true(r.is_recording())
