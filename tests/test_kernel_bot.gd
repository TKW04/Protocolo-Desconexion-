# Bot de Kernel (tanda K1 de docs/propuesta-kernel.md §8, pasos 7-9, 2026-11-04): lanza tools/play_kernel_bot.gd en un
# proceso aparte (--headless --fixed-fps 60, como los demas bots) y comprueba que completa cada nivel de Kernel del
# Mundo 1 siguiendo el camino exportado, con el progreso de quien llega a Kernel (lap 2, todo el kit): sin golpes
# ni muertes, en el 40-55 % del objetivo, y vuelve al hub con la carpeta de su mundo «extraña». Usa su propio guardado.
# Tanda K3 (pasos 15-17): tambien los del Mundo 2 (2-1k, 2-2k, 2-3k), sin tocar el borde del scroll ni repetir el bucle.
# Tanda K4 (pasos 19-21): tambien los del Mundo 3 (3-1k, 3-2k, 3-3k): Sismo, golpes al suelo, Embestida, filtro a
# oscuras, nodo de sesion con Modo Avion y Filo.
# Tanda K5 (pasos 24-26): tambien los del Mundo 4 (4-1k, 4-2k, 4-3k): Filo por las ranuras, nodo de servidor, Debug
# para el «¿Deshacer escritura?», Embestida, Sismo con la ola detras y nodo de sesion.
# Tanda K6 (pasos 28-30): tambien los del Mundo 5 (5-1k, 5-2k, 5-3k): marcos pequenos con el tiron de las Ofertas, nodo
# de servidor, nodo de sesion con Modo Avion entre Copias de Tienda, muro «Cargando más…», tramo a oscuras y nodo grande.
# Tanda K7 (paso 32): tambien los del Mundo 6 (6-1k, 6-2k, 6-3k): dos nodos de sesion en una zona, marco pequeno en una
# zona remix del M3, persiana, tramo a oscuras con la ola detras, estanteria con nodo de sesion y ranura entre nodos.
# Y el tope de tiempo del bot (falla limpio con --max-s).
extends GutTest

const PLAYER: String = "res://tools/play_kernel_bot.gd"


func _play(level: String) -> Dictionary:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--level", level]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_bot_test_%s.json" % level)
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	return {"code": code, "text": text, "summary": text.substr(maxi(text.find("play_kernel_bot"), 0))}


func _check(level: String, target_s: int, pieces: PackedStringArray) -> void:
	var run: Dictionary = _play(level)
	var text: String = run["text"]
	assert_eq(run["code"], 0, "El bot del %s termina con 0:\n%s" % [level, run["summary"]])
	assert_string_contains(text, "play_kernel_bot (%s): OK" % level)
	assert_false(text.contains("FALLO"), "Sin fallos:\n%s" % run["summary"])
	assert_false(text.contains("SCRIPT ERROR"), "Sin errores de script")
	for piece: String in ["muertes 0, golpes 0", "hub: carpeta M%s" % level.substr(0, 1),
			"(aspecto strange); %s completado true" % level]:
		assert_string_contains(text, piece)
	for piece: String in pieces:
		assert_string_contains(text, piece)
	var found := RegEx.create_from_string("duracion ([0-9.]+) s de %d s del objetivo \\((\\d+) %%\\)" % target_s).search(text)
	assert_not_null(found, "El bot anota la duracion frente al objetivo")
	if found != null:
		assert_between(int(found.get_string(2)), 40, 55, "Duracion del %s en el 40-55 %% del objetivo" % level)


func test_kernel_bot_completes_1_1k() -> void:
	_check("1-1k", 200, ["pulso a sticker sticker_k", "hub cargado tras completar el 1-1k"])


func test_kernel_bot_completes_1_2k() -> void:
	_check("1-2k", 210, ["Embestidas 1 (camino 1)", "hub cargado tras completar el 1-2k"])


func test_kernel_bot_completes_1_3k() -> void:
	_check("1-3k", 200, ["Sismos 1 (camino 1)", "hub cargado tras completar el 1-3k"])


