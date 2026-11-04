## Camara por secciones del Mundo 6 (2026-11-03, paso 5 de
## docs/propuesta-mundo-6.md §11; 6-1 «Almacenamiento», §4.1; parametros en
## data/camera_sections.json). Niveles con camera.vertical "sections": torre
## (TowerCamera, como el 1-2) salvo en UNA banda de filas (scroll.section) con
## scroll forzado (ScrollCamera, como el Mundo 2). No es un nodo: Isak la avanza
## en cada step() y coloca su Camera2D en el centro que devuelve.
##
## - Torre fuera de la banda. Al entrar Isak en ella (pies por encima de su borde
##   de abajo) se enciende el scroll, PARADO al entrar (start_resume_row) hasta
##   que Isak sube; el borde que dana y el techo de carga solo cuentan con el
##   scroll encendido y fuera de esa parada de entrada.
## - El scroll se para ARRIBA (borde de arriba de la vista en el de la banda: la
##   parada de salida). Al salir Isak por encima, vuelve la torre y la banda queda
##   hecha (no se repite en el intento aunque vuelva a bajar).
## - Si baja por debajo de la banda estando aun en la parada de entrada, vuelve la
##   torre sin dano (el scroll no ha empezado).
## - Los cambios de modo se funden en blend_s (tiempo real).
## - En horizontal manda siempre la torre (sigue a Isak con suavizado), tambien
##   con el scroll: el nivel puede ser mas ancho que la vista.
## - Reaparecer (reset_for): dentro de la banda, scroll en la parada de su
##   seccion (ScrollCamera.reset_for); por encima, hecha; por debajo, pendiente.
class_name SectionCamera
extends RefCounted

const DEFAULT_PATH: String = "res://data/camera_sections.json"
const MODE_TOWER: StringName = &"tower"
const MODE_SCROLL: StringName = &"scroll"

var blend_s: float = 0.35
var tower: TowerCamera
var scroll: ScrollCamera

var _mode: StringName = MODE_TOWER
var _done: bool = false
var _center: Vector2 = Vector2.ZERO
var _blend_from: Vector2 = Vector2.ZERO
var _blend_left: float = 0.0
var _snapped: bool = false


static func load_from_file(path: String = DEFAULT_PATH) -> SectionCamera:
	var camera := SectionCamera.new()
	camera.tower = TowerCamera.load_from_file()
	camera.scroll = ScrollCamera.load_from_file()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("SectionCamera: no se pudo leer %s; se usan los valores por defecto." % path)
		return camera
	camera.blend_s = float(data.get("blend_s", camera.blend_s))
	# Techo visible al subir (2026-11-04): la torre deja ver el techo de encima de cada
	# banda y la parada de arriba del scroll, el de salida.
	var reveal: float = float(data.get("band_top_reveal_px", 0.0))
	camera.tower.band_top_reveal_px = reveal
	camera.scroll.band_top_reveal_px = reveal
	return camera


## Vista (px del mundo), limites (el grid), bandas de la torre y seccion scroll del
## nivel (con scroll.section = [y_from, y_to]).
func configure(view_size: Vector2, limits: Rect2, bands: PackedVector2Array, scroll_config: Dictionary,
		tile_px: float = 64.0) -> void:
	tower.configure(view_size, limits, bands)
	scroll.configure(view_size, limits, scroll_config, tile_px)
	_mode = MODE_TOWER
	_done = false
	_blend_left = 0.0
	_snapped = false
	if not scroll.has_band():
		push_error("SectionCamera: la seccion scroll no tiene 'section' [y_from, y_to]; solo torre.")


## Coloca la camara sin fundido con Isak en `feet` (al empezar o tras moverlo a
## mano): entra en la banda si esta dentro (scroll parado en la entrada).
func snap(feet: Vector2) -> Vector2:
	tower.snap(feet)
	if _mode == MODE_TOWER and not _done and in_band(feet):
		scroll.restart()
		_mode = MODE_SCROLL
	elif _mode == MODE_TOWER and feet.y < band().x:
		_done = true
	_blend_left = 0.0
	_snapped = true
	_center = _target()
	return _center


## Un paso: `feet` = pies de Isak, `on_floor` = apoyado, `delta` = tiempo real,
## `world_delta` = tiempo del mundo (el Debug frena el scroll). Devuelve el centro.
func update(feet: Vector2, on_floor: bool, delta: float, world_delta: float) -> Vector2:
	if not _snapped:
		return snap(feet)
	tower.update(feet, on_floor, delta)
	var b: Vector2 = band()
	if _mode == MODE_TOWER:
		if not _done and in_band(feet):
			scroll.restart()
			_switch(MODE_SCROLL)
		elif feet.y < b.x:
			_done = true
	elif feet.y < b.x:
		_done = true
		_switch(MODE_TOWER)
	elif feet.y > b.y and is_entry_parked():
		_switch(MODE_TOWER)
	if _mode == MODE_SCROLL:
		scroll.update(feet, world_delta)
	var target: Vector2 = _target()
	if _blend_left > 0.0:
		_blend_left = maxf(_blend_left - delta, 0.0)
		var t: float = 1.0 - _blend_left / maxf(blend_s, 0.001)
		_center = _blend_from.lerp(target, smoothstep(0.0, 1.0, t))
	else:
		_center = target
	return _center


## Reaparecer en `feet` (muerte): scroll en la parada de su seccion si esta en la
## banda; por encima de ella, hecha; por debajo, pendiente otra vez.
func reset_for(feet: Vector2) -> void:
	_done = feet.y < band().x
	_blend_left = 0.0
	if in_band(feet):
		scroll.reset_for(feet)
		_mode = MODE_SCROLL
	else:
		scroll.restart()
		_mode = MODE_TOWER
	tower.snap(feet)
	_snapped = true
	_center = _target()


func _switch(mode: StringName) -> void:
	_mode = mode
	_blend_from = _center
	_blend_left = blend_s


func _target() -> Vector2:
	if _mode == MODE_SCROLL:
		return Vector2(tower.get_center().x, scroll.get_center().y)
	return tower.get_center()


## Banda del scroll en px (x = arriba, y = abajo).
func band() -> Vector2:
	return scroll.get_band()


func in_band(feet: Vector2) -> bool:
	var b: Vector2 = band()
	return b.y > b.x and feet.y >= b.x and feet.y < b.y


func get_mode() -> StringName:
	return _mode


func get_center() -> Vector2:
	return _center


## El scroll esta encendido (Isak dentro de la banda).
func is_scrolling() -> bool:
	return _mode == MODE_SCROLL


## Scroll encendido pero aun en la parada de entrada (no ha empezado a subir).
func is_entry_parked() -> bool:
	return _mode == MODE_SCROLL and scroll.get_parked_id() == &"start"


## El borde que dana y el techo de carga cuentan ahora.
func edge_active() -> bool:
	return _mode == MODE_SCROLL and not is_entry_parked()


## La banda ya se recorrio en este intento (Isak salio por arriba).
func is_done() -> bool:
	return _done


func is_blending() -> bool:
	return _blend_left > 0.0
