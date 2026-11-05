# Fragmentos del mensaje sellado en el juego (paso 13 de docs/propuesta-kernel.md
# §4.2-§4.3, 2026-11-04): el memory_pickup de un fragmento usa su aspecto (trozo
# de sobre que glitchea), Eco no lo ve (sin Q), las franjas del borde de la
# pantalla crecen al acercarse (suaves con «Reducir efectos»), el aviso dice
# «Fragmento recuperado: ???.» con la cuenta y la primera vez habla Isak; en Notas
# (carpeta del mensaje) «Mensaje perdido · Fragmentos: n/N», cada fragmento con su
# ficha TAPADA y, completo, «Mensaje recompuesto»; la carpeta del mundo late mas
# fuerte mientras guarda su fragmento y su panel dice « - Fragmento ?» / « 1/1».
# Usa su propia ruta de guardado.
extends GutTest

const ISAK_SCENE: PackedScene = preload("res://scenes/player/isak.tscn")
const PICKUP_SCENE: PackedScene = preload("res://scenes/levels/memory_pickup.tscn")
const BOX_SCENE: PackedScene = preload("res://scenes/ui/eco_text_box.tscn")
const EcoProgress = preload("res://tests/support/eco_progress.gd")
const PATH: String = "user://test_memory_fragment_ui.json"
const SEALED: StringName = &"msg_6_boss"
const T: float = 64.0

var _saved_path: String
var _saved_reduce: bool
var _album: NotasAlbum


func before_all() -> void:
	EcoTextBox.pause_important = false


func after_all() -> void:
	EcoTextBox.pause_important = true


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_reduce = GameState.reduce_low_sync_effects
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()
	GameState.reduce_low_sync_effects = false


func after_each() -> void:
	if is_instance_valid(_album):
		_album.free()
	_album = null
	get_tree().paused = false
	GameState.reduce_low_sync_effects = _saved_reduce
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _fragments() -> Array[StringName]:
	return MemoryCatalog.shared().fragments_of(SEALED)


## Caché completo y rollback de fin de vuelta: Kernel con msg_6_boss perdido.
func _to_kernel() -> void:
	EcoProgress.meet_notas()
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	for id: StringName in catalog.ids():
		if not catalog.is_fragment(id):
			GameState.obtain_memory(id)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	# En Caché se aprendieron las ayudas de La Nube: su carpeta del album esta visitada.
	for help: StringName in NotasAlbum.album_ids(6):
		GameState.learn_help(help)
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	GameState.recover_trash()


## Isak y un fragmento sueltos en una sala vacia (el fragmento en el origen e Isak
## lejos, para que no lo recoja al aparecer).
func _spawn(memory_id: StringName) -> Array:
	var host := Node2D.new()
	add_child_autofree(host)
	var isak := ISAK_SCENE.instantiate() as Isak
	isak.name = "Isak"
	isak.position = Vector2(40.0 * T, 0.0)
	host.add_child(isak)
	var pickup := PICKUP_SCENE.instantiate() as MemoryPickup
	pickup.memory_id = memory_id
	host.add_child(pickup)
	return [host, isak, pickup]


func _open_folder(world: int) -> void:
	_album = NotasAlbum.new()
	add_child(_album)
	_album.open()
	assert_true(_album.open_folder(world), "Mundo %d visitado" % world)
	assert_true(_album.set_tab(NotasAlbum.CATEGORY_MEMORY))


# --- El objeto en el nivel ---

func test_fragment_pickup_looks_and_is_invisible_to_eco() -> void:
	_to_kernel()
	var id: StringName = _fragments()[0]
	var spawned: Array = _spawn(id)
	var pickup: MemoryPickup = spawned[2]
	await wait_physics_frames(1)
	assert_true(pickup.is_fragment())
	assert_eq(pickup.get_idle_anim(), &"memory_fragment_idle", "Trozo de sobre que glitchea")
	assert_false(pickup.is_in_group(HelpCatalog.TARGET_GROUP), "Eco no ve los fragmentos: sin Q")
	assert_not_null(pickup.get_edge_glitch(), "Senal en el borde de la pantalla")
	var frames := load(String(MemoryPickup.fragment_config().get("frames", ""))) as SpriteFrames
	assert_true(frames.has_animation(&"memory_fragment_idle") and frames.has_animation(&"memory_fragment_collect"))


func test_a_normal_message_keeps_the_envelope() -> void:
	var spawned: Array = _spawn(&"msg_1_2")
	var pickup: MemoryPickup = spawned[2]
	await wait_physics_frames(1)
	assert_false(pickup.is_fragment())
	assert_eq(pickup.get_idle_anim(), MemoryPickup.IDLE_ANIM)
	assert_null(pickup.get_edge_glitch(), "Sin franjas")


