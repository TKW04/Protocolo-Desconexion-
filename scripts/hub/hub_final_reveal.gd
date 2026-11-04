## Revelacion del jefe final en el hub (paso 19 de docs/propuesta-mundo-6.md §6;
## datos en final_boss de data/hub.json: entry y reveal POR VUELTA). La crea
## HubRoom cuando el jefe final esta PENDIENTE (HubWorlds.is_final_boss_pending,
## calculado: 6-boss completado y la vuelta con entrada; persiste al guardar y
## cargar). Monta el espejo (MirrorPortal) en su pagina y celda.
## SECUENCIA LARGA (§6.2; la primera vez de la SESION que Isak llega de after_level,
## 6-boss): Isak conserva el control salvo en las lineas importantes (pausa).
##  1. Tras start_delay_s: el Modo Avion del HUD parpadea («Modo Avión: …desactivado»),
##     aparecen notificaciones grises en el borde (Doc §13.4: Eco intenta entrar), las
##     cinco ranuras del candado de M6 parpadean en sus colores, en orden, y el punto 1
##     del indicador de paginas parpadea.
##  2. Eco (importante): «Tus recuerdos, {apodo}…».
##  3. Camino a la pagina 1: en la 2, las carpetas M4 y M5 parpadean.
##  4. En la pagina 1: las cinco piezas de la foto parpadean una a una (piece_blinked;
##     la ultima se queda en blanco) y un brillo recorre la foto hasta la carpeta M3.
##  5. La carpeta M3 tiembla y de ella SUBE EL ESPEJO hasta su celda (sin prompt): en
##     el cristal, el reflejo de Isak, que no parpadea.
##  6. Con Isak a approach_tiles: el reflejo SALE (Isak Optimizado, de pie frente a
##     Isak) y dice «Siempre quise esto.»; Eco: «Te presento a quien vas a ser.».
##  7. Vuelve a entrar al espejo caminando hacia atras; el espejo se enciende (prompt
##     del pulso) y Notas (importante): «Guarda antes de cruzar…». Las notificaciones
##     se quedan a baja intensidad.
## SECUENCIA CORTA (otra visita, cargar partida, tras un game over con la victoria
## guardada): el espejo ya esta encendido, late short_pulse_s y Eco dice short (no
## importante).
## Con la Papelera llena no empieza hasta recuperarla (§6.1). Tiempo real del hub
## (este nodo se pausa con el arbol: espera a que se cierren las lineas).
class_name HubFinalReveal
extends Node

enum Step { WAITING, START_DELAY, BLINK, LINE_MEMORIES, TO_PAGE_1, PIECES, SWEEP, TREMBLE, RISE, WAIT_APPROACH,
	STEP_OUT, LINE_OPTIMIZED, LINE_PRESENT, STEP_BACK, LINE_NOTAS, DONE, SHORT }

const OPTIMIZED_SPEAKER: StringName = &"isak_optimized"
const NOTAS_SPEAKER: StringName = &"notas"
const ISAK_FRAMES: String = "res://scenes/player/isak_frames.tres"
## Tinte de Isak Optimizado en el hub (colores algo mas saturados; §7.1).
const OPTIMIZED_TINT: Color = Color(0.9, 1.0, 1.22)

## La secuencia larga ya salio en esta sesion (no se guarda).
static var long_seen_this_session: bool = false

signal step_changed(step: Step)
## Parpadea la ranura `index` (0-4) del candado de M6.
signal slot_blinked(index: int)
## Parpadea la pieza de la foto del mundo `world` (1-5; sfx_hub_memory_blink_<n> con `when` en data/audio.json).
signal piece_blinked(world: int)
signal mirror_risen
signal optimized_stepped_out
## La secuencia (larga o corta) termino: el espejo esta encendido.
signal finished

## Hub que la contiene (lo pone HubRoom).
var hub: HubRoom
## Larga (verdadero) o corta.
var long_version: bool = false

var _entry: Dictionary = {}
var _cfg: Dictionary = {}
var _step: Step = Step.WAITING
var _t: float = 0.0
var _started: bool = false
var _mirror: MirrorPortal
var _optimized: AnimatedSprite2D
var _fx: _RevealFx
var _layer: CanvasLayer
var _notifications: Array[Control] = []
var _airplane_label: Label
var _notif_alpha: float = 0.0
var _notif_target: float = 0.0
var _index: int = 0
var _line_text: String = ""
var _line_speaker: StringName = &""
var _line_started: bool = false
var _out_from: float = 0.0
var _out_to: float = 0.0
var _folder_base: Dictionary = {}
## Posicion del sprite dentro de Isak (sus pies en el origen de Isak).
var _sprite_offset: Vector2 = Vector2.ZERO


