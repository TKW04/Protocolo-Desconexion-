## Capturas a 1:1 (1280x720) del hub en Kernel (paso 2 de docs/propuesta-kernel.md
## §1.2-§1.3, 2026-11-04; scenes/hub/hub.tscn abierto directamente). Usa su propio
## guardado (user://render_hub_kernel_save.json, se borra al terminar). Caché
## completo y rollback de fin de vuelta a Kernel.
##   01_kernel_papelera_llena.png  llegada a Kernel con la Papelera llena
##   02_kernel_rafaga_m1.png       al recuperar la Papelera: rafaga de glitch en M1
##   03_kernel_m1_extrana.png      M1 «extraña» con Isak en su repisa
##   04_kernel_m2_sin_senal.png    M2 desactivada: «Sin señal» + «Completa el mundo anterior»
##   05_kernel_panel_m1.png        panel de M1: «Notif▒cacio▒es» y las filas de Kernel
##   06_kernel_m1_estable.png      M1 estable (1-bossk vencido) y M2 extraña
## Necesita ventana (no funciona con --headless) y --fixed-fps 60.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_hub_kernel.gd [-- carpeta_salida]
extends SceneTree

const SCENE: String = "res://scenes/hub/hub.tscn"
const DEFAULT_OUT: String = "user://hub_kernel"
const SAVE_PATH: String = "user://render_hub_kernel_save.json"

var _ok: bool = true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var state: Node = root.get_node(^"GameState")
	state.call(&"use_save_path", SAVE_PATH, true)
	for ally: StringName in [&"eco", &"notas", &"calc"]:
		state.call(&"meet_ally", ally)
	for ability: StringName in [&"pulse", &"laser", &"debug", &"dash", &"ground_pound", &"compress", &"combo"]:
		state.call(&"obtain_ability", ability)
	state.call(&"install_hub_upgrade", &"hub_update_4_6")
	for n: int in range(1, 7):
		for suffix: String in ["1", "2", "3", "boss"]:
			state.call(&"mark_level_completed", StringName("%d-%s" % [n, suffix]))
	state.call(&"save_game")
	state.call(&"apply_rollback", &"final_boss")
	var hub: Node = await _open()
	var isak: Node2D = hub.call(&"get_isak")
	await _save(out_dir, "01_kernel_papelera_llena.png")
	_check(bool(state.call(&"recover_trash")), "la Papelera no se recupera")
	await _frames(12)
	await _save(out_dir, "02_kernel_rafaga_m1.png")
	var intro: Node = hub.call(&"get_kernel_intro")
	for i: int in 120:
		await _close_lines(hub.call(&"get_text_box"))
		if intro == null or bool(intro.call(&"is_done")):
			break
		await _frames(5)
	await _close_lines(hub.call(&"get_text_box"))
	await _frames(60)
	await _stand_on(hub, isak, &"m1")
	await _save(out_dir, "03_kernel_m1_extrana.png")
	await _stand_on(hub, isak, &"m2")
	var m2: Node = hub.call(&"get_folder", &"m2")
	_check(String(m2.call(&"get_locked_hint_text")) == "Sin señal", "M2 sin «Sin señal»")
	await _save(out_dir, "04_kernel_m2_sin_senal.png")
	var m1: Node = await _stand_on(hub, isak, &"m1")
	_check(bool(m1.call(&"open", isak)), "M1 no se abre")
	await _frames(20)
	await _save(out_dir, "05_kernel_panel_m1.png")
	m1.call(&"close", true)
	hub.free()
	for suffix: String in ["1k", "2k", "3k", "bossk"]:
		state.call(&"mark_level_completed", StringName("1-" + suffix))
	hub = await _open()
	isak = hub.call(&"get_isak")
	await _frames(30)
	await _save(out_dir, "06_kernel_m1_estable.png")
	hub.free()
	SaveFile.delete(SAVE_PATH)
	quit(0 if _ok else 1)


func _stand_on(hub: Node, isak: Node2D, id: StringName, dx: float = 64.0) -> Node:
	var folder: Node2D = hub.call(&"get_folder", id)
	isak.global_position = Vector2(folder.position.x + dx, float(hub.call(&"get_shelf_top_y")))
	isak.set(&"velocity", Vector2.ZERO)
	await _frames(6)
	hub.call(&"finish_page_slide")
	await _frames(40)
	return folder


func _close_lines(box: Node) -> void:
	for i: int in 40:
		await _frames(2)
		if not bool(box.call(&"is_showing")):
			return
		box.call(&"finish_typing")
		box.call(&"confirm")
		box.call(&"advance", 30.0)


func _open() -> Node:
	var hub: Node = (load(SCENE) as PackedScene).instantiate()
	root.add_child(hub)
	_check(await _wait(func() -> bool: return hub.call(&"has_arrived")), "Isak no llega")
	await _close_lines(hub.call(&"get_text_box"))
	return hub


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_ok = false
		push_error("render_hub_kernel: " + msg)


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
	print("render_hub_kernel: %s (%s)" % [path, error_string(err)])
