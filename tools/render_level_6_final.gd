## Capturas de la pelea con el jefe final Isak Optimizado en Caché (arena 6-final;
## paso 24 de docs/propuesta-mundo-6.md §11, 2026-11-04). Extiende el bot del jefe
## final (tools/final_bot.gd, perfil ideal): pelea real con el Isak real y el Input
## Map, y este nodo captura la primera vez que pasa cada momento:
##   01_intro                 llegada al cuarto: la copia y la linea de Eco
##   02_fase1_aviso_dash      fase 1 «Duelo»: aviso del dash (linea en el suelo) y la pista de la voz de Isak
##   03_fase1_filo            Filo a la altura de la cama (aviso de su franja)
##   04_fase1_sismo           aviso del Sismo (todo el suelo)
##   05_fase1_recalculando    «RECALCULANDO»: la copia quieta, el rotulo y los tres segmentos
##   06_fase1_aturdida        aturdida tras el pulso («ATURDIDA» y su cuenta) y el laser
##   07_fase2_cables          fase 2 «Cables»: con el Debug, los cables a los conectores
##   08_fase2_cama            golpe al suelo sobre la cama (conector de la cama)
##   09_fase2_ventana         laser desde la estanteria a la ventana
##   10_fase2_armario         pulso de pie en el armario
##   11_fase2_escritorio      comprimido bajo el escritorio
##   12_fase3_router          fase 3 «Detenerse»: el router parpadea (flecha)
##   13_fase3_zona            zona sin señal del router con Isak dentro (anillo)
##   14_fase3_vacio           la serie al vacio: la copia ataca fuera de la zona
##   15_fase3_portatil        el portatil en Modo Avion
##   16_fase3_celular         el celular sobre la cama (la luz del cuarto)
##   17_de_rodillas           la copia cae de rodillas, pixelandose
##   18_sin_cobertura         panel «Recuerdo recuperado: Sin cobertura»
##   19_escape                la copia vuelve al espejo: «Todavía no. Te restauro.»
##   20_espejo_roto           el espejo roto y Eco: «Restaurando copia de seguridad…»
##   21_hub_kernel            hub en Kernel: la linea de Eco, la Papelera y los trozos del espejo
## Con --headless no hay imagen (solo lista). Uso (con ventana):
##   Godot --fixed-fps 60 --path . -s tools/render_level_6_final.gd -- [--out <carpeta>]
## (por defecto assets/levels_preview/6-final/).
extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = ProjectSettings.globalize_path("res://assets/levels_preview/6-final")
	var at: int = args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	var bot: Node = Node.new()
	bot.set_script(load("res://tools/render_level_6_final_bot.gd"))
	bot.set(&"shots_dir", out)
	bot.connect(&"finished", func(code: int) -> void:
		print("render_level_6_final: %s" % ", ".join(bot.call(&"taken_shots")))
		quit(code))
	root.add_child(bot)
