## Lee data/world6_objects.json (catalogo de objetos del Mundo 6, sus valores de
## ajuste y la paleta: variante B «Cielo de servidor» con el Debug base Lavanda,
## decididos por el usuario; 2026-11-03, docs/propuesta-mundo-6.md, paso 0).
## Se carga una vez y se comparte.
## Los tipos de los Mundos 1-5 siguen en World1ObjectsConfig ... World5ObjectsConfig.
class_name World6ObjectsConfig
extends RefCounted

const DEFAULT_PATH: String = "res://data/world6_objects.json"

static var _shared: Dictionary = {}


## Datos completos del archivo (vacio si no se puede leer).
static func data() -> Dictionary:
	if _shared.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_PATH))
		if parsed is Dictionary:
			_shared = parsed
		else:
			push_error("World6ObjectsConfig: no se pudo leer %s" % DEFAULT_PATH)
	return _shared


## Seccion de ajustes de un objeto ("airplane_switch", "session_node"...).
static func section(name: String) -> Dictionary:
	return data().get(name, {})


## Color de la paleta del Mundo 6 por nombre (`fallback` si no esta).
static func color(name: String, fallback: Color = Color.MAGENTA) -> Color:
	var palette: Dictionary = data().get("palette", {})
	if not palette.has(name):
		return fallback
	return Color(String(palette[name]))


## Tamano de tile (64).
static func tile_size() -> float:
	return float(data().get("tile_size", 64))