func test_kernel_bot_completes_2_1k() -> void:
	_check("2-1k", 260, ["compresiones 1", "nodos desconectados 1 de 1", "contactos con el borde 0",
		"repeticiones de bucle 0", "hub cargado tras completar el 2-1k"])


func test_kernel_bot_completes_2_2k() -> void:
	_check("2-2k", 396, ["Embestidas 1", "contactos con el borde 0", "repeticiones de bucle 0",
		"hub cargado tras completar el 2-2k"])


func test_kernel_bot_completes_2_3k() -> void:
	_check("2-3k", 462, ["sesiones cerradas 1 de 1", "contactos con el borde 0", "hub cargado tras completar el 2-3k"])


func test_kernel_bot_completes_3_1k() -> void:
	_check("3-1k", 160, ["Sismos 1 (camino 1)", "hub cargado tras completar el 3-1k"])


func test_kernel_bot_completes_3_2k() -> void:
	_check("3-2k", 180, ["Embestidas 1 (camino 1)", "hub cargado tras completar el 3-2k"])


func test_kernel_bot_completes_3_3k() -> void:
	_check("3-3k", 280, ["Filos 1 (camino 1)", "sesiones cerradas 1 de 1", "hub cargado tras completar el 3-3k"])


func test_kernel_bot_completes_4_1k() -> void:
	_check("4-1k", 400, ["Filos 1 (camino 1)", "nodos desconectados 1 de 1", "congelaciones 0",
		"hub cargado tras completar el 4-1k"])


func test_kernel_bot_completes_4_2k() -> void:
	_check("4-2k", 480, ["Embestidas 1 (camino 1)", "Filos 1 (camino 1)", "pared con glitch disuelta con el Debug",
		"congelaciones 0", "hub cargado tras completar el 4-2k"])


func test_kernel_bot_completes_4_3k() -> void:
	_check("4-3k", 480, ["Sismos 1 (camino 1)", "Filos 2 (camino 2)", "sesiones cerradas 1 de 1", "congelaciones 0",
		"hub cargado tras completar el 4-3k"])


func test_kernel_bot_completes_5_1k() -> void:
	_check("5-1k", 528, ["nodos desconectados 1 de 1", "hub cargado tras completar el 5-1k"])


func test_kernel_bot_completes_5_2k() -> void:
	_check("5-2k", 540, ["sesiones cerradas 1 de 1", "hub cargado tras completar el 5-2k"])


func test_kernel_bot_completes_5_3k() -> void:
	_check("5-3k", 600, ["nodos desconectados 1 de 1", "hub cargado tras completar el 5-3k"])


func test_kernel_bot_completes_6_1k() -> void:
	_check("6-1k", 520, ["sesiones cerradas 6 de 6", "hub cargado tras completar el 6-1k"])


func test_kernel_bot_completes_6_2k() -> void:
	_check("6-2k", 600, ["sesiones cerradas 8 de 8", "Embestidas 1", "hub cargado tras completar el 6-2k"])


func test_kernel_bot_completes_6_3k() -> void:
	_check("6-3k", 680, ["sesiones cerradas 15 de 15", "nodos desconectados 10 de 10", "hub cargado tras completar el 6-3k"])


## Tanda K7: con un tope menor que el recorrido el bot falla limpio (codigo 1 y el mensaje), no sigue corriendo.
func test_kernel_bot_time_cap_fails_cleanly() -> void:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--level", "1-1k", "--max-s", "10"]
	var output: Array = []
	var previous: String = OS.get_environment(GameState.SAVE_PATH_ENV)
	OS.set_environment(GameState.SAVE_PATH_ENV, "user://kernel_bot_test_tope.json")
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	if previous.is_empty():
		OS.unset_environment(GameState.SAVE_PATH_ENV)
	else:
		OS.set_environment(GameState.SAVE_PATH_ENV, previous)
	var text: String = "".join(output)
	assert_eq(code, 1, "Falla con codigo 1")
	assert_string_contains(text, "play_kernel_bot (1-1k): FALLO")
	assert_string_contains(text, "tope de tiempo: 10 s sin terminar el 1-1k")
