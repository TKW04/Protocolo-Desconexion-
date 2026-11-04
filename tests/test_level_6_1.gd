# Nivel 6-1 «Almacenamiento» con el flujo real (scenes/main.tscn, LevelRunner;
# paso 8 de docs/propuesta-mundo-6.md §11, 2026-11-03): carga por el atajo de
# depuracion (--start-level=6-1) y llegada por el vortice, tileset y fondo de La
# Nube (World6Background con la capa de racks de la torre), camara por secciones,
# piezas (nodos de servidor y de sesion, interruptores Modo Avion, zonas remix,
# copias optimizadas, 2 cargadores, 9 puntos, power bank, vida extra y msg_6_1),
# Eco con la esfera de siempre, los secretos (A tras la pared con glitch, C tras
# el nodo de sesion), el punto de sincronizacion, la terminal -> hub con el 6-1
# completado y el 6-2 desbloqueado (jugable desde el paso 11), el comentario de Calc y la
# carpeta del Mundo 6 tras El Vendedor. La ruta completa la comprueba
# tools/validate_level.py (tests/test_level_6_1.py); aqui Isak se coloca en cada
# punto. Usa su propia ruta de guardado (nunca user://save.json).
extends GutTest

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_level_6_1.json"
const LEVEL_ID: String = "6-1"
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
	# Se llega al 6-1 tras vencer a El Vendedor: todo el kit (con la Combinacion) y los cinco recuerdos de Caché.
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
			&"3-3", &"3-boss", &"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss"]:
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


func _grid() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/6-1.json"))
	return (data as Dictionary)["grid"]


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
	var terminal := _obj("terminal_almacenamiento") as ExitTerminal
	assert_true(terminal.activate(_isak), "El pulso activa la terminal")
	for i: int in 4:
		terminal.advance(LONG_STEP_S)
	if terminal.get_vortex() != null:
		terminal.get_vortex().advance(LONG_STEP_S)
	_main.advance(LONG_STEP_S)


# --- Pruebas ---

func test_cloud_tileset_background_and_section_camera() -> void:
	_start()
	await _arrive()
	assert_eq(_main.get_level_id(), LEVEL_ID)
	var bg: Node = _level().get_node(^"Background")
	assert_true(bg is World6Background, "Fondo de La Nube")
	assert_true((bg as World1Background).vertical, "Fondo en modo torre (camara por secciones)")
	assert_not_null((bg as World1Background).get_layer("Racks"), "Capa de racks que se mueve con la torre")
	var tiles: TileMapLayer = null
	for child: Node in _level().get_children():
		if child is TileMapLayer:
			tiles = child as TileMapLayer
	assert_not_null(tiles)
	assert_eq(tiles.tile_set.resource_path, "res://assets/tilesets/mundo6.tres", "Tileset del Mundo 6")
	assert_eq(_isak.camera_mode, &"sections")
	assert_not_null(_isak.get_section_camera(), "Camara por secciones (torre + scroll forzado en la banda)")


func test_objects_enemies_and_economy() -> void:
	_start()
	await _arrive()
	assert_eq(_count("Objects", ServerNode), 5, "Cuatro nodos normales y el grande del Archivo")
	assert_eq(_count("Objects", SessionNode), 5, "Ensenar, practicar, combinar, Archivo y el del secreto C")
	assert_eq(_count("Objects", AirplaneSwitch), 5, "Un interruptor por nodo de sesion")
	assert_eq(_count("Objects", RemixZone), 6,
		"Mundo 1 (Torres, Archivo y cima), Mundo 2 (Subida y cima) y Mundo 4 (copia de Chat)")
	assert_eq(_count("Objects", Charger), 2, "Dos cargadores")
	assert_eq(_count("AttentionPoints", AttentionPoint), 9, "7 en la ruta + 2 del secreto A")
	var copies: int = 0
	for enemy: Node in _level().get_node(^"Enemies").get_children():
		if enemy.has_meta(OptimizedCopy.SILENCED_META):
			copies += 1
	assert_eq(copies, 13, "Nueve Copias de Notificacion, tres de Feed y una de Chat (2026-11-04: tramos rellenos)")
	assert_true((_obj("nodo_grande") as ServerNode).is_large(), "El nodo grande con tapa")
	assert_not_null(_obj("power_bank_6_1"), "Power bank del secreto B")
	assert_not_null(_obj("mensaje_6_1"), "msg_6_1 del secreto A")
	assert_not_null(_obj("vida_extra_6_1"), "Vida extra del secreto C")


