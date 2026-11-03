# Interruptor Modo Avion del Mundo 6 (paso 1 de docs/propuesta-mundo-6.md §11; reglas de
# §3.1 y pruebas de §10.4): el pulso lo enciende (de cara, gratis; fuera de alcance no);
# zona sin senal de radio 4 tiles durante 6 s con 6 segmentos y un tic por segundo; el
# ultimo segundo parpadea; Isak se mueve dentro sin cortarla y Eco se atenua; enfriamiento
# de 8 s y reutilizable; listo al reaparecer; no da invulnerabilidad ni cambia el tiempo
# del mundo (no frena scroll ni ola); params por instancia del catalogo; sin habilidad
# `pause` en ningun sitio (decision del usuario 2026-11-03). Usa su propia ruta de guardado.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const SWITCH_SCENE: PackedScene = preload("res://scenes/levels/airplane_switch.tscn")
const PATH: String = "user://test_airplane_switch.json"
const DT: float = 1.0 / 60.0
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D
var _saved_path: String
var _no_signal: Array[bool] = []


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
	_no_signal.clear()
	EventBus.no_signal_changed.connect(_on_no_signal)
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	if EventBus.no_signal_changed.is_connected(_on_no_signal):
		EventBus.no_signal_changed.disconnect(_on_no_signal)
	GameState.begin_attempt()
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


func _on_no_signal(inside: bool) -> void:
	_no_signal.append(inside)


## Interruptor con la celda de abajo en la columna `col` (apoyado en el suelo, y = 0).
func _switch(col: float = 2.0) -> AirplaneSwitch:
	var sw := SWITCH_SCENE.instantiate() as AirplaneSwitch
	sw.object_id = &"modo_avion"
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


func _run(sw: AirplaneSwitch, seconds: float) -> void:
	var steps: int = roundi(seconds / DT)
	for i: int in steps:
		sw.advance(DT)


# --- Pruebas ---

func test_config_and_catalog() -> void:
	var cfg: Dictionary = World6ObjectsConfig.section("airplane_switch")
	assert_eq(int(cfg["radius_tiles"]), 4, "Radio 4 tiles")
	assert_eq(float(cfg["active_s"]), 6.0, "6 s")
	assert_eq(float(cfg["cooldown_s"]), 8.0, "Enfriamiento 8 s")
	assert_eq(float(cfg["session_close_s"]), 3.0, "Cierre de sesion 3 s")
	assert_eq(String(cfg["activation"]), "pulse", "Se activa con el pulso")
	var types: Dictionary = World6ObjectsConfig.data()["types"]
	assert_true(types.has("airplane_switch"), "Tipo en el catalogo del Mundo 6")
	var params: Dictionary = types["airplane_switch"]["level_params"]
	assert_eq([params["radius_tiles"]["min"], params["radius_tiles"]["max"]], [3.0, 5.0], "Radio 3-5")
	assert_eq([params["active_s"]["min"], params["active_s"]["max"]], [5.0, 8.0], "Zona 5-8 s")
	assert_eq([params["cooldown_s"]["min"], params["cooldown_s"]["max"]], [4.0, 12.0], "Enfriamiento 4-12 s")
	assert_true(params["blocks_attacks"]["bool"], "blocks_attacks es un si / no")
	var sw := _switch()
	assert_eq(sw.radius_tiles, 4.0, "Valores por defecto del catalogo")
	assert_eq(sw.get_radius_px(), 256.0, "256 px")
	assert_false(sw.blocks_attacks, "En los niveles la zona no bloquea ataques")
	assert_eq(sw.device, &"pedestal", "Pedestal por defecto")


func test_pulse_in_reach_turns_it_on_for_free() -> void:
	var sw := _switch()
	var energy: float = GameState.debug_energy
	watch_signals(sw)
	assert_false(sw.receive_pulse(_pulse_at(Vector2(-3.0 * T, -56.0))), "Fuera de alcance no se enciende")
	assert_true(sw.is_ready(), "Sigue listo")
	assert_true(sw.receive_pulse(_pulse_at(Vector2(1.0 * T, -56.0))), "En alcance se enciende")
	assert_true(sw.is_active(), "Activo")
	assert_signal_emitted(sw, "opened")
	assert_eq(GameState.debug_energy, energy, "Gratis: no gasta energia")
	assert_false(sw.receive_pulse(_pulse_at(Vector2(1.0 * T, -56.0))), "Activo, otro pulso no hace nada")
	assert_eq(sw.get_activation_count(), 1, "Una activacion")


func test_zone_radius_and_six_second_countdown() -> void:
	var sw := _switch()
	var center: Vector2 = sw.get_zone_center()
	assert_false(sw.contains_point(center), "Lista: no hay zona")
	sw.activate()
	assert_true(sw.contains_point(center + Vector2(255.0, 0.0)), "Dentro a 255 px")
	assert_false(sw.contains_point(center + Vector2(258.0, 0.0)), "Fuera a 258 px")
	assert_eq(AirplaneSwitch.zone_at(get_tree(), center + Vector2(0.0, -200.0)), sw, "zone_at la encuentra")
	assert_eq(sw.get_segment_count(), 6, "6 segmentos")
	assert_eq(sw.get_lit_segments(), 6, "Todos encendidos al abrir")
	watch_signals(sw)
	_run(sw, 1.0)
	assert_eq(sw.get_lit_segments(), 5, "Uno se apaga por segundo")
	assert_signal_emit_count(sw, "ticked", 1)
	assert_false(sw.is_blinking(), "No parpadea antes del ultimo segundo")
	_run(sw, 4.05)
	assert_eq(sw.get_lit_segments(), 1, "Queda uno")
	assert_true(sw.is_blinking(), "El ultimo segundo parpadea")
	_run(sw, 1.0)
	assert_true(sw.is_cooling(), "A los 6 s se cierra y se enfria")
	assert_signal_emit_count(sw, "ticked", 6, "Un tic por segundo")
	assert_signal_emitted(sw, "closed")
	assert_null(AirplaneSwitch.zone_at(get_tree(), center), "Cerrada: sin zona")


