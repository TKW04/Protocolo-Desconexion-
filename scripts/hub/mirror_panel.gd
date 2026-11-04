## Panel del espejo del hub (paso 19 de docs/propuesta-mundo-6.md §6.3; textos en
## final_boss.panel de data/hub.json y la confirmacion de las carpetas,
## folders.texts). Se abre con el pulso de espaldas al espejo (MirrorPortal):
## - «Espejo», una linea y Entrar / Volver.
## - Con cambios sin guardar, Entrar pide la confirmacion de siempre
##   («¿Seguro? Aún no has guardado.» + «Si caes sin guardar, Eco te devolverá a
##   tu última copia.»: Entrar sin guardar / Volver), como FolderPanel.
## - Entrar (o Entrar sin guardar) emite enter_chosen.
class_name MirrorPanel
extends HubPanel

enum Mode { MAIN, CONFIRM_UNSAVED }

const OPTION_ENTER: StringName = &"enter"
const OPTION_BACK: StringName = &"back"
const OPTION_ENTER_UNSAVED: StringName = &"enter_unsaved"
const OPTION_STAY: StringName = &"stay"

## Se eligio cruzar el espejo.
signal enter_chosen

var _mode: Mode = Mode.MAIN


func open() -> void:
	_mode = Mode.MAIN
	super.open()


func get_mode() -> Mode:
	return _mode


func is_confirming_unsaved() -> bool:
	return _mode == Mode.CONFIRM_UNSAVED


func refresh() -> void:
	if _title == null:
		return
	var folders: Dictionary = HubData.section("folders")
	var texts: Dictionary = folders.get("texts", {})
	var colors: Dictionary = folders.get("colors", {})
	var icons: Dictionary = folders.get("option_icons", {})
	var cfg: Dictionary = HubWorlds.final_boss_config().get("panel", {})
	if _mode == Mode.CONFIRM_UNSAVED:
		set_title(String(texts.get("confirm_unsaved_title", "")))
		var lines: Array = [{"text": String(cfg.get("title", "Espejo")), "color": String(colors.get("summary", "texto_tenue"))}]
		var risk: String = String(texts.get("confirm_unsaved_risk", ""))
		if not risk.is_empty():
			lines.append({"text": risk, "color": String(colors.get("message", "texto_claro"))})
		set_lines(lines)
		set_options([{"id": OPTION_ENTER_UNSAVED, "text": String(texts.get("option_enter_unsaved", "")),
				"icon": String(icons.get(String(OPTION_ENTER_UNSAVED), ""))},
			{"id": OPTION_STAY, "text": String(texts.get("option_stay", "Volver")),
				"icon": String(icons.get(String(OPTION_STAY), ""))}])
		set_hints("hub_confirm")
		super.refresh()
		return
	set_title(String(cfg.get("title", "Espejo")))
	set_lines([{"text": String(cfg.get("line", "")), "color": String(colors.get("summary", "texto_tenue"))}])
	set_options([{"id": OPTION_ENTER, "text": String(cfg.get("option_enter", "Entrar")),
			"icon": String(icons.get(String(OPTION_ENTER_UNSAVED), ""))},
		{"id": OPTION_BACK, "text": String(cfg.get("option_back", "Volver")),
			"icon": String(icons.get(String(OPTION_BACK), ""))}])
	set_hints("hub_confirm")
	super.refresh()


func _on_confirm(id: StringName) -> void:
	match id:
		OPTION_BACK:
			close_requested.emit()
		OPTION_STAY:
			_mode = Mode.MAIN
			_selected = 0
			refresh()
		OPTION_ENTER:
			if GameState.has_unsaved_changes():
				_mode = Mode.CONFIRM_UNSAVED
				_selected = 0
				refresh()
				return
			enter_chosen.emit()
		OPTION_ENTER_UNSAVED:
			_mode = Mode.MAIN
			enter_chosen.emit()


func _on_cancel() -> void:
	if _mode == Mode.CONFIRM_UNSAVED:
		_mode = Mode.MAIN
		_selected = 0
		refresh()
	else:
		close_requested.emit()
