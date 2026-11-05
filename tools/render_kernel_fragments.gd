## Capturas a 1:1 (1280x720) de los fragmentos del mensaje sellado (tanda K2 de
## docs/propuesta-kernel.md §4, pasos 13-14, 2026-11-04) con el flujo real
## (scenes/main.tscn) y un guardado propio (user://render_kernel_fragments_save.json,
## se borra al terminar). Caché completo y rollback de fin de vuelta a Kernel.
##   01_fragmento_1_1k_borde.png  el trozo de sobre en el «Sector dañado» del 1-1k con
##                                las franjas del borde de la pantalla (Isak cerca)
##   02_fragmento_aviso.png       al recogerlo: «Fragmento recuperado: ???.» y la linea de Isak
##   03_panel_m1_fragmento.png    panel de M1 en Kernel: « - Fragmento ?» en el 1-1
##   04_notas_mensaje_perdido.png Notas, carpeta de La Nube: «Mensaje perdido · Fragmentos: 1/6»
##   05_notas_ficha_tapada.png    ficha del fragmento, tapada
##   06_reunion_trozos.png        con los seis: los trozos vuelan de Notas al centro
##   07_reunion_sobre_eco.png     el sobre entero y Eco, que intenta guardarlo
##   08_notas_recompuesto.png     Notas: «Mensaje recompuesto»
## Necesita ventana (no funciona con --headless) y --fixed-fps 60.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_kernel_fragments.gd [-- carpeta_salida]
extends SceneTree

const MAIN_SCENE: String = "res://scenes/main.tscn"
const HUB_SCENE: String = "res://scenes/hub/hub.tscn"
const DEFAULT_OUT: String = "user://kernel_fragments"
const SAVE_PATH: String = "user://render_kernel_fragments_save.json"
const TILE: float = 64.0
const SEALED: StringName = &"msg_6_boss"
const ALBUM_SCRIPT: String = "res://scripts/hub/notas_album.gd"
const CATALOG_SCRIPT: String = "res://scripts/autoload/memory_catalog.gd"

var _ok: bool = true
var _state: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_state = root.get_node(^"GameState")
	_to_kernel()
	# (1) y (2): el fragmento en el 1-1k.
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	main.set(&"start_level_id", "1-1k")
	root.add_child(main)
	var isak: Node2D = main.call(&"get_isak")
	await _wait(func() -> bool: return not paused and not isak.call(&"is_warping"), 60 * 30)
	await _frames(30)
	var level: Node = main.call(&"get_level")
	var pickup: Node = level.get_node_or_null(^"Objects/fragmento_1")
	_check(pickup != null, "no esta el fragmento del 1-1k")
	isak.global_position = Vector2(197.5 * TILE, 10.0 * TILE)
	isak.set(&"velocity", Vector2.ZERO)
	await _frames(120)
	await _save(out_dir, "01_fragmento_1_1k_borde.png")
	if pickup != null:
		_check(bool(pickup.call(&"collect")), "no se recoge")
	await _frames(30)
	await _save(out_dir, "02_fragmento_aviso.png")
	main.queue_free()
	await _frames(4)
	# (3): panel de M1 con el fragmento pendiente (el guardado no lo tiene).
	var frags: Array = _fragments()
	_state.memories.erase(frags[0])
	for suffix: String in ["1k", "2k", "3k", "bossk"]:
		_state.call(&"mark_level_completed", StringName("1-" + suffix))
	var hub: Node = await _open_hub()
	isak = hub.call(&"get_isak")
	var m1: Node2D = hub.call(&"get_folder", &"m1")
	isak.global_position = Vector2(m1.position.x + 64.0, float(hub.call(&"get_shelf_top_y")))
	isak.set(&"velocity", Vector2.ZERO)
	await _frames(40)
	_check(bool(m1.call(&"open", isak)), "M1 no se abre")
	await _frames(20)
	await _save(out_dir, "03_panel_m1_fragmento.png")
	m1.call(&"close", true)
	# (4) y (5): Notas con un fragmento.
	_state.call(&"obtain_memory", frags[0])
	var album = (load(ALBUM_SCRIPT) as GDScript).new()
	hub.add_child(album)
	album.open()
	album.skip_input_delay()
	_check(bool(album.call(&"open_folder", 6)), "La Nube no esta visitada")
	album.set_tab("memory")
	album.move(0, 1)
	await _frames(10)
	await _save(out_dir, "04_notas_mensaje_perdido.png")
	var entries: Array = album.get_entries().duplicate()
	for i: int in entries.size():
		if entries[i]["id"] == frags[0]:
			album.select_cell(i)
	album.confirm()
	await _frames(10)
	await _save(out_dir, "05_notas_ficha_tapada.png")
	album.queue_free()
	hub.free()
	# (6)-(8): los seis y la reunion.
	for id: StringName in frags:
		_state.call(&"obtain_memory", id)
	hub = await _open_hub(false)
	var reunion: Node2D = hub.call(&"get_fragment_reunion")
	_check(reunion != null, "sin reunion")
	await _wait(func() -> bool: return reunion != null and bool(reunion.call(&"is_running")), 60 * 10)
	await _frames(40)
	await _save(out_dir, "06_reunion_trozos.png")
	await _wait(func() -> bool: return reunion.call(&"get_whole") != null, 60 * 10)
	var box: Node = hub.call(&"get_text_box")
	await _frames(20)
	box.call(&"finish_typing")
	box.call(&"confirm")
	await _frames(20)
	box.call(&"finish_typing")
	await _frames(10)
	await _save(out_dir, "07_reunion_sobre_eco.png")
	for i: int in 60:
		await _close_lines(box)
		if bool(reunion.call(&"is_done")):
			break
		await _frames(5)
	album = (load(ALBUM_SCRIPT) as GDScript).new()
	hub.add_child(album)
	album.open()
	album.skip_input_delay()
	album.open_folder(6)
	album.set_tab("memory")
	album.move(0, 1)
	await _frames(10)
	await _save(out_dir, "08_notas_recompuesto.png")
	hub.free()
	SaveFile.delete(SAVE_PATH)
	print("render_kernel_fragments: %s" % ("OK" if _ok else "con errores"))
	quit(0 if _ok else 1)


