# Bot del jefe final Isak Optimizado en Caché (paso 24 de docs/propuesta-mundo-6.md
# §11, 2026-11-04; §10.3): lanza tools/play_boss_bot.gd -- --boss isak_optimized
# (logica en tools/final_bot.gd) en procesos aparte (--headless --fixed-fps 60) y
# comprueba la pelea real en la arena 6-final con el Isak real y solo acciones del
# Input Map:
# - ideal: vence SIN MORIR (fase 1: pulso y laser en el «Recalculando»; fase 2: los
#   cuatro cables con su gesto; fase 3: los tres aparatos en Modo Avion en orden) y
#   tras el escape: boss_w6_l1 «Sin cobertura», el rollback a Kernel con la Papelera
#   llena, msg_6_boss perdido, las vidas conservadas y la linea de Eco del hub;
# - leave_zone: sale de la primera zona antes de la serie al vacio, la copia le ve,
#   espera el enfriamiento de 4 s y vence igual;
# - quieto: pierde EN LA FASE 1.
# Kernel y Raíz no se juegan: sin diseñar. El bot usa user://bot_save.json (procesos en serie).
extends GutTest

const PLAYER: String = "res://tools/play_boss_bot.gd"


func _run_bot(profile: String) -> Dictionary:
	var args: PackedStringArray = ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"-s", PLAYER, "--", "--boss", "isak_optimized", "--profile", profile]
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var text: String = "".join(output)
	return {"code": code, "text": text, "summary": text.substr(maxi(text.find("play_boss_bot"), 0))}


func _assert_victory(profile: String) -> Dictionary:
	var r: Dictionary = _run_bot(profile)
	var label: String = "play_boss_bot isak_optimized (Caché, %s)" % profile
	assert_eq(int(r["code"]), 0, "%s termina con 0:\n%s" % [label, r["summary"]])
	assert_string_contains(r["text"], label + ": OK")
	assert_false(String(r["text"]).contains("FALLO"), "Sin fallos:\n%s" % r["summary"])
	assert_string_contains(r["text"], "muertes 0")
	assert_string_contains(r["text"], "pasos 3, cables 4, series al vacio 3")
	assert_string_contains(r["text"], "tras el escape: Kernel (lap 2) si, «Sin cobertura» obtenido sin guardar si, mensaje sellado perdido si, Papelera llena si, vidas conservadas si")
	assert_string_contains(r["text"], "hub: «Acceso: Kernel» si, sin espejo en Kernel si")
	return r


func test_ideal_wins_without_dying() -> void:
	_assert_victory("ideal")


func test_leaving_the_zone_early_still_wins() -> void:
	var r: Dictionary = _assert_victory("leave_zone")
	assert_string_contains(r["text"], "zonas perdidas 1")


func test_standing_still_loses_in_phase_1() -> void:
	var r: Dictionary = _run_bot("idle")
	assert_eq(int(r["code"]), 0, "El quieto termina con 0 (pierde):\n%s" % r["summary"])
	assert_string_contains(r["text"], "quieto pierde en la fase 1")
	assert_false(String(r["text"]).contains("golpe final"))
