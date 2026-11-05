## Panel de subniveles de una carpeta del hub (docs/propuesta-hub-y-guardado.md
## §3.3; paso 7 de §6.2). Textos y colores en la seccion folders de
## data/hub.json; estados de HubWorlds.
## - Titulo: «Mundo N - Nombre»; linea con el nivel de acceso de la vuelta actual
##   («Acceso: Caché», HubWorlds.access_label(); no se elige: solo cambia con el
##   rollback; la UI nunca dice vuelta ni Easy/Normal/Hard).
## - Mundo sin subniveles en la vuelta (2026-10-21, Mundo 2 tras el jefe del
##   Mundo 1): una linea «Próximamente» (folders.texts.empty_world) y Volver.
## - Una opcion por subnivel de la vuelta actual con su estado: Completado (y
##   puntos capturados/total), Nuevo, Bloqueado o Proximamente; y Volver.
## - Pulso sobre un subnivel disponible o completado: emite level_chosen (la
##   carpeta cierra el panel e Isak se va por el vortice). Sobre uno bloqueado:
##   mensaje (Bloqueado / Proximamente) y no pasa nada mas. Salto o Volver:
##   close_requested.
## - Cambios sin guardar (paso 10, primer hub guiado; decision 2026-10-15):
##   SIEMPRE que se elige un subnivel disponible o completado con
##   GameState.has_unsaved_changes(), antes de entrar se pide confirmacion
##   («¿Seguro? Aún no has guardado.»: Entrar sin guardar / Volver). Volver (o
##   salto) deja en la lista del panel; con todo guardado entra directo. Desde
##   el 2026-10-16 el aviso anade el riesgo del game over (confirm_unsaved_risk:
##   «Si caes sin guardar, Eco te devolverá a tu última copia.»).
## - Iconos (2026-10-26, peticion del usuario): cada subnivel lleva su icono
##   (icon de worlds; gris, variante _off, si esta bloqueado o «Próximamente»), y
##   Volver / Entrar sin guardar los de folders.option_icons.
## - Linea del check (2026-10-26): bajo el acceso, lo que falta para el check de
##   la carpeta («Para el check: puntos, recuerdos», HubWorlds.world_missing) o
##   «Todo obtenido» (HubWorlds.is_world_all_done).
class_name FolderPanel
extends HubPanel

enum Mode { LIST, CONFIRM_UNSAVED }

const OPTION_BACK: StringName = &"back"
const OPTION_ENTER_UNSAVED: StringName = &"enter_unsaved"
const OPTION_STAY: StringName = &"stay"

## Se eligio entrar al subnivel `level_id`.
signal level_chosen(level_id: StringName)

## Mundo de la carpeta (entrada de worlds de data/hub.json).
var world_entry: Dictionary = {}

var _folders: Dictionary = HubData.section("folders")
var _mode: Mode = Mode.LIST
## Subnivel pendiente de confirmar (modo CONFIRM_UNSAVED).
var _pending_level: StringName = &""


func open() -> void:
	_mode = Mode.LIST
	_pending_level = &""
	super.open()


func get_mode() -> Mode:
	return _mode


## Verdadero mientras se pide confirmar la entrada sin guardar.
func is_confirming_unsaved() -> bool:
	return _mode == Mode.CONFIRM_UNSAVED


func get_pending_level() -> StringName:
	return _pending_level


