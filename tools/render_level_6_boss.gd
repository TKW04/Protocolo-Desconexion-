## Capturas de la pelea con el Nodo Maestro (arena 6-boss; paso 17 de
## docs/propuesta-mundo-6.md §11, 2026-11-04). Extiende el bot del jefe
## (tools/master_node_bot.gd, perfil ideal en Caché): pelea real con el Isak real y
## el Input Map, y este nodo captura la primera vez que pasa cada momento:
##   01_intro                 llegada: mensaje del sistema del rack
##   02_fase1                 fase 1 «Réplicas»: las dos replicas con sus cables que laten y la pista de Eco
##   03_fase1_onda            aviso de la onda de datos (linea blanca) y la onda
##   04_fase1_reconectando    una replica caida parpadea («Reconectando…»)
##   05_fase1_ventana         «SIN RÉPLICA»: LED rojo fijo, anillo y cuenta grande con su arco
##   06_fase1_marca           Debug y nucleo marcado
##   07_fase2                 fase 2 «Espejo»: el real y la copia, «Sincronizando en…»
##   08_fase2_ventana         tras el intercambio: LED rojo y cuenta SOLO en el real
##   09_fase2_copia_tarde     la copia enciende su LED 1 s despues (sin anillo ni cuenta)
##   10_fase2_abanico         los abanicos (el real y, 1 s despues, la copia)
##   11_fase3                 fase 3 «Desfragmentar»: rack arriba, compas y columna de datos con su sombra
##   12_fase3_sectores        los tres sectores encendidos (la llave)
##   13_fase3_ventana         «Desfragmentando…»: rack abajo, LED rojo, anillo y cuenta
##   14_golpe_final           golpe final («Restauración fallida.»)
##   15_desarme               desarme en pixeles
##   16_sobre_sellado         el sobre sellado flotando
##   17_eco_absorbe           Eco absorbe el sobre y habla
##   18_hub_pagina3           llegada al hub por la pagina 3 (M6)
## Con --headless no hay imagen (solo lista). Uso (con ventana):
##   Godot --fixed-fps 60 --path . -s tools/render_level_6_boss.gd -- [--out <carpeta>]
## (por defecto assets/levels_preview/6-boss/).
extends SceneTree

const BOT: String = "res://tools/master_node_bot.gd"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = ProjectSettings.globalize_path("res://assets/levels_preview/6-boss")
	var at: int = args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	var bot: Node = Node.new()
	bot.set_script(load("res://tools/render_level_6_boss_bot.gd"))
	bot.set(&"shots_dir", out)
	bot.connect(&"finished", func(code: int) -> void:
		print("render_level_6_boss: %s" % ", ".join(bot.call(&"taken_shots")))
		quit(code))
	root.add_child(bot)
