# Fragmento 2 en el 2-2k (paso 16 de docs/propuesta-kernel.md §4.1, tanda K3, 2026-11-05): el «Sector dañado» bajo
# el nivel del 2-2k guarda msg_6_boss_f2 (sin Q: Eco no lo ve) tras una tarjeta fragil oculta que solo rompe el
# golpe al suelo; recogerlo lo obtiene sin guardar y la carpeta M2 de Kernel se calma con 2-bossk vencido Y su
# fragmento. Usa su propia ruta de guardado.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const LEVEL_SCENE: PackedScene = preload("res://scenes/levels/2-2k.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_kernel_world2_fragment.json"
const SEALED: StringName = &"msg_6_boss"
const F2: StringName = &"msg_6_boss_f2"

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


func test_sector_danado_of_2_2k_holds_fragment_2() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/2-2k.json"))
	var secret: Dictionary = {}
	for s: Dictionary in data["secrets"]:
		if s["id"] == "sector_danado":
			secret = s
	assert_eq(Array(secret["reward"]), ["attention_points", "memory"])
	assert_eq(secret["memory_id"], String(F2))
	assert_true(bool(secret.get("needs_debug", false)), "Pide el Debug (la grieta esta oculta)")
	assert_eq(Array(secret.get("gates", [])), ["grieta_sector"])
	var crack: Dictionary = {}
	for o: Dictionary in data["objects"]:
		if (o.get("params", {}) as Dictionary).get("id", "") == "grieta_sector":
			crack = o["params"]
	assert_true(bool(crack.get("hidden", false)), "La grieta solo se ve con el Debug")
	assert_eq(String(crack.get("trigger", "")), "pound_only", "Solo la rompe el golpe al suelo")
	assert_false(data["objects"].any(func(o: Dictionary) -> bool: return o["type"] == "pause_player"),
		"Reproductor inerte con el golpe obtenido: fuera")
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	assert_eq(catalog.level(F2), "2-2k")
	assert_eq(catalog.secret(F2), "sector_danado")
	assert_eq(catalog.fragment_for_level(&"2-2k"), F2)


func test_fragment_2_is_collectible_in_2_2k() -> void:
	_to_kernel()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(2)
	var pickup := _level.get_node_or_null(^"Objects/fragmento_2") as MemoryPickup
	assert_not_null(pickup, "El fragmento esta en el «Sector dañado»")
	assert_true(pickup.is_fragment())
	assert_false(pickup.is_in_group(HelpCatalog.TARGET_GROUP), "Sin Q: Eco no lo ve")
	assert_not_null(pickup.get_edge_glitch())
	assert_true(pickup.collect())
	assert_true(GameState.has_memory(F2))
	assert_true(GameState.has_unsaved_changes())
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)
	_level.free()
	_level = LEVEL_SCENE.instantiate() as GeneratedLevel
	add_child(_level)
	await wait_physics_frames(1)
	assert_null(_level.get_node_or_null(^"Objects/fragmento_2"), "Obtenido: no reaparece")


func test_m2_folder_calms_with_its_kernel_boss_and_its_fragment() -> void:
	_to_kernel()
	for level: String in ["1-1k", "1-2k", "1-3k", "1-bossk", "2-1k", "2-2k", "2-3k", "2-bossk"]:
		GameState.mark_level_completed(StringName(level))
	GameState.obtain_memory(&"msg_6_boss_f1")
	_spawn_hub()
	var m2: FolderStation = _hub.get_folder(&"m2")
	assert_not_null(m2)
	assert_true(HubWorlds.is_fragment_pending(m2.world_entry), "Jefe vencido, fragmento sin encontrar")
	assert_eq(HubWorlds.kernel_look(m2.world_entry), HubWorlds.LOOK_STRANGE, "Sigue extraña")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m3")), "2-bossk abre M3 en Kernel")
	var panel := FolderPanel.new()
	panel.world_entry = m2.world_entry
	add_child_autofree(panel)
	var row: Dictionary = HubWorlds.levels_for_lap(m2.world_entry)[1]
	assert_eq(String(row.get("id", "")), "2-2k")
	assert_true(panel.level_text(row).ends_with(" - Fragmento ?"), panel.level_text(row))
	_hub.free()
	GameState.obtain_memory(F2)
	_spawn_hub()
	m2 = _hub.get_folder(&"m2")
	assert_eq(HubWorlds.kernel_look(m2.world_entry), HubWorlds.LOOK_STABLE, "Jefe + fragmento: estable")
	assert_true(panel.level_text(row).ends_with(" - Fragmento 1/1"), panel.level_text(row))