func test_edge_glitch_grows_closer_and_is_soft_with_reduced_effects() -> void:
	_to_kernel()
	var spawned: Array = _spawn(_fragments()[0])
	var isak: Isak = spawned[1]
	var pickup: MemoryPickup = spawned[2]
	await wait_physics_frames(1)
	var edge: FragmentEdgeGlitch = pickup.get_edge_glitch()
	var radius: float = float((MemoryPickup.fragment_config().get("edge", {}) as Dictionary).get("radius_tiles", 10))
	isak.global_position = pickup.global_position + Vector2((radius + 2.0) * T, 0.0)
	await wait_process_frames(2)
	assert_eq(edge.get_intensity(), 0.0, "Fuera del radio, nada")
	assert_eq(edge.get_alpha(), 0.0)
	isak.global_position = pickup.global_position + Vector2(radius * 0.75 * T, 0.0)
	await wait_process_frames(2)
	var far: float = edge.get_intensity()
	isak.global_position = pickup.global_position + Vector2(radius * 0.2 * T, 0.0)
	await wait_process_frames(2)
	var near: float = edge.get_intensity()
	assert_gt(far, 0.0, "Dentro del radio se ve")
	assert_gt(near, far, "Mas fuerte al acercarse")
	GameState.reduce_low_sync_effects = true
	await wait_process_frames(1)
	assert_true(edge.is_reduced())
	assert_almost_eq(edge.get_alpha(),
		float((MemoryPickup.fragment_config().get("edge", {}) as Dictionary).get("reduced_alpha", 0.18)), 0.001,
		"Con «Reducir efectos», tenue y fijo")


func test_collecting_shows_the_count_and_isak_speaks_the_first_time() -> void:
	_to_kernel()
	var frags: Array[StringName] = _fragments()
	var spawned: Array = _spawn(frags[0])
	var host: Node2D = spawned[0]
	var pickup: MemoryPickup = spawned[2]
	var box := BOX_SCENE.instantiate() as EcoTextBox
	box.name = "EcoTextBox"
	host.add_child(box)
	watch_signals(box)
	await wait_physics_frames(1)
	assert_true(pickup.collect())
	assert_true(GameState.has_memory(frags[0]))
	assert_true(GameState.has_unsaved_changes(), "Sin guardar, como todo recuerdo")
	assert_eq(Array(pickup.get_notice().get_lines()),
		["Fragmento recuperado: ???.", "Fragmentos: 1/%d. Guarda en Notas para conservarlo." % frags.size()])
	assert_null(pickup.get_edge_glitch(), "Recogido, sin franjas")
	assert_true(GameState.seen_notices.has(&"fragment_first"), "La linea de Isak, una vez")
	assert_signal_emitted(box, "line_started")
	var params: Array = get_signal_parameters(box, "line_started")
	assert_eq(String(params[0]), "Esto… es lo que se llevó Eco.")
	assert_eq(params[1], &"isak")
	# El segundo: sin la linea.
	var second: Array = _spawn(frags[1])
	var other_box := BOX_SCENE.instantiate() as EcoTextBox
	other_box.name = "EcoTextBox"
	(second[0] as Node2D).add_child(other_box)
	watch_signals(other_box)
	await wait_physics_frames(1)
	assert_true((second[2] as MemoryPickup).collect())
	assert_signal_not_emitted(other_box, "line_started")
	assert_eq((second[2] as MemoryPickup).get_notice().get_lines()[1],
		"Fragmentos: 2/%d. Guarda en Notas para conservarlo." % frags.size())


# --- Notas ---

