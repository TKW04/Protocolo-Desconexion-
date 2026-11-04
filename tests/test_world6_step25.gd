# Textos, ayudas Q, barras, luz y audio de los jefes del Mundo 6 (paso 25 de
# docs/propuesta-mundo-6.md §11, 2026-11-04; §5.2, §5.10, §7.1-§7.3 y §9.3): las 6
# ayudas nuevas existen (Mundo 6, ficha del album) y las piezas de los dos jefes las
# llevan solo mientras se ven; la barra «copia» del Nodo Maestro (Restaurando…, que
# retrocede, con el icono de la fase y su llave) y la «sync» de Isak Optimizado
# (Sincronización con Eco que baja y Agotamiento que se llena en la fase 3); las
# lineas forzadas arriba con un jefe activo van debajo de su barra; la penumbra del
# cuarto con el cono del celular y la luz de la copia, que se queda a oscuras con el
# celular del cuarto en Modo Avion; el halo plateado de la copia; las musicas y los
# IDs de audio del Mundo 6 con provisional y enganchados.
extends GutTest

const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const BOSS_ARENA: PackedScene = preload("res://scenes/levels/6-boss.tscn")
const FINAL_ARENA: PackedScene = preload("res://scenes/levels/6-final.tscn")
const PATH: String = "user://test_world6_step25.json"
const DT: float = 1.0 / 60.0
const NEW_TYPES: Dictionary = {"master_node_boss": "6-boss", "master_node_replica": "6-boss",
	"master_node_mirror": "6-boss", "master_node_sector": "6-boss", "isak_optimized": "6-final",
	"final_connector": "6-final"}
const W6_SOUNDS: Array[String] = ["amb_w6_cloud", "mus_w6_level", "mus_boss6", "mus_final_boss",
	"sfx_w6_node_pulse", "sfx_w6_node_off", "sfx_w6_session_tick", "sfx_w6_session_closed", "sfx_w6_airplane_on",
	"sfx_w6_airplane_tick", "sfx_w6_airplane_off", "sfx_w6_airplane_ready", "sfx_w6_protocol_slot",
	"sfx_boss6_window_open", "sfx_boss6_window_tick", "sfx_boss6_window_close", "sfx_boss6_swap",
	"sfx_boss6_copy_hit", "sfx_boss6_sector_ready", "sfx_hub_memory_blink_1", "sfx_hub_memory_blink_2",
	"sfx_hub_memory_blink_3", "sfx_hub_memory_blink_4", "sfx_hub_memory_blink_5", "sfx_hub_mirror_rise",
	"sfx_hub_mirror_enter", "sfx_final_recalc", "sfx_final_cable_ready", "sfx_final_cable_cut", "sfx_final_miss",
	"sfx_final_escape", "sfx_mirror_break"]

var _saved_path: String
var _level: Node


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	DebugMode.input_enabled = false
	DebugMode.reset()


func after_each() -> void:
	_level = null
	get_tree().paused = false
	DebugMode.reset()
	DebugMode.input_enabled = true
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _find(root: Node, cls: Variant) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if is_instance_of(n, cls):
			return n
		for c: Node in n.get_children():
			stack.append(c)
	return null


func _master() -> MasterNode:
	_level = BOSS_ARENA.instantiate()
	var boss := _level.get_node(^"Objects/master_node") as MasterNode
	boss.intro_on_arrival = false
	boss.defeat_sequence = false
	boss.auto_process = false
	boss.lap_override = 1
	add_child_autofree(_level)
	await wait_physics_frames(2)
	return boss


func _final() -> IsakOptimized:
	_level = FINAL_ARENA.instantiate()
	var boss := _level.get_node(^"Objects/isak_optimized") as IsakOptimized
	boss.intro_on_arrival = false
	boss.defeat_sequence = false
	boss.auto_process = false
	boss.lap_override = 1
	add_child_autofree(_level)
	await wait_physics_frames(2)
	return boss


func _to_phase(boss: BossBase, phase: int) -> void:
	while boss.get_phase() < phase and not boss.is_defeated():
		boss.take_core_hit(1)


# --- Ayudas Q (§5.10) ---

func test_help_types_exist_with_album_cards() -> void:
	var catalog: HelpCatalog = HelpCatalog.shared()
	for id: String in NEW_TYPES:
		assert_true(catalog.has(StringName(id)), "%s en data/help.json" % id)
		var entry: Dictionary = catalog.entry(StringName(id))
		assert_eq(int(entry.get("world", 0)), 6, "%s: carpeta del Mundo 6" % id)
		assert_eq(String(entry.get("first_level", "")), String(NEW_TYPES[id]))
		assert_false(String(entry.get("text", "")).is_empty())
		assert_string_contains(String(entry.get("_notes", "")), "PROPUESTO")
		for word: String in ["vuelta", "Easy", "Normal", "Hard", "Caché", "Kernel", "Raíz"]:
			assert_false(String(entry.get("text", "")).contains(word), "%s no nombra %s" % [id, word])
		assert_true(ResourceLoader.exists("res://assets/sprites/ui/album/album_card_%s.png" % id),
			"%s: ficha del album" % id)
	# El jefe final no da la solucion (Eco esta del lado de la copia, §7.2).
	for id: String in ["isak_optimized", "final_connector"]:
		var text: String = catalog.text(StringName(id))
		for word: String in ["pulso", "láser", "Debug", "Modo Avión", "corta"]:
			assert_false(text.contains(word), "%s no da la llave (%s)" % [id, word])


