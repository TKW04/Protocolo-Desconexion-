## Alerta Mayor, jefe del Mundo 1 (docs/propuesta-jefe-alerta-mayor.md; pasos
## 5-8 de §6, 2026-10-21). Un BossBase con tres fases; datos en
## data/bosses/alert_major.json (arena, phase1-3, laps, texts).
##
## - Llegada: con intro_on_arrival, cuando Isak termina de llegar por el vortice
##   sale la linea de intro (importante: pausa; texto PROPUESTO) y al cerrarla
##   empieza la fase 1 (start()).
## - Cuerpo: flota inflado (4 x 4 tiles) y baja desinflado (2 x 2) a los sitios
##   de la arena (arena.spots, celdas del nivel); el contador («99+», «66»...)
##   va encima con la fuente de textos. No es solido ni hace dano al tocarlo:
##   dañan sus ataques. El nucleo (WeakPoint, con el cuerpo desinflado como
##   cuerpo para la chispa gris) solo esta activo en las ventanas.
## - Fases: la vida es la de BossBase (3/3/3 en Caché). Al empezar cada fase se
##   activan los objetos del nivel con active_in_phase de esa fase (fase 3:
##   metronomo, plataformas que parpadean y campanas, con el compas y el
##   parpadeo de la vuelta: laps.<n>.phase3) y suena su linea (sin pausa).
## - Reaparicion por fase (BossBase.restart_phase): se borran sus ataques, los
##   cargadores vuelven a estar listos y la fase empieza de nuevo.
## - Golpe final: se borran los ataques, se paran el metronomo y las campanas,
##   las plataformas que parpadean quedan encendidas y se emite final_blow;
##   despues (defeat_sequence, paso 10) BossDefeat: congelacion, desarme en
##   pixeles (play_disarm, PixelBurst), recompensa (BossReward: capa Caché del
##   recuerdo, sin guardar), linea de derrota (say_line) y vortice al hub. Sin
##   rollback.
## Todo en tiempo del mundo (advance). Arte FINAL del cuerpo (paso 16,
## 2026-10-22): AlertMajorBody con las animaciones de AutoSprite (hover,
## inflate, descend, ascend, window, lunge_warn, lunge; seccion art del JSON);
## _refresh_art elige la animacion por estado y aplica el MISMO cuadro a la real
## y a las copias. El resto del arte (escudo, notificacion, «pop»...) es por
## script (tools/gen_boss_alert_major.py; definitivo, sin _placeholder desde el 2026-10-22). Ataques de cada
## fase: _phase1_* (paso 6), _phase2_* (paso 7) y _phase3_* (paso 8).
## VARIANTES DE KERNEL (2026-11-06; solo con kernel_variants, que pone el nivel 1-bossk): AlertMajorKernel
## (scripts/bosses/alert_major_kernel.gd) anade la mira de Aviso, las invocaciones, la cuarta fase «Modo
## Kernel» con la arena corrupta, y kernel_variants de su JSON cambia golpes, marca, ventanas y vuelo. Sin el
## flag (1-boss, tambien con --lap 2) nada de esto existe y todo va igual que antes.
class_name AlertMajor
extends BossBase

## Empieza un ataque (para el audio y el bot): spit, sweep, popup, burst,
## shield, split, launch.
signal attack_started(attack: StringName)
## El cuerpo cambia de movimiento (hover, descend, down, ascend...).
signal move_changed(move: StringName)
## Un lanzamiento de la fase 3 ha golpeado a Isak.
signal player_hit(amount: float)
## Golpe final (contador a 0): gancho del paso 10 (congelacion, desarme y
## recompensa con BossReward: BossDefeat).
signal final_blow
## El cuerpo se ha desarmado en pixeles (fase DISARM de BossDefeat).
signal disarmed

## Ayudas de Eco con Q (paso 12; data/help.json): por defecto de help_id (la
## seccion help de data/bosses/alert_major.json manda).
const HELP_BODY: StringName = &"alert_major"
const HELP_CORE: StringName = &"alert_major_core"
const HELP_BUBBLE: StringName = &"alert_major_bubble"
const HELP_POPUP: StringName = &"alert_major_popup"
const HELP_SHIELD: StringName = &"boss_popup_shield"
const HELP_SHOT: StringName = &"notification_shot"
const HELP_CLONE: StringName = &"alert_major_clone"

const WEAK_POINT_SCENE: PackedScene = preload("res://scenes/bosses/weak_point.tscn")
const BUBBLE_SCENE: PackedScene = preload("res://scenes/enemies/alert_bubble.tscn")
const BANNER_SCENE: PackedScene = preload("res://scenes/enemies/spam_banner.tscn")
const POPUP_SCENE: PackedScene = preload("res://scenes/levels/overlay_popup.tscn")

const MOVE_HOVER: StringName = &"hover"
const MOVE_DESCEND: StringName = &"descend"
const MOVE_DOWN: StringName = &"down"
const MOVE_ASCEND: StringName = &"ascend"
const MOVE_GONE: StringName = &"gone"
## Fase 3: el cuerpo lo mueven las rondas de copias (get_round_state).
const MOVE_CLONES: StringName = &"clones"

const ART_SHIELD: String = "alert_major_shield.png"

## Id del objeto en el nivel (params.id).
@export var object_id: StringName = &""
## Con Isak llegando por el vortice, espera a que termine y dice la intro.
@export var intro_on_arrival: bool = true
## Variantes de Kernel (kernel_variants de data/bosses/alert_major.json). La pone el nivel (params del
## objeto alert_major de 1-bossk); Caché, sin ella.
@export var kernel_variants: bool = false

var _arena: Dictionary = {}
var _texts: Dictionary = {}
var _lap: Dictionary = {}
var _tile: float = 64.0
var _move: StringName = MOVE_HOVER
var _move_time: float = 0.0
var _move_from: Vector2 = Vector2.ZERO
var _move_to: Vector2 = Vector2.ZERO
## Centro del cuerpo (global).
var _center: Vector2 = Vector2.ZERO
var _down: bool = false
var _inflated: bool = false
var _hover_dir: float = 1.0
var _body: AlertMajorBody
## Animacion del cuerpo que va por tiempo (hover, inflate, window) y su reloj
## (s del mundo): la comparten la real y las copias.
var _art_anim: StringName = &""
var _art_t: float = 0.0
var _label_dark: int = -1
var _label: Label
var _core: WeakPoint
## Contenedor de los ataques (top_level: coordenadas globales).
var _attacks: Node2D
var _intro_state: int = 0
var _defeat_seq: BossDefeat
var _music: BossMusic
var _burst: PixelBurst
var _textures: Dictionary = {}
## Avisos dibujados (flechas, lineas, contornos): {kind, id?, ...} en globales.
var _warnings: Array[Dictionary] = []
var _warn_layer: WarnLayer
# Fase 1.
var _bubbles: Array[AlertBubble] = []
var _banners: Dictionary = {}
var _round_spit_done: bool = false
var _spit_left: float = 0.0
var _spit_cooldown: float = 0.0
var _spit_targets: Array[StringName] = []
var _sweep_t: float = 0.0
var _sweep_index: int = 0
## Ronda de la fase 1 (cada bajada empieza otra): una Burbuja cuenta como
## neutralizada si se aturdio en esta ronda (meta stun_round) o esta derrotada.
var _round_id: int = 0
# Fase 2.
var _rng := RandomNumberGenerator.new()
## Pop-ups de la lluvia: {quarter, t, node} (node null mientras avisa).
var _popups: Array[Dictionary] = []
var _popup_t: float = 0.0
var _popup_button_lane: int = 0
var _burst_state: StringName = &""
var _burst_t: float = 0.0
var _burst_t_next: float = 0.0
var _burst_fired: int = 0
var _burst_dir: int = 1
var _burst_lane: String = "floor"
var _window_t: float = 0.0
var _perch_t: float = 0.0
var _perch_spot: StringName = &""
var _shield: OverlayPopup
# Fase 3.
var _rng3 := RandomNumberGenerator.new()
## Copias de la ronda en orden de lanzamiento: {spot, home, from, node} (node
## null = la real, que es el propio cuerpo del jefe).
var _copies: Array[Dictionary] = []
var _round: StringName = &""
var _round_t: float = 0.0
var _beats_seen: int = 0
var _launch_index: int = -1
var _launch_phase: StringName = &""
var _launch_target: Vector2 = Vector2.ZERO
## Kernel (null sin kernel_variants).
var _kernel: AlertMajorKernel