## Trozos del espejo que se desvanecen en el dock (llegada tras el escape de Caché,
## §6.5): `entry` es la entrada de la vuelta de la que se viene. Devuelve el nodo.
static func spawn_shards(hub: HubRoom, entry: Dictionary) -> Node2D:
	if hub == null or entry.is_empty():
		return null
	var shards := _MirrorShards.new()
	shards.name = "MirrorShards"
	var t: float = HubData.tile_size()
	var page: int = int(entry.get("page", 1))
	var cell: Array = entry.get("cell", [13, 5])
	var size: Array = entry.get("size_tiles", [2, 3])
	shards.position = Vector2(float(page - 1) * float(hub.get_page_size_tiles().x) * t + float(cell[0]) * t, hub.get_floor_y())
	shards.width = float(size[0]) * t
	hub.add_child(shards)
	return shards


## Reinicia la marca de la sesion (pruebas).
static func reset_session() -> void:
	long_seen_this_session = false


func _ready() -> void:
	_entry = HubWorlds.final_boss_entry()
	_cfg = HubWorlds.final_boss_reveal()
	_build_mirror()
	_build_layer()
	_fx = _RevealFx.new()
	_fx.name = "RevealFx"
	_fx.z_index = 30
	_fx.reveal = self
	hub.add_child(_fx)
	if long_version:
		_mirror.visible = false
		_mirror.set_powered(false)
	else:
		_mirror.set_powered(true)
		_notif_alpha = _low_alpha()
		_notif_target = _notif_alpha


func _exit_tree() -> void:
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_free()


func _process(delta: float) -> void:
	advance(delta)


# --- Consultas ---

func get_step() -> Step:
	return _step


func is_done() -> bool:
	return _step == Step.DONE


func is_running() -> bool:
	return _started and _step != Step.DONE


func get_mirror() -> MirrorPortal:
	return _mirror


func get_optimized() -> AnimatedSprite2D:
	return _optimized if _optimized != null and is_instance_valid(_optimized) else null


func get_notifications() -> Array[Control]:
	return _notifications


func get_notification_alpha() -> float:
	return _notif_alpha


func get_entry() -> Dictionary:
	return _entry


func get_config() -> Dictionary:
	return _cfg


## Centro del espejo en su sitio (global).
func get_mirror_center() -> Vector2:
	return _mirror_rect().get_center()


## Isak a menos de approach_tiles del espejo (horizontal).
func is_isak_close() -> bool:
	var isak: Isak = hub.get_isak() if hub != null else null
	if isak == null:
		return false
	var tiles: float = float(_entry.get("approach_tiles", 4.0))
	return absf(isak.global_position.x - get_mirror_center().x) <= tiles * HubData.tile_size()


## Lo que dibuja el efecto (ranura que parpadea, pieza, brillo).
func get_fx_state() -> Dictionary:
	return {"step": _step, "t": _t, "index": _index}


# --- Avance ---

