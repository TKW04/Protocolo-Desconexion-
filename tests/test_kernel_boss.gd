# Fila 1-bossk de Kernel (paso 10 de docs/propuesta-kernel.md §8, 2026-11-04): la arena de Alerta Mayor con lap 2.
# - Datos: la fila es jugable, se desbloquea con el 1-3k y su vencimiento abre M2 en Kernel (unlocked_by_lap).
# - Bot del jefe con --kernel (tools/play_boss_bot.gd, proceso aparte): vence con la tabla laps.2, entrega
#   boss_w1_l2 sin guardar, la carpeta M1 queda completada en Kernel, M2 disponible y la pieza del Mundo 1 se
#   enciende con el barrido nitido (HubRoom.get_piece_sharpened).
#   Desde el 2026-11-06 con las variantes de Kernel de Alerta Mayor (kernel_variants): cuatro fases (la cuarta, el
#   Modo Kernel) y el bot esquiva las miras (tests/test_alert_major_kernel.gd prueba cada ataque).
# - El barrido nitido solo sale desde Kernel (room.piece_sharpen.from_lap de data/hub.json).
# - Tanda K3 (paso 18): la fila 2-bossk (Autoplay con laps.2; tools/play_boss_bot.gd -- --boss autoplay --kernel)
#   entrega boss_w2_l2, completa la carpeta M2 en Kernel, abre M3 y la pieza del Mundo 2 se enciende nitida.
#   Desde el 2026-11-12 con las variantes de Kernel «El feed manda» de Autoplay (kernel_variants): cuatro fases (la
#   cuarta, el Modo Kernel con las Historias en directo) y el bot cambia de Historia, se aparta de la Repeticion y va
#   al hueco de la Subida (tests/test_autoplay_kernel.gd prueba cada ataque).
# - Tanda K4 (paso 22): la fila 3-bossk (La Curadora con laps.2; tools/play_boss_bot.gd -- --boss curator --kernel)
#   entrega boss_w3_l2, completa la carpeta M3 en Kernel, abre M4 (sin acertijo: el upgrade del hub se conserva) y la
#   pieza del Mundo 3 se enciende nitida.
# - Tanda K5 (paso 27): la fila 4-bossk (El Visto con laps.2; tools/play_boss_bot.gd -- --boss seen --kernel) entrega
#   boss_w4_l2, completa la carpeta M4 en Kernel, abre M5 y la pieza del Mundo 4 se enciende nitida.
# - Tanda K6 (paso 31): la fila 5-bossk (El Vendedor con laps.2; tools/play_boss_bot.gd -- --boss vendor --kernel)
#   entrega boss_w5_l2, completa la carpeta M5 en Kernel, enciende la quinta ranura del candado de M6 de Kernel, abre M6
#   y la pieza del Mundo 5 se enciende nitida.
# - Tanda K7 (paso 32): la fila 6-bossk (Nodo Maestro con laps.2 y sus variantes de Kernel; tools/play_boss_bot.gd --
#   --boss master_node --kernel) suelta el fragmento 6 sin guardar (no el sobre sellado), completa la carpeta M6 en
#   Kernel y la deja estable (jefe + fragmento), con los 6/6 fragmentos.
extends GutTest

const PLAYER: String = "res://tools/play_boss_bot.gd"


func before_each() -> void:
	GameState.use_save_path("user://test_save.json", true)
	GameState.reset_progress()


func after_each() -> void:
	GameState.reset_progress()


func test_row_and_unlock_by_lap() -> void:
	GameState.lap = GameState.LAP_NORMAL
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m1").get("levels", []):
		if String(level.get("id", "")) == "1-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "1-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "1-boss")
	var level_1_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/1-3k.json"))
	assert_eq((level_1_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "1-bossk"}], "El 1-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/1-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/1-bossk.tscn"), "Escena generada")
	assert_false(HubWorlds.is_world_unlocked(HubWorlds.world(&"m2")), "M2 cerrada en Kernel sin 1-bossk")
	GameState.mark_level_completed(&"1-bossk")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m2")), "M2 disponible tras 1-bossk")


func test_sharp_sweep_data_only_from_kernel() -> void:
	var hub: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hub.json"))
	var sharpen: Dictionary = ((hub as Dictionary).get("room", {}) as Dictionary).get("piece_sharpen", {})
	assert_eq(int(sharpen.get("from_lap", 0)), 2, "El barrido nitido es de Kernel (en Caché la pieza de siempre)")
	assert_gt(float(sharpen.get("sweep_s", 0.0)), 0.0)
	assert_true(ResourceLoader.exists("res://assets/shaders/piece_sharpen.gdshader"))


