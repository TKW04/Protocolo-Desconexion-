## Lanzador del bot de Kernel (tanda K1 de docs/propuesta-kernel.md; logica en tools/kernel_bot.gd, que extiende
## tools/cloud_bot.gd y toda su cadena). Sigue el camino que exporta tools/validate_level.py con la fisica real y las
## acciones del Input Map, con el progreso de quien llega a Kernel tras el rollback de fin de Caché.
## Uso (sin ventana; codigo 0 si completa el nivel y vuelve al hub sin morir, sin golpes y con la duracion entre el
## 40 y el 55 % del objetivo; 1 si no):
##   Godot --headless --fixed-fps 60 --path . -s tools/play_kernel_bot.gd
##        [-- --level 1-1k|1-2k|1-3k|2-1k|2-2k|2-3k|3-1k|3-2k|3-3k|4-1k|4-2k|4-3k|5-1k|5-2k|5-3k|6-1k|6-2k|6-3k] [--path <camino.json>] [--verbose] [--shots <carpeta>] [--max-s <s>]
## Sin --path el bot exporta el camino con el validador. Con ventana: quita --headless.
## Tope de tiempo (tanda K7): si no termina en el objetivo del nivel + 60 s de cuadros (o --max-s), falla limpio con
## un mensaje (codigo 1).
extends SceneTree

const BOT_SCRIPT: String = "res://tools/kernel_bot.gd"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var bot: Node = Node.new()
	bot.set_script(load(BOT_SCRIPT))
	bot.connect(&"finished", func(code: int) -> void: quit(code))
	root.add_child(bot)
