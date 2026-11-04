## Lanzador de los bots de jefe: Alerta Mayor (paso 14 de
## docs/propuesta-jefe-alerta-mayor.md §6; logica en tools/boss_bot.gd),
## Autoplay (paso 19 de docs/propuesta-mundo-2.md §8; logica en
## tools/autoplay_bot.gd), La Curadora (paso 18 de docs/propuesta-mundo-3.md §8;
## logica en tools/curator_bot.gd), El Visto (paso 19 de docs/propuesta-mundo-4.md
## §8; logica en tools/seen_bot.gd) y El Vendedor (paso 19 de
## docs/propuesta-mundo-5.md §8; logica en tools/vendor_bot.gd). Pelea en la arena
## real (1-boss … 5-boss) con el Isak real y solo acciones del Input Map, vence y
## vuelve al hub.
## Uso (rapido, sin ventana; codigo 0 si el perfil cumple, 1 si no):
##   Godot --headless --fixed-fps 60 --path . -s tools/play_boss_bot.gd
##        [-- --boss alert_major|autoplay|curator|seen|vendor|master_node|isak_optimized] [--profile ideal|clumsy|idle] [--lap 1|2|3] [--verbose] [--trace]
## --boss: alert_major (por defecto, arena 1-boss), autoplay (arena 2-boss),
## curator (arena 3-boss), seen (arena 4-boss), vendor (arena 5-boss) o master_node (arena 6-boss,
## tools/master_node_bot.gd; paso 17 de docs/propuesta-mundo-6.md) o isak_optimized (el jefe final en
## Caché, arena 6-final, tools/final_bot.gd; paso 24: perfiles ideal, leave_zone e idle).
## --profile: ideal (por defecto, pelea limpia: vence sin morir), clumsy (torpe:
## validation_model del JSON del jefe; vence sin quedarse sin energia en una
## ventana) o idle (quieto: debe acabar en game over sin vencer).
## --lap: acceso 1 Caché (por defecto), 2 Kernel o 3 Raíz (GameState.lap).
## Con ventana: quita --headless.
extends SceneTree

const BOT_SCRIPTS: Dictionary = {
	"alert_major": "res://tools/boss_bot.gd",
	"autoplay": "res://tools/autoplay_bot.gd",
	"curator": "res://tools/curator_bot.gd",
	"seen": "res://tools/seen_bot.gd",
	"vendor": "res://tools/vendor_bot.gd",
	"master_node": "res://tools/master_node_bot.gd",
	"isak_optimized": "res://tools/final_bot.gd",
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var boss: String = "alert_major"
	var at: int = args.find("--boss")
	if at >= 0 and at + 1 < args.size():
		boss = args[at + 1]
	if not BOT_SCRIPTS.has(boss):
		print("play_boss_bot: jefe desconocido «%s» (alert_major, autoplay, curator, seen, vendor, master_node, isak_optimized)" % boss)
		quit(1)
		return
	var bot: Node = Node.new()
	bot.set_script(load(String(BOT_SCRIPTS[boss])))
	bot.connect(&"finished", func(code: int) -> void: quit(code))
	root.add_child(bot)