func _fragments() -> Array:
	return (load(CATALOG_SCRIPT) as GDScript).call(&"shared").fragments_of(SEALED)


func _to_kernel() -> void:
	_state.call(&"use_save_path", SAVE_PATH, true)
	for ally: StringName in [&"eco", &"notas", &"calc"]:
		_state.call(&"meet_ally", ally)
	for ability: StringName in [&"pulse", &"laser", &"debug", &"dash", &"ground_pound", &"compress", &"combo"]:
		_state.call(&"obtain_ability", ability)
		_state.call(&"mark_notice_seen", ability)
	_state.call(&"install_hub_upgrade", &"hub_update_4_6")
	var help: Object = load("res://scripts/levels/help_catalog.gd").call(&"shared")
	for id: StringName in help.call(&"ids"):
		_state.call(&"learn_help", id)
	var catalog: Object = (load(CATALOG_SCRIPT) as GDScript).call(&"shared")
	for id: StringName in catalog.call(&"ids"):
		if not bool(catalog.call(&"is_fragment", id)):
			_state.call(&"obtain_memory", id)
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			_state.call(&"mark_level_completed", StringName("%d-%s" % [n, suffix]))
	_state.call(&"save_game")
	_state.call(&"apply_rollback", &"final_boss")
	_state.call(&"recover_trash")
	_state.seen_notices[&"kernel_intro"] = true


func _open_hub(close_lines: bool = true) -> Node:
	var hub: Node = (load(HUB_SCENE) as PackedScene).instantiate()
	root.add_child(hub)
	_check(await _wait(func() -> bool: return hub.call(&"has_arrived")), "Isak no llega")
	if close_lines:
		await _close_lines(hub.call(&"get_text_box"))
	return hub


func _close_lines(box: Node) -> void:
	for i: int in 40:
		await _frames(2)
		if not bool(box.call(&"is_showing")):
			return
		box.call(&"finish_typing")
		box.call(&"confirm")
		box.call(&"advance", 30.0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_ok = false
		push_error("render_kernel_fragments: " + msg)


func _wait(cond: Callable, max_frames: int = 60 * 10) -> bool:
	for i: int in max_frames:
		if cond.call():
			return true
		await process_frame
	return bool(cond.call())


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _save(out_dir: String, file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir.path_join(file_name)
	var err: Error = root.get_texture().get_image().save_png(path)
	print("render_kernel_fragments: %s (%s)" % [path, error_string(err)])
