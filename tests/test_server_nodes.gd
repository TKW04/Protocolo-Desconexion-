# Nodos del Mundo 6 (paso 2 de docs/propuesta-mundo-6.md §11; reglas de §3.2 y §3.9 y
# pruebas de §10.4): nodo de servidor normal (1 x 3, vida 2: pulso o golpe al suelo; el
# laser rebota; onda de datos con aviso de 9 cuadros que quita 10 de Sync; desconectado
# da +10 de energia y abre el paso; al reaparecer vuelve a su vida) y grande (2 x 5, vida
# 3, tapa que solo rompe la Embestida); nodo de sesion que SOLO se cierra dentro de la
# zona de un interruptor Modo Avion tras 3 s sin tocarlo, que se renueva con pulso, golpe,
# laser y combos, que pierde la cuenta si la zona se cierra y que fuera de una zona no cae
# con nada; la sala nodos_test carga. Usa su propia ruta de guardado.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SERVER_SCENE: PackedScene = preload("res://scenes/levels/server_node.tscn")
const SESSION_SCENE: PackedScene = preload("res://scenes/levels/session_node.tscn")
const SWITCH_SCENE: PackedScene = preload("res://scenes/levels/airplane_switch.tscn")
const ROOM_SCENE: String = "res://scenes/levels/nodos_test.tscn"
const PATH: String = "user://test_server_nodes.json"
const DT: float = 1.0 / 60.0
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D
var _saved_path: String


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.begin_attempt()
	GameState.sync_rate = GameState.get_sync_rate_max()
	GameState.debug_energy = 50.0
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	GameState.begin_attempt()
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


# --- Utilidades ---

## Nodo de servidor apoyado en el suelo (y = 0) con su columna en `col`.
func _server(col: float = 4.0, large: bool = false) -> ServerNode:
	var node := SERVER_SCENE.instantiate() as ServerNode
	node.object_id = &"nodo"
	node.size = ServerNode.SIZE_LARGE if large else ServerNode.SIZE_NORMAL
	node.position = Vector2(col * T, -(5.0 if large else 3.0) * T)
	node.target = _isak
	_world.add_child(node)
	node.set_physics_process(false)
	return node


func _session(col: float = 6.0) -> SessionNode:
	var node := SESSION_SCENE.instantiate() as SessionNode
	node.object_id = &"sesion"
	node.position = Vector2(col * T, -3.0 * T)
	_world.add_child(node)
	node.set_physics_process(false)
	return node


## Interruptor con la celda de abajo en `col`, apoyado en el suelo.
func _switch(col: float) -> AirplaneSwitch:
	var sw := SWITCH_SCENE.instantiate() as AirplaneSwitch
	sw.position = Vector2(col * T, -T)
	sw.target = _isak
	_world.add_child(sw)
	sw.set_physics_process(false)
	return sw


func _pulse_at(center: Vector2, radius: float = 96.0) -> Area2D:
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	area.add_child(shape)
	area.position = center
	_world.add_child(area)
	return area


func _pulse(node_rect: Rect2) -> void:
	EventBus.pulse_fired.emit(_pulse_at(Vector2(node_rect.position.x - 40.0, node_rect.end.y - 56.0)))


func _pound(node_rect: Rect2) -> void:
	EventBus.ground_pound_landed.emit(Rect2(node_rect.position.x - 80.0, node_rect.end.y - 32.0, 96.0, 32.0), _isak)


# --- Nodo de servidor ---

func test_normal_node_blocks_and_disconnects_with_pulse_and_pound() -> void:
	var node := _server()
	var cfg: Dictionary = World6ObjectsConfig.section("server_node")
	assert_eq(node.get_node_size(), Vector2(64.0, 192.0), "1 x 3 tiles")
	assert_eq(node.get_max_health(), 2, "Vida 2")
	assert_true(node.is_solid(), "Bloquea el paso")
	assert_ne(node.collision_layer, 0, "Con colision")
	watch_signals(node)
	node.on_laser_hit(1.0, null)
	assert_signal_emitted_with_parameters(node, "deflected", [ServerNode.BY_LASER])
	assert_eq(node.get_health(), 2, "El laser rebota: no le quita vida")
	_pulse(node.get_node_rect())
	assert_eq(node.get_health(), 1, "El pulso le quita 1")
	var energy: float = GameState.debug_energy
	_pound(node.get_node_rect())
	assert_true(node.is_disconnected(), "Un pulso y un golpe lo desconectan")
	assert_eq(node.collision_layer, 0, "Sin colision: abre el paso")
	assert_eq(GameState.debug_energy, energy + float(cfg["energy_drop"]), "+10 de energia")
	assert_signal_emitted(node, "disconnected")
	_pulse(node.get_node_rect())
	assert_signal_emit_count(node, "hit", 2, "Desconectado ya no cuenta")


