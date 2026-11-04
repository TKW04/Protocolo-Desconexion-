## Copias optimizadas del Mundo 6 «La Nube» (paso 3 de docs/propuesta-mundo-6.md §11;
## reglas de §3.3, efecto 2 de §3.1 y §9.1 regla 5). No son tipos nuevos: un enemigo de
## los Mundos 1-5 con `level_params.optimized: true` crea este ayudante, que le aplica lo
## comun a todas las copias (valores en la seccion `optimized` de data/world6_objects.json):
## - velocidad x speed_scale (1,25): `speed_fields` del tipo se multiplican y
##   `time_fields` (esperas entre ataques) se dividen; el aviso nunca baja de
##   min_warn_frames (6) cuadros (regla fija de 6-12 cuadros);
## - SIN SONIDO PROPIO: marca el nodo con SILENCED_META y AudioManager no reproduce las
##   senales de sus nodos (ni las de las piezas que lance, si el enemigo las marca);
##   el aviso visual se mantiene;
## - aspecto plata (sombreador que lleva el color hacia `silver`) con un FILO del
##   debug_colors de su mundo de origen (`edge_colors`, regla 5 de la paleta) y, como no
##   suenan, un DESTELLO del filo mientras avisa (accesibilidad); nunca rojo;
## - textos sin chistes y lo que el tipo no hace de copia (`overrides`: propiedades que se sustituyen);
## - «prediccion» (efecto 2 de §3.1): con Isak dentro de la zona sin senal de un
##   interruptor Modo Avion (AirplaneSwitch.isak_in_no_signal) las copias que persiguen o
##   apuntan (`tracks`) PIERDEN EL RASTRO: se paran lost_s (copy_lost_s de la seccion
##   airplane_switch, 1 s) con un «?» y no lo vuelven a buscar hasta que Isak sale o la zona
##   se cierra. Siguen danando por contacto y lo ya lanzado (o ya avisado) sigue su camino.
## Cada enemigo decide que significa «buscar» (can_track); «avisar» son sus `warn_states`
## (o su is_copy_warning()); el ayudante solo lleva la cuenta y dibuja.
class_name OptimizedCopy
extends RefCounted

## Metadato de AudioManager: el nodo no suena (sus senales no reproducen nada).
const SILENCED_META: StringName = &"audio_silenced"
## Metadato del enemigo: es una copia optimizada.
const COPY_META: StringName = &"optimized_copy"
const SECTION: String = "optimized"
const FX_NAME: String = "OptimizedEdge"