func test_eco_is_the_usual_sphere_in_world_6() -> void:
	_start()
	await _arrive()
	var eco: EcoCompanion = _main.get_eco_companion()
	assert_not_null(eco, "Eco acompaña a Isak")
	assert_eq(eco.get_sprite_frames().resource_path, String(EcoCompanion.load_data()["frames"]),
		"La esfera de siempre (Eco igual en todos los mundos, decision del usuario 2026-10-29)")


func test_secret_a_photo_behind_the_glitch_wall() -> void:
	_start()
	await _arrive()
	var wall := _obj("pared_foto") as GlitchWall
	assert_not_null(wall)
	assert_true(wall.visible_only_with_debug, "Sin el Debug parece terreno")
	var memory := _obj("mensaje_6_1") as MemoryPickup
	assert_eq(memory.memory_id, &"msg_6_1")
	assert_true(memory.global_position.x > wall.global_position.x, "El mensaje, detras de la pared (en la pared derecha)")
	# 2026-11-04: escondido en un abultamiento de la pared derecha (antes, una torre suelta muy a la vista).
	var grid: Array = _grid()
	assert_eq(String(grid[120]).substr(20, 4), "####", "Techo del abultamiento pegado a la pared")
	assert_eq(String(grid[123]).substr(20, 4), "####", "Suelo del abultamiento pegado a la pared")
	assert_eq(String(grid[123]).substr(10, 4), "....", "Ya no hay torre suelta en medio de la plataforma")
	var zone := _obj("remix_m1") as RemixZone
	assert_true(zone.get_zone_rect().has_point(wall.global_position), "En la zona remix del Mundo 1 (Debug cian)")


func test_secret_c_extra_life_behind_the_session_node() -> void:
	_start()
	await _arrive()
	assert_eq(HubWorlds.level_extra_life_secrets(&"6-1"), [&"C"] as Array[StringName])
	var node := _obj("sesion_c") as SessionNode
	var life := _obj("vida_extra_6_1") as ExtraLifePickup
	assert_true(life.global_position.x < node.global_position.x, "La vida extra, en el nicho detras del nodo")
	assert_eq(GameState.lives_max, 3)
	_teleport(1, 32)
	await wait_physics_frames(10)
	assert_eq(GameState.lives_max, 4, "Recogerla sube el maximo de vidas")


func test_sync_point_and_lives() -> void:
	_start()
	await _arrive()
	assert_eq(GameState.lives, 3, "3 vidas al empezar el intento")
	var sync_1 := _level().get_node(^"Checkpoints/sync_1") as Checkpoint
	assert_almost_eq(sync_1.global_position.y, 69.0 * TILE, TILE, "sync_1 en el Descanso")
	sync_1.activate()
	_teleport(15, 62)
	await wait_physics_frames(3)
	_die()
	assert_eq(GameState.lives, 2, "Morir resta una vida")
	assert_true(_isak.global_position.is_equal_approx(sync_1.get_spawn_position()), "Reaparece en sync_1")


func test_terminal_completes_the_level_and_calc_remarks() -> void:
	_start()
	await _arrive()
	var terminal := _obj("terminal_almacenamiento") as ExitTerminal
	assert_eq(terminal.text, "Almacenamiento: 100 %")
	_teleport(4, 7)
	await wait_physics_frames(3)
	_complete()
	assert_true(_main.is_in_hub(), "Vuelve al hub")
	assert_true(GameState.is_level_completed(&"6-1"), "6-1 en completed_levels")
	assert_true(GameState.is_level_unlocked(&"6-2"), "Desbloquea la fila del 6-2")
	assert_false(HubWorlds.is_coming_soon(HubWorlds.levels(HubWorlds.world(&"m6"))[1]), "El 6-2, jugable (paso 11)")
	var remark: Dictionary = {}
	for entry: Variant in (HubData.section("calc") as Dictionary).get("remarks", []):
		if String((entry as Dictionary).get("after_level", "")) == "6-1":
			remark = entry
	assert_false(remark.is_empty(), "Comentario de Calc tras el 6-1")


