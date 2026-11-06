## Senal de «danado» o «bloqueado» (Kernel M1, 2026-11-05, pedido del usuario: «si hay algo que no
## funcione, cambiale el color o coloca una senal de danado o bloqueado»). Todo objeto que en Kernel
## no funciona a proposito la lleva: tinte apagado y rojizo en su dibujo (lo aplica quien la pone,
## con tint_color()) y un icono dibujado por codigo, legible a distancia, encima del objeto:
## - KIND_DAMAGED: placa oscura con un triangulo de aviso partido por una grieta (receptor con fails);
## - KIND_BLOCKED: placa oscura con un candado y un aspa (puente que no se tiende).
## Late despacio (alfa) y, con flash(), destella al intentar usar el objeto. Valores en la seccion
## broken_mark de data/world1_objects.json (colores de la paleta del Mundo 1, alerta = dano). Nunca
## en Caché: solo la ponen objetos con fails (Kernel) o enlazados a uno.
class_name BrokenMark
extends Node2D

const KIND_DAMAGED: StringName = &"damaged"
const KIND_BLOCKED: StringName = &"blocked"

## Tipo de icono (KIND_DAMAGED o KIND_BLOCKED).
@export var kind: StringName = KIND_DAMAGED

var _config: Dictionary = World1ObjectsConfig.section("broken_mark")
var _time: float = 0.0
var _flash_left: float = 0.0


## Pone una senal de `kind` como hija de `host` en `offset` (px locales del host). Devuelve la senal.
static func attach(host: Node, mark_kind: StringName, offset: Vector2) -> BrokenMark:
	var mark := BrokenMark.new()
	mark.name = "BrokenMark"
	mark.kind = mark_kind
	mark.position = offset
	mark.z_index = int(mark._config.get("z_index", 5))
	host.add_child(mark)
	return mark


## Tinte del dibujo del objeto que no funciona (apagado y rojizo).
static func tint_color() -> Color:
	var c: Array = World1ObjectsConfig.section("broken_mark").get("tint", [0.72, 0.45, 0.45, 1.0])
	return Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]) if c.size() > 3 else 1.0)


## Destello al intentar usar el objeto (pulso a un receptor que falla).
func flash() -> void:
	_flash_left = float(_config.get("flash_s", 0.6))
	queue_redraw()


func is_flashing() -> bool:
	return _flash_left > 0.0


func _process(delta: float) -> void:
	_time += delta
	if _flash_left > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
	queue_redraw()


func _color(name: String, fallback: Color) -> Color:
	var hex: String = String(_config.get("colors", {}).get(name, ""))
	return Color(hex) if not hex.is_empty() else fallback


func _draw() -> void:
	var size: float = float(_config.get("size_px", 36.0))
	var h: float = size * 0.5
	var dark: Color = _color("plate", Color("#0b0e1a"))
	var red: Color = _color("mark", Color("#ff4a2a"))
	var red_dark: Color = _color("mark_shadow", Color("#a3221c"))
	var light: Color = _color("light", Color("#f2f4f8"))
	var period: float = maxf(float(_config.get("pulse_s", 1.2)), 0.1)
	var beat: float = 0.5 + 0.5 * sin(_time * TAU / period)
	var alpha: float = lerpf(float(_config.get("alpha_min", 0.75)), 1.0, beat)
	var flashing: bool = _flash_left > 0.0 and int(floor(_flash_left * 12.0)) % 2 == 0
	var ink: Color = light if flashing else red
	var plate := Rect2(-h, -h, size, size)
	draw_rect(plate.grow(2.0), Color(red_dark, alpha))
	draw_rect(plate, Color(dark, alpha))
	ink.a = alpha
	if kind == KIND_BLOCKED:
		# Candado: arco y cuerpo, con un aspa encima.
		var body := Rect2(-h * 0.5, -h * 0.1, h, h * 0.75)
		draw_arc(Vector2(0.0, -h * 0.1), h * 0.32, PI, TAU, 12, ink, 3.0)
		draw_rect(body, ink)
		draw_rect(Rect2(-2.0, h * 0.1, 4.0, h * 0.3), Color(dark, alpha))
		var x: float = h * 0.78
		draw_line(Vector2(-x, -x), Vector2(x, x), Color(light if not flashing else red, alpha), 3.0)
		draw_line(Vector2(x, -x), Vector2(-x, x), Color(light if not flashing else red, alpha), 3.0)
	else:
		# Triangulo de aviso partido por una grieta.
		var tri := PackedVector2Array([Vector2(0.0, -h * 0.78), Vector2(h * 0.8, h * 0.62), Vector2(-h * 0.8, h * 0.62)])
		draw_colored_polygon(tri, ink)
		var crack := PackedVector2Array([Vector2(-h * 0.1, -h * 0.7), Vector2(h * 0.12, -h * 0.25),
			Vector2(-h * 0.12, h * 0.05), Vector2(h * 0.15, h * 0.35), Vector2(-h * 0.05, h * 0.62)])
		draw_polyline(crack, Color(dark, alpha), 3.0)
		draw_rect(Rect2(h * 0.32, h * 0.12, 3.0, 8.0), Color(dark, alpha))