func _ready() -> void:
	if boss_id.is_empty():
		boss_id = &"alert_major"
	super._ready()
	var cfg: Dictionary = get_config()
	_arena = cfg.get("arena", {})
	_texts = cfg.get("texts", {})
	_tile = float(World1ObjectsConfig.tile_size())
	_lap = _lap_entry()
	_build()
	if kernel_variants:
		_setup_kernel()
	_center = get_hover_center(clampf(position.x / _tile + 2.0, _hover_x_min(), _hover_x_max()))
	_set_move(MOVE_HOVER)
	_apply_lap_settings.call_deferred()


func _physics_process(delta: float) -> void:
	if _intro_state == 0 and intro_on_arrival and not is_fighting() and not is_defeated():
		_poll_arrival()
	super._physics_process(delta)
	_art_t += WorldTime.scaled_delta(delta)
	_refresh_art()


# --- Consultas (HUD, bot y pruebas) ---

func get_move() -> StringName:
	return _move


func get_attack_state() -> StringName:
	return _round if get_phase() == 3 and is_fighting() else _move


func get_body_center() -> Vector2:
	return _center


## Encuadre de la arena (BossCamera, 2026-10-22): el cuerpo y, en la fase 3, las
## copias que siguen en pie.
func get_camera_focus_xs() -> PackedFloat32Array:
	var xs := PackedFloat32Array([_center.x])
	for clone: AlertMajorClone in get_clones():
		xs.append(clone.global_position.x)
	return xs


func is_down() -> bool:
	return _down


## Variantes de Kernel (null en Caché).
func get_kernel() -> AlertMajorKernel:
	return _kernel


## Seccion de kernel_variants (vacia sin el flag).
func kernel_section(key: String) -> Variant:
	if _kernel == null:
		return {}
	return (get_config().get("kernel_variants", {}) as Dictionary).get(key, {})


## Ventana de la fase `phase_index` (s del mundo): la de su fase o, con las variantes de Kernel, la suya.
func window_s_for(phase_index: int) -> float:
	var base: float = float(phase_data(phase_index).get("window_s", 5.0 if phase_index != 2 else 4.0))
	if _kernel == null:
		return base
	return float((kernel_section("window_s") as Dictionary).get(str(phase_index), base))


func get_core() -> WeakPoint:
	return _core


func get_counter_text() -> String:
	return _label.text


func get_attacks_root() -> Node2D:
	return _attacks


## Centro global de un sitio de la arena (arena.spots) con el cuerpo desinflado.
func get_spot_center(spot: StringName) -> Vector2:
	var s: Array = (_arena.get("spots", {}) as Dictionary).get(String(spot), [12.0, 10])
	var half: float = _down_size().y * 0.5
	return _to_global(Vector2(float(s[0]) * _tile, float(s[1]) * _tile - half))


## Centro global del cuerpo flotando en la columna (tiles) `x_tiles`.
func get_hover_center(x_tiles: float) -> Vector2:
	var hover: Dictionary = _arena.get("hover", {})
	return _to_global(Vector2(x_tiles * _tile, float(hover.get("y_tiles", 3.0)) * _tile))


## Valor de la vuelta actual (laps.<n>.<section>.<key> o laps.<n>.<key>).
func lap_value(key: String, fallback: Variant, section: String = "") -> Variant:
	var src: Dictionary = _lap
	if section != "":
		src = _lap.get(section, {})
	return src.get(key, fallback)


## Datos de una fase (phase1, phase2, phase3).
func phase_data(phase_index: int) -> Dictionary:
	return get_config().get("phase%d" % phase_index, {})


## Aviso de `frames` cuadros a anim_fps (s del mundo).
func frames_s(frames: Variant) -> float:
	return float(frames) / maxf(float(_arena.get("anim_fps", 12.0)), 1.0)



# --- Pelea ---

## Empieza la intro ya (sin esperar a la llegada).
func begin_intro() -> void:
	if _intro_state != 0:
		return
	var text: String = String(_texts.get("intro", ""))
	if text.is_empty():
		_intro_state = 2
		start()
		return
	_intro_state = 1
	_inflate(true)
	say_line(text, true, _on_intro_finished, &"intro")


func _on_phase_started(phase_index: int) -> void:
	_start_music()
	_clear_attacks()
	_apply_lap_settings()
	BossBase.apply_phase_nodes(_level_root(), phase_index)
	_down = false
	_set_core_enabled(false)
	_set_move(MOVE_HOVER)
	if _kernel != null:
		_kernel.phase_started(phase_index, _restarting)
	match phase_index:
		1:
			_phase1_start()
		2:
			_phase2_start()
		3:
			_set_move(MOVE_CLONES)
			_phase3_start()
	if phase_index > 1:
		var line: String = String((_texts.get("phase_lines", {}) as Dictionary).get(str(phase_index), ""))
		if _kernel != null and line.is_empty():
			line = String(((kernel_section("texts") as Dictionary).get("phase_lines", {}) as Dictionary).get(
				str(phase_index), ""))
		if not line.is_empty():
			say_line(line, false, Callable(), &"phase")
	_update_label()


func _on_phase_restarted(phase_index: int) -> void:
	for charger: Charger in _chargers():
		charger.make_ready()
	_restarting = true
	_on_phase_started(phase_index)
	_restarting = false


func _on_advance(dt: float) -> void:
	_advance_move(dt)
	if not is_fighting():
		return
	match get_phase():
		1:
			_phase1_advance(dt)
		2:
			_phase2_advance(dt)
		3:
			_phase3_advance(dt)
		4:
			if _kernel != null and _move == MOVE_HOVER:
				_kernel.phase4_step(dt)
	if _kernel != null and is_fighting():
		_kernel.advance(dt)
	if not _warnings.is_empty():
		_warn_layer.queue_redraw()


func _on_window_closed() -> void:
	match get_phase():
		1:
			_phase1_window_closed()
		2:
			_phase2_window_closed()
		3:
			_phase3_window_closed()
		4:
			_set_core_enabled(false)
			move_body_to(get_hover_center(_from_global(_center).x / _tile), false)


func _on_core_hit(_remaining_hits: int) -> void:
	_update_label()


func _on_defeated() -> void:
	_stop_music()
	# Las copias que quedan se descartan con su «pop», sin Burbujas.
	_free_copies(false)
	_clear_attacks(true)
	_round = &""
	if _kernel != null:
		_kernel.reset()
	for node: Node in BossBase.phase_nodes(_level_root()):
		if node is BlinkPlatform:
			(node as BlinkPlatform).hold_on()
		else:
			BossBase.set_phase_node_active(node, false)
	_set_core_enabled(false)
	_update_label()
	final_blow.emit()
	if defeat_sequence:
		_begin_defeat.call_deferred()


## Secuencia de derrota (paso 10 de Alerta Mayor): BossDefeat bajo el nivel.
func _begin_defeat() -> void:
	if _defeat_seq != null or not is_inside_tree():
		return
	var root: Node = _level_root()
	var id: String = (root as GeneratedLevel).level_id if root is GeneratedLevel else ""
	if id.is_empty():
		id = String(GameState.current_level)
	_defeat_seq = BossDefeat.begin(self, root, id)


## Secuencia de derrota en curso (null antes del golpe final o sin ella).
func get_defeat() -> BossDefeat:
	return _defeat_seq if _defeat_seq != null and is_instance_valid(_defeat_seq) else null




## Desarme en pixeles (BossDefeat, fase DISARM): el cuerpo y el contador se
## apagan y sus pixeles se sueltan (PixelBurst, defeat.pixels del JSON).
func play_disarm() -> PixelBurst:
	# El cuadro que se ve ahora (arte final: AlertMajorBody) se suelta en pixeles.
	var tex: Texture2D = _body.get_texture() if _body != null else null
	var at: Vector2 = _body.get_texture_center() if _body != null else _center
	var scale_px: float = _body.get_draw_scale() * float(_arena.get("draw_scale", 1.0)) if _body != null else 1.0
	var cfg: Dictionary = (get_config().get("defeat", {}) as Dictionary).get("pixels", {})
	_set_move(MOVE_GONE)
	_core.set_enabled(false)
	var root: Node = _level_root()
	_burst = PixelBurst.spawn(tex, at, scale_px, root if root != null else self, cfg)
	disarmed.emit()
	return _burst


## Desarme en curso (null si no hay).
func get_pixel_burst() -> PixelBurst:
	return _burst if _burst != null and is_instance_valid(_burst) else null


