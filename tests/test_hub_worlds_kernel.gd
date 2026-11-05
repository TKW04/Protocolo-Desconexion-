# Hub por vuelta (paso 1 de docs/propuesta-kernel.md §8, 2026-11-04): subniveles
# de Kernel con id propio («1-1k» … «6-bossk», laps [2], base_level), mundos con
# unlocked_by_lap y el candado de M6 con las capas Kernel (lock_slots_by_lap).
# Tras el rollback de fin de vuelta (ROLLBACK_FINAL_BOSS) con Caché completo: con
# la Papelera llena no se entra a nada; al recuperarla M1 esta disponible y
# M2-M6 bloqueadas; cada X-bossk abre el mundo siguiente; las piezas del fondo
# (folder_state) se apagan y cada mundo de Kernel terminado enciende la suya.
# Caché no cambia (mismos subniveles, desbloqueos y candado).
extends GutTest

const PATH: String = "user://test_hub_worlds_kernel.json"
const WORLDS: Array[StringName] = [&"m1", &"m2", &"m3", &"m4", &"m5", &"m6"]

var _saved_path: String


func before_each() -> void:
	_saved_path = GameState.save_path
	GameState.use_save_path(PATH, true)
	GameState.reset_progress()


func after_each() -> void:
	HubWorlds.requires_upgrade_override = -1
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path


func _w(id: StringName) -> Dictionary:
	return HubWorlds.world(id)


func _ids(entries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append(String(entry.get("id", "")))
	return out


## Caché completo (los 24 subniveles, upgrade del hub y capas Caché) y rollback
## de fin de vuelta a Kernel.
func _to_kernel() -> void:
	for ally: StringName in [GameState.ALLY_ECO, GameState.ALLY_NOTAS, GameState.ALLY_CALC]:
		GameState.meet_ally(ally)
	GameState.obtain_ability(GameState.ABILITY_LASER)
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			GameState.mark_level_completed(StringName("%d-%s" % [n, suffix]))
		if n <= 5:
			GameState.obtain_memory(StringName("boss_w%d_l1" % n))
	GameState.save_game()
	GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)


# --- Datos ---

func test_kernel_rows_mirror_cache() -> void:
	for n: int in range(1, 7):
		var entry: Dictionary = _w(StringName("m%d" % n))
		var cache: Array[String] = _ids(HubWorlds.levels_for_lap(entry, GameState.LAP_EASY))
		var kernel: Array[String] = _ids(HubWorlds.levels_for_lap(entry, GameState.LAP_NORMAL))
		assert_eq(cache, ["%d-1" % n, "%d-2" % n, "%d-3" % n, "%d-boss" % n] as Array[String], "Caché m%d sin cambios" % n)
		assert_eq(kernel, ["%d-1k" % n, "%d-2k" % n, "%d-3k" % n, "%d-bossk" % n] as Array[String], "Kernel m%d" % n)
		for level: Dictionary in HubWorlds.levels_for_lap(entry, GameState.LAP_NORMAL):
			var id := StringName(String(level["id"]))
			var base: StringName = HubWorlds.base_level(id)
			assert_eq(String(base) + "k", String(id), "%s sale de %s" % [id, base])
			assert_eq(HubWorlds.is_boss(level), String(base).ends_with("-boss"), "%s: kind del jefe" % id)
		if n > 1:
			assert_eq(HubWorlds.unlocked_by(entry, GameState.LAP_EASY), ["%d-boss" % (n - 1)], "unlocked_by de Caché")
			assert_eq(HubWorlds.unlocked_by(entry, GameState.LAP_NORMAL), ["%d-bossk" % (n - 1)], "unlocked_by de Kernel")
	assert_eq(HubWorlds.base_level(&"1-1"), &"1-1", "Caché: el propio id")
	assert_eq(HubWorlds.base_level(&"no-existe"), &"no-existe")
	var m6: Dictionary = _w(&"m6")
	assert_eq(HubWorlds.lock_slots(m6, GameState.LAP_EASY),
			["boss_w1_l1", "boss_w2_l1", "boss_w3_l1", "boss_w4_l1", "boss_w5_l1"], "Candado de Caché")
	assert_eq(HubWorlds.lock_slots(m6, GameState.LAP_NORMAL),
			["boss_w1_l2", "boss_w2_l2", "boss_w3_l2", "boss_w4_l2", "boss_w5_l2"], "Candado de Kernel")


