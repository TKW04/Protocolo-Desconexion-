## Capturas a 1:1 (1280x720) de la revelacion del jefe final en el hub (paso 19 de
## docs/propuesta-mundo-6.md §6; scenes/hub/hub.tscn abierto directamente como si
## se llegara de 6-boss). Usa su propio guardado (user://render_hub_final_reveal.json,
## se borra al terminar), nunca el del jugador. Las lineas importantes se cierran
## solas (EcoTextBox.pause_important falso) e Isak se coloca a mano.
##   01_llegada_pagina3.png      llegada a la pagina 3 (la de M6) tras vencer al Nodo Maestro
##   02_modo_avion_ranuras.png   Modo Avion que parpadea, notificaciones del borde y ranuras del candado
##   03_eco_recuerdos.png        Eco: «Tus recuerdos…»
##   04_piezas.png               pagina 1: las piezas de la foto parpadean
##   05_brillo.png               el brillo recorre la foto hasta la carpeta M3
##   06_espejo_sube.png          el espejo sube de la carpeta M3
##   07_espejo_flota.png         el espejo flota entre M2 y M3 con el reflejo de Isak
##   08_isak_optimizado.png      Isak Optimizado sale: «Siempre quise esto.»
##   09_eco_te_presento.png      Eco: «Te presento a quien vas a ser.»
##   10_notas.png                vuelve al espejo; Notas: «Guarda antes de cruzar…»
##   11_espejo_prompt.png        el espejo con la tecla del pulso (notificaciones tenues)
##   12_panel_espejo.png         panel del espejo (Entrar / Volver)
##   13_sin_guardar.png          «¿Seguro? Aún no has guardado.»
##   14_volteo.png               la pantalla se voltea al cruzar
## Necesita ventana (no funciona con --headless).
## Uso: Godot --fixed-fps 60 --path . -s tools/render_hub_final_reveal.gd [-- carpeta_salida]
extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var node: Node = Node.new()
	node.set_script(load("res://tools/render_hub_final_reveal_run.gd"))
	node.connect(&"finished", func(code: int) -> void: quit(code))
	root.add_child(node)