func test_cooldown_then_reusable() -> void:
	var sw := _switch()
	sw.activate()
	_run(sw, 6.1)
	assert_true(sw.is_cooling(), "Enfriandose")
	assert_false(sw.receive_pulse(_pulse_at(Vector2(1.0 * T, -56.0))), "Enfriandose, el pulso no hace nada")
	_run(sw, 7.8)
	assert_true(sw.is_cooling(), "Aun enfriandose antes de 8 s")
	watch_signals(sw)
	_run(sw, 0.3)
	assert_true(sw.is_ready(), "Lista tras 8 s")
	assert_signal_emitted(sw, "became_ready")
	assert_true(sw.receive_pulse(_pulse_at(Vector2(1.0 * T, -56.0))), "Reutilizable")
	assert_eq(sw.get_activation_count(), 2, "Segunda activacion")


func test_ready_again_on_respawn() -> void:
	var sw := _switch()
	sw.activate()
	_run(sw, 6.5)
	assert_true(sw.is_cooling(), "Enfriandose")
	EventBus.player_respawned.emit(Vector2.ZERO, true)
	assert_true(sw.is_ready(), "Lista al reaparecer")
	sw.activate()
	EventBus.player_respawned.emit(Vector2.ZERO, false)
	assert_true(sw.is_ready(), "Activa: tambien vuelve a estar lista")


func test_isak_moves_inside_and_eco_dims() -> void:
	var sw := _switch(2.0)
	var eco := EcoCompanion.attach(_isak, _world)
	await wait_physics_frames(1)
	sw.activate()
	assert_true(sw.is_isak_inside(), "Isak (en la columna 0) esta dentro")
	assert_eq(_no_signal, [true] as Array[bool], "Aviso de zona sin senal")
	assert_true(eco.is_no_signal_dim(), "Eco atenuado dentro")
	assert_lt(eco.modulate.a, 1.0, "Eco mas transparente")
	# Se mueve libremente dentro: la zona no se corta.
	_sim.input.move_axis = 1.0
	_sim.step(20)
	_sim.input.move_axis = 0.0
	assert_gt(_isak.global_position.x, 32.0, "Isak anda dentro de la zona")
	sw.advance(DT)
	assert_true(sw.is_active(), "Moverse no la corta")
	assert_true(sw.is_isak_inside(), "Sigue dentro")
	# Sale: Eco vuelve.
	_isak.global_position = Vector2(12.0 * T, 0.0)
	sw.advance(DT)
	assert_false(sw.is_isak_inside(), "Fuera")
	assert_eq(_no_signal.back(), false, "Aviso de salida")
	assert_false(eco.is_no_signal_dim(), "Eco con su color")
	assert_eq(eco.modulate.a, 1.0, "Eco opaco")


func test_zone_closing_releases_eco() -> void:
	var sw := _switch(2.0)
	sw.activate()
	assert_true(sw.is_isak_inside(), "Dentro")
	_run(sw, 6.1)
	assert_false(sw.is_isak_inside(), "Al cerrarse ya no esta en la zona")
	assert_eq(_no_signal, [true, false] as Array[bool], "Entra y sale")


func test_no_invulnerability_and_world_time_unchanged() -> void:
	var sw := _switch(2.0)
	var scale_before: float = WorldTime.scaled_delta(1.0)
	sw.activate()
	assert_true(sw.is_isak_inside(), "Dentro")
	assert_eq(WorldTime.scaled_delta(1.0), scale_before, "No cambia el tiempo del mundo (scroll y ola siguen)")
	assert_false(_isak.is_invulnerable(), "No da invulnerabilidad")
	assert_true(_isak.take_hit(1.0), "Recibe el golpe dentro (el Sync lo resta quien golpea)")
	assert_eq(_isak.get_state_name(), PlayerState.HURT, "Y su reaccion")


func test_instance_params() -> void:
	var sw := SWITCH_SCENE.instantiate() as AirplaneSwitch
	sw.radius_tiles = 3.0
	sw.active_s = 5.0
	sw.cooldown_s = 4.0
	sw.blocks_attacks = true
	sw.target = _isak
	_world.add_child(sw)
	sw.set_physics_process(false)
	assert_eq(sw.get_radius_px(), 192.0, "Radio propio")
	sw.activate()
	_run(sw, 5.05)
	assert_true(sw.is_cooling(), "Zona de 5 s")
	_run(sw, 4.05)
	assert_true(sw.is_ready(), "Enfriamiento de 4 s")
	assert_true(sw.blocks_attacks, "La arena final puede bloquear ataques")


func test_no_pause_ability_anywhere() -> void:
	assert_false(GameState.ABILITIES.has(&"pause"), "Sin habilidad pause en GameState")
	var abilities: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/isak_abilities.json"))
	assert_false((abilities as Dictionary).has("pause"), "Sin seccion pause en isak_abilities.json")
	var notices: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ability_notices.json"))
	assert_false(JSON.stringify(notices).contains("\"pause\":"), "Sin aviso de control de la Pausa")
	assert_false(InputMap.has_action(&"gesture_pause"), "Sin accion de la Pausa")
