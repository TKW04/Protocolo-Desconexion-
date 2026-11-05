# Carpetas en Kernel y llegada (paso 2 de docs/propuesta-kernel.md §1.2-§1.3,
# 2026-11-04): desactivada (mundo bloqueado: icono atenuado, «Sin señal» +
# «Completa el mundo anterior»), extraña (glitch del sombreador folder_glitch;
# titulo del panel con dos letras «▒») y estable (jefe de Kernel vencido y su
# fragmento encontrado: glitch residual; Decision del usuario 2026-11-04). Con
# «Reducir efectos» el glitch es suave. Al recuperar la Papelera en Kernel, una vez:
# rafaga en M1 y las lineas de Eco. En Caché, ni material ni tinte.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_hub_kernel_folders.json"

var _hub: HubRoom
var _saved_path: String
var _saved_reduce: bool


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_reduce = GameState.reduce_low_sync_effects
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	EcoProgress.meet_notas()


func after_each() -> void:
	if _hub != null and is_instance_valid(_hub):
		_hub.free()
	_hub = null
	get_tree().paused = false
	GameState.reduce_low_sync_effects = _saved_reduce
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _spawn() -> HubRoom:
	_hub = HUB_SCENE.instantiate() as HubRoom
	add_child(_hub)
	var vortex: WarpVortex = _hub.get_arrival_vortex()
	if vortex != null:
		vortex.advance(5.0)
	return _hub


## Caché completo y rollback de fin de vuelta a Kernel (Papelera llena).
func _to_kernel() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	GameState.obtain_ability(GameState.ABILITY_LASER)
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)


func test_cache_folders_have_no_kernel_look() -> void:
	_spawn()
	for id: StringName in _hub.get_folder_ids():
		var folder: FolderStation = _hub.get_folder(id)
		assert_eq(HubWorlds.kernel_look(folder.world_entry), HubWorlds.LOOK_NONE)
		assert_eq(folder.get_glitch_strength(), 0.0, "%s sin glitch en Caché" % id)
	assert_eq(_hub.get_folder(&"m2").get_locked_hint_text(), "Sin descargar", "Texto de siempre")
	assert_null(_hub.get_kernel_intro(), "Sin llegada de Kernel en Caché")


func test_kernel_states_disabled_and_strange() -> void:
	_to_kernel()
	GameState.recover_trash()
	_spawn()
	var m1: FolderStation = _hub.get_folder(&"m1")
	assert_eq(HubWorlds.kernel_look(m1.world_entry), HubWorlds.LOOK_STRANGE, "M1 extraña")
	# Guarda su fragmento (tanda K2): late mas fuerte.
	assert_almost_eq(m1.get_glitch_strength(), 1.6, 0.001)
	assert_false(m1.is_glitch_reduced())
	for id: StringName in [&"m2", &"m3"]:
		var folder: FolderStation = _hub.get_folder(id)
		assert_eq(folder.get_kernel_look(), HubWorlds.LOOK_DISABLED, "%s desactivada" % id)
		assert_eq(folder.get_glitch_strength(), 0.0)
		assert_eq(folder.get_locked_hint_text(), "Sin señal")
		assert_eq(folder.get_locked_condition_text(), "Completa el mundo anterior")
		assert_false(folder.is_miniature_visible(), "Sin miniatura")
	assert_eq(HubWorlds.panel_title(m1.world_entry), "Mundo 1 - Notif▒cacio▒es", "Titulo con dos letras rotas")
	assert_eq(HubWorlds.panel_title(_hub.get_folder(&"m2").world_entry), "Mundo 2 - El Feed",
			"Las desactivadas no abren panel: titulo de siempre")
	var panel := FolderPanel.new()
	panel.world_entry = m1.world_entry
	add_child_autofree(panel)
	var first: Dictionary = HubWorlds.levels_for_lap(m1.world_entry)[0]
	assert_eq(panel.level_text(first), "1-1 Bandeja de entrada - Nuevo",
			"El jugador ve el numero de siempre (sin la k)")


func test_stable_after_the_kernel_boss() -> void:
	_to_kernel()
	GameState.recover_trash()
	for suffix: String in ["1k", "2k", "3k", "bossk"]:
		GameState.mark_level_completed(StringName("1-" + suffix))
	# Tanda K2: el fragmento del mundo tambien hace falta (sin el, sigue extraña:
	# tests/test_fragment_reunion.gd).
	GameState.obtain_memory(HubWorlds.fragment_id(1))
	_spawn()
	var m1: FolderStation = _hub.get_folder(&"m1")
	assert_false(HubWorlds.is_fragment_pending(m1.world_entry))
	assert_eq(m1.get_kernel_look(), HubWorlds.LOOK_STABLE, "Estable con el jefe de Kernel vencido")
	assert_almost_eq(m1.get_glitch_strength(), 0.25, 0.001, "Glitch residual")
	var m2: FolderStation = _hub.get_folder(&"m2")
	assert_eq(HubWorlds.kernel_look(m2.world_entry), HubWorlds.LOOK_STRANGE, "M2 se abre extraña")
	assert_true(HubWorlds.is_fragment_pending(m2.world_entry), "Y guarda su fragmento (tanda K2)")
	assert_almost_eq(m2.get_glitch_strength(), 1.6, 0.001, "Late mas fuerte mientras lo guarda")
	assert_eq(HubWorlds.panel_title(m1.world_entry), "Mundo 1 - Notificaciones", "Estable: titulo sano")


func test_reduced_effects_soften_the_glitch() -> void:
	_to_kernel()
	GameState.recover_trash()
	_spawn()
	var m1: FolderStation = _hub.get_folder(&"m1")
	GameState.reduce_low_sync_effects = true
	assert_true(m1.is_glitch_reduced(), "Parpadeo suave con «Reducir efectos»")
	GameState.reduce_low_sync_effects = false
	assert_false(m1.is_glitch_reduced())


func test_kernel_arrival_plays_once_on_recovering_the_trash() -> void:
	_to_kernel()
	_spawn()
	var intro: KernelIntro = _hub.get_kernel_intro()
	assert_not_null(intro, "Llegada de Kernel preparada")
	assert_false(intro.is_running(), "Espera a la Papelera")
	assert_true(GameState.recover_trash())
	assert_true(intro.is_running(), "Empieza al recuperar la Papelera")
	assert_true(_hub.get_folder(&"m1").is_glitch_bursting(), "Rafaga en M1")
	assert_true(GameState.seen_notices.has(KernelIntro.NOTICE_ID))
	await wait_for_signal(intro.finished, 15.0)
	assert_true(intro.is_done())
	assert_false(KernelIntro.is_pending(), "No se repite")