func test_notas_shows_the_lost_message_and_covered_fragments() -> void:
	_to_kernel()
	var frags: Array[StringName] = _fragments()
	_open_folder(6)
	var rows: PackedStringArray = _album.get_memory_rows()
	assert_true(rows.has("Mensaje perdido · Fragmentos: 0/%d" % frags.size()), str(rows))
	assert_false(rows.has("Fragmentos"), "Sin fragmentos, sin su seccion")
	assert_false(rows.has("Mensaje sin abrir"), "Ya no esta sellado")
	_album.close()
	GameState.obtain_memory(frags[0])
	_album.open()
	_album.open_folder(6)
	_album.set_tab(NotasAlbum.CATEGORY_MEMORY)
	rows = _album.get_memory_rows()
	assert_true(rows.has("Mensaje perdido · Fragmentos: 1/%d" % frags.size()), str(rows))
	assert_eq(rows[rows.size() - 2], "Fragmentos")
	assert_eq(rows[rows.size() - 1], "%s - Nuevo" % MemoryCatalog.shared().title(frags[0]))
	# El perdido no se abre.
	var entries: Array[Dictionary] = _album.get_entries().duplicate()
	var lost_index: int = -1
	var fragment_index: int = -1
	for i: int in entries.size():
		if entries[i]["id"] == SEALED:
			lost_index = i
		if entries[i]["id"] == frags[0]:
			fragment_index = i
	_album.select_cell(lost_index)
	_album.confirm()
	assert_eq(_album.get_mode(), NotasAlbum.Mode.GRID, "Perdido: no se lee")
	assert_eq(_album.get_message(), "Reúne sus fragmentos para leerlo")
	# La ficha del fragmento va tapada.
	_album.select_cell(fragment_index)
	_album.confirm()
	assert_eq(_album.get_mode(), NotasAlbum.Mode.CARD)
	var text: String = _album.get_card_text()
	assert_true(text.contains("Fragmentos: 1/%d" % frags.size()), text)
	assert_true(text.contains("▒▒▒"), "Texto tapado")
	assert_true(GameState.is_memory_read(frags[0]), "Abrir la ficha la marca leida")


func test_notas_shows_the_rebuilt_message_with_all_fragments() -> void:
	_to_kernel()
	for id: StringName in _fragments():
		GameState.obtain_memory(id)
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_COMPLETE)
	_open_folder(6)
	var rows: PackedStringArray = _album.get_memory_rows()
	assert_true(rows.has("Mensaje recompuesto"), str(rows))
	var entries: Array[Dictionary] = _album.get_entries().duplicate()
	for i: int in entries.size():
		if entries[i]["id"] == SEALED:
			_album.select_cell(i)
			break
	_album.confirm()
	assert_eq(_album.get_mode(), NotasAlbum.Mode.CARD, "Completo: se lee entero")
	assert_eq(_album.get_card_title(), "Mensaje recompuesto")
	assert_true(_album.get_card_text().contains(MemoryCatalog.shared().complete_text(SEALED)),
		"Con su texto (contenido pendiente del usuario)")


func test_cache_still_shows_the_sealed_message() -> void:
	EcoProgress.meet_notas()
	for help: StringName in NotasAlbum.album_ids(6):
		GameState.learn_help(help)
	GameState.obtain_memory(SEALED)
	_open_folder(6)
	var rows: PackedStringArray = _album.get_memory_rows()
	assert_true(rows.has("Mensaje sin abrir - Nuevo"), str(rows))
	assert_false(rows.has("Fragmentos"), "En Caché no hay fragmentos")


# --- Carpetas ---

func _world(world: int) -> Dictionary:
	for entry: Dictionary in HubWorlds.worlds():
		if int(entry.get("world", 0)) == world:
			return entry
	return {}


func test_folder_pulses_until_its_fragment_and_the_panel_says_so() -> void:
	_to_kernel()
	# El primer fragmento cuyo subnivel ya se juega (los de los Mundos 2-5 llegan con su tanda).
	var fragment: StringName = &""
	var row: Dictionary = {}
	var entry: Dictionary = {}
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	for id: StringName in _fragments():
		var world_entry: Dictionary = _world(catalog.world(id))
		for level: Dictionary in HubWorlds.levels_for_lap(world_entry):
			if String(level.get("id", "")) == catalog.level(id) and bool(level.get("playable", false)) \
					and not HubWorlds.is_boss(level):
				fragment = id
				row = level
				entry = world_entry
	if fragment.is_empty():
		pass_test("Aun no hay ningun subnivel de Kernel con fragmento jugable")
		return
	var world: int = catalog.world(fragment)
	for level: Dictionary in HubWorlds.levels_for_lap(entry):
		GameState.mark_level_completed(StringName(String(level.get("id", ""))))
	if world > 1:
		GameState.mark_level_completed(StringName("%d-bossk" % (world - 1)))
	assert_true(HubWorlds.is_fragment_pending(entry))
	assert_eq(HubWorlds.kernel_look(entry), HubWorlds.LOOK_STRANGE, "Jefe vencido sin fragmento: sigue extraña")
	var panel := FolderPanel.new()
	panel.world_entry = entry
	add_child_autofree(panel)
	assert_true(panel.level_text(row).ends_with(" - Fragmento ?"), panel.level_text(row))
	GameState.obtain_memory(fragment)
	assert_true(panel.level_text(row).ends_with(" - Fragmento 1/1"), panel.level_text(row))
	assert_false(HubWorlds.is_fragment_pending(entry))
	assert_eq(HubWorlds.kernel_look(entry), HubWorlds.LOOK_STABLE, "Jefe y fragmento: estable")