func test_boss_bot_wins_1_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot del jefe en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "1-bossk completado si", "recuerdo boss_w1_l2 sin guardar si",
			"Mundo 2 desbloqueado si", "carpeta M1 completada en Kernel si", "pieza nitida (barrido de Kernel) si",
			"golpes 0, muertes 0", "fase 4 a los", "KERNEL: miras esquivadas"]:
		assert_string_contains(text, piece)


func test_debug_kernel_test_arg() -> void:
	# Atajo de depuracion para probar Kernel (paso 11): -- --start-level=hub --kernel-test.
	assert_false(GameState.apply_debug_kernel_test(PackedStringArray([])), "Sin el argumento, nada")
	assert_true(GameState.apply_debug_kernel_test(PackedStringArray([GameState.DEBUG_KERNEL_TEST_ARG])))
	assert_eq(GameState.save_path, GameState.DEBUG_KERNEL_SAVE_PATH, "Guardado aparte, nunca el real")
	assert_eq(GameState.lap, GameState.LAP_NORMAL, "En Kernel")
	assert_true(GameState.has_trash_pending(), "Llega con la Papelera llena")
	assert_true(GameState.recover_trash())
	assert_true(GameState.is_ability_obtained(GameState.ABILITY_COMBO), "Kit completo de vuelta")
	assert_eq(HubWorlds.folder_state(HubWorlds.world(&"m1")), HubWorlds.STATE_AVAILABLE)
	assert_true(HubWorlds.can_enter(&"1-1k"), "Se entra al 1-1k")
	SaveFile.delete(GameState.DEBUG_KERNEL_SAVE_PATH)
	GameState.use_save_path("user://test_save.json", true)



# --- Tanda K3 (paso 18): fila 2-bossk (Autoplay con laps.2), boss_w2_l2, pieza nitida del Mundo 2 y M3 en Kernel ---

func test_row_2_bossk_and_m3_by_lap() -> void:
	GameState.lap = GameState.LAP_NORMAL
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m2").get("levels", []):
		if String(level.get("id", "")) == "2-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "2-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "2-boss")
	var level_2_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/2-3k.json"))
	assert_eq((level_2_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "2-bossk"}], "El 2-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/2-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/2-bossk.tscn"), "Escena generada")
	assert_false(HubWorlds.is_world_unlocked(HubWorlds.world(&"m3")), "M3 cerrada en Kernel sin 2-bossk")
	GameState.mark_level_completed(&"2-bossk")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m3")), "M3 disponible tras 2-bossk")


func test_autoplay_bot_wins_2_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "autoplay", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test_2.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot de Autoplay en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "2-bossk completado si", "recuerdo boss_w2_l2 sin guardar si",
			"Mundo 3 desbloqueado si", "carpeta M2 completada en Kernel si", "pieza ambar encendida si",
			"pieza nitida (barrido de Kernel) si", "golpes 0, muertes 0", "fase 4 a los", "KERNEL: Historias caducadas"]:
		assert_string_contains(text, piece)


# --- Tanda K4 (paso 22): fila 3-bossk (La Curadora con laps.2), boss_w3_l2, pieza nitida del Mundo 3 y M4 en Kernel ---

func test_row_3_bossk_and_m4_by_lap() -> void:
	GameState.lap = GameState.LAP_NORMAL
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m3").get("levels", []):
		if String(level.get("id", "")) == "3-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "3-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "3-boss")
	var level_3_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/3-3k.json"))
	assert_eq((level_3_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "3-bossk"}], "El 3-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/3-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/3-bossk.tscn"), "Escena generada")
	assert_false(HubWorlds.is_world_unlocked(HubWorlds.world(&"m4")), "M4 cerrada en Kernel sin 3-bossk")
	GameState.mark_level_completed(&"3-bossk")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m4")), "M4 disponible tras 3-bossk")


func test_curator_bot_wins_3_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "curator", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test_3.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot de La Curadora en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "3-bossk completado si", "recuerdo boss_w3_l2 sin guardar si",
			"Mundo 4 desbloqueado si", "carpeta M3 completada en Kernel si", "pieza verde encendida si",
			"pieza nitida (barrido de Kernel) si", "golpes 0, muertes 0"]:
		assert_string_contains(text, piece)