## Rellena el panel con el estado actual de GameState.
func refresh() -> void:
	if _title == null:
		return
	var texts: Dictionary = _folders.get("texts", {})
	var colors: Dictionary = _folders.get("colors", {})
	if _mode == Mode.CONFIRM_UNSAVED:
		set_title(String(texts.get("confirm_unsaved_title", "")))
		var lines: Array = [{"text": level_text(_level(_pending_level)), "color": String(colors.get("summary", "texto_tenue"))}]
		var risk: String = String(texts.get("confirm_unsaved_risk", ""))
		if not risk.is_empty():
			lines.append({"text": risk, "color": String(colors.get("message", "texto_claro"))})
		set_lines(lines)
		set_options([{"id": OPTION_ENTER_UNSAVED, "text": String(texts.get("option_enter_unsaved", "")),
				"icon": option_icon_path(OPTION_ENTER_UNSAVED)},
			{"id": OPTION_STAY, "text": String(texts.get("option_stay", "Volver")), "icon": option_icon_path(OPTION_STAY)}])
		set_hints("hub_confirm")
		super.refresh()
		return
	set_title(HubWorlds.panel_title(world_entry))
	var lines: Array = [{"text": HubWorlds.access_label(), "color": String(colors.get("summary", "texto_tenue"))}]
	# Mundo sin subniveles en la vuelta (Mundo 2 recien desbloqueado): «Próximamente».
	if HubWorlds.levels_for_lap(world_entry).is_empty():
		lines.append({"text": String(texts.get("empty_world", "")), "color": String(colors.get("message", "texto_claro"))})
	else:
		var done: bool = HubWorlds.is_world_all_done(world_entry)
		lines.append({"text": todo_text(), "color": String(colors.get("todo_done" if done else "todo_missing", "texto_tenue"))})
	set_lines(lines)
	var options: Array = []
	for level: Dictionary in HubWorlds.levels_for_lap(world_entry):
		options.append({"id": StringName(String(level.get("id", ""))), "text": level_text(level), "icon": level_icon_path(level)})
	options.append({"id": OPTION_BACK, "text": String(texts.get("option_back", "Volver")), "icon": option_icon_path(OPTION_BACK)})
	set_options(options)
	# Sin subniveles solo queda Volver: nada que elegir ni que entrar (2026-10-22,
	# la carpeta del Mundo 2 decia «Pulso: entrar»).
	var empty: bool = HubWorlds.levels_for_lap(world_entry).is_empty()
	set_hints("hub_folder_empty" if empty else "hub_folder")
	super.refresh()


## Linea del check: «Todo obtenido» o «Para el check: <lo que falta>».
func todo_text() -> String:
	var texts: Dictionary = _folders.get("texts", {})
	if HubWorlds.is_world_all_done(world_entry):
		return String(texts.get("todo_done", ""))
	var parts: Dictionary = texts.get("todo_parts", {})
	var names: PackedStringArray = []
	for key: String in HubWorlds.world_missing(world_entry):
		names.append(String(parts.get(key, key)))
	return String(texts.get("todo_missing", "%s")) % ", ".join(names)


## Icono del subnivel (icon de worlds o level_icon_unknown); bloqueado o
## «Próximamente», su variante gris _off.
func level_icon_path(level: Dictionary) -> String:
	var path: String = String(level.get("icon", _folders.get("level_icon_unknown", "")))
	if HubWorlds.level_state(world_entry, level) == HubWorlds.STATE_LOCKED and path.ends_with("_00.png"):
		var off: String = path.trim_suffix("_00.png") + "_off_00.png"
		if ResourceLoader.exists(off):
			return off
	return path


## Ruta del icono de la opcion `id` (folders.option_icons; vacia si no tiene).
func option_icon_path(id: StringName) -> String:
	return String(_folders.get("option_icons", {}).get(String(id), ""))


## Estado del subnivel `level_id` (HubWorlds.STATE_*; locked si no esta).
func get_level_state(level_id: StringName) -> StringName:
	var level: Dictionary = _level(level_id)
	return HubWorlds.STATE_LOCKED if level.is_empty() else HubWorlds.level_state(world_entry, level)