## help_id de la pieza `key` (body, core, bubble, popup, shield, shot, clone):
## seccion help de data/bosses/alert_major.json.
func help_id(key: String) -> StringName:
	var defaults: Dictionary = {"body": HELP_BODY, "core": HELP_CORE, "bubble": HELP_BUBBLE, "popup": HELP_POPUP,
		"shield": HELP_SHIELD, "shot": HELP_SHOT, "clone": HELP_CLONE}
	return StringName(String((get_config().get("help", {}) as Dictionary).get(key, defaults.get(key, ""))))


# --- Musica (mus_boss1 mientras dura la pelea: BossMusic, ambience de audio) ---

func _start_music() -> void:
	if _music == null or not is_instance_valid(_music):
		_music = BossMusic.new()
		_music.name = "BossMusic"
		add_child(_music)


func _stop_music() -> void:
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
	_music = null


func get_music() -> BossMusic:
	return _music if _music != null and is_instance_valid(_music) else null


# --- Movimiento del cuerpo ---

## Empieza a moverse del centro actual a `to` (global) en descend_s / ascend_s; down: llega
## desinflado.
func move_body_to(to: Vector2, down: bool) -> void:
	_move_from = _center
	_move_to = to
	_set_move(MOVE_DESCEND if down else MOVE_ASCEND)


func _advance_move(dt: float) -> void:
	_move_time += dt
	match _move:
		MOVE_HOVER:
			var speed: float = float((_arena.get("hover", {}) as Dictionary).get("speed_tiles_s", 1.5)) * _tile
			if _kernel != null:
				speed = float((get_config().get("kernel_variants", {}) as Dictionary).get("hover_speed_tiles_s", speed / _tile)) * _tile
			var x: float = _from_global(_center).x + _hover_dir * speed * dt
			var lo: float = _hover_x_min() * _tile
			var hi: float = _hover_x_max() * _tile
			if x >= hi:
				x = hi
				_hover_dir = -1.0
			elif x <= lo:
				x = lo
				_hover_dir = 1.0
			_center = _to_global(Vector2(x, _from_global(get_hover_center(0.0)).y))
		MOVE_DESCEND, MOVE_ASCEND:
			var down: bool = _move == MOVE_DESCEND
			var f: float = clampf(_move_time / maxf(_move_s(down), 0.001), 0.0, 1.0)
			_center = _move_from.lerp(_move_to, _move_ease(down, f))
			if f >= 1.0:
				_on_move_finished(_move)
	_place()


## Termina una bajada (queda abajo) o una subida (vuelve a flotar). Los jefes
## de cada fase reaccionan en _on_arrived.
func _on_move_finished(move: StringName) -> void:
	if move == MOVE_DESCEND:
		_set_move(MOVE_DOWN)
	else:
		_set_move(MOVE_HOVER)
	_on_arrived(move)


## Ha terminado de bajar (MOVE_DESCEND) o subir: lo que toque en cada fase.
func _on_arrived(move_done: StringName) -> void:
	if not is_fighting():
		return
	match get_phase():
		1:
			_phase1_arrived(move_done)
		2:
			_phase2_arrived(move_done)
		4:
			if move_done == MOVE_DESCEND:
				_set_core_enabled(true)
				open_window(window_s_for(4))
			elif _kernel != null:
				_kernel.phase4_resume()


func _set_move(move: StringName) -> void:
	_move = move
	_move_time = 0.0
	_down = move == MOVE_DOWN or move == MOVE_DESCEND
	if move != MOVE_DOWN:
		_set_core_enabled(false)
	_update_body()
	_place()
	move_changed.emit(move)


## Lo que tarda en bajar (`down`) o subir: arena.descend_s / arena.ascend_s
## (ritmo, 2026-10-21; antes un solo move_s de 0,6 s lineal).
func _move_s(down: bool) -> float:
	return float(_arena.get("descend_s" if down else "ascend_s", _arena.get("move_s", 0.6)))


## Fraccion del recorrido con la curva de arena.descend_ease / ascend_ease
## ("linear", "out_cubic": llega frenando; "in_out_cubic": arranca y frena suave).
func _move_ease(down: bool, f: float) -> float:
	return ease_named(String(_arena.get("descend_ease" if down else "ascend_ease", "linear")), f)


static func ease_named(curve: String, f: float) -> float:
	f = clampf(f, 0.0, 1.0)
	match curve:
		"out_cubic":
			return 1.0 - pow(1.0 - f, 3.0)
		"in_out_cubic":
			return 4.0 * f * f * f if f < 0.5 else 1.0 - pow(-2.0 * f + 2.0, 3.0) * 0.5
	return f


func _hover_x_min() -> float:
	return float((_arena.get("hover", {}) as Dictionary).get("x_min", 4.0))


func _hover_x_max() -> float:
	return float((_arena.get("hover", {}) as Dictionary).get("x_max", 20.0))


# --- Nucleo ---

func _set_core_enabled(enabled: bool) -> void:
	if _core != null:
		_core.set_enabled(enabled)
		_place()


# --- Interno ---

func _lap_entry() -> Dictionary:
	var lap: int = lap_override if lap_override > 0 else GameState.lap
	var laps: Dictionary = get_config().get("laps", {})
	return laps.get(str(lap), laps.get("1", {}))


## Ajustes de la vuelta: enfriamiento de los cargadores, compas de la fase 3 y
## parpadeo de sus plataformas.
func _apply_lap_settings() -> void:
	var cooldown: float = float(lap_value("charger_cooldown_s", -1.0))
	if cooldown > 0.0:
		for charger: Charger in _chargers():
			charger.cooldown_s = cooldown
	var p3: Dictionary = _lap.get("phase3", {})
	for node: Node in BossBase.phase_nodes(_level_root()):
		if node is RhythmZone and p3.has("tempo_steps_s"):
			(node as RhythmZone).tempo_steps_s = (p3["tempo_steps_s"] as Array).duplicate()
		elif node is BlinkPlatform and p3.has("blink_on_fraction"):
			(node as BlinkPlatform).on_fraction = float(p3["blink_on_fraction"])


func _to_global(p: Vector2) -> Vector2:
	var parent := get_parent() as Node2D
	return parent.to_global(p) if parent != null else p


func _from_global(p: Vector2) -> Vector2:
	var parent := get_parent() as Node2D
	return parent.to_local(p) if parent != null else p


func _up_size() -> Vector2:
	var s: Array = _arena.get("body_up_px", [256, 256])
	return Vector2(float(s[0]), float(s[1]))


func _down_size() -> Vector2:
	var s: Array = _arena.get("body_down_px", [128, 128])
	return Vector2(float(s[0]), float(s[1]))


