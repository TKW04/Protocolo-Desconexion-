## Penumbra y luz del «Cuarto de Isak» (arena 6-final; paso 25 de
## docs/propuesta-mundo-6.md §7.3, 2026-11-04; PROVISIONAL por codigo con la paleta
## B). Doc: el cuarto esta a oscuras salvo la luz del celular. Un ColorRect que cubre
## la arena con assets/shaders/final_room_dark.gdshader, por encima del cuarto
## dibujado (IsakOptimizedFx layer room, z 38) y por debajo de los avisos, ataques y
## cuentas (IsakOptimizedFx layer front, z 40) y de la copia (z 41): lo jugable se ve
## siempre. Luces (arena.light de data/bosses/isak_optimized.json):
## - el CONO DEL CELULAR de Isak, que lo sigue hacia donde mira, y un halo corto a
##   su alrededor (siempre se le ve);
## - la luz FRIA de la copia (es señal);
## - la pantalla del celular del cuarto mientras no esta en Modo Avion (al
##   desconectarlo el cuarto se queda a oscuras: dark_alpha_off y sin cono);
## - las zonas sin señal abiertas (se lee su anillo) y el aparato que toca.
## El Modo oscuro del Mundo 4 no se usa (sin acechadores). Tiempo real del dibujo.
class_name FinalRoomLight
extends ColorRect

const SHADER: Shader = preload("res://assets/shaders/final_room_dark.gdshader")
const MAX_LIGHTS: int = 8

var boss: IsakOptimized
var _cfg: Dictionary = {}
var _lights: PackedVector4Array = PackedVector4Array()
var _dark: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	if boss != null:
		_cfg = boss.arena_value("light", {}) as Dictionary


func _tiles(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback)) * World6ObjectsConfig.tile_size()


## Rectangulo de la arena en globales (origen y tamano), con el ColorRect encima.
func place(origin: Vector2, rect_size: Vector2) -> void:
	global_position = origin
	size = rect_size
	var mat := material as ShaderMaterial
	mat.set_shader_parameter(&"rect_origin", origin)
	mat.set_shader_parameter(&"rect_size", rect_size)
	var name_c: String = String(_cfg.get("dark_color", "nube_noche"))
	mat.set_shader_parameter(&"dark_color", World6ObjectsConfig.color(name_c, Color("#0b0e15")))
	mat.set_shader_parameter(&"steps", float(_cfg.get("steps", 3)))
	mat.set_shader_parameter(&"pixel", float(_cfg.get("pixel_px", 4)))
	mat.set_shader_parameter(&"tint_color", World6ObjectsConfig.color(String(_cfg.get("tint_color", "plata_clara")), Color("#c4cbd8")))
	mat.set_shader_parameter(&"tint_alpha", float(_cfg.get("tint_alpha", 0.1)))


## El cuarto esta del todo a oscuras (el celular del cuarto ya en Modo Avion).
func is_dark() -> bool:
	return _dark


## Luces que se pintan ahora (x, y, radio, fuerza; pruebas).
func get_lights() -> PackedVector4Array:
	return _lights


func is_cone_on() -> bool:
	return not _dark and visible


func refresh() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var mat := material as ShaderMaterial
	_lights = PackedVector4Array()
	var phone_on: bool = true
	for sw: AirplaneSwitch in boss.get_devices():
		if sw.device == &"phone" and sw.is_disconnected():
			phone_on = false
		var c: Vector2 = sw.get_zone_center()
		if sw.is_active():
			_add(c, sw.get_radius_px() + 8.0, float(_cfg.get("zone_light", 0.45)))
		elif sw.device == &"phone" and not sw.is_disconnected():
			_add(c, _tiles("phone_glow_tiles", 1.4), float(_cfg.get("phone_light", 0.7)))
		elif sw.is_highlighted():
			_add(c, _tiles("device_glow_tiles", 1.0), 0.6)
	_dark = not phone_on
	var isak: Isak = boss.find_isak()
	if isak != null:
		var phone: Vector2 = isak.global_position + Vector2(isak.facing * 12.0, -52.0)
		_add(phone, _tiles("isak_glow_tiles", 1.3), 1.0)
		mat.set_shader_parameter(&"cone_origin", phone)
		mat.set_shader_parameter(&"cone_dir", Vector2(signf(isak.facing) if isak.facing != 0.0 else 1.0, 0.18).normalized())
	if not boss.is_copy_hidden():
		_add(boss.get_copy_rect().get_center(), _tiles("copy_glow_tiles", 1.6), float(_cfg.get("copy_light", 0.8)))
	mat.set_shader_parameter(&"cone_on", 0.0 if _dark or isak == null else 1.0)
	mat.set_shader_parameter(&"cone_length", _tiles("cone_tiles", 5.5))
	mat.set_shader_parameter(&"cone_cos", cos(deg_to_rad(float(_cfg.get("cone_half_angle_deg", 30.0)))))
	mat.set_shader_parameter(&"dark_alpha", float(_cfg.get("dark_alpha_off" if _dark else "dark_alpha", 0.55)))
	var padded: PackedVector4Array = _lights.duplicate()
	while padded.size() < MAX_LIGHTS:
		padded.append(Vector4.ZERO)
	mat.set_shader_parameter(&"lights", padded)
	mat.set_shader_parameter(&"light_count", mini(_lights.size(), MAX_LIGHTS))


func _add(p: Vector2, radius: float, strength: float) -> void:
	if _lights.size() < MAX_LIGHTS:
		_lights.append(Vector4(p.x, p.y, radius, strength))
