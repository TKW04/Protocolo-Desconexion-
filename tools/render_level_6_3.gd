## Capturas del 6-3 «Núcleo» (paso 12 de docs/propuesta-mundo-6.md §11, 2026-11-03): la escena del nivel con el Isak
## real y Eco (la esfera de siempre), Isak colocado en los momentos de cada tramo (el recorrido lo hace el bot de la
## nube). Una captura por sitio (<nn>_<nombre>.png, 1280x720). Sirven para revisar la legibilidad (fotos de la
## galeria como plataformas, Copias de Tienda, cuentas regresivas, nodos, interruptores, estanterias, ranuras, el
## nodo grande, las cinco zonas remix con sus copias, los secretos y la sala del Protocolo).
## Necesita ventana (no funciona con --headless). Usa el guardado de herramientas.
## Uso: Godot --path . -s tools/render_level_6_3.gd [-- carpeta_salida]   (por defecto user://level_6_3)
extends SceneTree

const DEFAULT_OUT: String = "user://level_6_3"
const TILE: float = 64.0
const SETTLE_FRAMES: int = 40
## (nombre, columna, fila de los pies, mirando a la derecha)
const SHOTS: Array = [
	["01_galeria_entrada", 8, 12, true],
	["02_cuenta_regresiva", 26, 12, true],
	["03_copia_tienda", 39, 12, true],
	["04_foso_galeria", 56, 12, true],
	["05_sesion_banda_a", 83, 12, true],
	["06_banda_b_sesion", 75, 7, false],
	["07_banda_c_copia_tienda", 58, 3, true],
	["08_sismo_estanterias", 157, 7, false],
	["09_sesion_entre_ofertas", 132, 7, false],
	["10_secreto_b_ranura", 110, 7, false],
	["11_ranura_entre_nodos", 119, 12, true],
	["12_nodo_grande", 134, 12, true],
	["13_zona_m1_notificacion", 188, 12, true],
	["14_zona_m2_copia_feed", 209, 3, true],
	["15_zona_m3_vitrina", 236, 12, true],
	["16_zona_m4_chat", 257, 12, true],
	["17_secreto_a", 292, 7, true],
	["18_cierre_protocolo", 313, 12, true],
	# La ultima: la linea importante de Eco pausa el juego (la camara se queda donde estaba).
	["19_linea_de_eco", 308, 12, true],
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
	var level: Node = (load("res://scenes/levels/6-3.tscn") as PackedScene).instantiate()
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
	print("render_level_6_3: %s (%s)" % [file_name, error_string(err)])