func _texture(file_name: String) -> Texture2D:
	if not _textures.has(file_name):
		var path: String = String(_arena.get("art_dir", "res://assets/sprites/bosses/")) + file_name
		_textures[file_name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[file_name]


func _build() -> void:
	_body = AlertMajorBody.new()
	_body.name = "Body"
	_body.top_level = true
	add_child(_body)
	HelpCatalog.tag(_body, help_id("body"))
	_label = Label.new()
	_label.name = "Counter"
	_label.top_level = true
	var font := load(String(_arena.get("font", "res://assets/sprites/ui/text_font.fnt"))) as Font
	if font != null:
		_label.add_theme_font_override(&"font", font)
	_label.add_theme_font_size_override(&"font_size", int(_arena.get("font_size", 12)))
	_label.add_theme_color_override(&"font_color", Color.html(String(_arena.get("label_color", "#f2f4f8"))))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.size = Vector2(_tile * 2.0, 24.0)
	_label.scale = Vector2(2.0, 2.0)
	add_child(_label)
	_core = WEAK_POINT_SCENE.instantiate() as WeakPoint
	_core.name = "Core"
	_core.top_level = true
	add_child(_core)
	var size: Vector2 = _down_size()
	var off: Array = _arena.get("core_offset_px", [0, -56])
	var core_from_center := Vector2(float(off[0]), float(off[1]) + size.y * 0.5)
	_core.set_shell_rect(Rect2(-core_from_center - size * 0.5, size))
	HelpCatalog.tag(_core, help_id("core"))
	set_weak_point(_core)
	_core.set_enabled(false)
	_attacks = Node2D.new()
	_attacks.name = "Attacks"
	_attacks.top_level = true
	add_child(_attacks)
	_warn_layer = WarnLayer.new()
	_warn_layer.name = "Warnings"
	_warn_layer.top_level = true
	_warn_layer.z_index = 40
	_warn_layer.boss = self
	add_child(_warn_layer)
	# Rendimiento: la hoja de los pop-ups (fase 2) se carga con la arena, no en la pelea.
	OverlayPopup.preload_frames()


func _update_body() -> void:
	if _body == null:
		return
	var scale_px: float = float(_arena.get("draw_scale", 1.0))
	if _move == MOVE_GONE:
		_body.visible = false
		_label.visible = false
		return
	_body.visible = true
	_body.scale = Vector2(scale_px, scale_px)
	_refresh_art()


## Animacion del cuerpo segun el estado: [anim, fraccion (movimientos), por tiempo].
func _group_visual() -> Array:
	if get_phase() == 3 and is_fighting() and _round != &"":
		match _round:
			&"split":
				return [&"inflate", 0.0, true]
			&"descend":
				return [&"descend", _move_ease(true, clampf(_round_t / maxf(_move_s(true), 0.001), 0.0, 1.0)), false]
			&"ascend":
				return [&"ascend", _move_ease(false, clampf(_round_t / maxf(_move_s(false), 0.001), 0.0, 1.0)), false]
			_:
				return [&"window", 0.0, true]
	match _move:
		MOVE_DESCEND:
			return [&"descend", _move_ease(true, clampf(_move_time / maxf(_move_s(true), 0.001), 0.0, 1.0)), false]
		MOVE_ASCEND:
			return [&"ascend", _move_ease(false, clampf(_move_time / maxf(_move_s(false), 0.001), 0.0, 1.0)), false]
		MOVE_DOWN:
			return [&"window", 0.0, true]
	return [&"inflate" if _inflated else &"hover", 0.0, true]


## Aplica la animacion al cuerpo real y a las copias (el mismo cuadro: la copia
## es identica a la real). La que se lanza en la fase 3 (real o copia) muestra
## lunge_warn durante el aviso y lunge durante el lanzamiento, con su estela.
func _refresh_art() -> void:
	if _body == null or _move == MOVE_GONE:
		return
	# Fase 3 con las copias fuera: sin contador (delataria a la real; la barra
	# del jefe del HUD lo sigue enseñando).
	_label.visible = not (get_phase() == 3 and is_fighting() and _round != &"" and _round != &"split")
	var v: Array = _group_visual()
	var anim: StringName = v[0]
	if anim != _art_anim:
		_art_anim = anim
		_art_t = 0.0
	var frame: int = AlertMajorBody.frame_at_time(anim, _art_t) if bool(v[2]) \
		else AlertMajorBody.frame_at_fraction(anim, float(v[1]))
	var launching: int = _launch_index if _round == &"launch" and get_phase() == 3 else -1
	if _copies.is_empty() or get_phase() != 3:
		_body.show_frame(anim, frame, float(v[1]))
		return
	for i: int in _copies.size():
		var c: Dictionary = _copies[i]
		var node: Variant = c.get("node")
		var target: AlertMajorBody = _body if node == null else null
		if node != null and is_instance_valid(node):
			target = (node as AlertMajorClone).get_body()
		if target == null:
			continue
		if i == launching:
			_show_launch_frame(target, c)
		else:
			target.show_frame(anim, frame, float(v[1]))


func _show_launch_frame(target: AlertMajorBody, c: Dictionary) -> void:
	var p3: Dictionary = phase_data(3)
	var home: Vector2 = c.get("home", _center)
	match _launch_phase:
		&"warn":
			var f: float = clampf(_round_t / maxf(frames_s(p3.get("launch_warn_frames", 9)), 0.001), 0.0, 1.0)
			target.show_frame(&"lunge_warn", AlertMajorBody.frame_at_fraction(&"lunge_warn", f), f,
				_launch_target.x < home.x)
		&"lunge":
			var f: float = clampf(_round_t / maxf(float(p3.get("lunge_s", 0.3)), 0.001), 0.0, 1.0)
			var to: Vector2 = c.get("lunge_to", home)
			var dir: float = -1.0 if to.x < home.x else 1.0
			target.show_frame(&"lunge", AlertMajorBody.frame_at_fraction(&"lunge", f), f, dir < 0.0, dir)
		_:
			target.show_frame(&"window", AlertMajorBody.frame_at_time(&"window", _art_t))


func _place() -> void:
	if _body == null:
		return
	_body.global_position = _center
	# Arriba el contador va sobre la pastilla en blanco del badge (texto oscuro);
	# abajo, encima del cuerpo (claro).
	# Durante la bajada y la subida el cuerpo pasa de un tamano a otro: el contador
	# acompana a la pastilla con la misma fraccion (2026-10-22: al empezar a bajar
	# saltaba encima del badge y tocaba su borde superior).
	var up_off: Array = _arena.get("label_up_offset_px", [0, 0])
	var down_pos: Vector2 = _center + Vector2(-_tile * 2.0, -_down_size().y * 0.5 - 52.0)
	var up_pos: Vector2 = _center + Vector2(-_tile * 2.0 + float(up_off[0]), float(up_off[1]) - 24.0)
	var k: float = get_label_up_weight()
	_label.global_position = down_pos.lerp(up_pos, k).round()
	var dark: int = 1 if k >= 0.5 else 0
	if dark != _label_dark:
		_label_dark = dark
		_label.add_theme_color_override(&"font_color", Color.html(String(_arena.get(
			"label_up_color" if dark == 1 else "label_color", "#f2f4f8"))))
	var off: Array = _arena.get("core_offset_px", [0, -56])
	_core.global_position = _center + Vector2(float(off[0]), _down_size().y * 0.5 + float(off[1]))


## 1 = el contador va en la pastilla de arriba, 0 = encima del cuerpo abajo; en
## medio durante la bajada y la subida (fraccion del movimiento, con su curva).
func get_label_up_weight() -> float:
	match _move:
		MOVE_DESCEND:
			return 1.0 - _move_ease(true, clampf(_move_time / maxf(_move_s(true), 0.001), 0.0, 1.0))
		MOVE_ASCEND:
			return _move_ease(false, clampf(_move_time / maxf(_move_s(false), 0.001), 0.0, 1.0))
	return 0.0 if _down else 1.0


func _inflate(on: bool) -> void:
	_inflated = on
	_update_body()


func _update_label() -> void:
	if _label != null:
		_label.text = get_counter_label()


## Borra todos los ataques en curso (cambio de fase, reaparicion, golpe final).
func _clear_attacks(keep_clones: bool = false) -> void:
	_inflate(false)
	if not keep_clones:
		_copies.clear()
	_round = &""
	_clear_warnings()
	_bubbles.clear()
	_banners.clear()
	_popups.clear()
	_burst_state = &""
	_shield = null
	if _kernel != null:
		_kernel.reset()
	if _attacks == null:
		return
	for child: Node in _attacks.get_children():
		if keep_clones and child is AlertMajorClone:
			continue
		_attacks.remove_child(child)
		child.queue_free()


func _poll_arrival() -> void:
	var isak: Isak = find_isak()
	if isak == null:
		return
	if isak.is_warping() or isak.is_dead():
		return
	begin_intro()


func _on_intro_finished() -> void:
	_intro_state = 2
	_inflate(false)
	start()


# --- Avisos (telegrafiado: 9 cuadros, regla de 6-12) ---

func get_warnings() -> Array[Dictionary]:
	return _warnings


func _clear_warnings() -> void:
	_warnings.clear()
	if _warn_layer != null:
		_warn_layer.queue_redraw()


func _remove_warning(id: String) -> void:
	_warnings = _warnings.filter(func(w: Dictionary) -> bool: return String(w.get("id", "")) != id)
	_warn_layer.queue_redraw()


func _set_warning_line(id: String, from: Vector2, to: Vector2) -> void:
	for w: Dictionary in _warnings:
		if String(w.get("id", "")) == id:
			w["from"] = from
			w["to"] = to


## Capa de los avisos (arte provisional por codigo, colores de mundo1.gpl):
## arrow_down (flecha alerta que cae en un sitio), lane (flecha en el muro de
## entrada y linea discontinua por el carril), outline (contorno punteado
## banner_blanco donde saldra un pop-up) y line (linea alerta de un
## lanzamiento). Parpadean a anim_fps / 2.
class WarnLayer extends Node2D:
	var boss: AlertMajor
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += WorldTime.scaled_delta(delta)
		if boss != null and not boss.get_warnings().is_empty():
			queue_redraw()

	func _draw() -> void:
		if boss == null:
			return
		var cfg: Dictionary = boss.get_config().get("arena", {})
		var warn := Color.html(String(cfg.get("warn_color", "#ff4a2a")))
		var shade := Color.html(String(cfg.get("warn_shadow", "#a3221c")))
		var white := Color.html(String(cfg.get("outline_color", "#f2f4f8")))
		var on: bool = int(floor(_t * float(cfg.get("anim_fps", 12.0)) / 2.0)) % 2 == 0
		for w: Dictionary in boss.get_warnings():
			match String(w.get("kind", "")):
				"arrow_down":
					var at: Vector2 = w["at"]
					var c: Color = warn if on else shade
					draw_colored_polygon(PackedVector2Array([at + Vector2(-20, -40), at + Vector2(20, -40), at]), c)
					draw_rect(Rect2(at + Vector2(-6, -64), Vector2(12, 24)), c)
				"lane":
					var y: float = float(w["y"])
					var x0: float = float(w["x0"])
					var x1: float = float(w["x1"])
					var x: float = x0
					while x < x1 and on:
						draw_rect(Rect2(Vector2(x, y - 2.0), Vector2(16.0, 4.0)), warn)
						x += 32.0
					var e: float = float(w["entry"])
					var d: float = float(w["dir"])
					draw_colored_polygon(PackedVector2Array([Vector2(e, y - 20.0), Vector2(e, y + 20.0),
						Vector2(e + d * 32.0, y)]), warn if on else shade)
				"outline":
					var r: Rect2 = w["rect"]
					var step: float = 16.0
					if on:
						var xx: float = r.position.x
						while xx < r.end.x:
							draw_rect(Rect2(Vector2(xx, r.position.y), Vector2(8.0, 3.0)), white)
							draw_rect(Rect2(Vector2(xx, r.end.y - 3.0), Vector2(8.0, 3.0)), white)
							xx += step
						var yy: float = r.position.y
						while yy < r.end.y:
							draw_rect(Rect2(Vector2(r.position.x, yy), Vector2(3.0, 8.0)), white)
							draw_rect(Rect2(Vector2(r.end.x - 3.0, yy), Vector2(3.0, 8.0)), white)
							yy += step
				"line":
					if on:
						draw_dashed_line(w["from"], w["to"], warn, 4.0, 12.0)


# --- Fase 1 «99+»: Burbujas y barridos (paso 6, §2.5) ---

## Burbujas vivas de la fase 1 (sin reventar).
func get_bubbles() -> Array[AlertBubble]:
	var out: Array[AlertBubble] = []
	for b: AlertBubble in _bubbles:
		if is_instance_valid(b) and b.get_state() != AlertBubble.STATE_POPPED:
			out.append(b)
	return out


## Banners de la fase 1 por carril ({"floor": SpamBanner, "high": SpamBanner}).
func get_banners() -> Dictionary:
	return _banners


## Escupiendo Burbujas: segundos del mundo de aviso que quedan (0 si no).
func get_spit_left() -> float:
	return _spit_left


## Las Burbujas de la ronda ya salieron y ninguna viva patrulla (todas aturdidas o
## derrotadas a la vez): el jefe puede bajar.
func are_bubbles_neutralized() -> bool:
	if not _round_spit_done:
		return false
	for b: AlertBubble in get_bubbles():
		if not b.is_stunned() or int(b.get_meta(&"stun_round", -1)) != _round_id:
			return false
	return true


## Fuerza un barrido del carril `lane` (pruebas y bot). Falso si ese banner ya barre.
func trigger_sweep(lane: String) -> bool:
	var banner := _banners.get(lane) as SpamBanner
	if banner == null or not banner.trigger():
		return false
	attack_started.emit(&"sweep")
	return true


func _phase1_start() -> void:
	var p1: Dictionary = phase_data(1)
	_bubbles.clear()
	_round_id += 1
	_round_spit_done = false
	_spit_left = 0.0
	_spit_cooldown = 0.0
	_sweep_t = float(p1.get("sweep_interval_s", 3.0)) - float(p1.get("sweep_first_s", 2.0))
	_sweep_index = 0
	_banners.clear()
	var lanes: Dictionary = _arena.get("lanes", {})
	for sw: Dictionary in p1.get("sweeps", []):
		var lane: Dictionary = lanes.get(String(sw.get("lane", "")), {})
		if lane.is_empty():
			continue
		var banner := BANNER_SCENE.instantiate() as SpamBanner
		banner.name = "Banner_%s" % sw["lane"]
		_attacks.add_child(banner)
		var span: int = int(lane["to_col"]) - int(lane["from_col"]) + 1
		banner.manual = true
		banner.corridor_tiles = span
		banner.direction = int(sw.get("direction", 1))
		banner.interval_s = 0.0
		banner.global_position = Vector2((float(sw.get("entry_col", lane["from_col"])) + 0.5) * _tile,
			float(lane["surface_row"]) * _tile)
		banner.reset_patrol()
		_banners[String(sw["lane"])] = banner


func _phase1_advance(dt: float) -> void:
	var p1: Dictionary = phase_data(1)
	if _move != MOVE_HOVER:
		return
	_spit_cooldown = maxf(_spit_cooldown - dt, 0.0)
	# Escupir: aviso (se infla y marca donde caeran) y despues las Burbujas.
	if _spit_left > 0.0:
		_spit_left -= dt
		if _spit_left <= 0.0:
			_spit_now()
		return
	if not _round_spit_done and _spit_cooldown <= 0.0:
		var targets: Array[StringName] = _free_spit_spots()
		if targets.is_empty():
			_round_spit_done = true
		else:
			_spit_targets = targets
			_spit_left = frames_s(p1.get("spit_warn_frames", 9))
			_inflate(true)
			_set_warnings_spit(targets)
			attack_started.emit(&"spit")
			return
	# Kernel: la mira de Aviso (nunca escupiendo, barriendo ni con las Burbujas neutralizadas; mientras
	# apunta no empiezan barridos ni baja).
	var aiming: bool = _kernel != null and _kernel.phase1_step(dt, not _any_banner_busy() and not are_bubbles_neutralized())
	# Barridos alternos (uno cada sweep_interval_s). Con hold_sweeps_for_window (ritmo,
	# 2026-10-21) no empieza uno nuevo con las Burbujas neutralizadas: la ventana se abre
	# en cuanto acaba el que este en curso, sin esperar al hueco entre dos barridos.
	_sweep_t += dt
	var interval: float = float(p1.get("sweep_interval_s", 3.0))
	var hold: bool = aiming or bool(p1.get("hold_sweeps_for_window", false)) and are_bubbles_neutralized()
	if _sweep_t >= interval and not hold:
		var sweeps: Array = p1.get("sweeps", [])
		if not sweeps.is_empty():
			var lane: String = String((sweeps[_sweep_index % sweeps.size()] as Dictionary).get("lane", ""))
			if trigger_sweep(lane):
				_sweep_index += 1
				_sweep_t = 0.0
	# Ventana: Burbujas neutralizadas y ningun barrido en curso.
	if are_bubbles_neutralized() and not _any_banner_busy() and not aiming:
		move_body_to(get_spot_center(StringName(String(p1.get("window_spot", "floor_center")))), true)


func _phase1_arrived(move_done: StringName) -> void:
	if move_done == MOVE_DESCEND:
		_set_core_enabled(true)
		open_window(window_s_for(1))
	else:
		_round_id += 1
		_round_spit_done = false
		_spit_cooldown = float(phase_data(1).get("spit_cooldown_s", 1.0))
		_sweep_t = 0.0


func _phase1_window_closed() -> void:
	move_body_to(get_hover_center(_from_global(_center).x / _tile), false)


## Sitios de escupir sin Burbuja viva (como mucho bubble_max - vivas).
func _free_spit_spots() -> Array[StringName]:
	var p1: Dictionary = phase_data(1)
	var alive: Array[AlertBubble] = get_bubbles()
	var room: int = int(p1.get("bubble_max", 2)) - alive.size()
	var out: Array[StringName] = []
	for spot: Variant in p1.get("spit_spots", []):
		if out.size() >= room:
			break
		var taken: bool = false
		var center: Vector2 = get_spot_center(StringName(String(spot)))
		for b: AlertBubble in alive:
			if absf(b.global_position.x - center.x) < _tile * 2.5 and absf(b.global_position.y - (center.y + _down_size().y * 0.5)) < _tile * 1.5:
				taken = true
		if not taken:
			out.append(StringName(String(spot)))
	return out


func _spit_now() -> void:
	_spit_left = 0.0
	_inflate(false)
	_clear_warnings()
	var p1: Dictionary = phase_data(1)
	var bottom: float = _center.y + _up_size().y * 0.5
	for spot: StringName in _spit_targets:
		var bubble := BUBBLE_SCENE.instantiate() as AlertBubble
		bubble.patrol_range_px = float(p1.get("bubble_patrol_range_px", 256.0))
		var spot_center: Vector2 = get_spot_center(spot)
		bubble.position = Vector2(spot_center.x, minf(bottom, spot_center.y))
		HelpCatalog.tag(bubble, help_id("bubble"))
		_attacks.add_child(bubble)
		_track_bubble(bubble)
	_spit_targets.clear()
	_round_spit_done = true


func _track_bubble(bubble: AlertBubble) -> void:
	_bubbles.append(bubble)
	bubble.stunned.connect(func() -> void: bubble.set_meta(&"stun_round", _round_id))


func _any_banner_busy() -> bool:
	for banner: Variant in _banners.values():
		if is_instance_valid(banner) and (banner as SpamBanner).is_busy():
			return true
	return false


## Flecha alerta sobre cada sitio donde caera una Burbuja.
func _set_warnings_spit(targets: Array[StringName]) -> void:
	_warnings.clear()
	for spot: StringName in targets:
		var c: Vector2 = get_spot_center(spot)
		_warnings.append({"kind": "arrow_down", "at": c + Vector2(0.0, -_tile * 0.25)})
	_warn_layer.queue_redraw()


# --- Fase 2 «66»: pop-ups, rafagas y escudo (paso 7, §2.6) ---

## Pop-ups de la lluvia abiertos (sin el escudo).
func get_popups() -> Array[OverlayPopup]:
	var out: Array[OverlayPopup] = []
	for p: Dictionary in _popups:
		var node: Variant = p.get("node")
		if node != null and is_instance_valid(node) and (node as OverlayPopup).is_open():
			out.append(node as OverlayPopup)
	return out


## Notificaciones de la rafaga en vuelo.
func get_shots() -> Array[NotificationShot]:
	var out: Array[NotificationShot] = []
	for child: Node in _attacks.get_children():
		if child is NotificationShot and not (child as NotificationShot).is_done():
			out.append(child as NotificationShot)
	return out


## Pop-up escudo (null fuera de la fase 2).
func get_shield() -> OverlayPopup:
	return _shield if _shield != null and is_instance_valid(_shield) else null


## Rafaga en curso: aviso (warn) o disparando (fire); &"" si no hay.
func get_burst_state() -> StringName:
	return _burst_state


## Carril de la rafaga en curso (o la ultima).
func get_burst_lane() -> String:
	return _burst_lane


## Cuarto de la arena (indice de phase2.popup_quarters) que contiene `point` o -1.
func quarter_of(point: Vector2) -> int:
	var quarters: Array = phase_data(2).get("popup_quarters", [])
	for i: int in quarters.size():
		if _quarter_rect(i).grow(0.5).has_point(point):
			return i
	return -1


## Fuerza una rafaga ya (pruebas y bot). Falso si hay una en curso.
func start_burst() -> bool:
	if _burst_state != &"":
		return false
	var isak: Isak = find_isak()
	var lanes: Dictionary = _arena.get("lanes", {})
	_burst_lane = "floor"
	if isak != null:
		var floor_feet: float = float((lanes.get("floor", {}) as Dictionary).get("surface_row", 10)) * _tile
		_burst_lane = "floor" if isak.global_position.y > floor_feet - _tile * 1.5 else "high"
	var lane: Dictionary = lanes.get(_burst_lane, {})
	var x0: float = float(lane.get("from_col", 1)) * _tile
	var x1: float = (float(lane.get("to_col", 22)) + 1.0) * _tile
	var ix: float = isak.global_position.x if isak != null else (x0 + x1) * 0.5
	# Entra por el muro mas lejano de Isak (le da tiempo a reaccionar).
	_burst_dir = 1 if ix - x0 > x1 - ix else -1
	_burst_state = &"warn"
	_burst_t = 0.0
	_burst_fired = 0
	var y: float = float(lane.get("surface_row", 10)) * _tile + _phone_y()
	var entry_x: float = x0 if _burst_dir > 0 else x1
	_warnings.append({"kind": "lane", "id": "burst", "x0": x0, "x1": x1, "y": y, "dir": _burst_dir,
		"entry": entry_x})
	_warn_layer.queue_redraw()
	attack_started.emit(&"burst")
	return true


func _phase2_start() -> void:
	var p2: Dictionary = phase_data(2)
	_rng.seed = int(p2.get("seed", 1021))
	_popups.clear()
	_popup_t = float(p2.get("popup_every_s", 6.0)) - float(p2.get("popup_first_s", 1.5))
	_burst_t_next = float(p2.get("burst_every_s", 4.5)) - float(p2.get("burst_first_s", 3.0))
	_burst_state = &""
	_window_t = 0.0
	_perch_t = 0.0
	_perch_spot = &""
	_popup_button_lane = 0
	_build_shield()


func _phase2_advance(dt: float) -> void:
	var p2: Dictionary = phase_data(2)
	_advance_popups(dt, p2)
	_advance_burst(dt, p2)
	match _move:
		MOVE_HOVER:
			_window_t += dt
			if _kernel != null:
				_kernel.phase2_step(dt)
			if _window_t >= float(p2.get("window_every_s", 12.0)) and _burst_state == &"":
				if _kernel != null:
					_kernel.on_perch()
				_perch_spot = _far_perch_spot()
				_shield.reopen()
				_shield.visible = true
				move_body_to(get_spot_center(_perch_spot), true)
		MOVE_DOWN:
			if not is_window_open():
				_perch_t += dt
				if _perch_t >= float(p2.get("perch_s", 7.0)):
					_phase2_leave()


func _phase2_arrived(move_done: StringName) -> void:
	if move_done == MOVE_DESCEND:
		_perch_t = 0.0
		attack_started.emit(&"shield")
		if not _shield.is_open():
			_on_shield_closing()
	else:
		_window_t = 0.0
		_shield.visible = false


func _phase2_window_closed() -> void:
	_phase2_leave()


func _phase2_leave() -> void:
	_set_core_enabled(false)
	_shield.reopen()
	move_body_to(get_hover_center(_from_global(_center).x / _tile), false)


## El escudo se cierra con el pulso: abre la ventana.
func _on_shield_closing() -> void:
	if get_phase() != 2 or _move != MOVE_DOWN or is_window_open():
		return
	_set_core_enabled(true)
	open_window(window_s_for(2))


func _build_shield() -> void:
	if _shield != null and is_instance_valid(_shield):
		return
	var p2: Dictionary = phase_data(2)
	var sh: Dictionary = p2.get("shield", {})
	_shield = POPUP_SCENE.instantiate() as OverlayPopup
	_shield.name = "Shield"
	_shield.object_id = &"escudo"
	_shield.text = ""
	_shield.width_tiles = int(sh.get("width_tiles", 2))
	_shield.height_tiles = int(sh.get("height_tiles", 2))
	var b: Array = sh.get("close_button_px", [52, 96])
	_shield.close_button_position = Vector2(float(b[0]), float(b[1]))
	_shield.close_button_size = int(sh.get("close_button_size_px", 24))
	_shield.opaque = true
	_shield.icon_texture = _texture(ART_SHIELD)
	var size: Vector2 = Vector2(_shield.width_tiles, _shield.height_tiles) * _tile
	_shield.follow_offset = -size * 0.5
	_attacks.add_child(_shield)
	_shield.follow_target = _body
	_shield.closing_started.connect(_on_shield_closing)
	HelpCatalog.tag(_shield, help_id("shield"))
	_shield.visible = false


func _advance_popups(dt: float, p2: Dictionary) -> void:
	# Caducan (popup_life_s) y avisos que se convierten en pop-up.
	for p: Dictionary in _popups:
		p["t"] = float(p["t"]) + dt
		var node: Variant = p.get("node")
		if node == null:
			if float(p["t"]) >= frames_s(p2.get("popup_warn_frames", 9)):
				_open_popup(p, p2)
		elif is_instance_valid(node) and float(p["t"]) >= frames_s(p2.get("popup_warn_frames", 9)) \
				+ float(p2.get("popup_life_s", 8.0)):
			(node as OverlayPopup).close()
	_popups = _popups.filter(func(p: Dictionary) -> bool:
		var node: Variant = p.get("node")
		return node == null or (is_instance_valid(node) and not (node as OverlayPopup).is_closed()))
	_popup_t += dt
	if _popup_t < float(p2.get("popup_every_s", 6.0)):
		return
	var max_n: int = int(lap_value("popup_max", 2, "phase2"))
	if _popups.size() >= max_n:
		return
	var q: int = _pick_quarter()
	if q < 0:
		return
	_popup_t = 0.0
	_popups.append({"quarter": q, "t": 0.0, "node": null})
	_warnings.append({"kind": "outline", "id": "popup_%d" % q, "rect": _quarter_rect(q)})
	_warn_layer.queue_redraw()
	attack_started.emit(&"popup")


func _pick_quarter() -> int:
	var quarters: Array = phase_data(2).get("popup_quarters", [])
	var isak: Isak = find_isak()
	var isak_q: int = quarter_of(isak.global_position - Vector2(0.0, 40.0)) if isak != null else -1
	var free: Array[int] = []
	for i: int in quarters.size():
		if i == isak_q:
			continue
		var used: bool = false
		for p: Dictionary in _popups:
			if int(p["quarter"]) == i:
				used = true
		if not used:
			free.append(i)
	if free.is_empty():
		return -1
	return free[_rng.randi_range(0, free.size() - 1)]


func _quarter_rect(i: int) -> Rect2:
	var q: Array = phase_data(2).get("popup_quarters", [])[i]
	return Rect2(_to_global(Vector2(float(q[0]), float(q[1])) * _tile), Vector2(float(q[2]), float(q[3])) * _tile)


func _open_popup(p: Dictionary, p2: Dictionary) -> void:
	_remove_warning("popup_%d" % int(p["quarter"]))
	var rect: Rect2 = _quarter_rect(int(p["quarter"]))
	var popup := POPUP_SCENE.instantiate() as OverlayPopup
	var texts: Array = _texts.get("popups", [])
	popup.text = String(texts[_rng.randi_range(0, texts.size() - 1)]) if not texts.is_empty() else "99+"
	popup.width_tiles = roundi(rect.size.x / _tile)
	popup.height_tiles = roundi(rect.size.y / _tile)
	popup.opacity = float(p2.get("popup_opacity", 0.7))
	popup.debug_opacity = float(p2.get("popup_debug_opacity", 0.15))
	# Boton de 24 px a la altura del celular de Isak en un carril (alterna suelo / alto).
	var lanes: Dictionary = _arena.get("lanes", {})
	var lane: String = "floor" if _popup_button_lane % 2 == 0 else "high"
	_popup_button_lane += 1
	var phone_y: float = float((lanes.get(lane, {}) as Dictionary).get("surface_row", 10)) * _tile + _phone_y()
	var size: int = popup.close_button_size
	popup.close_button_position = Vector2(rect.size.x * 0.5 - size * 0.5, phone_y - rect.position.y - size * 0.5)
	HelpCatalog.tag(popup, help_id("popup"))
	_attacks.add_child(popup)
	popup.global_position = rect.position
	p["node"] = popup


func _advance_burst(dt: float, p2: Dictionary) -> void:
	if _burst_state == &"":
		if is_window_open():
			return
		_burst_t_next += dt
		if _burst_t_next >= float(p2.get("burst_every_s", 4.5)):
			_burst_t_next = 0.0
			start_burst()
		return
	_burst_t += dt
	var warn: float = frames_s(p2.get("burst_warn_frames", 9))
	if _burst_state == &"warn":
		if _burst_t >= warn:
			_burst_state = &"fire"
			_burst_t = 0.0
			_remove_warning("burst")
		return
	var shots: int = int(p2.get("burst_shots", 3))
	var spacing: float = float(p2.get("burst_spacing_s", 0.5))
	while _burst_fired < shots and _burst_t >= float(_burst_fired) * spacing:
		_fire_shot(p2, _burst_t - float(_burst_fired) * spacing)
		_burst_fired += 1
	if _burst_fired >= shots and get_shots().is_empty():
		_burst_state = &""


func _fire_shot(p2: Dictionary, late_s: float) -> void:
	var lanes: Dictionary = _arena.get("lanes", {})
	var lane: Dictionary = lanes.get(_burst_lane, {})
	var x0: float = float(lane.get("from_col", 1)) * _tile
	var x1: float = (float(lane.get("to_col", 22)) + 1.0) * _tile
	var s: Array = p2.get("shot_size_px", [64, 32])
	var shot := NotificationShot.new()
	shot.direction = _burst_dir
	shot.speed_px_s = float(p2.get("shot_speed_px_s", 640.0))
	shot.size_px = Vector2(float(s[0]), float(s[1]))
	shot.contact_damage = float(p2.get("contact_damage", 10.0))
	shot.travel_px = (x1 - x0) - shot.size_px.x
	var y: float = float(lane.get("surface_row", 10)) * _tile + _phone_y()
	var start_x: float = (x0 + shot.size_px.x * 0.5) if _burst_dir > 0 else (x1 - shot.size_px.x * 0.5)
	HelpCatalog.tag(shot, help_id("shot"))
	_attacks.add_child(shot)
	shot.global_position = _to_global(Vector2(start_x, y))
	if late_s > 0.0:
		shot.step(late_s)


## Plataforma de phase2.perch_spots mas lejana de Isak.
func _far_perch_spot() -> StringName:
	var spots: Array = phase_data(2).get("perch_spots", ["platform_left", "platform_right"])
	var isak: Isak = find_isak()
	var best: StringName = StringName(String(spots[0]))
	var best_d: float = -1.0
	for spot: Variant in spots:
		var d: float = absf(get_spot_center(StringName(String(spot))).x - (isak.global_position.x if isak != null else 0.0))
		if d > best_d:
			best_d = d
			best = StringName(String(spot))
	return best


func _phone_y() -> float:
	var off: Array = _arena.get("core_offset_px", [0, -56])
	return float(off[1])


# --- Fase 3 «33»: copias al compas (paso 8, §2.7) ---

## Copias vivas (sin la real ni las descartadas).
func get_clones() -> Array[AlertMajorClone]:
	var out: Array[AlertMajorClone] = []
	for c: Dictionary in _copies:
		var node: Variant = c.get("node")
		if node != null and is_instance_valid(node) and not (node as AlertMajorClone).is_popped():
			out.append(node as AlertMajorClone)
	return out


## Sitio de la real en esta ronda (&"" fuera de la fase 3).
func get_real_spot() -> StringName:
	for c: Dictionary in _copies:
		if c.get("node") == null:
			return StringName(c["spot"])
	return &""


## Sitios de las copias de la ronda, en el orden en que se lanzan.
func get_copy_spots() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Dictionary in _copies:
		out.append(StringName(c["spot"]))
	return out


## Estado de la ronda: split (se infla), descend, land (espera el compas),
## launch, window, ascend; &"" fuera de la fase 3.
func get_round_state() -> StringName:
	return _round


## Copia que se lanza ahora (indice en get_copy_spots) o -1.
func get_launching_index() -> int:
	return _launch_index if _round == &"launch" else -1


func _phase3_start() -> void:
	_rng3.seed = int(phase_data(3).get("seed", 3021))
	_copies.clear()
	_begin_split()


func _begin_split() -> void:
	_free_copies(false)
	_round = &"split"
	_round_t = 0.0
	_inflate(true)
	attack_started.emit(&"split")


func _phase3_advance(dt: float) -> void:
	var p3: Dictionary = phase_data(3)
	_round_t += dt
	match _round:
		&"split":
			if _round_t >= frames_s(p3.get("split_warn_frames", 9)):
				_split_now()
		&"descend":
			var f: float = clampf(_round_t / maxf(_move_s(true), 0.001), 0.0, 1.0)
			for c: Dictionary in _copies:
				_place_copy(c, (c["from"] as Vector2).lerp(c["home"], _move_ease(true, f)))
			if f >= 1.0:
				_round = &"land"
				_round_t = 0.0
				_beats_seen = _beat_count()
		&"land":
			# Aterrizan al empezar un compas; despues, un lanzamiento por compas.
			if _beat_count() > _beats_seen or _rhythm() == null and _round_t >= 0.5:
				_launch_index = -1
				_next_launch()
		&"launch":
			_advance_launch(dt, p3)
		&"window":
			pass
		&"ascend":
			var f: float = clampf(_round_t / maxf(_move_s(false), 0.001), 0.0, 1.0)
			var top: Vector2 = get_hover_center(12.0)
			for c: Dictionary in _copies:
				_place_copy(c, (c["home"] as Vector2).lerp(top, _move_ease(false, f)))
			if f >= 1.0:
				_center = top
				_down = false
				_place()
				_begin_split()


func _split_now() -> void:
	_inflate(false)
	var p3: Dictionary = phase_data(3)
	var n: int = int(lap_value("copies", 3, "phase3"))
	var spots: Array = (p3.get("copy_spots", []) as Array).slice(0, n)
	# Orden de lanzamiento y real: de la semilla (el bot es determinista).
	var order: Array = spots.duplicate()
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = _rng3.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	var real_i: int = _rng3.randi_range(0, order.size() - 1)
	_copies.clear()
	for i: int in order.size():
		var spot := StringName(String(order[i]))
		var c: Dictionary = {"spot": spot, "home": get_spot_center(spot), "from": _center, "node": null}
		if i != real_i:
			var clone := AlertMajorClone.new()
			clone.body_size = _down_size()
			clone.draw_scale = float(_arena.get("draw_scale", 1.0))
			_attacks.add_child(clone)
			clone.global_position = _center
			clone.discarded.connect(_on_clone_discarded)
			HelpCatalog.tag(clone, help_id("clone"))
			c["node"] = clone
		_copies.append(c)
	_down = true
	_update_body()
	_round = &"descend"
	_round_t = 0.0
	attack_started.emit(&"clones")


func _place_copy(c: Dictionary, at: Vector2) -> void:
	var node: Variant = c.get("node")
	if node == null:
		_center = at
		_place()
	elif is_instance_valid(node):
		(node as Node2D).global_position = at


func _copy_pos(c: Dictionary) -> Vector2:
	var node: Variant = c.get("node")
	if node == null:
		return _center
	return (node as Node2D).global_position if is_instance_valid(node) else c["home"]


func _next_launch() -> void:
	var launches: int = int(lap_value("launches_per_round", 3, "phase3"))
	_launch_index += 1
	while _launch_index < _copies.size() and _launch_index < launches and _copy_gone(_launch_index):
		_launch_index += 1
	if _launch_index >= _copies.size() or _launch_index >= launches:
		_open_round_window()
		return
	_round = &"launch"
	_launch_phase = &"warn"
	_round_t = 0.0
	var isak: Isak = find_isak()
	_launch_target = isak.global_position + Vector2(0.0, -48.0) if isak != null else _copy_pos(_copies[_launch_index])
	_warnings.append({"kind": "line", "id": "launch", "from": _copy_pos(_copies[_launch_index]), "to": _launch_target})
	_warn_layer.queue_redraw()
	attack_started.emit(&"launch")


func _copy_gone(i: int) -> bool:
	var node: Variant = _copies[i].get("node")
	return node != null and (not is_instance_valid(node) or (node as AlertMajorClone).is_popped())


func _advance_launch(_dt: float, p3: Dictionary) -> void:
	var c: Dictionary = _copies[_launch_index]
	var warn: float = frames_s(p3.get("launch_warn_frames", 9))
	var lunge_s: float = float(p3.get("lunge_s", 0.3))
	var ret_s: float = float(p3.get("return_s", 0.6))
	if _copy_gone(_launch_index):
		_remove_warning("launch")
		_launch_wait_beat()
		return
	match _launch_phase:
		&"warn":
			# La linea sigue a Isak hasta el final del aviso (como el punto rojo).
			var isak: Isak = find_isak()
			if isak != null:
				_launch_target = isak.global_position + Vector2(0.0, -48.0)
				_set_warning_line("launch", _copy_pos(c), _launch_target)
			if _round_t >= warn:
				_remove_warning("launch")
				var from: Vector2 = c["home"]
				var dir: Vector2 = (_launch_target - from)
				var dist: float = minf(dir.length(), minf(float(p3.get("lunge_max_px", 384.0)),
					float(p3.get("lunge_speed_px_s", 1280.0)) * lunge_s))
				c["lunge_to"] = from + (dir.normalized() * dist if dir.length() > 0.01 else Vector2.ZERO)
				_launch_phase = &"lunge"
				_round_t = 0.0
				_set_copy_lunging(c, true)
		&"lunge":
			var f: float = clampf(_round_t / maxf(lunge_s, 0.001), 0.0, 1.0)
			_place_copy(c, (c["home"] as Vector2).lerp(c["lunge_to"], f))
			_check_copy_hit(c, p3)
			if f >= 1.0:
				_launch_phase = &"return"
				_round_t = 0.0
				_set_copy_lunging(c, false)
		&"return":
			var f: float = clampf(_round_t / maxf(ret_s, 0.001), 0.0, 1.0)
			_place_copy(c, (c["lunge_to"] as Vector2).lerp(c["home"], f))
			if f >= 1.0:
				_launch_wait_beat()
		&"wait_beat":
			if _beat_count() > _beats_seen or _rhythm() == null:
				_next_launch()


func _launch_wait_beat() -> void:
	_launch_phase = &"wait_beat"
	_beats_seen = _beat_count()


func _set_copy_lunging(c: Dictionary, on: bool) -> void:
	var node: Variant = c.get("node")
	if node != null and is_instance_valid(node):
		(node as AlertMajorClone).set_lunging(on)
	elif node == null:
		_inflate(on)


func _check_copy_hit(c: Dictionary, p3: Dictionary) -> void:
	var isak: Isak = find_isak()
	if isak == null:
		return
	var s: Array = p3.get("body_damage_px", [96, 96])
	var size := Vector2(float(s[0]), float(s[1]))
	var rect := Rect2(_copy_pos(c) - size * 0.5, size)
	if not LevelLookup.isak_body_rect(isak).intersects(rect):
		return
	if isak.take_hit(signf(isak.global_position.x - _copy_pos(c).x)):
		GameState.apply_enemy_damage(float(p3.get("contact_damage", 10.0)))
		player_hit.emit(GameState.scaled_enemy_damage(float(p3.get("contact_damage", 10.0))))


func _open_round_window() -> void:
	_round = &"window"
	_round_t = 0.0
	_set_core_enabled(true)
	open_window(window_s_for(3))


func _phase3_window_closed() -> void:
	_set_core_enabled(false)
	_round = &"ascend"
	_round_t = 0.0
	for c: Dictionary in _copies:
		c["home"] = _copy_pos(c)


## Copia golpeada: se descarta y suelta una Burbuja en su sitio (decision 6).
func _on_clone_discarded(clone: AlertMajorClone) -> void:
	if not bool(phase_data(3).get("bubble_on_pop", true)) or not is_fighting():
		return
	var bubble := BUBBLE_SCENE.instantiate() as AlertBubble
	bubble.patrol_range_px = float(phase_data(1).get("bubble_patrol_range_px", 256.0))
	bubble.position = clone.global_position + Vector2(0.0, _down_size().y * 0.5 - 2.0)
	HelpCatalog.tag(bubble, help_id("bubble"))
	_attacks.add_child(bubble)
	_bubbles.append(bubble)


func _free_copies(notify: bool) -> void:
	for c: Dictionary in _copies:
		var node: Variant = c.get("node")
		if node != null and is_instance_valid(node):
			(node as AlertMajorClone).discard(notify)
	_copies.clear()


func _rhythm() -> RhythmZone:
	for node: Node in BossBase.phase_nodes(_level_root()):
		if node is RhythmZone and BossBase.is_phase_node_active(node):
			return node as RhythmZone
	return null


func _beat_count() -> int:
	var r: RhythmZone = _rhythm()
	return r.get_cycle_count() if r != null else 0


# --- Variantes de Kernel (2026-11-06; AlertMajorKernel) ---

var _restarting: bool = false


func _setup_kernel() -> void:
	var kv: Dictionary = get_config().get("kernel_variants", {})
	_hits_per_phase.clear()
	for value: Variant in kv.get("hits_per_phase", [4, 4, 4, 3]):
		_hits_per_phase.append(maxi(int(value), 1))
	_remaining = get_total_hits()
	if float(kv.get("mark_duration_s", 0.0)) > 0.0:
		_mark_duration_s = float(kv["mark_duration_s"])
	_mark_hits = maxi(int(kv.get("mark_hits", 0)), 0)
	_apply_mark_duration()
	_kernel = AlertMajorKernel.new()
	add_child(_kernel)
	_kernel.setup(self, kv)


## Aviso dibujado por las variantes de Kernel (la flecha de una invocacion).
func add_kernel_warning(w: Dictionary) -> void:
	_warnings.append(w)
	_warn_layer.queue_redraw()


func remove_kernel_warning(id: String) -> void:
	_remove_warning(id)


## Fase 4: baja a `spot` y, al llegar, abre la ventana (_on_arrived).
func kernel_descend_to_window(spot: StringName) -> void:
	move_body_to(get_spot_center(spot), true)
