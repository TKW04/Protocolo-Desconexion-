# Fragmento 4 en el 4-1k (paso 24 de docs/propuesta-kernel.md §4.1, tanda K5, 2026-11-05): el «Sector dañado» del
# 4-1k, a oscuras en la izquierda de la banda 68 del Piso 1 (pasos en tinta con la Linterna y una ranura de precios
# que solo cruza el Filo), guarda msg_6_boss_f4 (sin Q: Eco no lo ve); recogerlo lo obtiene sin guardar y la carpeta
# M4 de Kernel se calma con 4-bossk vencido Y su fragmento; 4-bossk abre M5 en Kernel. Usa su propia ruta de guardado.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const LEVEL_SCENE: PackedScene = preload("res://scenes/levels/4-1k.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_kernel_world4_fragment.json"
const SEALED: StringName = &"msg_6_boss"
const F4: StringName = &"msg_6_boss_f4"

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


## Caché completo y rollback de fin de vuelta a Kernel, con la Papelera recuperada y la llegada de Kernel ya vista.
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


func test_sector_danado_of_4_1k_holds_fragment_4() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/4-1k.json"))
	var secret: Dictionary = {}
	for s: Dictionary in data["secrets"]:
		if s["id"] == "sector_danado":
			secret = s
	assert_eq(Array(secret["reward"]), ["attention_points", "memory"])
	assert_eq(secret["memory_id"], String(F4))
	assert_eq(Array(secret.get("gates", [])), ["ranura_sector"], "Tras la ranura de precios: solo con el Filo")
	var kinds: Dictionary = {}
	for o: Dictionary in data["objects"]:
		kinds[(o.get("params", {}) as Dictionary).get("id", "")] = String(o["type"])
	assert_eq(kinds.get("ranura_sector", ""), "price_rail", "Se cruza con el Filo")
	assert_eq(kinds.get("tinta_sector", ""), "ink_only", "Pasos en tinta: solo con la Linterna")
	assert_eq(kinds.get("sector_oscuro", ""), "dark_zone", "A oscuras")
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_eq(catalog.level(F4), "4-1k")
	assert_eq(catalog.secret(F4), "sector_danado")
	assert_eq(catalog.fragment_for_level(&"4-1k"), F4)


func test_fragment_4_is_collectible_in_4_1k() -> void:
	_to_kernel()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(2)
	var pickup := _level.get_node_or_null(^"Objects/fragmento_4") as MemoryPickup
	assert_not_null(pickup, "El fragmento esta en el «Sector dañado»")
	assert_true(pickup.is_fragment())
	assert_false(pickup.is_in_group(HelpCatalog.TARGET_GROUP), "Sin Q: Eco no lo ve")
	assert_not_null(pickup.get_edge_glitch())
	assert_true(pickup.collect())
	assert_true(GameState.has_memory(F4))
	assert_true(GameState.has_unsaved_changes())
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)
	_level.free()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(1)
	assert_null(_level.get_node_or_null(^"Objects/fragmento_4"), "Obtenido: no reaparece")


func test_m4_folder_calms_with_its_kernel_boss_and_its_fragment() -> void:
	_to_kernel()
	for level: String in ["1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk", "3-1k", "3-2k", "3-3k",
			"3-bossk", "4-1k", "4-2k", "4-3k", "4-bossk"]:
		GameState.mark_level_completed(StringName(level))
	for id: StringName in [&"msg_6_boss_f1", &"msg_6_boss_f2", &"msg_6_boss_f3"]:
		GameState.obtain_memory(id)
	_spawn_hub()
	var m4: FolderStation = _hub.get_folder(&"m4")
	assert_not_null(m4)
	assert_true(HubWorlds.is_fragment_pending(m4.world_entry), "Jefe vencido, fragmento sin encontrar")
	assert_eq(HubWorlds.kernel_look(m4.world_entry), HubWorlds.LOOK_STRANGE, "Sigue extraña")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m5")), "4-bossk abre M5 en Kernel")
	var panel := FolderPanel.new()
	panel.world_entry = m4.world_entry
	add_child_autofree(panel)
	var row: Dictionary = HubWorlds.levels_for_lap(m4.world_entry)[0]
	assert_eq(String(row.get("id", "")), "4-1k")
	assert_true(panel.level_text(row).ends_with(" - Fragmento ?"), panel.level_text(row))
	_hub.free()
	GameState.obtain_memory(F4)
	_spawn_hub()
	m4 = _hub.get_folder(&"m4")
	assert_eq(HubWorlds.kernel_look(m4.world_entry), HubWorlds.LOOK_STABLE, "Jefe + fragmento: estable")
	assert_true(panel.level_text(row).ends_with(" - Fragmento 1/1"), panel.level_text(row))