func test_world_6_folder_lists_6_1_after_the_vendor_and_loads_it() -> void:
	_start(LevelRunner.START_HUB)
	_main.advance(LONG_STEP_S)
	assert_true(_main.is_in_hub())
	var hub: HubRoom = _main.get_hub()
	var arrival: WarpVortex = hub.get_arrival_vortex()
	if arrival != null:
		arrival.advance(LONG_STEP_S)
	var folder: FolderStation = hub.get_folder(&"m6")
	assert_not_null(folder, "Carpeta M6 en la pagina 3")
	assert_false(folder.is_locked(), "Mundo 6 abierto tras El Vendedor")
	assert_true(folder.open(hub.get_isak()))
	var panel: FolderPanel = folder.get_folder_panel()
	var levels: Array = HubWorlds.levels(HubWorlds.world(&"m6"))
	assert_eq(levels.size(), 4, "6-1, 6-2, 6-3 y el jefe")
	assert_eq(panel.level_text(levels[0]), "6-1 Almacenamiento - Nuevo")
	assert_false(HubWorlds.is_coming_soon(levels[1]), "6-2 jugable desde el paso 11")
	assert_false(HubWorlds.is_coming_soon(levels[2]), "6-3 jugable desde el paso 12")
	assert_false(HubWorlds.is_coming_soon(levels[3]), "Nodo Maestro jugable desde el paso 14")
	panel.skip_input_delay()
	assert_true(panel.select_option(&"6-1"))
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
	assert_eq(_main.get_level_id(), LEVEL_ID, "Carga el 6-1")


# --- Ajustes del 6-1 tras la prueba del usuario (2026-11-04) ---

## Bug: el pulso de 96 px (sin mejoras de Calc) no desconectaba un nodo de servidor desde fuera de su onda. Isak se
## acerca a cada nodo normal hasta quedarse con el cuerpo justo fuera de la onda (como un jugador prudente), pulsa y
## le quita vida; dos pulsos lo desconectan sin que la onda lo toque.
func test_server_nodes_fall_to_the_base_pulse_from_outside_their_wave() -> void:
	_start()
	await _arrive()
	assert_almost_eq(_isak.abilities.pulse_radius_px, 96.0, 0.01, "Pulso 1 (sin mejoras)")
	for id: String in ["nodo_1", "nodo_2", "nodo_3", "nodo_4"]:
		for side: float in [-1.0, 1.0]:
			var node := _obj(id) as ServerNode
			node.reset()
			if node.is_disconnected():
				continue
			var wave: Rect2 = node.get_wave_rect()
			var half: float = _isak.get_hitbox_size().x * 0.5
			var x: float = wave.position.x - half - 6.0 if side < 0.0 else wave.end.x + half + 6.0
			_isak.global_position = Vector2(x, node.get_node_rect().end.y)
			_isak.velocity = Vector2.ZERO
			_isak.input.move_axis = -side
			await wait_physics_frames(1)
			_isak.input.move_axis = 0.0
			_isak.global_position.x = x
			await wait_physics_frames(6)
			assert_false(LevelLookup.isak_body_rect(_isak).intersects(wave), "%s: Isak fuera de la onda" % id)
			var before: int = node.get_health()
			_isak.input.pulse_pressed = true
			await wait_physics_frames(1)
			_isak.input.clear_just_pressed()
			await wait_physics_frames(30)
			assert_lt(node.get_health(), before, "%s (lado %d): el pulso de 96 px llega desde fuera de la onda" % [id, side])