## Avanza `dt` segundos reales.
func advance(dt: float) -> void:
	_t += dt
	_update_notifications(dt)
	if _fx != null:
		_fx.queue_redraw()
	match _step:
		Step.WAITING:
			if _can_start():
				_begin()
		Step.START_DELAY:
			if _t >= float(_cfg.get("start_delay_s", 2.0)):
				_set_step(Step.BLINK)
		Step.BLINK:
			var each: float = float(_cfg.get("slot_blink_s", 0.35))
			var idx: int = int(_t / maxf(each, 0.01))
			if idx != _index and idx < 5:
				_index = idx
				slot_blinked.emit(_index)
			if _t >= each * 5.0 + 0.2:
				_say(Step.LINE_MEMORIES, "memories", true)
		Step.TO_PAGE_1:
			_blink_page_2_folders()
			if hub.get_current_page() == int(_entry.get("page", 1)) and not hub.is_page_sliding():
				_restore_folders()
				_set_step(Step.PIECES)
		Step.PIECES:
			var each: float = float(_cfg.get("piece_blink_s", 0.45))
			var idx: int = int(_t / maxf(each, 0.01))
			if idx != _index and idx < 5:
				_index = idx
				piece_blinked.emit(_index + 1)
				_blink_piece(_index + 1)
			if _t >= each * 5.0:
				_set_step(Step.SWEEP)
		Step.SWEEP:
			if _t >= float(_cfg.get("sweep_s", 0.9)):
				_restore_pieces()
				_set_step(Step.TREMBLE)
		Step.TREMBLE:
			_tremble_folder(_t)
			if _t >= float(_cfg.get("tremble_s", 0.8)):
				_restore_folders()
				_mirror.visible = true
				_mirror.set_rise(0.0, _folder_top_y())
				_set_step(Step.RISE)
		Step.RISE:
			var p: float = _t / maxf(float(_cfg.get("rise_s", 1.2)), 0.01)
			_mirror.set_rise(p, _folder_top_y())
			if p >= 1.0:
				_mirror.set_rise(1.0, _folder_top_y())
				mirror_risen.emit()
				_set_step(Step.WAIT_APPROACH)
		Step.WAIT_APPROACH:
			_mirror.set_glow(0.5 + 0.5 * sin(_t * 4.0))
			if is_isak_close():
				_mirror.set_glow(0.0)
				_step_out()
		Step.STEP_OUT:
			var p: float = clampf(_t / maxf(float(_cfg.get("step_out_s", 0.8)), 0.01), 0.0, 1.0)
			_place_optimized(lerpf(_out_from, _out_to, p))
			if p >= 1.0:
				_optimized.play(&"idle")
				_optimized.pause()
				optimized_stepped_out.emit()
				_say(Step.LINE_OPTIMIZED, "optimized", true)
		Step.STEP_BACK:
			var p: float = clampf(_t / maxf(float(_cfg.get("step_back_s", 1.0)), 0.01), 0.0, 1.0)
			_place_optimized(lerpf(_out_to, _out_from, p))
			if p >= 1.0:
				_optimized.queue_free()
				_optimized = null
				_mirror.set_reflection_visible(true)
				_mirror.set_powered(true)
				_notif_target = _low_alpha()
				_say(Step.LINE_NOTAS, "notas", true)
		Step.SHORT:
			var s: float = float(_cfg.get("short_pulse_s", 1.2))
			_mirror.set_glow(maxf(0.0, sin(_t / maxf(s, 0.01) * PI)))
			if _t >= s:
				_mirror.set_glow(0.0)
				_finish()


# --- Pasos ---

func _can_start() -> bool:
	if hub == null or not hub.has_arrived() or GameState.has_trash_pending():
		return false
	var intro: GameOverIntro = hub.get_game_over_intro()
	return intro == null or not intro.is_running()


func _begin() -> void:
	_started = true
	if not long_version:
		_set_step(Step.SHORT)
		var line: Dictionary = (_cfg.get("lines", {}) as Dictionary).get("short", {})
		var box: EcoTextBox = hub.get_text_box()
		if box != null and not String(line.get("text", "")).is_empty():
			box.show_line(String(line["text"]), -1.0, false, StringName(String(line.get("speaker", ""))))
		return
	long_seen_this_session = true
	_set_step(Step.START_DELAY)


func _set_step(step: Step) -> void:
	_step = step
	_t = 0.0
	_index = -1
	match step:
		Step.BLINK:
			_notif_target = float((_cfg.get("notifications", {}) as Dictionary).get("alpha", 0.7))
			var hud: Hud = hub.get_hud()
			if hud != null:
				hud.flicker_airplane(float(_cfg.get("airplane_flicker_s", 1.0)))
			if _airplane_label != null:
				_airplane_label.visible = true
			_blink_page_dot()
		Step.TO_PAGE_1:
			if _airplane_label != null:
				_airplane_label.visible = false
	step_changed.emit(step)


## Dice la linea `key` de reveal.lines y pasa a `step` hasta que se cierre.
func _say(step: Step, key: String, important: bool) -> void:
	var line: Dictionary = (_cfg.get("lines", {}) as Dictionary).get(key, {})
	_set_step(step)
	var box: EcoTextBox = hub.get_text_box()
	var text: String = String(line.get("text", ""))
	if box == null or text.is_empty():
		_after_line()
		return
	_line_text = GameState.apply_nickname(text)
	_line_speaker = StringName(String(line.get("speaker", "")))
	_line_started = false
	if not box.line_started.is_connected(_on_line_started):
		box.line_started.connect(_on_line_started)
		box.line_finished.connect(_on_line_finished)
	box.show_line(text, -1.0, important, _line_speaker)


