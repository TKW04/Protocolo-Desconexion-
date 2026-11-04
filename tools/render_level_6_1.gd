## Capturas del 6-1 «Almacenamiento» (paso 8 de docs/propuesta-mundo-6.md §11, 2026-11-03): la escena del nivel con
## el Isak real y Eco (la esfera de siempre), Isak colocado en los momentos de cada tramo (no recorre el nivel: el bot
## de la nube es el paso 9). Una captura por sitio (<nn>_<nombre>.png, 1280x720). Sirven para revisar la legibilidad (tileset y fondo de La Nube, nodos, interruptores, copias y zonas).
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --path . -s tools/render_level_6_1.gd [-- carpeta_salida]   (por defecto user://level_6_1)
extends SceneTree

const DEFAULT_OUT: String = "user://level_6_1"
const TILE: float = 64.0
const SETTLE_FRAMES: int = 40
## (nombre, columna, fila de los pies, mirando a la derecha)
const SHOTS: Array = [
	["01_ingesta", 3, 148, true],
	["02_torres_copia", 15, 134, false],
	["03_popup", 13, 137, false],
	["04_torre_secreto", 18, 122, true],
	["05_subida_scroll", 12, 100, true],
	["06_parada_secreto_b", 13, 88, true],
	["07_descanso_sync", 7, 68, true],
	["08_ensenar_modo_avion", 13, 62, false],
	["09_practicar_alto", 10, 56, true],
	["10_combinar_copia_chat", 13, 50, false],
	["11_archivo_nodos", 19, 38, false],
	["12_secreto_c", 7, 32, false],
	["13_nodo_grande", 18, 26, false],
	["14_cierre", 10, 7, false],
	# 2026-11-04 (ajustes tras la prueba del usuario): el techo de encima se ve desde el piso mas alto del tramo, la
	# cima del Archivo con la Copia de Feed de tres rayos y el pasillo de la Copia de Notificacion de cerca.
	["15_techo_tramo3", 12, 44, true],
	["16_cima_techo", 10, 12, true],
	["17_copia_notificacion", 14, 125, false],
	# 2026-11-04 (segunda prueba): la torre baja pegada al nodo grande; de pie encima y mirandolo, el pulso de 96 px
	# le llega.
	["18_torre_nodo_grande", 12, 24, false],
]

var _out: String
var _ok: bool = true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ProjectSettings.globalize_path(DEFAULT_OUT)
	DirAccess.make_dir_recursive_absolute(_out)
	var state: Node = root.get_node(^"GameState")
	state.call(&"reset_progress")
	state.call(&"meet_ally", &"eco")
	for notice: StringName in [&"debug", &"laser", &"dash", &"combo", &"ground_pound", &"compress"]:
		state.call(&"mark_notice_seen", notice)
	for memory: StringName in [&"boss_w1_l1", &"boss_w2_l1", &"boss_w3_l1", &"boss_w4_l1", &"boss_w5_l1"]:
		state.call(&"obtain_memory", memory)
	var level: Node = (load("res://scenes/levels/6-1.tscn") as PackedScene).instantiate()
	root.add_child(level)
	var isak: Node2D = level.get_node(^"Isak")
	var eco: Node2D = (load("res://scripts/levels/eco_companion.gd") as GDScript).call(&"attach", isak, level)
	await _frames(SETTLE_FRAMES)
	for shot: Array in SHOTS:
		isak.global_position = Vector2((float(shot[1]) + 0.5) * TILE, (float(shot[2]) + 1.0) * TILE)
		isak.set(&"velocity", Vector2.ZERO)
		isak.call(&"snap_camera")
		if not bool(shot[3]):
			Input.action_press(&"move_left")
			await _frames(2)
			Input.action_release(&"move_left")
		eco.global_position = isak.global_position + Vector2(-48.0, -120.0)
		# Quinto campo (opcional): cuadros de espera.
		await _frames(int(shot[4]) if shot.size() > 4 else SETTLE_FRAMES)
		await _save("%s.png" % shot[0])
	quit(0 if _ok else 1)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _save(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var err: Error = image.save_png(_out.path_join(file_name))
	if err != OK:
		_ok = false
	print("render_level_6_1: %s (%s)" % [file_name, error_string(err)])
