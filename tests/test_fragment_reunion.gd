# Fragmento 1 en el 1-1k y reunion del mensaje sellado (paso 14 de
# docs/propuesta-kernel.md §4.1 y §4.3, 2026-11-04): el «Sector dañado» del 1-1k
# guarda msg_6_boss_f1 (sin Q: Eco no lo ve) y recogerlo lo obtiene sin guardar;
# la carpeta M1 se calma con el jefe de Kernel vencido Y su fragmento; con los seis
# fragmentos (simulados) la primera llegada al hub hace la reunion una sola vez
# (trozos que vuelan de Notas al centro de la pagina 1, sobre entero, lineas de
# Eco) y en Notas el mensaje pasa a «Mensaje recompuesto» (texto pendiente del
# usuario). Usa su propia ruta de guardado.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const LEVEL_SCENE: PackedScene = preload("res://scenes/levels/1-1k.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_fragment_reunion.json"
const SEALED: StringName = &"msg_6_boss"
const F1: StringName = &"msg_6_boss_f1"

var _hub: HubRoom
var _level: GeneratedLevel
var _saved_path: String


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	EcoProgress.meet_notas()


func after_each() -> void:
	if _hub != null and is_instance_valid(_hub):
		_hub.free()
	_hub = null
	if _level != null and is_instance_valid(_level):
		_level.free()
	_level = null
	get_tree().paused = false
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


## Caché completo y rollback de fin de vuelta a Kernel, con la Papelera recuperada
## y la llegada de Kernel ya vista.
func _to_kernel() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	GameState.obtain_ability(GameState.ABILITY_LASER)
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	for id: StringName in catalog.ids():
		if not catalog.is_fragment(id):
			GameState.obtain_memory(id)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	GameState.recover_trash()
	GameState.seen_notices[KernelIntro.NOTICE_ID] = true


func _spawn_hub() -> HubRoom:
	_hub = HUB_SCENE.instantiate() as HubRoom
	add_child(_hub)
	var vortex: WarpVortex = _hub.get_arrival_vortex()
	if vortex != null:
		vortex.advance(5.0)
	return _hub


# --- Fragmento 1 en el 1-1k ---

func test_sector_danado_of_1_1k_holds_fragment_1() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/1-1k.json"))
	var secret: Dictionary = {}
	for s: Dictionary in data["secrets"]:
		if s["id"] == "sector_danado":
			secret = s
	assert_eq(Array(secret["reward"]), ["attention_points", "memory"])
	assert_eq(secret["memory_id"], String(F1))
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_eq(catalog.level(F1), "1-1k")
	assert_eq(catalog.secret(F1), "sector_danado")
	assert_eq(catalog.fragment_for_level(&"1-1k"), F1)


func test_fragment_1_is_collectible_in_1_1k() -> void:
	_to_kernel()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(2)
	var pickup := _level.get_node_or_null(^"Objects/fragmento_1") as MemoryPickup
	assert_not_null(pickup, "El fragmento esta en el «Sector dañado»")
	assert_true(pickup.is_fragment())
	assert_false(pickup.is_in_group(HelpCatalog.TARGET_GROUP), "Sin Q: Eco no lo ve")
	assert_not_null(pickup.get_edge_glitch())
	# La zona de recogida baja hasta el suelo de la celda: la toca Isak comprimido en la sala de 1 tile.
	assert_eq(pickup.get_pickup_rect().end.y, 64.0)
	assert_true(pickup.collect())
	assert_true(GameState.has_memory(F1))
	assert_true(GameState.has_unsaved_changes())
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)
	_level.free()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(1)
	assert_null(_level.get_node_or_null(^"Objects/fragmento_1"), "Obtenido: no reaparece")