## Texto del subnivel: «1-1 Bandeja de entrada - Completado 9/9 - Power bank 1/1»
## (el power bank solo si el mapa tiene alguno; « - Fragmento ?» / « - Fragmento
## 1/1» si guarda un fragmento del mensaje sellado), «... - Nuevo».
## El jefe (kind "boss") sale como «Jefe: Alerta Mayor - Nuevo», sin id ni
## puntos (la arena no tiene puntos de atencion).
func level_text(level: Dictionary) -> String:
	var texts: Dictionary = _folders.get("texts", {})
	var id: String = String(level.get("id", ""))
	var name: String = String(level.get("name", id))
	# Kernel (paso 2 de docs/propuesta-kernel.md): el jugador ve el numero de siempre
	# (1-1, no 1-1k: la UI nunca habla de vueltas).
	var shown: String = String(level.get("base_level", id))
	var state: StringName = HubWorlds.level_state(world_entry, level)
	var label: String = state_text(level)
	if HubWorlds.is_boss(level):
		return String(texts.get("boss_level", "%s - %s")) % [name, label]
	if state == HubWorlds.STATE_COMPLETED:
		var text: String = String(texts.get("level_points", "%s %s %s %d/%d")) % [shown, name, label,
			GameState.get_captured_points(StringName(id)).size(), HubWorlds.level_points_total(id)]
		# Power banks del mapa (coleccionable puro, 2026-10-25), como los puntos.
		var banks: Vector2i = GameState.get_level_power_bank_progress(StringName(id))
		if banks.y > 0:
			text += String(texts.get("level_power_banks", " %d/%d")) % [banks.x, banks.y]
		# Fragmento del mensaje sellado que guarda el mapa (tanda K2 de
		# docs/propuesta-kernel.md §4.2): «?» hasta encontrarlo.
		var fragment: StringName = MemoryCatalog.shared().fragment_for_level(StringName(id))
		if not fragment.is_empty():
			var key: String = "level_fragment_found" if GameState.has_memory(fragment) else "level_fragment_missing"
			text += String(texts.get(key, ""))
		return text
	return String(texts.get("level", "%s %s")) % [shown, name] + " - " + label


## Nombre del estado del subnivel (Completado, Nuevo, Bloqueado, Proximamente).
## Un subnivel con `available_text` (data/hub.json) lo usa en vez de «Nuevo»
## mientras esta disponible: el 2-2 sale como «Siguiente video» tras el 2-1
## (paso 13 de docs/propuesta-mundo-2.md, §4.6).
func state_text(level: Dictionary) -> String:
	var texts: Dictionary = _folders.get("texts", {})
	match HubWorlds.level_state(world_entry, level):
		HubWorlds.STATE_COMPLETED:
			return String(texts.get("state_completed", ""))
		HubWorlds.STATE_AVAILABLE:
			return String(level.get("available_text", texts.get("state_available", "")))
	if HubWorlds.is_coming_soon(level):
		return String(texts.get("state_coming_soon", ""))
	return String(texts.get("state_locked", ""))


# --- HubPanel ---

func _on_confirm(id: StringName) -> void:
	match id:
		OPTION_BACK:
			close_requested.emit()
			return
		OPTION_ENTER_UNSAVED:
			var pending: StringName = _pending_level
			_back_to_list()
			if not pending.is_empty():
				level_chosen.emit(pending)
			return
		OPTION_STAY:
			_back_to_list()
			return
	var level: Dictionary = _level(id)
	if level.is_empty():
		return
	var texts: Dictionary = _folders.get("texts", {})
	var colors: Dictionary = _folders.get("colors", {})
	if HubWorlds.level_state(world_entry, level) == HubWorlds.STATE_LOCKED:
		var key: String = "message_coming_soon" if HubWorlds.is_coming_soon(level) else "message_locked"
		set_message(String(texts.get(key, "")), String(colors.get("message", "texto_claro")))
		return
	if GameState.has_unsaved_changes():
		_mode = Mode.CONFIRM_UNSAVED
		_pending_level = id
		_selected = 0
		set_message("")
		refresh()
		return
	level_chosen.emit(id)


func _on_cancel() -> void:
	if _mode == Mode.CONFIRM_UNSAVED:
		_back_to_list()
	else:
		close_requested.emit()


## Vuelve a la lista de subniveles con el subnivel pendiente elegido.
func _back_to_list() -> void:
	var pending: StringName = _pending_level
	_mode = Mode.LIST
	_pending_level = &""
	set_message("")
	refresh()
	if not pending.is_empty():
		select_option(pending)


func _refresh_options() -> void:
	super._refresh_options()
	# Los subniveles bloqueados se ven apagados aunque se puedan recorrer.
	var colors: Dictionary = _folders.get("colors", {})
	for i: int in mini(_option_labels.size(), _option_ids.size()):
		var level: Dictionary = _level(_option_ids[i])
		if level.is_empty() or i == _selected:
			continue
		var state: StringName = HubWorlds.level_state(world_entry, level)
		_set_color(_option_labels[i], String(colors.get(String(state), "texto_tenue")))


func _level(level_id: StringName) -> Dictionary:
	for level: Dictionary in HubWorlds.levels(world_entry):
		if StringName(String(level.get("id", ""))) == level_id:
			return level
	return {}
