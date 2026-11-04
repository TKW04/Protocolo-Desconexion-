# Bot de La Nube (paso 9 de docs/propuesta-mundo-6.md §11, 2026-11-03): lanza tools/play_cloud_bot.gd en un proceso
# aparte (--headless --fixed-fps 60, como los bots de los Mundos 2-5) y comprueba que completa el 6-1 «Almacenamiento»
# real siguiendo el camino exportado: el scroll de la banda sin tocar el borde, las Copias de Feed (sale de la espera
# antes del clip siguiente y se aparta del rayo que lo apunta quieto), la frágil, los cuatro Modo Avión con sus
# sesiones cerradas, los cinco nodos de servidor desconectados (el grande, con la Embestida a la tapa) sin que le
# alcance su onda de datos (la salta), sin golpes ni muertes, en el 40-55 % del objetivo, y vuelve al hub. La sala
# nodos_test, normal y con --late-zone: deja cerrarse la zona del interruptor y lo enciende otra vez, esperando sus
# 8 s de enfriamiento (lo que el validador no modela). Tambien el 6-2 (paso 11) y el 6-3 (paso 12: 14 sesiones,
# 8 nodos, Filo, Embestida y Sismo, Copias de Tienda contra el tiron). Usa su propio guardado (ISAK_SAVE_PATH).
extends GutTest

const PLAYER: String = "res://tools/play_cloud_bot.gd"


func _play(level: String, extra: PackedStringArray = []) -> Dictionary:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--level", level]
	args.append_array(extra)
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://cloud_bot_test_%s.json" % level)
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	return {"code": code, "text": text, "summary": text.substr(maxi(text.find("play_cloud_bot"), 0))}


func test_cloud_bot_completes_level_6_1() -> void:
	var run: Dictionary = _play("6-1")
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot del 6-1 termina con 0:\n%s" % run["summary"])
	assert_string_contains(text, "play_cloud_bot (6-1): OK")
	assert_false(text.contains("FALLO"), "Sin fallos:\n%s" % run["summary"])
	for piece: String in ["hub cargado tras completar el 6-1", "golpes 0, muertes 0", "golpes 0 (de la onda 0)",
			"contactos con el borde 0", "sesiones cerradas 4 de 4", "nodos desconectados 5 de 5", "Embestidas 1",
			"Embestida: tapa de nodo_grande rota", "terminal de la azotea activada", "hub: carpeta M6"]:
		assert_string_contains(text, piece)
	var found := RegEx.create_from_string("duracion ([0-9.]+) s de 600 s del objetivo \\((\\d+) %\\)").search(text)
	assert_not_null(found, "El bot anota la duracion frente al objetivo")
	if found != null:
		assert_between(int(found.get_string(2)), 40, 55, "Duracion del 6-1 en el 40-55 % del objetivo")


func test_cloud_bot_completes_level_6_2() -> void:
	var run: Dictionary = _play("6-2")
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot del 6-2 termina con 0:\n%s" % run["summary"])
	assert_string_contains(text, "play_cloud_bot (6-2): OK")
	assert_false(text.contains("FALLO"), "Sin fallos:\n%s" % run["summary"])
	for piece: String in ["hub cargado tras completar el 6-2", "golpes 0, muertes 0", "golpes 0 (de la onda 0)",
			"congelaciones 0", "sesiones cerradas 8 de 8", "nodos desconectados 6 de 6", "hub: carpeta M6"]:
		assert_string_contains(text, piece)
	var found := RegEx.create_from_string("duracion ([0-9.]+) s de 660 s del objetivo \\((\\d+) %\\)").search(text)
	assert_not_null(found, "El bot anota la duracion frente al objetivo")
	if found != null:
		assert_between(int(found.get_string(2)), 40, 55, "Duracion del 6-2 en el 40-55 % del objetivo")


func test_cloud_bot_completes_level_6_3() -> void:
	var run: Dictionary = _play("6-3")
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot del 6-3 termina con 0:\n%s" % run["summary"])
	assert_string_contains(text, "play_cloud_bot (6-3): OK")
	assert_false(text.contains("FALLO"), "Sin fallos:\n%s" % run["summary"])
	for piece: String in ["hub cargado tras completar el 6-3", "golpes 0, muertes 0", "golpes 0 (de la onda 0)",
			"congelaciones 0", "sesiones cerradas 14 de 14", "nodos desconectados 8 de 8", "Embestidas 1",
			"Filos 1 (camino 1), Sismos 1 (camino 1)", "hub: carpeta M6"]:
		assert_string_contains(text, piece)
	var found := RegEx.create_from_string("duracion ([0-9.]+) s de 720 s del objetivo \\((\\d+) %\\)").search(text)
	assert_not_null(found, "El bot anota la duracion frente al objetivo")
	if found != null:
		assert_between(int(found.get_string(2)), 40, 55, "Duracion del 6-3 en el 40-55 % del objetivo")


func test_cloud_bot_completes_nodos_test() -> void:
	var run: Dictionary = _play("nodos_test")
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot de nodos_test termina con 0:\n%s" % run["summary"])
	for piece: String in ["play_cloud_bot (nodos_test): OK", "golpes 0 (de la onda 0)", "sesiones cerradas 1 de 1",
			"nodos desconectados 2 de 2", "Embestidas 1", "enfriamientos esperados 0"]:
		assert_string_contains(text, piece)


func test_cloud_bot_waits_switch_cooldown() -> void:
	var run: Dictionary = _play("nodos_test", ["--late-zone"])
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot de nodos_test con --late-zone termina con 0:\n%s" % run["summary"])
	for piece: String in ["--late-zone: espera a que la zona de modo_avion_1 se cierre",
			"interruptor modo_avion_1 enfriandose: espera 8.0 s (listo)", "interruptores 2 (enfriamientos esperados 1",
			"golpes 0 (de la onda 0)"]:
		assert_string_contains(text, piece)