func _on_line_started(text: String, speaker: StringName) -> void:
	if text == _line_text and speaker == _line_speaker:
		_line_started = true


func _on_line_finished(speaker: StringName) -> void:
	if not _line_started or speaker != _line_speaker:
		return
	_line_started = false
	_line_text = ""
	_after_line.call_deferred()


func _after_line() -> void:
	match _step:
		Step.LINE_MEMORIES:
			_set_step(Step.TO_PAGE_1)
		Step.LINE_OPTIMIZED:
			_say(Step.LINE_PRESENT, "present", true)
		Step.LINE_PRESENT:
			_set_step(Step.STEP_BACK)
			_optimized.play(&"walk")
			_optimized.speed_scale = -1.0
		Step.LINE_NOTAS:
			_finish()


func _finish() -> void:
	var box: EcoTextBox = hub.get_text_box() if hub != null else null
	if box != null and box.line_started.is_connected(_on_line_started):
		box.line_started.disconnect(_on_line_started)
		box.line_finished.disconnect(_on_line_finished)
	_mirror.set_powered(true)
	_set_step(Step.DONE)
	finished.emit()


## Termina la secuencia al instante con el espejo encendido (pruebas y capturas).
func skip() -> void:
	if _optimized != null and is_instance_valid(_optimized):
		_optimized.queue_free()
	_optimized = null
	_restore_folders()
	_restore_pieces()
	_mirror.visible = true
	_mirror.set_rise(1.0, _folder_top_y())
	_mirror.set_reflection_visible(true)
	_notif_target = _low_alpha()
	_started = true
	_finish()


# --- Espejo e Isak Optimizado ---

func _mirror_rect() -> Rect2:
	var t: float = HubData.tile_size()
	var page: int = int(_entry.get("page", 1))
	var cell: Array = _entry.get("cell", [13, 5])
	var size: Array = _entry.get("size_tiles", [2, 3])
	var x0: float = float(page - 1) * float(hub.get_page_size_tiles().x) * t + float(cell[0]) * t
	return Rect2(Vector2(x0, float(cell[1]) * t), Vector2(float(size[0]), float(size[1])) * t)


func _build_mirror() -> void:
	_mirror = MirrorPortal.new()
	_mirror.name = "FinalMirror"
	_mirror.entry = _entry
	_mirror.isak = hub.get_isak()
	_mirror.position = _mirror_rect().position
	hub.add_child(_mirror)
	# Detras de Isak (flota sobre el dock; Isak pasa por delante).
	var isak: Isak = hub.get_isak()
	if isak != null and isak.get_parent() == hub:
		hub.move_child(_mirror, isak.get_index())
	_mirror.enter_requested.connect(hub.enter_final_boss)


## Carpeta del mundo de la que sale el espejo (from_world).
func _source_folder() -> FolderStation:
	for id: StringName in hub.get_folder_ids():
		var folder: FolderStation = hub.get_folder(id)
		if int(folder.world_entry.get("world", 0)) == int(_entry.get("from_world", 3)):
			return folder
	return null


func _folder_top_y() -> float:
	var folder: FolderStation = _source_folder()
	return folder.global_position.y if folder != null else _mirror_rect().position.y


func _step_out() -> void:
	var isak: Isak = hub.get_isak()
	var frames: SpriteFrames = load(ISAK_FRAMES) as SpriteFrames if ResourceLoader.exists(ISAK_FRAMES) else null
	_optimized = AnimatedSprite2D.new()
	_optimized.name = "IsakOptimizado"
	_optimized.sprite_frames = frames
	_optimized.modulate = OPTIMIZED_TINT
	_optimized.z_index = isak.z_index if isak != null else 0
	var sprite := isak.get_node_or_null(^"AnimatedSprite2D") as AnimatedSprite2D if isak != null else null
	if sprite != null:
		_sprite_offset = sprite.position
		_optimized.offset = sprite.offset
		_optimized.centered = sprite.centered
		_optimized.scale = sprite.scale
	hub.add_child(_optimized)
	_out_from = get_mirror_center().x
	var dir: float = signf(isak.global_position.x - _out_from) if isak != null else 1.0
	if dir == 0.0:
		dir = 1.0
	_out_to = (isak.global_position.x if isak != null else _out_from) - dir * HubData.tile_size() * 1.5
	_optimized.flip_h = dir < 0.0
	if frames != null and frames.has_animation(&"walk"):
		_optimized.play(&"walk")
	_place_optimized(_out_from)
	_mirror.set_reflection_visible(false)
	_set_step(Step.STEP_OUT)