## Bug (segunda prueba del usuario, 2026-11-04): el nodo grande (3 luces) no caia «por mas pulsos que tire». Desde la
## torre baja que hay delante (el sitio natural: fuera de la onda y desde donde se hace la Embestida) el celular quedaba a
## 108 px o mas del nodo y el pulso de 96 px no llegaba; solo servia un hueco de 32 px en el suelo entre la onda y la
## torre. Ahora, rota la tapa, desde cualquier punto encima de la torre, mirando al nodo, cada pulso apaga una luz y
## tres lo desconectan (Pulso 1-3: el radio solo crece con el Pulso 2, asi que el de 96 px es el peor caso).
func test_large_node_falls_to_base_pulses_from_the_low_tower_in_front() -> void:
	_start()
	await _arrive()
	assert_almost_eq(_isak.abilities.pulse_radius_px, 96.0, 0.01, "Pulso 1 (sin mejoras)")
	var node := _obj("nodo_grande") as ServerNode
	var nr: Rect2 = node.get_node_rect()
	var grid: Array = _grid()
	var floor_row: int = int(nr.end.y / TILE) - 1
	var col: int = int(nr.end.x / TILE)
	while col < 23 and String(grid[floor_row])[col] != "#":
		col += 1
	assert_lt(col, 23, "Hay una torre baja delante del nodo grande")
	var tower_x0: float = col * TILE
	var tower_x1: float = tower_x0
	while String(grid[floor_row])[int(tower_x1 / TILE)] == "#":
		tower_x1 += TILE
	var top_row: int = floor_row
	while String(grid[top_row - 1])[col] == "#":
		top_row -= 1
	var feet_y: float = top_row * TILE
	var half: float = _isak.get_hitbox_size().x * 0.5
	var x: float = tower_x0 + half
	while x <= tower_x1 - half + 0.01:
		node.reconnect()
		_isak.global_position = Vector2(x, feet_y)
		_isak.velocity = Vector2.ZERO
		_isak.input.move_axis = -1.0
		await wait_physics_frames(1)
		_isak.input.move_axis = 0.0
		_isak.global_position.x = x
		await wait_physics_frames(6)
		assert_true(node.has_lid(), "La tapa esta puesta al reaparecer")
		_isak.input.pulse_pressed = true
		await wait_physics_frames(1)
		_isak.input.clear_just_pressed()
		await wait_physics_frames(30)
		assert_eq(node.get_health(), 3, "Con la tapa puesta el pulso rebota (x=%d)" % x)
		assert_true(node.break_lid(), "La Embestida rompe la tapa")
		for i: int in 3:
			assert_false(LevelLookup.isak_body_rect(_isak).intersects(node.get_wave_rect()), "Encima de la torre, fuera de la onda")
			_isak.input.pulse_pressed = true
			await wait_physics_frames(1)
			_isak.input.clear_just_pressed()
			await wait_physics_frames(30)
			assert_eq(node.get_health(), 2 - i, "Pulso %d desde la torre (x=%d) apaga una luz" % [i + 1, x])
		assert_true(node.is_disconnected(), "Tres pulsos desconectan el nodo grande (x=%d)" % x)
		x += 16.0



## Bug: al llegar arriba subiendo, el techo que separa cada tramo del de encima no se veia y se chocaba con el. De pie
## en el piso mas alto de cada tramo de torre, la vista deja ver la fila de techo de encima entera.
func test_ceiling_above_each_tower_section_is_visible_from_its_top_floor() -> void:
	_start()
	await _arrive()
	# (columna, fila de pie en el piso mas alto del tramo, fila del techo de encima)
	for spot: Array in [[12, 44, 39], [11, 26, 21], [10, 12, 8]]:
		_teleport(int(spot[0]), int(spot[1]))
		await wait_physics_frames(45)
		var view_top: float = _isak.get_camera().get_screen_center_position().y - 360.0
		assert_lte(view_top, float(spot[2]) * TILE, "Fila %d: se ve el techo de la fila %d" % [spot[1], spot[2]])
