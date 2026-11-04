## Logica de tools/render_hub_final_reveal.gd (un Node: asi puede nombrar las clases del juego).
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
## Lanzador: Godot --fixed-fps 60 --path . -s tools/render_hub_final_reveal.gd [-- carpeta_salida]
extends Node

const SCENE: String = "res://scenes/hub/hub.tscn"
const DEFAULT_OUT: String = "user://hub_final_reveal"
const SAVE_PATH: String = "user://render_hub_final_reveal.json"
const TILE: float = 64.0

var _ok: bool = true


signal finished(code: int)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var state: Node = get_node(^"/root/GameState")
	state.call(&"use_save_path", SAVE_PATH, true)
	state.call(&"reset_progress")
	for ally: StringName in [&"eco", &"notas", &"calc", &"linterna"]:
		state.call(&"meet_ally", ally)
	for ability: StringName in [&"pulse", &"laser", &"debug", &"dash", &"ground_pound", &"compress", &"combo"]:
		state.call(&"obtain_ability", ability)
	for id: StringName in [&"1-1", &"1-2", &"1-3", &"1-boss", &"2-1", &"2-2", &"2-3", &"2-boss", &"3-1", &"3-2",
			&"3-3", &"3-boss"]:
		state.call(&"mark_level_completed", id)
	state.call(&"install_hub_upgrade", &"hub_update_4_6")
	for id: StringName in [&"4-1", &"4-2", &"4-3", &"4-boss", &"5-1", &"5-2", &"5-3", &"5-boss", &"6-1", &"6-2",
			&"6-3", &"6-boss"]:
		state.call(&"mark_level_completed", id)
	for n: int in [1, 2, 3, 4, 5]:
		state.call(&"obtain_memory", StringName("boss_w%d_l1" % n))
	state.call(&"obtain_memory", &"msg_6_boss")
	EcoTextBox.pause_important = false
	HubFinalReveal.reset_session()
	var hub: HubRoom = (load(SCENE) as PackedScene).instantiate() as HubRoom
	hub.arrived_from_level = "6-boss"
	get_tree().root.add_child(hub)
	_check(await _wait(func() -> bool: return hub.has_arrived()), "Isak no llega")
	var reveal: HubFinalReveal = hub.get_final_reveal()
	_check(reveal != null and reveal.long_version, "sin la secuencia larga")
	await _frames(20)
	await _save(out_dir, "01_llegada_pagina3.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.BLINK), "sin parpadeo")
	await _frames(40)
	await _save(out_dir, "02_modo_avion_ranuras.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.LINE_MEMORIES), "sin la linea")
	await _frames(70)
	await _save(out_dir, "03_eco_recuerdos.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.TO_PAGE_1, 60 * 15), "no libera")
	hub.slide_to_page(1)
	hub.finish_page_slide()
	var isak: Isak = hub.get_isak()
	isak.global_position = Vector2(5.5 * TILE, hub.get_floor_y())
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.PIECES), "sin piezas")
	await _frames(70)
	await _save(out_dir, "04_piezas.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.SWEEP), "sin brillo")
	await _frames(30)
	await _save(out_dir, "05_brillo.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.RISE), "sin subida")
	await _frames(40)
	await _save(out_dir, "06_espejo_sube.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.WAIT_APPROACH), "no flota")
	await _frames(30)
	await _save(out_dir, "07_espejo_flota.png")
	isak.global_position = Vector2(reveal.get_mirror_center().x + 3.5 * TILE, hub.get_floor_y())
	isak.facing = -1.0
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.LINE_OPTIMIZED), "no sale")
	await _frames(50)
	await _save(out_dir, "08_isak_optimizado.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.LINE_PRESENT, 60 * 15), "sin Eco")
	await _frames(70)
	await _save(out_dir, "09_eco_te_presento.png")
	_check(await _wait(func() -> bool: return reveal.get_step() == HubFinalReveal.Step.LINE_NOTAS, 60 * 15), "sin Notas")
	await _frames(70)
	await _save(out_dir, "10_notas.png")
	_check(await _wait(func() -> bool: return reveal.is_done(), 60 * 15), "no termina")
	isak.global_position = Vector2(reveal.get_mirror_center().x, hub.get_floor_y())
	await _frames(40)
	await _save(out_dir, "11_espejo_prompt.png")
	var mirror: MirrorPortal = hub.get_final_mirror()
	hub.level_handler = func(_id: StringName) -> void: pass
	_check(mirror.open(isak), "el espejo no se abre")
	var panel := mirror.get_panel() as MirrorPanel
	panel.skip_input_delay()
	await _frames(20)
	await _save(out_dir, "12_panel_espejo.png")
	panel.confirm()
	await _frames(10)
	await _save(out_dir, "13_sin_guardar.png")
	panel.confirm()
	var flip: MirrorFlip = hub.get_mirror_flip()
	_check(flip != null, "sin volteo")
	if flip != null:
		flip.auto_process = false
		flip.advance(0.13)
	await _frames(4)
	await _save(out_dir, "14_volteo.png")
	EcoTextBox.pause_important = true
	hub.queue_free()
	SaveFile.delete(SAVE_PATH)
	print("render_hub_final_reveal: %s" % ("OK" if _ok else "FALLO"))
	finished.emit(0 if _ok else 1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_ok = false
		push_error("render_hub_final_reveal: " + msg)


func _wait(cond: Callable, max_frames: int = 60 * 10) -> bool:
	for i: int in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _save(out_dir: String, file_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir.path_join(file_name)
	var err: Error = get_tree().root.get_texture().get_image().save_png(path)
	print("render_hub_final_reveal: %s (%s)" % [path, error_string(err)])