func test_master_node_pieces_help_only_while_shown() -> void:
	var boss: MasterNode = await _master()
	var body: Node = boss.get_node(^"BodyHelp")
	var mirror: Node = boss.get_node(^"MirrorHelp")
	var sector: Node = boss.get_node(^"SectorHelp0")
	assert_eq(HelpCatalog.help_id_of(body), &"master_node_boss")
	assert_eq(HelpCatalog.help_id_of(mirror), &"master_node_mirror")
	assert_eq(HelpCatalog.help_id_of(sector), &"master_node_sector")
	assert_true(HelpCatalog.is_help_live(body), "El rack ayuda antes de empezar")
	assert_false(HelpCatalog.is_help_live(mirror), "Sin Espejo fuera de la fase 2")
	boss.start()
	var replicas: Array[ServerNode] = boss.get_replicas()
	assert_eq(replicas.size(), 2)
	assert_eq(HelpCatalog.help_id_of(replicas[0]), &"master_node_replica", "Las replicas: master_node_replica")
	_to_phase(boss, 2)
	boss.advance(DT)
	assert_true(HelpCatalog.is_help_live(mirror), "Fase 2: la copia del Espejo")
	assert_almost_eq((mirror as Node2D).global_position, boss.get_copy_rect().get_center(), Vector2(1.0, 1.0))
	assert_false(HelpCatalog.is_help_live(sector))
	_to_phase(boss, 3)
	boss.advance(DT)
	assert_true(HelpCatalog.is_help_live(sector), "Fase 3: los sectores")
	assert_almost_eq((sector as Node2D).global_position, boss.get_sector_rect(0).get_center(), Vector2(1.0, 1.0))
	assert_false(HelpCatalog.is_help_live(mirror))
	while not boss.is_defeated():
		boss.take_core_hit(1)
	assert_false(HelpCatalog.is_help_live(body), "Tras el golpe final, sin ayuda")
	assert_false(HelpCatalog.is_help_live(sector))


func test_final_boss_copy_and_connectors_help() -> void:
	var boss: IsakOptimized = await _final()
	var body: Node = boss.get_node(^"BodyHelp")
	var conn: Node = boss.get_node(^"ConnectorHelp0")
	assert_eq(HelpCatalog.help_id_of(body), &"isak_optimized")
	assert_eq(HelpCatalog.help_id_of(conn), &"final_connector")
	assert_true(HelpCatalog.is_help_live(body))
	boss.start()
	_to_phase(boss, 2)
	boss.advance(DT)
	assert_false(HelpCatalog.is_help_live(conn), "Sin encontrar con el Debug: sin ayuda")
	var cables := boss.get_phase_module(2) as FinalPhaseCables
	cables._found[0] = true
	boss.advance(DT)
	assert_true(HelpCatalog.is_help_live(conn), "Encontrado: ayuda")
	assert_almost_eq((conn as Node2D).global_position, cables.get_rect(0).get_center(), Vector2(1.0, 1.0))
	cables._cut[0] = true
	assert_false(HelpCatalog.is_help_live(conn), "Cortado: sin ayuda")
	while not boss.is_defeated():
		boss.take_core_hit(1)
	assert_false(HelpCatalog.is_help_live(body), "Tras el golpe final, sin ayuda")


# --- Barras (§5.2 y §7.1) ---

func _hud_bar() -> BossBar:
	var hud := HUD_SCENE.instantiate() as Hud
	add_child_autofree(hud)
	return hud.get_boss_bar()


func _plain_boss(id: StringName) -> BossBase:
	var boss := BossBase.new()
	boss.boss_id = id
	boss.auto_process = false
	boss.lap_override = 1
	add_child_autofree(boss)
	return boss


func test_master_node_copy_bar_restoring_goes_back_with_phase_icons() -> void:
	var bar: BossBar = _hud_bar()
	var boss: BossBase = _plain_boss(&"master_node")
	boss.start()
	assert_eq(bar.get_style(), "copy")
	assert_eq(bar.get_title_text(), "Nodo Maestro · Restaurando…")
	assert_eq(bar.get_phase_icon(), "node", "Fase 1: el nodo")
	assert_almost_eq(bar.get_playback_fraction(), 1.0, 0.001)
	boss.take_core_hit(1)
	assert_lt(bar.get_playback_fraction(), 1.0, "Retrocede con cada golpe")
	_to_phase(boss, 2)
	assert_eq(bar.get_phase_icon(), "mirror", "Fase 2: el espejo")
	_to_phase(boss, 3)
	assert_eq(bar.get_phase_icon(), "sectors", "Fase 3: los sectores")


