## Espejo del hub que lleva al jefe final (paso 19 de docs/propuesta-mundo-6.md §6;
## entrada final_boss.entry.by_lap.<vuelta> de data/hub.json). Una HubStation de
## size_tiles (2 x 3) que flota sobre el dock de la pagina 1, entre las carpetas
## M2 y M3: sale de la carpeta del Mundo 3 (La Vitrina) en la revelacion
## (HubFinalReveal) y despues se queda como ENTRADA a la arena del jefe final.
## - Apagado (set_powered(false)) mientras dura la secuencia: sin prompt ni panel.
## - Encendido: con Isak cerca, la tecla del pulso; el pulso lo abre con Isak de
##   espaldas (como las carpetas) y el panel (MirrorPanel) ofrece Entrar / Volver,
##   con la confirmacion «¿Seguro? Aún no has guardado.» si hay cambios sin guardar.
##   Entrar emite enter_requested (HubRoom: la pantalla se voltea y se carga la
##   arena).
## - Con la Papelera llena no se abre (como las carpetas; HubWorlds.can_enter).
## ARTE PROVISIONAL por codigo (marco dorado, familia del Mundo 3, y el cristal con
## el REFLEJO de Isak, que no parpadea: siempre el primer cuadro de idle, tintado).
class_name MirrorPortal
extends HubStation

const ISAK_FRAMES: String = "res://scenes/player/isak_frames.tres"

## Se eligio cruzar el espejo (Entrar o Entrar sin guardar).
signal enter_requested

## Entrada de la vuelta (final_boss.entry.by_lap.<n>).
var entry: Dictionary = {}
## Isak cuyo reflejo se ve (lo pone HubRoom).
var isak: Isak

var _art: _MirrorArt


func _init() -> void:
	visual_kind = &"mirror"


func _ready() -> void:
	var size: Array = entry.get("size_tiles", [2, 3])
	width_tiles = int(size[0])
	height_tiles = int(size[1])
	if station_id.is_empty():
		station_id = &"final_mirror"
	super._ready()


## Proceso propio del reflejo.
func _process(delta: float) -> void:
	super._process(delta)
	if _art != null:
		_art.isak = isak
		_art.queue_redraw()


func get_art() -> Node2D:
	return _art


## El reflejo de Isak se ve en el cristal (falso cuando Isak Optimizado ha salido).
func set_reflection_visible(value: bool) -> void:
	if _art != null:
		_art.reflection = value


func is_reflection_visible() -> bool:
	return _art != null and _art.reflection


## Latido del espejo (0-1; la version corta y al aparecer).
func set_glow(value: float) -> void:
	if _art != null:
		_art.glow = clampf(value, 0.0, 1.0)


## Subida desde la carpeta (0 = dentro de la carpeta, 1 = en su sitio).
func set_rise(progress: float, from_y: float) -> void:
	var p: float = clampf(progress, 0.0, 1.0)
	if _art != null:
		_art.position.y = (from_y - global_position.y) * (1.0 - p)
		_art.modulate.a = p
		_art.scale = Vector2(1.0, maxf(p, 0.05))


func receive_pulse(area: Area2D) -> bool:
	if GameState.has_trash_pending():
		return false
	return super.receive_pulse(area)


func _create_panel() -> HubPanel:
	var panel := MirrorPanel.new()
	panel.enter_chosen.connect(_on_enter_chosen)
	return panel


func _build_visual(size: Vector2) -> Node2D:
	_art = _MirrorArt.new()
	_art.size = size
	_art.cfg = HubWorlds.final_boss_config().get("mirror", {})
	var frames: SpriteFrames = load(ISAK_FRAMES) as SpriteFrames if ResourceLoader.exists(ISAK_FRAMES) else null
	if frames != null and frames.has_animation(&"idle"):
		_art.texture = frames.get_frame_texture(&"idle", 0)
	return _art


func _show_visual_state(value: StringName) -> void:
	if _art != null:
		_art.state = value
		_art.queue_redraw()


func _on_enter_chosen() -> void:
	if get_state() != State.OPEN:
		return
	get_panel().close()
	enter_requested.emit()


## Marco dorado, cristal y reflejo (PROVISIONAL por codigo).
class _MirrorArt:
	extends Node2D
	var size: Vector2 = Vector2(128.0, 192.0)
	var cfg: Dictionary = {}
	var texture: Texture2D
	var isak: Isak
	var reflection: bool = true
	var glow: float = 0.0
	var state: StringName = &"off"

	func _c(key: String, fallback: String) -> Color:
		return Color.html(String(cfg.get(key, fallback)))

	func _draw() -> void:
		var outer := Rect2(Vector2.ZERO, size)
		var frame: float = 10.0
		draw_rect(outer, _c("frame_shadow", "#54442a"))
		draw_rect(outer.grow(-2.0), _c("frame", "#b0a064"))
		draw_rect(Rect2(Vector2(2.0, 2.0), Vector2(size.x - 4.0, 3.0)), _c("frame_light", "#d6c896"))
		draw_rect(Rect2(Vector2(2.0, 2.0), Vector2(3.0, size.y - 4.0)), _c("frame_light", "#d6c896"))
		var glass := outer.grow(-frame)
		draw_rect(glass, _c("glass", "#2a3346"))
		# Brillo diagonal del cristal.
		var light: Color = _c("glass_light", "#5a6b86")
		light.a = 0.35
		draw_colored_polygon(PackedVector2Array([glass.position + Vector2(8.0, 0.0), glass.position + Vector2(28.0, 0.0),
			glass.position + Vector2(0.0, 40.0), glass.position + Vector2(0.0, 20.0)]), light)
		if reflection and texture != null:
			var t: Array = cfg.get("reflection_tint", [1.12, 1.12, 1.18, 0.85])
			var tint := Color(float(t[0]), float(t[1]), float(t[2]), float(t[3]))
			var tex_size: Vector2 = texture.get_size()
			var scale_f: float = minf(glass.size.x / tex_size.x * 1.2, glass.size.y / tex_size.y)
			var draw_size: Vector2 = tex_size * scale_f
			var pos := Vector2(glass.get_center().x - draw_size.x * 0.5, glass.end.y - draw_size.y)
			# El reflejo mira hacia Isak (espejado); nunca parpadea (primer cuadro de idle).
			var flip: bool = isak != null and is_instance_valid(isak) and isak.global_position.x > global_position.x + size.x * 0.5
			if flip:
				draw_set_transform(Vector2(pos.x * 2.0 + draw_size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(texture, Rect2(pos, draw_size), false, tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var halo: Color = _c("halo", "#dde3ec")
		var strength: float = glow
		if state == &"prompt":
			strength = maxf(strength, 0.5)
		if strength > 0.0:
			halo.a = 0.6 * strength
			draw_rect(outer.grow(3.0), halo, false, 3.0)