func test_m1_folder_calms_with_its_kernel_boss_and_its_fragment() -> void:
	_to_kernel()
	for suffix: String in ["1k", "2k", "3k", "bossk"]:
		GameState.mark_level_completed(StringName("1-" + suffix))
	_spawn_hub()
	var m1: FolderStation = _hub.get_folder(&"m1")
	assert_true(HubWorlds.is_fragment_pending(m1.world_entry), "Jefe vencido, fragmento sin encontrar")
	assert_eq(HubWorlds.kernel_look(m1.world_entry), HubWorlds.LOOK_STRANGE, "Sigue extraña")
	assert_almost_eq(m1.get_glitch_strength(), 1.6, 0.001, "Late mas fuerte mientras lo guarda")
	var panel := FolderPanel.new()
	panel.world_entry = m1.world_entry
	add_child_autofree(panel)
	var row: Dictionary = HubWorlds.levels_for_lap(m1.world_entry)[0]
	assert_true(panel.level_text(row).ends_with(" - Fragmento ?"), panel.level_text(row))
	_hub.free()
	GameState.obtain_memory(F1)
	_spawn_hub()
	m1 = _hub.get_folder(&"m1")
	assert_eq(HubWorlds.kernel_look(m1.world_entry), HubWorlds.LOOK_STABLE, "Jefe + fragmento: estable")
	assert_almost_eq(m1.get_glitch_strength(), 0.25, 0.001, "Glitch residual")
	assert_true(panel.level_text(row).ends_with(" - Fragmento 1/1"), panel.level_text(row))


# --- Reunion ---

func test_reunion_with_six_fragments_plays_once() -> void:
	_to_kernel()
	var frags: Array[StringName] = MemoryCatalog.shared().fragments_of(SEALED)
	assert_eq(frags.size(), 6, "6 fragmentos (Decision del usuario 2026-11-04)")
	for id: StringName in frags:
		GameState.obtain_memory(id)
	assert_true(FragmentReunion.is_pending())
	_spawn_hub()
	var reunion: FragmentReunion = _hub.get_fragment_reunion()
	assert_not_null(reunion, "Reunion preparada al entrar")
	await wait_process_frames(2)
	assert_true(reunion.is_running(), "Empieza al terminar la llegada")
	assert_true(_hub.blocks_pause_menu(), "Sin menu de pausa durante la reunion")
	assert_true(get_tree().paused, "Pausa el juego")
	assert_eq(reunion.get_pieces().size(), 6, "Un trozo por fragmento")
	assert_true(GameState.seen_notices.has(FragmentReunion.notice_id()), "Vista al empezar")
	reunion.skip_flight()
	assert_not_null(reunion.get_whole(), "Los trozos se juntan en el sobre entero")
	assert_eq(reunion.get_whole().global_position.x, float(_hub.get_camera_rect(1).get_center().x),
		"En el centro de la pagina 1")
	assert_eq(Array(reunion.get_eco_lines()).back(), "Sin cobertura.", "Eco intenta absorberlo y no puede")
	await wait_for_signal(reunion.finished, 15.0)
	assert_true(reunion.is_done())
	assert_false(get_tree().paused, "Quita su pausa")
	assert_false(FragmentReunion.is_pending(), "No se repite")
	_hub.free()
	_spawn_hub()
	assert_null(_hub.get_fragment_reunion(), "Segunda llegada: sin reunion")
	# En Notas, el mensaje recompuesto.
	var album := NotasAlbum.new()
	add_child_autofree(album)
	for help: StringName in NotasAlbum.album_ids(6):
		GameState.learn_help(help)
	album.open()
	assert_true(album.open_folder(6))
	album.set_tab(NotasAlbum.CATEGORY_MEMORY)
	assert_true(album.get_memory_rows().has("Mensaje recompuesto"), str(album.get_memory_rows()))


func test_no_reunion_with_a_fragment_missing_or_in_cache() -> void:
	GameState.obtain_memory(SEALED)
	assert_false(FragmentReunion.is_pending(), "Caché: sellado, sin reunion")
	GameState.reset_progress()
	EcoProgress.meet_notas()
	_to_kernel()
	var frags: Array[StringName] = MemoryCatalog.shared().fragments_of(SEALED)
	for id: StringName in frags.slice(0, frags.size() - 1):
		GameState.obtain_memory(id)
	assert_false(FragmentReunion.is_pending(), "Falta uno")
	_spawn_hub()
	assert_null(_hub.get_fragment_reunion())
