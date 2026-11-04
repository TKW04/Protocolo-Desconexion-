# Nivel 6-2 «Red» con el flujo real (scenes/main.tscn, LevelRunner; paso 11 de
# docs/propuesta-mundo-6.md §11, 2026-11-03): carga por el atajo de depuracion
# (--start-level=6-2) y llegada por el vortice, tileset y fondo de La Nube con la
# camara simple, piezas (nodos de servidor y de sesion, interruptores Modo Avion,
# zonas remix de los Mundos 3 y 4, copias optimizadas, ola de «Visto», sombra del
# Reflejo falso con placas y puertas, filtros, plataformas de likes, 2 cargadores,
# 9 puntos, power bank y msg_6_2), el secreto A tras la pared con glitch y el nodo,
# el punto de sincronizacion, la terminal -> hub con el 6-2 completado y el 6-3
# desbloqueado (jugable desde el paso 12) y la carpeta del Mundo 6 con el 6-2 jugable. La
# ruta completa la comprueban tools/validate_level.py (tests/test_level_6_2.py) y
# el bot (tests/test_cloud_bot.gd); aqui Isak se coloca en cada punto. Usa su
# propia ruta de guardado (nunca user://save.json).
extends GutTest

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_level_6_2.json"
const LEVEL_ID: String = "6-2"
const TILE: float = 64.0
const LAND_FRAMES: int = 30
const LONG_STEP_S: float = 5.0
const POUND: StringName = GameState.ABILITY_GROUND_POUND
const UPGRADE: StringName = &"hub_update_4_6"
const BOSSES: Array[StringName] = [&"boss_w1_l1", &"boss_w2_l1", &"boss_w3_l1", &"boss_w4_l1", &"boss_w5_l1"]

var _saved_path: String
var _saved_level: StringName
var _saved_pulse: bool
var _main: LevelRunner
var _isak: Isak


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_level = GameState.current_level
	_saved_pulse = GameState.is_ability_unlocked(GameState.ABILITY_PULSE)
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	DebugMode.input_enabled = false
	# Se llega al 6-2 tras el 6-1: todo el kit (con la Combinacion) y los cinco recuerdos de Caché.
	EcoProgress.meet_eco_with_pulse()
	EcoProgress.meet_notas()
	EcoProgress.meet_calc()
	for ability: StringName in [GameState.ABILITY_LASER, GameState.ABILITY_DASH, POUND, GameState.ABILITY_COMPRESS,
			GameState.ABILITY_COMBO]:
		GameState.obtained_abilities[ability] = true
		GameState.seen_notices[ability] = true
		GameState.set_ability_unlocked(ability, true)
	EcoProgress.obtain_debug()
	for id: StringName in [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1", &"3-2",
			&"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1"]:
		GameState.unlock_level(id)
		GameState.mark_level_completed(id)
	for memory: StringName in BOSSES:
		GameState.obtain_memory(memory)
	GameState.install_hub_upgrade(UPGRADE)


func after_each() -> void:
	if is_instance_valid(_main):
		_main.free()
	_main = null
	_isak = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	Engine.time_scale = 1.0
	SaveFile.delete(PATH)
	GameState.reset_progress()
	for ability: StringName in [GameState.ABILITY_DASH, POUND, GameState.ABILITY_COMPRESS, GameState.ABILITY_COMBO]:
		GameState.set_ability_unlocked(ability, false)
	GameState.last_checkpoint.clear()
	GameState.save_path = _saved_path
	GameState.current_level = _saved_level
	GameState.set_ability_unlocked(GameState.ABILITY_PULSE, _saved_pulse)
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.DEBUG_ENERGY_MAX


func _start(level_id: String = LEVEL_ID) -> void:
	_main = MAIN_SCENE.instantiate() as LevelRunner
	_main.auto_advance = false
	_main.start_level_id = level_id
	add_child(_main)


func _arrive() -> void:
	_main.advance(LONG_STEP_S)
	var vortex: WarpVortex = _main.get_arrival_vortex()
	for i: int in 600:
		if vortex == null or not is_instance_valid(vortex) or vortex.is_done():
			break
		vortex.advance(1.0 / 60.0)
	_isak = _main.get_isak()
	_isak.input = PlayerInput.new()
	await wait_physics_frames(LAND_FRAMES)


func _level() -> GeneratedLevel:
	return _main.get_level()


func _obj(id: String) -> Node:
	return _level().get_node_or_null(NodePath("Objects/" + id))


func _teleport(col: int, row: int) -> void:
	_isak.global_position = Vector2((col + 0.5) * TILE, (row + 1) * TILE)
	_isak.velocity = Vector2.ZERO
	_isak.snap_camera()


func _die() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MIN
	assert_true(_isak.is_dead(), "Muere con Sync Rate 0")
	_main.advance(_main.get_death_wait_s() + 0.01)
	_main.advance(LONG_STEP_S)
	_main.advance(LONG_STEP_S)


func _count(parent: String, cls: Variant) -> int:
	var n: int = 0
	var node: Node = _level().get_node_or_null(NodePath(parent))
	if node == null:
		return 0
	for child: Node in node.get_children():
		if is_instance_of(child, cls):
			n += 1
	return n


func _complete() -> void:
	var terminal := _obj("terminal_red") as ExitTerminal
	assert_true(terminal.activate(_isak), "El pulso activa la terminal")
	for i: int in 4:
		terminal.advance(LONG_STEP_S)
	if terminal.get_vortex() != null:
		terminal.get_vortex().advance(LONG_STEP_S)
	_main.advance(LONG_STEP_S)


# --- Pruebas ---