func _place_optimized(x: float) -> void:
	if _optimized != null:
		_optimized.global_position = Vector2(x, hub.get_floor_y()) + _sprite_offset


# --- Parpadeos ---

func _blink_page_dot() -> void:
	var indicator: HubPageIndicator = hub.get_page_indicator(hub.get_current_page())
	if indicator == null:
		return
	var tw := indicator.create_tween()
	for i: int in 6:
		tw.tween_property(indicator, "modulate", Color(2.0, 2.0, 2.0) if i % 2 == 0 else Color.WHITE, 0.15)


func _blink_page_2_folders() -> void:
	if hub.get_current_page() != 2:
		return
	var on: bool = fmod(_t, float(_cfg.get("folder_blink_s", 0.3)) * 2.0) < float(_cfg.get("folder_blink_s", 0.3))
	for id: StringName in hub.get_folder_ids():
		var folder: FolderStation = hub.get_folder(id)
		var world: int = int(folder.world_entry.get("world", 0))
		if world == 4 or world == 5:
			folder.modulate = Color(1.7, 1.7, 1.7) if on else Color.WHITE


func _tremble_folder(t: float) -> void:
	var folder: FolderStation = _source_folder()
	if folder == null:
		return
	if not _folder_base.has(folder):
		_folder_base[folder] = folder.position
	folder.position = (_folder_base[folder] as Vector2) + Vector2(sin(t * 60.0) * 3.0, 0.0)


func _restore_folders() -> void:
	for id: StringName in hub.get_folder_ids():
		var folder: FolderStation = hub.get_folder(id)
		folder.modulate = Color.WHITE
		if _folder_base.has(folder):
			folder.position = _folder_base[folder]
	_folder_base.clear()


## Sprite de la pieza de la foto del mundo `world` (la 1 es el fondo).
func _piece(world: int) -> CanvasItem:
	if world == 1:
		return hub.get_node_or_null(^"Room/Background") as CanvasItem
	return hub.get_piece_sprite(world)


func _blink_piece(world: int) -> void:
	var piece: CanvasItem = _piece(world)
	if piece == null:
		return
	var tw := piece.create_tween()
	var each: float = float(_cfg.get("piece_blink_s", 0.45))
	tw.tween_property(piece, "modulate", Color(1.9, 1.9, 1.9), each * 0.3)
	tw.tween_property(piece, "modulate", Color(1.35, 1.35, 1.35) if world == 5 else Color.WHITE, each * 0.6)


func _restore_pieces() -> void:
	for world: int in [1, 2, 3, 4, 5]:
		var piece: CanvasItem = _piece(world)
		if piece != null:
			piece.modulate = Color.WHITE


# --- Notificaciones del borde ---

func _low_alpha() -> float:
	return float((_cfg.get("notifications", {}) as Dictionary).get("low_alpha", 0.25))


