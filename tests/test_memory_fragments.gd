# Fragmentos del mensaje sellado msg_6_boss (tanda K2 de docs/propuesta-kernel.md
# §4, 2026-11-04; Decisiones del usuario): datos kind fragment (fragment_of),
# GameState.get_fragment_progress, estados sealed -> lost -> partial -> complete
# (get_message_state), msg_6_boss cuenta como UN mensaje para el final real
# (has_all_memories: sellado en Caché o con todos sus fragmentos), guardado y
# game over como cualquier recuerdo y los fragmentos se conservan de Kernel a Raíz.
# Usa su propia ruta de guardado.
extends GutTest

const PATH: String = "user://test_memory_fragments.json"
const SEALED: StringName = &"msg_6_boss"

var _saved_path: String


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()


func after_each() -> void:
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _fragments() -> Array[StringName]:
	return MemoryCatalog.shared().fragments_of(SEALED)


func _obtain_all_but_fragments() -> void:
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	for id: StringName in catalog.ids():
		if not catalog.is_fragment(id):
			GameState.obtain_memory(id)


## Caché completo y rollback de fin de vuelta (pierde msg_6_boss).
func _to_kernel() -> void:
	_obtain_all_but_fragments()
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	GameState.recover_trash()


func test_catalog_fragments_of_the_sealed_message() -> void:
	var catalog: MemoryCatalog = MemoryCatalog.shared()
	var frags: Array[StringName] = _fragments()
	assert_gt(frags.size(), 0)
	for id: StringName in frags:
		assert_true(catalog.is_fragment(id))
		assert_eq(catalog.fragment_of(id), SEALED)
		assert_eq(catalog.first_lap(id), GameState.LAP_NORMAL, "%s se busca desde Kernel" % id)
		assert_false(catalog.is_reached(id, GameState.LAP_EASY), "En Caché no sale")
		assert_eq(catalog.text(id), "", "Ficha tapada: sin texto por partes")
	assert_eq(catalog.fragment_of(SEALED), &"", "El sellado no es un fragmento")
	assert_eq(catalog.complete_title(SEALED), "Mensaje recompuesto")
	assert_eq(catalog.fragment_for_level(&"6-bossk"), &"msg_6_boss_f6", "El sexto lo suelta el Nodo Maestro de Kernel")
	assert_eq(catalog.fragment_for_level(&"1-1"), &"", "Caché no guarda fragmentos")


func test_states_sealed_lost_partial_complete() -> void:
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_NONE, "Caché, antes del Nodo Maestro")
	GameState.obtain_memory(SEALED)
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_SEALED)
	_to_kernel()
	assert_false(GameState.has_memory(SEALED), "El rollback lo pierde")
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_LOST)
	var frags: Array[StringName] = _fragments()
	assert_eq(GameState.get_fragment_progress(SEALED), Vector2i(0, frags.size()))
	GameState.obtain_memory(frags[0])
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)
	assert_eq(GameState.get_fragment_progress(SEALED), Vector2i(1, frags.size()))
	for id: StringName in frags:
		GameState.obtain_memory(id)
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_COMPLETE)
	assert_eq(GameState.get_fragment_progress(SEALED), Vector2i(frags.size(), frags.size()))


func test_cache_has_all_memories_as_before() -> void:
	# En Caché todo lo de antes (capas, mensajes y el sellado) basta: los fragmentos
	# quedan cubiertos por el sellado obtenido.
	_obtain_all_but_fragments()
	assert_eq(GameState.lap, GameState.LAP_EASY)
	assert_true(GameState.has_all_memories(), "Como antes de los fragmentos")
	assert_eq(GameState.real_ending_missing(), [] as Array[StringName])
	GameState.reset_progress()
	_obtain_all_but_fragments()
	var lacking: Dictionary = GameState.memories.duplicate()
	lacking.erase(&"msg_1_2")
	GameState.memories = lacking
	assert_false(GameState.has_all_memories(), "Sigue faltando un mensaje")


func test_sealed_message_counts_once_with_its_fragments() -> void:
	_to_kernel()
	GameState.lap = GameState.LAP_HARD
	assert_false(GameState.has_all_memories(), "Sin el sellado ni sus fragmentos")
	var missing: Array[StringName] = GameState.real_ending_missing()
	assert_true(missing.has(SEALED), "Falta el mensaje")
	for id: StringName in _fragments():
		assert_true(missing.has(id), "Y cada fragmento que lo completa")
	var frags: Array[StringName] = _fragments()
	for id: StringName in frags.slice(0, frags.size() - 1):
		GameState.obtain_memory(id)
	assert_false(GameState.has_all_memories(), "Con uno menos, incompleto")
	assert_eq(GameState.real_ending_missing(), [SEALED, frags[frags.size() - 1]] as Array[StringName],
		"El mensaje (aun incompleto) y el fragmento que falta")
	GameState.obtain_memory(frags[frags.size() - 1])
	assert_true(GameState.has_all_memories(), "Recompuesto: cuenta como un mensaje completo")
	assert_true(GameState.real_ending_unlocked())


func test_saved_fragments_survive_a_game_over_and_unsaved_are_lost() -> void:
	_to_kernel()
	var frags: Array[StringName] = _fragments()
	GameState.obtain_memory(frags[0])
	assert_true(GameState.has_unsaved_changes(), "Recogerlo deja «sin guardar»")
	assert_true(GameState.save_game())
	GameState.obtain_memory(frags[1])
	GameState.apply_rollback(GameState.ROLLBACK_GAME_OVER)
	assert_true(GameState.has_memory(frags[0]), "El guardado vuelve con la copia")
	assert_false(GameState.has_memory(frags[1]), "El no guardado se pierde (reaparece en su secreto)")
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)


func test_fragments_are_kept_from_kernel_to_root() -> void:
	_to_kernel()
	var frags: Array[StringName] = _fragments()
	GameState.obtain_memory(frags[0])
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	assert_eq(GameState.lap, GameState.LAP_HARD)
	assert_eq(report["lost_memories"], [], "Kernel -> Raíz no pierde fragmentos")
	assert_true(GameState.has_memory(frags[0]))
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL)
	assert_true(MemoryCatalog.shared().is_reached(frags[1], GameState.LAP_HARD), "Los que faltan reaparecen en Raíz")


func test_fragments_go_to_disk_like_any_memory() -> void:
	_to_kernel()
	var frags: Array[StringName] = _fragments()
	GameState.obtain_memory(frags[0])
	assert_true(GameState.save_game())
	GameState.reset_progress()
	assert_true(GameState.load_game())
	assert_true(GameState.has_memory(frags[0]))
	assert_eq(GameState.get_message_state(SEALED), GameState.MESSAGE_PARTIAL, "El estado sale de lo guardado")