func test_cloud_tileset_background_and_simple_camera() -> void:
	_start()
	await _arrive()
	assert_eq(_main.get_level_id(), LEVEL_ID)
	assert_true(_level().get_node(^"Background") is World6Background, "Fondo de La Nube")
	var tiles: TileMapLayer = null
	for child: Node in _level().get_children():
		if child is TileMapLayer:
			tiles = child as TileMapLayer
	assert_not_null(tiles)
	assert_eq(tiles.tile_set.resource_path, "res://assets/tilesets/mundo6.tres", "Tileset del Mundo 6")
	assert_null(_isak.get_section_camera(), "Horizontal: sin camara por secciones")


func test_objects_enemies_and_economy() -> void:
	_start()
	await _arrive()
	assert_eq(_count("Objects", ServerNode), 7, "Seis nodos en la banda A y el del secreto A")
	assert_eq(_count("Objects", SessionNode), 8, "Ocho nodos de sesion")
	assert_eq(_count("Objects", AirplaneSwitch), 8, "Un interruptor por nodo de sesion")
	assert_eq(_count("Objects", RemixZone), 5, "Mundo 3 (Cables y Filtros, y las tres bandas de la Sombra) y Mundo 4 (Visto)")
	assert_eq(_count("Objects", Charger), 2, "Dos cargadores")
	assert_eq(_count("AttentionPoints", AttentionPoint), 9, "6 en la ruta + 2 del secreto A + 1 del C")
	var copies: int = 0
	for enemy: Node in _level().get_node(^"Enemies").get_children():
		if enemy.has_meta(OptimizedCopy.SILENCED_META):
			copies += 1
	assert_eq(copies, 3, "Una Copia de Vitrina y dos de Chat")
	assert_not_null(_level().get_node_or_null(^"Enemies/sombra_reflejo"), "La sombra del Reflejo falso")
	assert_not_null(_obj("ola_visto_red"), "Ola de «Visto»")
	assert_not_null(_obj("power_bank_6_2"), "Power bank del secreto B")
	assert_not_null(_obj("mensaje_6_2"), "msg_6_2 del secreto A")


func test_secret_a_conversation_behind_the_glitch_wall_and_node() -> void:
	_start()
	await _arrive()
	var wall := _obj("pared_conversacion") as GlitchWall
	assert_not_null(wall)
	assert_true(wall.visible_only_with_debug, "Sin el Debug parece terreno")
	var node := _obj("nodo_conversacion") as ServerNode
	var memory := _obj("mensaje_6_2") as MemoryPickup
	assert_eq(memory.memory_id, &"msg_6_2")
	assert_true(wall.global_position.x < node.global_position.x and node.global_position.x < memory.global_position.x,
		"Pared, nodo y mensaje, en ese orden")
	for zone: Node in _level().get_node(^"Objects").get_children():
		if zone is RemixZone:
			assert_false((zone as RemixZone).get_zone_rect().has_point(memory.global_position), "Fuera de las zonas remix")


func test_sync_point_and_lives() -> void:
	_start()
	await _arrive()
	assert_eq(GameState.lives, 3, "3 vidas al empezar el intento")
	var sync_1 := _level().get_node(^"Checkpoints/sync_1") as Checkpoint
	assert_almost_eq(sync_1.global_position.x, 89.5 * TILE, TILE, "sync_1 al bajar a la banda A del Tramo 2")
	sync_1.activate()
	_teleport(95, 12)
	await wait_physics_frames(3)
	_die()
	assert_eq(GameState.lives, 2, "Morir resta una vida")
	assert_true(_isak.global_position.is_equal_approx(sync_1.get_spawn_position()), "Reaparece en sync_1")


func test_terminal_completes_the_level() -> void:
	_start()
	await _arrive()
	var terminal := _obj("terminal_red") as ExitTerminal
	assert_eq(terminal.text, "Desconectar de la red")
	_teleport(295, 12)
	await wait_physics_frames(3)
	_complete()
	assert_true(_main.is_in_hub(), "Vuelve al hub")
	assert_true(GameState.is_level_completed(&"6-2"), "6-2 en completed_levels")
	assert_true(GameState.is_level_unlocked(&"6-3"), "Desbloquea la fila del 6-3")
	assert_false(HubWorlds.is_coming_soon(HubWorlds.levels(HubWorlds.world(&"m6"))[2]), "El 6-3, jugable (paso 12)")


func test_world_6_folder_lists_6_2_and_loads_it() -> void:
	GameState.unlock_level(&"6-2")
	_start(LevelRunner.START_HUB)
	_main.advance(LONG_STEP_S)
	var hub: HubRoom = _main.get_hub()
	var arrival: WarpVortex = hub.get_arrival_vortex()
	if arrival != null:
		arrival.advance(LONG_STEP_S)
	var folder: FolderStation = hub.get_folder(&"m6")
	assert_true(folder.open(hub.get_isak()))
	var panel: FolderPanel = folder.get_folder_panel()
	var levels: Array = HubWorlds.levels(HubWorlds.world(&"m6"))
	assert_false(HubWorlds.is_coming_soon(levels[1]), "6-2 jugable")
	assert_eq(panel.level_text(levels[1]), "6-2 Red - Nuevo")
	panel.skip_input_delay()
	assert_true(panel.select_option(&"6-2"))
	panel.confirm()
	if panel.is_confirming_unsaved():
		assert_true(panel.select_option(FolderPanel.OPTION_ENTER_UNSAVED))
		panel.confirm()
	var departure: WarpVortex = hub.get_departure_vortex()
	assert_not_null(departure, "Vortice de salida")
	departure.advance(LONG_STEP_S)
	await wait_process_frames(2)
	_main.advance(LONG_STEP_S)
	_main.advance(LONG_STEP_S)
	assert_false(_main.is_in_hub())
	assert_eq(_main.get_level_id(), LEVEL_ID, "Carga el 6-2")