func _build_layer() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "RevealEdge"
	_layer.layer = 9
	add_child(_layer)
	var n: Dictionary = _cfg.get("notifications", {})
	var size: Array = n.get("size_px", [132, 30])
	var labels: Array = n.get("labels", [])
	var font: Font = load("res://assets/sprites/ui/text_font.fnt") as Font
	var screen := Vector2(1280.0, 720.0)
	var spots: Array[Vector2] = [Vector2(8, 120), Vector2(screen.x - float(size[0]) - 8.0, 170), Vector2(8, 330),
		Vector2(screen.x - float(size[0]) - 8.0, 400), Vector2(8, 520), Vector2(screen.x - float(size[0]) - 8.0, 600)]
	for i: int in mini(int(n.get("count", 6)), spots.size()):
		var panel := ColorRect.new()
		panel.name = "Notification%d" % i
		panel.color = Color.html(String(n.get("color", "#aab4c6")))
		panel.size = Vector2(float(size[0]), float(size[1]))
		panel.position = spots[i]
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.text = String(labels[i % labels.size()]) if not labels.is_empty() else ""
		if font != null:
			label.add_theme_font_override(&"font", font)
		label.add_theme_font_size_override(&"font_size", 12)
		label.add_theme_color_override(&"font_color", Color.html(String(n.get("text", "#0b0e15"))))
		label.position = Vector2(6.0, 6.0)
		panel.add_child(label)
		_layer.add_child(panel)
		_notifications.append(panel)
	_airplane_label = Label.new()
	_airplane_label.name = "AirplaneText"
	_airplane_label.text = String(_cfg.get("airplane_text", ""))
	if font != null:
		_airplane_label.add_theme_font_override(&"font", font)
	_airplane_label.add_theme_font_size_override(&"font_size", 12)
	_airplane_label.scale = Vector2(2.0, 2.0)
	_airplane_label.position = Vector2(screen.x - 470.0, 64.0)
	_airplane_label.visible = false
	_layer.add_child(_airplane_label)
	_apply_notification_alpha()


func _update_notifications(dt: float) -> void:
	if _airplane_label != null and _airplane_label.visible and _step == Step.BLINK \
			and _t >= float(_cfg.get("airplane_flicker_s", 1.0)):
		_airplane_label.visible = false
	if is_equal_approx(_notif_alpha, _notif_target):
		return
	_notif_alpha = move_toward(_notif_alpha, _notif_target, dt * 1.5)
	_apply_notification_alpha()


func _apply_notification_alpha() -> void:
	for i: int in _notifications.size():
		var panel: Control = _notifications[i]
		panel.visible = _notif_alpha > 0.01
		panel.modulate.a = _notif_alpha


## Ranuras del candado, brillo de la foto y destello del espejo (PROVISIONAL por codigo).
class _RevealFx:
	extends Node2D
	var reveal: HubFinalReveal

	func _draw() -> void:
		if reveal == null or reveal.hub == null:
			return
		var s: Dictionary = reveal.get_fx_state()
		var cfg: Dictionary = reveal.get_config()
		var t: float = float(s["t"])
		match int(s["step"]):
			HubFinalReveal.Step.BLINK:
				var m6: FolderStation = null
				for id: StringName in reveal.hub.get_folder_ids():
					var f: FolderStation = reveal.hub.get_folder(id)
					if f.get_lock_slot_count() > 0:
						m6 = f
				if m6 == null:
					return
				var colors: Array = cfg.get("slot_colors", [])
				var base: Vector2 = m6.global_position + Vector2(-16.0, -40.0)
				for i: int in colors.size():
					var c := Color.html(String(colors[i]))
					c.a = 1.0 if i == int(s["index"]) else 0.35
					draw_rect(Rect2(base + Vector2(i * 34.0, 0.0), Vector2(28.0, 20.0)), c)
			HubFinalReveal.Step.SWEEP:
				var from := Vector2(640.0, 220.0)
				var to: Vector2 = reveal.get_mirror_center()
				var p: float = clampf(t / maxf(float(cfg.get("sweep_s", 0.9)), 0.01), 0.0, 1.0)
				var head: Vector2 = from.lerp(to, p)
				draw_line(from, head, Color(1.0, 1.0, 1.0, 0.5), 6.0)
				draw_circle(head, 12.0, Color(1.0, 1.0, 1.0, 0.9))


## Trozos del espejo roto en el dock: se desvanecen en fade_s y desaparecen.
class _MirrorShards:
	extends Node2D
	var width: float = 128.0
	var fade_s: float = 3.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= fade_s:
			queue_free()

	func get_alpha() -> float:
		return clampf(1.0 - _t / fade_s, 0.0, 1.0)

	func _draw() -> void:
		var gold := Color("#b0a064")
		var glass := Color("#5a6b86")
		gold.a = get_alpha()
		glass.a = get_alpha()
		for i: int in 7:
			var x: float = width * float(i) / 6.0
			var w: float = 10.0 + float((i * 7) % 9)
			draw_colored_polygon(PackedVector2Array([Vector2(x, -2.0), Vector2(x + w, -2.0), Vector2(x + w * 0.5, -10.0 - float(i % 3) * 4.0)]),
				glass if i % 2 == 0 else gold)