# --- Tanda K5 (paso 27): fila 4-bossk (El Visto con laps.2), boss_w4_l2, pieza nitida del Mundo 4 y M5 en Kernel ---

func test_row_4_bossk_and_m5_by_lap() -> void:
	GameState.lap = GameState.LAP_NORMAL
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m4").get("levels", []):
		if String(level.get("id", "")) == "4-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "4-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "4-boss")
	var level_4_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/4-3k.json"))
	assert_eq((level_4_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "4-bossk"}], "El 4-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/4-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/4-bossk.tscn"), "Escena generada")
	assert_false(HubWorlds.is_world_unlocked(HubWorlds.world(&"m5")), "M5 cerrada en Kernel sin 4-bossk")
	GameState.mark_level_completed(&"4-bossk")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m5")), "M5 disponible tras 4-bossk")


func test_seen_bot_wins_4_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "seen", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test_4.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot de El Visto en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "4-bossk completado si", "recuerdo boss_w4_l2 sin guardar si",
			"Mundo 5 desbloqueado si", "carpeta M4 completada en Kernel si", "pieza coral encendida si",
			"pieza nitida (barrido de Kernel) si", "golpes 0, muertes 0"]:
		assert_string_contains(text, piece)


# --- Tanda K6 (paso 31): fila 5-bossk (El Vendedor con laps.2), boss_w5_l2, pieza nitida del Mundo 5 y M6 en Kernel ---

func test_row_5_bossk_and_m6_by_lap() -> void:
	GameState.lap = GameState.LAP_NORMAL
	GameState.install_hub_upgrade(GameState.HUB_UPGRADE_UPDATE_4_6)
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m5").get("levels", []):
		if String(level.get("id", "")) == "5-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "5-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "5-boss")
	var level_5_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/5-3k.json"))
	assert_eq((level_5_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "5-bossk"}], "El 5-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/5-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/5-bossk.tscn"), "Escena generada")
	assert_false(HubWorlds.is_world_unlocked(HubWorlds.world(&"m6")), "M6 cerrada en Kernel sin 5-bossk")
	GameState.mark_level_completed(&"5-bossk")
	assert_true(HubWorlds.is_world_unlocked(HubWorlds.world(&"m6")), "M6 disponible tras 5-bossk")


func test_vendor_bot_wins_5_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "vendor", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test_5.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot de El Vendedor en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "5-bossk completado si", "recuerdo boss_w5_l2 sin guardar si",
			"Mundo 6 disponible si", "carpeta M5 completada en Kernel si", "quinta pieza encendida si",
			"pieza nitida (barrido de Kernel) si", "cinco ranuras del candado si", "golpes 0, muertes 0"]:
		assert_string_contains(text, piece)


# --- Tanda K7 (paso 32): fila 6-bossk (Nodo Maestro de Kernel), fragmento 6 y carpeta M6 estable ---

func test_row_6_bossk() -> void:
	var row: Dictionary = {}
	for level: Dictionary in HubWorlds.world(&"m6").get("levels", []):
		if String(level.get("id", "")) == "6-bossk":
			row = level
	assert_true(bool(row.get("playable", false)), "6-bossk jugable")
	assert_eq(String(row.get("base_level", "")), "6-boss")
	var level_6_3k: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/6-3k.json"))
	assert_eq((level_6_3k as Dictionary).get("unlocks", []), [{"type": "level", "id": "6-bossk"}], "El 6-3k abre la fila del jefe")
	var arena: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/6-bossk.json"))
	assert_eq(int((arena as Dictionary).get("lap", 0)), 2)
	assert_eq(String((arena as Dictionary).get("kind", "")), "boss")
	assert_true(ResourceLoader.exists("res://scenes/levels/6-bossk.tscn"), "Escena generada")


func test_master_node_bot_wins_6_bossk() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "master_node", "--kernel"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_boss_bot_test_6.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 0, "El bot del Nodo Maestro en Kernel termina con 0:\n%s" % text.right(2000))
	for piece: String in ["acceso Kernel (vuelta 2)", "6-bossk completado si", "fragmento msg_6_boss_f6 sin guardar si",
			"sin sobre sellado si", "carpeta M6 completada en Kernel si", "carpeta M6 estable si", "fragmentos 6/6 si",
			"golpes 0, muertes 0"]:
		assert_string_contains(text, piece)
