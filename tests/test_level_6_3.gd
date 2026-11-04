# Nivel 6-3 «Núcleo» con el flujo real (scenes/main.tscn, LevelRunner; paso 12 de
# docs/propuesta-mundo-6.md §11, 2026-11-03): carga por el atajo de depuracion
# (--start-level=6-3) y llegada por el vortice, tileset y fondo de La Nube con la
# camara simple, piezas (fotos de la galeria encendidas como plataformas, nodos de
# servidor normales y el grande, nodos de sesion con su interruptor Modo Avion, seis
# zonas remix, copias de los cinco mundos, Ofertas, ranuras de precios, estanterias,
# cuentas regresivas, 2 cargadores, 11 puntos, power bank y msg_6_3), fotos apagadas
# sin su recuerdo, el secreto A tras la pared con glitch, la linea de Eco del
# Cierre, el punto de sincronizacion, la terminal del Protocolo -> hub con el 6-3
# completado y la fila del jefe desbloqueada (jugable desde el paso 14) y la carpeta del
# Mundo 6 con el 6-3 jugable. La ruta completa la comprueban tools/validate_level.py
# (tests/test_level_6_3.py) y el bot (tests/test_cloud_bot.gd); aqui Isak se coloca
# en cada punto. Usa su propia ruta de guardado (nunca user://save.json).
extends GutTest

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_level_6_3.json"
const LEVEL_ID: String = "6-3"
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
	# Se llega al 6-3 tras el 6-1 y el 6-2: todo el kit (con la Combinacion) y los cinco recuerdos de Caché.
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
			&"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2"]:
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
	var terminal := _obj("terminal_protocolo") as ExitTerminal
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
	assert_eq(_count("Objects", ServerNode), 8, "Siete normales y el grande")
	assert_eq(_count("Objects", SessionNode), 15, "Catorce en el camino y la del secreto B")
	assert_eq(_count("Objects", AirplaneSwitch), 15, "Un interruptor por nodo de sesion")
	assert_eq(_count("Objects", RemixZone), 6, "Mundo 5 (Tramos 1 y 2) y las cinco del Tramo 3")
	assert_eq(_count("Objects", GalleryPhoto), 10, "Cinco en la entrada y cinco sobre el foso")
	assert_eq(_count("Objects", PriceRail), 2, "Ranura del camino y la del secreto B")
	assert_eq(_count("Objects", ClearanceShelf), 3, "Tres sectores del Sismo")
	assert_eq(_count("Objects", Charger), 2, "Dos cargadores")
	assert_eq(_count("AttentionPoints", AttentionPoint), 11, "7 en la ruta + 4 del secreto A")
	var copies: int = 0
	for enemy: Node in _level().get_node(^"Enemies").get_children():
		if enemy.has_meta(OptimizedCopy.SILENCED_META):
			copies += 1
	assert_eq(copies, 12, "Seis de Tienda, dos de Notificacion, una de Feed, una de Vitrina y dos de Chat")
	assert_not_null(_level().get_node_or_null(^"Enemies/oferta_t2_este"), "Ofertas de siempre junto a la sesion")
	assert_false(_level().get_node(^"Enemies/oferta_t2_este").has_meta(OptimizedCopy.SILENCED_META), "No es copia")
	var large := _obj("nodo_grande") as ServerNode
	assert_true(large.has_lid(), "El nodo grande, con su tapa")
	assert_not_null(_obj("power_bank_6_3"), "Power bank del secreto B")
	assert_not_null(_obj("mensaje_6_3"), "msg_6_3 del secreto A")


func test_gallery_photos_are_lit_with_the_five_memories() -> void:
	_start()
	await _arrive()
	for k: int in range(1, 6):
		var photo := _obj("foto_t1_%d" % k) as GalleryPhoto
		assert_true(photo.is_lit() and photo.is_solid(), "foto_t1_%d encendida y solida" % k)
		assert_eq(photo.get_memory_world(), k, "Una foto por mundo, en orden")
	# Sobre una foto del foso Isak se queda de pie.
	_teleport(51, 12)
	await wait_physics_frames(LAND_FRAMES)
	assert_true(_isak.is_on_floor(), "La foto es plataforma")
	assert_almost_eq(_isak.global_position.y, 13.0 * TILE, 4.0, "De pie sobre la foto del foso")