func test_two_pounds_also_disconnect() -> void:
	var node := _server()
	_pound(node.get_node_rect())
	_pound(node.get_node_rect())
	assert_true(node.is_disconnected(), "Dos golpes al suelo")


func test_wave_has_warning_and_damages_in_reach() -> void:
	# Onda de 1 tile desde el 2026-11-04 (con 2 el pulso de 96 px no llegaba desde fuera de ella): Isak junto al nodo.
	var node := _server(0.5)
	_isak.global_position = Vector2(0.0, 0.0)
	var cfg: Dictionary = World6ObjectsConfig.section("server_node")
	assert_almost_eq(node.get_warn_s(), 9.0 / 60.0, 0.001, "Aviso de 9 cuadros")
	watch_signals(node)
	var warned_at: float = -1.0
	var wave_at: float = -1.0
	var t: float = 0.0
	while t < 3.2:
		node.advance(DT)
		t += DT
		if warned_at < 0.0 and node.is_warning():
			warned_at = t
		if wave_at < 0.0 and node.is_wave():
			wave_at = t
	assert_gt(warned_at, 0.0, "Avisa")
	assert_almost_eq(wave_at - warned_at, node.get_warn_s(), DT * 1.5, "El aviso precede a la onda 9 cuadros")
	assert_almost_eq(wave_at, float(cfg["interval_s"]) - node.get_wave_s(), DT * 1.5, "Cada 3 s")
	assert_signal_emitted(node, "hit_player")
	assert_lt(GameState.sync_rate, GameState.get_sync_rate_max(), "Quita Sync")
	var wave: Rect2 = node.get_wave_rect()
	assert_almost_eq(wave.position.x, node.get_node_rect().position.x - 1.0 * T, 0.01, "1 tile a la izquierda")
	assert_almost_eq(wave.end.x, node.get_node_rect().end.x + 1.0 * T, 0.01, "1 tile a la derecha")


func test_wave_misses_out_of_reach_and_stops_when_off() -> void:
	var node := _server(8.0)
	_isak.global_position = Vector2(0.0, 0.0)
	watch_signals(node)
	for i: int in roundi(3.2 / DT):
		node.advance(DT)
	assert_signal_emitted(node, "wave_fired")
	assert_signal_not_emitted(node, "hit_player", "Lejos no le alcanza")
	_pound(node.get_node_rect())
	_pound(node.get_node_rect())
	for i: int in roundi(3.2 / DT):
		node.advance(DT)
	assert_false(node.is_wave(), "Desconectado no emite")


func test_respawn_restores_health_but_not_disconnected() -> void:
	var node := _server()
	_pulse(node.get_node_rect())
	assert_eq(node.get_health(), 1, "Herido")
	EventBus.player_respawned.emit(Vector2.ZERO, true)
	assert_eq(node.get_health(), 2, "Vuelve a su vida al reaparecer")
	_pulse(node.get_node_rect())
	_pulse(node.get_node_rect())
	assert_true(node.is_disconnected(), "Desconectado")
	EventBus.player_respawned.emit(Vector2.ZERO, true)
	assert_true(node.is_disconnected(), "Sigue apagado en el intento")


func test_large_node_needs_ram_on_lid() -> void:
	var node := _server(4.0, true)
	assert_eq(node.get_node_size(), Vector2(128.0, 320.0), "2 x 5 tiles")
	assert_eq(node.get_max_health(), 3, "Vida 3")
	assert_true(node.has_lid(), "Con tapa")
	watch_signals(node)
	_pulse(node.get_node_rect())
	_pound(node.get_node_rect())
	assert_eq(node.get_health(), 3, "Con la tapa, pulso y golpe rebotan")
	assert_signal_emit_count(node, "deflected", 2)
	EventBus.combo_landed.emit(Isak.COMBO_QUAKE, node.get_node_rect(), _isak)
	assert_true(node.has_lid(), "El Sismo no rompe la tapa")
	EventBus.combo_landed.emit(Isak.COMBO_RAM, Rect2(node.get_node_rect().position + Vector2(0.0, -16.0),
		Vector2(128.0, 24.0)), _isak)
	assert_false(node.has_lid(), "La Embestida rompe la tapa")
	assert_signal_emitted(node, "lid_broken")
	_pulse(node.get_node_rect())
	_pound(node.get_node_rect())
	_pulse(node.get_node_rect())
	assert_true(node.is_disconnected(), "Tres golpes al nucleo")
	EventBus.player_respawned.emit(Vector2.ZERO, true)
	assert_true(node.is_disconnected(), "Sigue apagado")


# --- Nodo de sesion ---