func test_final_sync_bar_drains_then_exhaustion_fills() -> void:
	var bar: BossBar = _hud_bar()
	var boss: BossBase = _plain_boss(&"isak_optimized")
	boss.start()
	assert_eq(bar.get_style(), "sync")
	assert_eq(bar.get_title_text(), "Sincronización con Eco")
	assert_eq(bar.get_counter_text(), "100 %")
	assert_false(bar.is_exhaust_mode())
	var last: int = 100
	while boss.get_phase() < 3:
		boss.take_core_hit(1)
		if boss.get_phase() < 3:
			assert_lt(bar.get_sync_percent(), last, "Baja con cada acierto")
			last = bar.get_sync_percent()
	assert_true(bar.is_exhaust_mode(), "Fase 3: Agotamiento")
	assert_eq(bar.get_title_text(), "Agotamiento")
	assert_eq(bar.get_counter_text(), "0 %")
	boss.take_core_hit(1)
	assert_eq(bar.get_counter_text(), "33 %", "Se llena por tercios")
	boss.take_core_hit(1)
	assert_eq(bar.get_exhaust_percent(), 67)


func test_forced_top_lines_go_below_the_boss_bar() -> void:
	var boss: MasterNode = await _master()
	boss.start()
	var box := _level.get_node(^"EcoTextBox") as EcoTextBox
	box.show_line("Pista de prueba larga para ver dónde cae el cuadro con el jefe.", -1.0, false, &"", true)
	await wait_process_frames(2)
	var cfg: Dictionary = BossBar.load_config()
	var bar_bottom: float = (float(cfg.get("top_px", 20)) + 30.0) * float(cfg.get("pixel_scale", 2))
	assert_gt(box.get_panel_rect().position.y, bar_bottom - 0.5, "Debajo de la barra del jefe")
	box.show_line("Linea normal", -1.0, false, &"", false)


# --- Cuarto a oscuras, cono del celular y halo (§7.1 y §7.3) ---

func test_room_darkness_cone_and_copy_halo() -> void:
	var boss: IsakOptimized = await _final()
	var light: FinalRoomLight = boss.get_room_light()
	assert_not_null(light, "Penumbra del cuarto")
	assert_true(light.visible)
	boss.advance(DT)
	assert_gt(light.z_index, boss.get_node(^"IsakOptimizedRoom").z_index, "Encima del cuarto dibujado")
	assert_lt(light.z_index, boss.get_node(^"IsakOptimizedFx").z_index, "Debajo de avisos y ataques")
	assert_lt(light.z_index, boss.get_copy_sprite().z_index, "La copia se ve (luz fria)")
	assert_true(light.is_cone_on(), "El cono del celular de Isak")
	assert_false(light.is_dark())
	assert_gt(light.get_lights().size(), 1, "Luz de Isak, de la copia y del celular del cuarto")
	var mat := boss.get_copy_sprite().material as ShaderMaterial
	assert_not_null(mat, "Halo plateado de la copia")
	assert_eq(mat.shader.resource_path, "res://assets/shaders/optimized_copy.gdshader")
	for sw: AirplaneSwitch in boss.get_devices():
		if sw.device == &"phone":
			sw.set_disconnected(true)
	boss.advance(DT)
	assert_true(light.is_dark(), "Celular del cuarto en Modo Avion: a oscuras")
	assert_false(light.is_cone_on())


# --- Musica y audio (§9.3) ---

func test_boss_music_during_the_fight_only() -> void:
	var boss: IsakOptimized = await _final()
	assert_null(boss.get_music())
	boss.start()
	assert_true(boss.get_music() is FinalBossMusic, "mus_final_boss en la pelea")
	while not boss.is_defeated():
		boss.take_core_hit(1)
	assert_null(boss.get_music(), "Se quita en el golpe final")
	var bg: Node = _find(_level, World6Background)
	assert_not_null(bg)
	assert_null(bg.call(&"get_music"), "En la arena no suena la musica del nivel")


func test_master_node_music() -> void:
	var boss: MasterNode = await _master()
	boss.start()
	assert_true(boss.get_music() is MasterNodeMusic, "mus_boss6 en la pelea")
	while not boss.is_defeated():
		boss.take_core_hit(1)
	assert_null(boss.get_music())


func test_world6_sound_ids_with_placeholders_and_bindings() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio.json"))
	var sounds: Dictionary = data.get("sounds", {})
	var used: Dictionary = {}
	for section: String in ["event_bus", "nodes", "ambience"]:
		for item: Variant in data.get(section, []):
			used[String((item as Dictionary).get("sound", ""))] = true
	for id: String in W6_SOUNDS:
		assert_true(sounds.has(id), "%s en data/audio.json" % id)
		assert_true(used.has(id), "%s enganchado" % id)
		assert_true(FileAccess.file_exists("res://assets/audio/%s.wav" % id), "%s: provisional" % id)
	for n: int in range(1, 6):
		assert_true(FileAccess.file_exists("res://assets/audio/mus_w6_layer_w%d.wav" % n), "capa %d: provisional" % n)
	for id: String in ["sfx_boss6_window_tick", "sfx_w6_airplane_tick", "sfx_final_recalc"]:
		assert_true(bool((sounds[id] as Dictionary).get("cue", false)), "%s: senal de ritmo" % id)
