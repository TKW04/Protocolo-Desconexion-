# Bot del jefe Nodo Maestro (paso 17 de docs/propuesta-mundo-6.md §11, 2026-11-04;
# §10.3): lanza tools/play_boss_bot.gd -- --boss master_node (logica en
# tools/master_node_bot.gd) en procesos aparte (--headless --fixed-fps 60) y
# comprueba la pelea real en la arena 6-boss con el Isak real y solo acciones del
# Input Map:
# - ideal: vence sin golpes ni muertes en Caché, Kernel y Raíz (fase 1: remata las
#   Copias de Notificacion, desconecta las dos replicas y golpea con «SIN RÉPLICA»;
#   fase 2: va al real del LED rojo; fase 3: Sismo con los sectores encendidos);
# - torpe (validation_model de data/bosses/master_node.json): vence sin morir ni
#   quedarse sin energia en una ventana; pierde una ventana por fase y Eco repite la
#   pista;
# - quieto: pierde (game over) sin vencer.
# Al vencer: msg_6_boss sellado sin guardar (sin capa de recuerdo del Mundo 6), las
# dos lineas de Eco y la llegada al hub por la pagina 3 con 6-boss completado; en
# cada fase, la pista de Eco. El bot usa user://bot_save.json (procesos en serie).
extends GutTest

const PLAYER: String = "res://tools/play_boss_bot.gd"
const ACCESS: Dictionary = {1: "Caché", 2: "Kernel", 3: "Raíz"}


func _run_bot(profile: String, lap: int) -> Dictionary:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "master_node", "--profile", profile, "--lap", str(lap)]
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var text: String = "".join(output)
	return {"code": code, "text": text, "summary": text.substr(maxi(text.find("play_boss_bot"), 0))}


func _assert_victory(profile: String, lap: int) -> Dictionary:
	var r: Dictionary = _run_bot(profile, lap)
	var label: String = "play_boss_bot master_node (%s, %s)" % [ACCESS[lap], profile]
	assert_eq(int(r["code"]), 0, "%s termina con 0:\n%s" % [label, r["summary"]])
	assert_string_contains(r["text"], label + ": OK")
	assert_false(String(r["text"]).contains("FALLO"), "Sin fallos:\n%s" % r["summary"])
	assert_string_contains(r["text"], "hub tras la pelea: 6-boss completado si, mensaje sellado msg_6_boss sin guardar si, sin capa de recuerdo del Mundo 6 si, sellado sin remitente ni texto si, dos lineas de Eco si, llega a la pagina 3 si")
	assert_string_contains(r["text"], "muertes 0")
	assert_string_contains(r["text"], "Debug cortado en ventana 0")
	assert_string_contains(r["text"], "golpe final")
	for p: int in [1, 2, 3]:
		assert_false(String(r["text"]).contains("F%d" % p) and String(r["text"]).contains("F%d 0.0 s" % p),
			"Fase %d jugada" % p)
	if profile == "ideal":
		assert_string_contains(r["text"], "golpes 0, muertes 0")
	return r


func test_ideal_wins_in_cache_without_hits() -> void:
	_assert_victory("ideal", 1)


func test_ideal_wins_in_kernel() -> void:
	_assert_victory("ideal", 2)


func test_ideal_wins_in_raiz() -> void:
	_assert_victory("ideal", 3)


## El torpe pierde una ventana por fase: Eco repite la pista (2 en cada fase).
func test_clumsy_wins_in_cache_and_hears_the_hint_again() -> void:
	var r: Dictionary = _assert_victory("clumsy", 1)
	for p: int in [1, 2, 3]:
		assert_true(RegEx.create_from_string("F%d [0-9.]+ s, 4 ventanas, 3 golpes, 2 pistas de Eco" % p).search(r["text"]) != null,
			"Fase %d: 4 ventanas (una perdida) y la pista repetida:\n%s" % [p, r["summary"]])


## Negativo: quedarse quieto pierde (game over) sin vencer al Nodo Maestro.
func test_standing_still_loses() -> void:
	var r: Dictionary = _run_bot("idle", 1)
	assert_eq(int(r["code"]), 0, "El quieto termina con 0 (pierde):\n%s" % r["summary"])
	assert_string_contains(r["text"], "play_boss_bot master_node (Caché, idle): OK")
	assert_string_contains(r["text"], "quieto pierde")
	assert_false(String(r["text"]).contains("golpe final"), "Quieto no vence:\n%s" % r["summary"])