## Plata + FILO con la forma del dibujo (2026-11-04, ajustes del 6-1 tras la prueba del
## usuario: el filo era un rectangulo alrededor de la caja del cuerpo y en la Copia de
## Notificacion se veia un recuadro). Con edge_texels > 0 los pixeles transparentes a esa
## distancia (en texeles) de uno opaco se pintan con edge_color: contorno de la silueta.
## Las primitivas (draw_rect, draw_circle) usan una textura blanca opaca: no reciben filo.
const SILVER_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec4 silver : source_color = vec4(0.77, 0.80, 0.85, 1.0);
uniform float strength = 0.8;
uniform vec4 edge_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float edge_texels = 0.0;
uniform float edge_alpha = 1.0;
void fragment() {
	vec4 raw = texture(TEXTURE, UV);
	vec4 c = raw * COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l) * silver.rgb * 1.15, strength);
	if (edge_texels > 0.0 && raw.a < 0.5) {
		float m = 0.0;
		for (int k = 1; k <= 8; k++) {
			if (float(k) > edge_texels) {
				break;
			}
			for (int i = 0; i < 8; i++) {
				float ang = float(i) * 0.785398;
				vec2 o = vec2(cos(ang), sin(ang)) * TEXTURE_PIXEL_SIZE * float(k);
				m = max(m, texture(TEXTURE, UV + o).a);
			}
		}
		if (m > 0.5) {
			// COLOR ya trae el alfa de la textura (0 aqui): el del filo va en edge_alpha.
			c = vec4(edge_color.rgb, edge_color.a * edge_alpha);
		}
	}
	COLOR = c;
}
"""
## Filo: «outline» = contorno de la silueta por el sombreador (dibujos con textura: la
## Burbuja, el Influencer); «shape» = el enemigo lo dibuja con su forma
## (draw_copy_edge: el Fantasma); «rect» = rectangulo de su caja (solo cuerpos
## rectangulares: la tarjeta del video, el cartel de la oferta).
const EDGE_OUTLINE: String = "outline"
const EDGE_SHAPE: String = "shape"
const EDGE_RECT: String = "rect"

static var _shader: Shader

var host: Node2D
var type_id: String = ""
## Mundo de origen (1-5) y su filo.
var world: int = 0
var edge_color: Color = Color.WHITE
var tracks: bool = false
var warn_states: PackedStringArray = []
var lost_s: float = 1.0
var speed_scale: float = 1.25
var edge_px: float = 2.0
var flash_px: float = 4.0
var flash_hz: float = 10.0
## Como se dibuja el filo (EDGE_OUTLINE, EDGE_SHAPE o EDGE_RECT; `edge` del tipo).
var edge_mode: String = EDGE_RECT
var _material: ShaderMaterial

var _lost_left: float = 0.0
var _suppressed: bool = false
var _time: float = 0.0
var _fx: Node2D


# --- Datos ---

static func config() -> Dictionary:
	return World6ObjectsConfig.section(SECTION)


static func type_config(id: String) -> Dictionary:
	return (config().get("types", {}) as Dictionary).get(id, {})


## Tipos que admiten `optimized` (los cinco de §3.3).
static func type_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for key: Variant in config().get("types", {}):
		if not String(key).begins_with("_"):
			out.append(String(key))
	return out


static func edge_color_for(world_id: int) -> Color:
	var edges: Dictionary = config().get("edge_colors", {})
	return Color(String(edges.get(str(world_id), "#ffffff")))


static func is_optimized(node: Object) -> bool:
	return node != null and node.has_meta(COPY_META)


static func is_silenced(node: Object) -> bool:
	return node != null and bool(node.get_meta(SILENCED_META, false))


static func silence(node: Object) -> void:
	if node != null:
		node.set_meta(SILENCED_META, true)


## Aplica lo comun de las copias a `node` (enemigo de tipo `id`). Llamar una sola vez:
## el enemigo guarda lo que devuelve (null si el tipo no admite `optimized`).
static func attach(node: Node2D, id: String) -> OptimizedCopy:
	var cfg: Dictionary = type_config(id)
	if cfg.is_empty():
		push_error("OptimizedCopy: '%s' no admite optimized (seccion optimized.types)." % id)
		return null
	var copy := OptimizedCopy.new()
	copy.host = node
	copy.type_id = id
	copy._setup(cfg)
	return copy


func _setup(cfg: Dictionary) -> void:
	var all: Dictionary = config()
	world = int(cfg.get("world", 0))
	edge_color = edge_color_for(world)
	tracks = bool(cfg.get("tracks", false))
	for state: Variant in cfg.get("warn_states", []):
		warn_states.append(String(state))
	# 2026-11-04 (ajustes del Mundo 6): cada tipo puede ir mas rapido que el comun.
	speed_scale = float(cfg.get("speed_scale", all.get("speed_scale", 1.25)))
	edge_px = float(all.get("edge_px", 2.0))
	flash_px = float(all.get("flash_px", 4.0))
	flash_hz = float(all.get("flash_hz", 10.0))
	edge_mode = String(cfg.get("edge", EDGE_RECT))
	lost_s = float(World6ObjectsConfig.section("airplane_switch").get("copy_lost_s", 1.0))
	for field: Variant in cfg.get("speed_fields", []):
		var f := String(field)
		if f in host:
			host.set(f, float(host.get(f)) * speed_scale)
	for field: Variant in cfg.get("time_fields", []):
		var f := String(field)
		if f in host:
			host.set(f, float(host.get(f)) / speed_scale)
	var overrides: Dictionary = cfg.get("overrides", {})
	for key: Variant in overrides:
		if String(key) in host:
			host.set(String(key), overrides[key])
	# Params de la copia (2026-11-04: mas vida y movimientos propios), con los nombres de
	# los params del nivel (health -> max_health, como GeneratedLevel); los lee tambien
	# tools/world6_model.py (lower) para el validador.
	var params: Dictionary = cfg.get("params", {})
	for key: Variant in params:
		var prop: String = "max_health" if String(key) == "health" else String(key)
		if prop in host:
			host.set(prop, params[key])
	var min_frames: int = int(all.get("min_warn_frames", 6))
	if "anticipation_frames" in host:
		host.set("anticipation_frames", maxi(int(host.get("anticipation_frames")), min_frames))
	host.set_meta(COPY_META, true)
	silence(host)
	_apply_silver(all)
	_fx = _CopyEdge.new()
	_fx.name = FX_NAME
	(_fx as _CopyEdge).copy = self
	_fx.z_as_relative = true
	_fx.z_index = 1
	host.add_child(_fx)


func _apply_silver(all: Dictionary) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SILVER_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("silver", World6ObjectsConfig.color(String(all.get("silver", "plata_clara")), Color("#c4cbd8")))
	mat.set_shader_parameter("strength", float(all.get("silver_strength", 0.8)))
	mat.set_shader_parameter("edge_color", edge_color)
	mat.set_shader_parameter("edge_texels", edge_px if edge_mode == EDGE_OUTLINE else 0.0)
	_material = mat
	host.material = mat
	# Solo sus propios sprites (hijos directos): lo que lanza (ola, rayo) conserva sus
	# colores de aviso.
	for child: Node in host.get_children():
		if (child is AnimatedSprite2D or child is Sprite2D) and (child as CanvasItem).material == null:
			(child as CanvasItem).material = mat


# --- Rastro (zona sin senal) ---

## Avanza `dt` (tiempo del mundo). Verdadero en el paso en que pierde el rastro.
func update(dt: float) -> bool:
	_time += dt
	var inside: bool = host.is_inside_tree() and AirplaneSwitch.isak_in_no_signal(host.get_tree())
	if inside and not _suppressed:
		_suppressed = true
		_lost_left = lost_s if tracks else 0.0
		return tracks
	if not inside:
		_suppressed = false
		_lost_left = 0.0
	else:
		_lost_left = maxf(_lost_left - dt, 0.0)
	return false


## Puede buscar a Isak (no lo ha perdido en una zona sin senal).
func can_track() -> bool:
	return not (tracks and _suppressed)


## Esta parada con el «?» (lost_s tras perder el rastro).
func is_confused() -> bool:
	return _lost_left > 0.0


func get_lost_left() -> float:
	return _lost_left


## Al reaparecer Isak: vuelve a buscar.
func reset() -> void:
	_suppressed = false
	_lost_left = 0.0


func get_edge_node() -> Node2D:
	return _fx


## Destello del filo encendido ahora (mientras el enemigo avisa).
func is_flash_on() -> bool:
	return is_warning() and int(floor(_time * flash_hz)) % 2 == 0


## El enemigo esta avisando: su is_copy_warning() o su estado en `warn_states` del tipo.
func is_warning() -> bool:
	if host.has_method("is_copy_warning"):
		return bool(host.call("is_copy_warning"))
	return host.has_method("get_state") and warn_states.has(String(host.call("get_state")))


func get_time() -> float:
	return _time


func get_material() -> ShaderMaterial:
	return _material


## Grosor del filo del sombreador ahora (texeles; 0 si el filo no es «outline» o el
## enemigo no se ve): edge_px, y edge_px + flash_px mientras destella.
func get_outline_texels() -> float:
	if edge_mode != EDGE_OUTLINE:
		return 0.0
	if host.has_method("is_copy_drawn") and not bool(host.call("is_copy_drawn")):
		return 0.0
	return edge_px + flash_px if is_flash_on() else edge_px


## Dibuja el filo un rectangulo alrededor de la caja del cuerpo (solo con edge «rect»).
func draws_box() -> bool:
	return edge_mode == EDGE_RECT


func _sync_material() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("edge_texels", get_outline_texels())
	var alpha: float = 1.0
	if host.has_method("get_alpha"):
		alpha = clampf(float(host.call("get_alpha")) / 0.6, 0.0, 1.0)
	_material.set_shader_parameter("edge_alpha", alpha)


## Filo de la copia: contorno del cuerpo en el color de su mundo, destello mientras avisa
## y «?» al perder el rastro. Sigue al enemigo (hijo suyo).
class _CopyEdge:
	extends Node2D
	var copy: OptimizedCopy

	func _process(_delta: float) -> void:
		if copy != null:
			copy._sync_material()
		queue_redraw()

	func _draw() -> void:
		if copy == null or not is_instance_valid(copy.host):
			return
		var host: Node2D = copy.host
		if host.has_method("is_copy_drawn") and not bool(host.call("is_copy_drawn")):
			return
		var alpha: float = 1.0
		if host.has_method("get_alpha"):
			alpha = clampf(float(host.call("get_alpha")) / 0.6, 0.0, 1.0)
		if alpha <= 0.0:
			return
		var rect: Rect2 = (host.call("get_body_rect") as Rect2) if host.has_method("get_body_rect") else Rect2()
		rect.position -= host.global_position
		var color := Color(copy.edge_color, alpha)
		if copy.edge_mode == EDGE_SHAPE and host.has_method("draw_copy_edge"):
			host.call("draw_copy_edge", self, color, copy.edge_px)
			if copy.is_flash_on():
				host.call("draw_copy_edge", self, color, copy.edge_px + copy.flash_px)
		elif copy.edge_mode == EDGE_RECT:
			draw_rect(rect.grow(copy.edge_px * 0.5), color, false, copy.edge_px)
			if copy.is_flash_on():
				draw_rect(rect.grow(copy.edge_px + copy.flash_px * 0.5), color, false, copy.flash_px)
		if copy.is_confused():
			var font: Font = ThemeDB.fallback_font
			draw_string(font, Vector2(rect.position.x, rect.position.y - 8.0), "?", HORIZONTAL_ALIGNMENT_CENTER,
				rect.size.x, 22, Color(copy.edge_color, 1.0))