func test_photos_without_their_memory_are_off() -> void:
	GameState.memories.erase(&"boss_w3_l1")
	_start()
	await _arrive()
	var photo := _obj("foto_t1_3") as GalleryPhoto
	assert_false(photo.is_lit(), "Sin boss_w3_l1, apagada")
	assert_false(photo.is_solid(), "Apagada, sin colision")
	assert_true((_obj("foto_t1_2") as GalleryPhoto).is_lit(), "Las demas, encendidas")


func test_secret_a_before_the_phone_behind_the_glitch_wall() -> void:
	_start()
	await _arrive()
	var wall := _obj("pared_antes_del_celular") as GlitchWall
	assert_not_null(wall)
	assert_true(wall.visible_only_with_debug, "Sin el Debug parece terreno")
	var memory := _obj("mensaje_6_3") as MemoryPickup
	assert_eq(memory.memory_id, &"msg_6_3")
	assert_true(wall.global_position.x < memory.global_position.x, "Pared y, detras, el mensaje")


func test_eco_line_before_the_protocol_terminal() -> void:
	_start()
	await _arrive()
	var line := _obj("eco_optimizable") as EcoLine
	assert_not_null(line)
	assert_eq(line.text, "No puedes irte. Eres demasiado optimizable.")
	assert_true(line.important, "Linea importante")
	var terminal := _obj("terminal_protocolo") as ExitTerminal
	assert_true(terminal.is_protocol(), "Terminal del Protocolo")
	assert_true(line.get_zone_rect().end.x <= terminal.global_position.x, "Eco habla antes de la terminal")
	_teleport(306, 12)
	await wait_physics_frames(3)
	_teleport(309, 12)
	await wait_physics_frames(6)
	assert_true(line.has_fired(), "Al pasar, Eco lo dice")


func test_sync_point_and_lives() -> void:
	_start()
	await _arrive()
	assert_eq(GameState.lives, 3, "3 vidas al empezar el intento")
	var sync_1 := _level().get_node(^"Checkpoints/sync_1") as Checkpoint
	assert_almost_eq(sync_1.global_position.x, 114.5 * TILE, TILE, "sync_1 al bajar a la banda A del Tramo 2")
	sync_1.activate()
	_teleport(119, 12)
	await wait_physics_frames(3)
	_die()
	assert_eq(GameState.lives, 2, "Morir resta una vida")
	assert_true(_isak.global_position.is_equal_approx(sync_1.get_spawn_position()), "Reaparece en sync_1")


func test_protocol_terminal_completes_the_level() -> void:
	_start()
	await _arrive()
	var terminal := _obj("terminal_protocolo") as ExitTerminal
	_teleport(314, 12)
	await wait_physics_frames(3)
	_complete()
	assert_true(_main.is_in_hub(), "Vuelve al hub")
	assert_true(GameState.is_level_completed(&"6-3"), "6-3 en completed_levels")
	assert_true(GameState.is_level_unlocked(&"6-boss"), "Desbloquea la fila del jefe")
	assert_false(HubWorlds.is_coming_soon(HubWorlds.levels(HubWorlds.world(&"m6"))[3]), "El jefe, jugable (paso 14)")
	assert_true(HubWorlds.can_enter(&"6-boss"), "Se entra a la arena del Nodo Maestro")
	assert_not_null(terminal)


func test_world_6_folder_lists_6_3_and_loads_it() -> void:
	GameState.unlock_level(&"6-3")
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
	assert_false(HubWorlds.is_coming_soon(levels[2]), "6-3 jugable")
	assert_eq(panel.level_text(levels[2]), "6-3 Núcleo - Nuevo")
	panel.skip_input_delay()
	assert_true(panel.select_option(&"6-3"))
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
	assert_eq(_main.get_level_id(), LEVEL_ID, "Carga el 6-3")
