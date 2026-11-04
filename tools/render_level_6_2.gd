## Capturas del 6-2 «Red» (paso 11 de docs/propuesta-mundo-6.md §11, 2026-11-03): la escena del nivel con el Isak
## real y Eco (la esfera de siempre), Isak colocado en los momentos de cada tramo (el recorrido lo hace el bot de la
## nube). Una captura por sitio (<nn>_<nombre>.png, 1280x720). Sirven para revisar la legibilidad (bandas y capas de
## servidores, espejos, filtros, likes, nodos, interruptores, copias, ola, sombra y secretos).
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --path . -s tools/render_level_6_2.gd [-- carpeta_salida]   (por defecto user://level_6_2)
extends SceneTree

const DEFAULT_OUT: String = "user://level_6_2"
const TILE: float = 64.0
const SETTLE_FRAMES: int = 40
## (nombre, columna, fila de los pies, mirando a la derecha)
const SHOTS: Array = [
	["01_enrutador", 3, 12, true],
	["02_cables_espejo", 33, 12, true],
	["03_puente_pinchos", 38, 11, true],
	["04_banda_b_marco", 53, 7, false],
	["05_banda_c_sesion", 35, 3, true],
	["06_publicacion_likes", 96, 12, true],
	["07_filtro_nodo", 113, 12, true],
	["08_copia_vitrina", 121, 12, true],
	["09_secreto_c_filtro", 140, 7, true],
	["10_visto_copia_chat", 158, 12, true],
	["11_modo_avion_sesion", 187, 12, true],
	["12_sombra_puertas", 232, 12, true],
	["13_secreto_a", 284, 7, true],
	["14_banda_c_foso", 236, 3, true],
	["15_cierre", 294, 12, true],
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
	var level: Node = (load("res://scenes/levels/6-2.tscn") as PackedScene).instantiate()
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
		await _frames(SETTLE_FRAMES)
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
	print("render_level_6_2: %s (%s)" % [file_name, error_string(err)])