func test_kernel_rows_wait_for_their_level() -> void:
	# Tandas K1 (pasos 7-10), K3 (pasos 15-18), K4 (pasos 19-22), K5 (pasos 24-27) y K6 (pasos 28-31): las filas de los
	# Mundos 1-5 ya tienen nivel; las de M6 salen «Próximamente» hasta el suyo.
	for world: StringName in [&"m1", &"m2", &"m3", &"m4", &"m5"]:
		for level: Dictionary in HubWorlds.levels_for_lap(_w(world), GameState.LAP_NORMAL):
			assert_true(bool(level.get("playable", false)), "%s jugable (tandas K1, K3, K4, K5 y K6)" % level["id"])
			assert_true(FileAccess.file_exists("res://data/levels/%s.json" % level["id"]), "%s tiene nivel" % level["id"])
	for id: StringName in [&"m6"]:
		for level: Dictionary in HubWorlds.levels_for_lap(_w(id), GameState.LAP_NORMAL):
			assert_false(bool(level.get("playable", true)), "%s aun sin nivel" % level["id"])


# --- Cache sin cambios ---

func test_cache_unlocks_are_unchanged() -> void:
	HubWorlds.requires_upgrade_override = 1
	assert_eq(HubWorlds.folder_state(_w(&"m1")), HubWorlds.STATE_AVAILABLE)
	assert_eq(HubWorlds.folder_state(_w(&"m2")), HubWorlds.STATE_LOCKED)
	GameState.mark_level_completed(&"1-bossk")
	assert_eq(HubWorlds.folder_state(_w(&"m2")), HubWorlds.STATE_LOCKED, "1-bossk no abre M2 en Caché")
	GameState.mark_level_completed(&"1-boss")
	assert_eq(HubWorlds.folder_state(_w(&"m2")), HubWorlds.STATE_AVAILABLE, "1-boss abre M2 en Caché")
	assert_false(HubWorlds.can_enter(&"1-1k"), "Las filas de Kernel no se eligen en Caché")


# --- Kernel ---

func test_kernel_after_final_rollback() -> void:
	_to_kernel()
	assert_eq(GameState.lap, GameState.LAP_NORMAL)
	assert_true(GameState.has_trash_pending(), "Llega con la Papelera llena")
	assert_false(HubWorlds.can_enter(&"1-1k"), "Con la Papelera llena no se entra")
	assert_false(HubWorlds.can_enter(&"1-1"), "Caché no se rejuega")
	assert_true(GameState.recover_trash())
	assert_eq(HubWorlds.folder_state(_w(&"m1")), HubWorlds.STATE_AVAILABLE, "M1 disponible tras la Papelera")
	for id: StringName in [&"m2", &"m3", &"m4", &"m5", &"m6"]:
		assert_eq(HubWorlds.folder_state(_w(id)), HubWorlds.STATE_LOCKED, "%s bloqueada en Kernel" % id)
	assert_eq(HubWorlds.most_advanced_level(), &"1-1k", "El primer nivel de Kernel (tanda K1)")


func test_each_kernel_boss_opens_the_next_world() -> void:
	_to_kernel()
	GameState.recover_trash()
	for n: int in range(1, 6):
		var next: Dictionary = _w(StringName("m%d" % (n + 1)))
		assert_eq(HubWorlds.folder_state(next), HubWorlds.STATE_LOCKED, "m%d espera a %d-bossk" % [n + 1, n])
		GameState.mark_level_completed(StringName("%d-bossk" % n))
		assert_eq(HubWorlds.folder_state(next), HubWorlds.STATE_AVAILABLE, "%d-bossk abre m%d" % [n, n + 1])


func test_pieces_follow_the_kernel_folders() -> void:
	_to_kernel()
	GameState.recover_trash()
	var m1: Dictionary = _w(&"m1")
	assert_eq(HubWorlds.folder_state(m1), HubWorlds.STATE_AVAILABLE, "La pieza 1 se apaga en Kernel")
	for suffix: String in ["1k", "2k", "3k"]:
		GameState.mark_level_completed(StringName("1-" + suffix))
	assert_eq(HubWorlds.folder_state(m1), HubWorlds.STATE_AVAILABLE, "Falta el jefe de Kernel")
	GameState.mark_level_completed(&"1-bossk")
	assert_eq(HubWorlds.folder_state(m1), HubWorlds.STATE_COMPLETED, "Con 1-bossk la carpeta (y su pieza) se completa")


func test_m6_lock_uses_kernel_layers() -> void:
	_to_kernel()
	GameState.recover_trash()
	var lit: int = 0
	for id: Variant in HubWorlds.lock_slots(_w(&"m6")):
		lit += 1 if GameState.has_memory(StringName(String(id))) else 0
	assert_eq(lit, 0, "Las capas Caché no encienden el candado de Kernel")
	GameState.obtain_memory(&"boss_w1_l2")
	lit = 0
	for id: Variant in HubWorlds.lock_slots(_w(&"m6")):
		lit += 1 if GameState.has_memory(StringName(String(id))) else 0
	assert_eq(lit, 1, "Cada capa Kernel enciende su ranura")