func test_session_node_never_falls_outside_a_zone() -> void:
	var node := _session()
	assert_true(node.is_solid(), "Bloquea el paso")
	assert_eq(node.get_node_size(), Vector2(64.0, 192.0), "1 x 3")
	_pulse(node.get_node_rect())
	_pound(node.get_node_rect())
	node.on_laser_hit(1.0, null)
	EventBus.combo_landed.emit(Isak.COMBO_RAM, node.get_node_rect(), _isak)
	EventBus.combo_landed.emit(Isak.COMBO_QUAKE, node.get_node_rect(), _isak)
	for i: int in roundi(10.0 / DT):
		node.advance(DT)
	assert_false(node.is_closed(), "Sin zona no cae con nada ni esperando")
	assert_eq(node.get_renewal_count(), 5, "Cada gesto la renueva")


func test_session_closes_after_three_idle_seconds_in_zone() -> void:
	var sw := _switch(3.0)
	var node := _session(6.0)
	sw.activate()
	assert_true(sw.contains_point(node.get_center()), "El nodo esta dentro de la zona")
	watch_signals(node)
	for i: int in roundi(2.9 / DT):
		sw.advance(DT)
		node.advance(DT)
	assert_true(node.is_counting(), "Contando")
	assert_false(node.is_closed(), "Aun no a los 2,9 s")
	assert_lt(node.get_hourglass(), 0.1, "El reloj casi vacio")
	for i: int in roundi(0.2 / DT):
		sw.advance(DT)
		node.advance(DT)
	assert_true(node.is_closed(), "Cerrada a los 3 s")
	assert_signal_emitted(node, "closed")
	assert_eq(node.collision_layer, 0, "Abre el paso")
	EventBus.player_respawned.emit(Vector2.ZERO, true)
	assert_true(node.is_closed(), "Para siempre en el intento")


func test_any_gesture_renews_the_session() -> void:
	var sw := _switch(3.0)
	var node := _session(6.0)
	sw.activate()
	var gestures: Array[Callable] = [
		func() -> void: _pulse(node.get_node_rect()),
		func() -> void: _pound(node.get_node_rect()),
		func() -> void: node.on_laser_hit(1.0, null),
		func() -> void: EventBus.combo_landed.emit(Isak.COMBO_RAM, node.get_node_rect(), _isak),
	]
	for g: Callable in gestures:
		for i: int in roundi(2.0 / DT):
			node.advance(DT)
		g.call()
		assert_eq(node.get_idle_s(), 0.0, "La cuenta vuelve a cero")
	assert_false(node.is_closed(), "Renovada cada vez: no se cierra")
	assert_eq(node.get_renewal_count(), 4, "Cuatro renovaciones")


func test_zone_closing_loses_the_count() -> void:
	var sw := _switch(3.0)
	var node := _session(6.0)
	for i: int in roundi(8.0 / DT):
		sw.advance(DT)
	assert_true(sw.is_ready(), "Lista")
	sw.activate()
	for i: int in roundi(4.0 / DT):
		sw.advance(DT)
	# 4 s de zona sin el nodo contando (la sesion se pone a contar ahora: quedan 2 s).
	for i: int in roundi(2.5 / DT):
		sw.advance(DT)
		node.advance(DT)
	assert_false(sw.is_active(), "La zona se ha cerrado")
	assert_false(node.is_closed(), "No le dio tiempo")
	assert_eq(node.get_idle_s(), 0.0, "La cuenta se pierde")


func test_hide_mode_does_not_close_sessions() -> void:
	var node := _session(6.0)
	GameState.set_player_hidden(true)
	for i: int in roundi(5.0 / DT):
		node.advance(DT)
	GameState.set_player_hidden(false)
	assert_false(node.is_closed(), "El Ocultarte no es una zona sin senal")


func test_room_loads() -> void:
	var room: Node = (load(ROOM_SCENE) as PackedScene).instantiate()
	add_child_autofree(room)
	await wait_physics_frames(2)
	assert_eq(get_tree().get_nodes_in_group(ServerNode.GROUP).size(), 2, "Dos nodos de servidor")
	assert_eq(get_tree().get_nodes_in_group(SessionNode.GROUP).size(), 1, "Un nodo de sesion")
	assert_eq(get_tree().get_nodes_in_group(AirplaneSwitch.GROUP).size(), 1, "Un interruptor")
	var large: ServerNode = null
	for n: Node in get_tree().get_nodes_in_group(ServerNode.GROUP):
		if (n as ServerNode).is_large():
			large = n
	assert_not_null(large, "El grande")
	var sw := get_tree().get_nodes_in_group(AirplaneSwitch.GROUP)[0] as AirplaneSwitch
	var session := get_tree().get_nodes_in_group(SessionNode.GROUP)[0] as SessionNode
	sw.activate()
	assert_true(sw.contains_point(session.get_center()), "La sesion esta dentro de la zona del interruptor")
	var gap: float = absf(session.get_center().x - sw.get_zone_center().x) / T
	assert_true(gap >= 3.0 and gap <= 4.0, "Interruptor a 3-4 tiles del nodo (%.2f)" % gap)
