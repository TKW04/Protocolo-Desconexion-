## Lanzador del bot de La Nube (Mundo 6; paso 9 de docs/propuesta-mundo-6.md; logica en tools/cloud_bot.gd, que
## extiende tools/mall_bot.gd, tools/chat_bot.gd, tools/gallery_bot.gd, tools/dnd_bot.gd y tools/tower_bot.gd). Sigue
## el camino que exporta tools/validate_level.py (formato isak-path/1: pasos airplane, close_session,
## disconnect_node y wait_scroll incluidos) con la fisica real y las acciones del Input Map.
## Uso (rapido, sin ventana; codigo 0 si completa el nivel y vuelve al hub sin morir, sin golpes —tampoco de la onda
## de los nodos de servidor—, sin tocar el borde del scroll y con la duracion entre el 40 y el 55 % del objetivo;
## 1 si no):
##   Godot --headless --fixed-fps 60 --path . -s tools/play_cloud_bot.gd
##        [-- --level 6-1|<sala>_test] [--path <camino.json>] [--verbose] [--shots <carpeta>]
## Sin --path el bot exporta el camino con el validador. Con ventana: quita --headless.
extends SceneTree

const BOT_SCRIPT: String = "res://tools/cloud_bot.gd"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var bot: Node = Node.new()
	bot.set_script(load(BOT_SCRIPT))
	bot.connect(&"finished", func(code: int) -> void: quit(code))
	root.add_child(bot)
